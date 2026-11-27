//! The deal of a new character (contract C10, the Character Creation note): race, the split of
//! 900 bp in 90 chips of 10 bp, the attuned and warded marks and the start zone, from the
//! 32-byte creation seed. `reveal_character` runs it on chain; `game/sim/deal.gd` and
//! `server/src/chain/deal.ts` are ports of it, and all three must reproduce the test vectors.
//!
//! Streams (C10): for each of `race`, `deal` and `zone`, d = SHA-256(creation seed ‖ the stream
//! name in ASCII); the initial state is bytes 0 to 7 of d and the stream selector bytes 8 to 15,
//! both u64 little-endian, fed to the reference PCG32 initialisation (`Rng.seeded` in
//! game/sim/rng.gd). `rand(n)` is the next 32-bit output modulo n.

use crate::constants::*;

/// PCG32 (PCG-XSH-RR, 64-bit state, 32-bit output), as `Rng` in game/sim/rng.gd.
pub struct Pcg32 {
    state: u64,
    inc: u64,
}

const PCG_MULT: u64 = 6_364_136_223_846_793_005;

impl Pcg32 {
    /// The reference seeding, `pcg32_srandom(init_state, init_seq)`.
    pub fn seeded(init_state: u64, init_seq: u64) -> Self {
        let mut rng = Pcg32 { state: 0, inc: (init_seq << 1) | 1 };
        rng.next_u32();
        rng.state = rng.state.wrapping_add(init_state);
        rng.next_u32();
        rng
    }

    /// A stream of the deal: seeded from SHA-256(creation seed ‖ name).
    pub fn stream(creation_seed: &[u8; 32], name: &[u8]) -> Self {
        let d = solana_sha256_hasher::hashv(&[creation_seed, name]).to_bytes();
        let state = u64::from_le_bytes(d[0..8].try_into().unwrap());
        let selector = u64::from_le_bytes(d[8..16].try_into().unwrap());
        Pcg32::seeded(state, selector)
    }

    pub fn next_u32(&mut self) -> u32 {
        let old = self.state;
        self.state = old.wrapping_mul(PCG_MULT).wrapping_add(self.inc);
        let xorshifted = (((old >> 18) ^ old) >> 27) as u32;
        xorshifted.rotate_right((old >> 59) as u32)
    }

    /// The next output modulo n (n ≥ 1).
    pub fn below(&mut self, n: u32) -> u32 {
        self.next_u32() % n
    }
}

/// A dealt character, in the account's numbers.
#[derive(Clone, Debug, PartialEq, Eq)]
pub struct Dealt {
    /// 1 to 6.
    pub race: u8,
    /// Points per sub-stat, by C10 index.
    pub stats: [u8; STAT_COUNT],
    /// Elements 0 to 6.
    pub attuned: u8,
    pub warded: u8,
    /// 0 to 3.
    pub zone: u8,
    /// The two talents (sub-stat indices, SEN and RES already resolved to the marks). Not stored
    /// on chain; kept for the test vectors.
    pub talents: [u8; 2],
}

impl Dealt {
    /// The budget the deal spent: always 900 bp.
    pub fn bp(&self) -> u32 {
        (0..STAT_COUNT).map(|i| self.stats[i] as u32 * BP_PER_POINT[i] as u32).sum()
    }

    /// STR + the larger of CUT and WGT.
    pub fn edge(&self) -> u8 {
        edge(&self.stats, STAT_COUNT, 0)
    }
}

/// The edge if sub-stat `code` were set to `value` (no change when `code` is out of range).
fn edge(stats: &[u8; STAT_COUNT], code: usize, value: u8) -> u8 {
    let at = |i: u8| if code == i as usize { value } else { stats[i as usize] };
    at(stat::STR) + at(stat::CUT).max(at(stat::WGT))
}

/// One group's draw table with the marks resolved and the weights of this deal applied.
struct Table {
    codes: [u8; 11],
    weights: [u32; 11],
    len: usize,
    total: u32,
}

/// The three tables for one phase of the deal: favoured sub-stats weigh double and talents
/// triple (of the base weight; a talent that is also favoured weighs triple).
fn tables(race: &RaceDef, talents: &[u8], attuned: u8, warded: u8) -> [Table; 3] {
    core::array::from_fn(|g| {
        let entries = DEAL_TABLES[g];
        let mut t = Table { codes: [0; 11], weights: [0; 11], len: entries.len(), total: 0 };
        for (k, &(raw, base)) in entries.iter().enumerate() {
            let code = match raw {
                DEAL_SEN => stat::SEN_FIRE + attuned,
                DEAL_RES => stat::RES_FIRE + warded,
                code => code,
            };
            let mut w = base as u32;
            if talents.contains(&code) {
                w *= 3;
            } else if race.favoured.contains(&code) || race.favoured.contains(&raw) {
                w *= 2;
            }
            t.codes[k] = code;
            t.weights[k] = w;
            t.total += w;
        }
        t
    })
}

/// One draw: rand(100) against the race's group weights (body, mind, spirit), then rand(total)
/// walking that group's table in printed order.
fn draw(rng: &mut Pcg32, race: &RaceDef, tables: &[Table; 3]) -> u8 {
    let g = rng.below(100);
    let mut group = 2;
    let mut acc = 0u32;
    for (i, &weight) in race.groups.iter().enumerate() {
        acc += weight as u32;
        if g < acc {
            group = i;
            break;
        }
    }
    let table = &tables[group];
    let t = rng.below(table.total);
    let mut acc = 0u32;
    for k in 0..table.len {
        acc += table.weights[k];
        if t < acc {
            return table.codes[k];
        }
    }
    table.codes[table.len - 1]
}

/// Deals a character from its creation seed. The same seed always gives the same character.
pub fn deal(creation_seed: &[u8; 32]) -> Dealt {
    let mut race_rng = Pcg32::stream(creation_seed, b"race");
    let mut deal_rng = Pcg32::stream(creation_seed, b"deal");
    let mut zone_rng = Pcg32::stream(creation_seed, b"zone");

    // 1. Race: rand(100) against the weights, in race number order.
    let draw_race = race_rng.below(100);
    let mut r = RACE_COUNT - 1;
    let mut acc = 0u32;
    for (i, def) in RACES.iter().enumerate() {
        acc += def.weight as u32;
        if draw_race < acc {
            r = i;
            break;
        }
    }
    let race = &RACES[r];

    // 2. The floor every race is dealt, then the race's own floors above it, from the same chips.
    let mut stats = DEAL_FLOOR;
    for &(code, points) in race.floors {
        stats[code as usize] = stats[code as usize].max(points);
    }
    let mut chips = DEAL_CHIPS as u32;
    for i in 0..STAT_COUNT {
        chips -= stats[i] as u32 * BP_PER_POINT[i] as u32 / DEAL_CHIP_BP as u32;
    }

    // 3. Marks: the attuned element, then the warded one.
    let attuned = deal_rng.below(ELEMENT_COUNT as u32) as u8;
    let warded = deal_rng.below(ELEMENT_COUNT as u32) as u8;

    // 4. Talents: two draws with the favoured sub-stats doubled; a repeat is drawn again.
    let plain = tables(race, &[], attuned, warded);
    let first = draw(&mut deal_rng, race, &plain);
    let mut second = draw(&mut deal_rng, race, &plain);
    while second == first {
        second = draw(&mut deal_rng, race, &plain);
    }
    let talents = [first, second];

    // 5. The rest of the chips by the same pair of draws, with the talents tripled. A lot is void
    // (and the next one drawn) when it costs more chips than remain, passes a creation cap, or
    // lifts the edge above 19.
    let weighted = tables(race, &talents, attuned, warded);
    let mut voids = 0u32;
    while chips > 0 && voids < DEAL_VOID_LIMIT {
        let code = draw(&mut deal_rng, race, &weighted) as usize;
        let bp = BP_PER_POINT[code] as u32;
        let chip = DEAL_CHIP_BP as u32;
        let cost = (bp / chip).max(1);
        let gain = (chip / bp).max(1);
        let after = stats[code] as u32 + gain;
        if cost > chips
            || after > CREATION_CAP[code] as u32
            || edge(&stats, code, after as u8) as u32 > DEAL_EDGE_MAX as u32
        {
            voids += 1;
            continue;
        }
        voids = 0;
        stats[code] = after as u8;
        chips -= cost;
    }

    // 6. The start zone.
    let zone = zone_rng.below(ZONE_COUNT as u32) as u8;

    Dealt { race: r as u8 + 1, stats, attuned, warded, zone, talents }
}

#[cfg(test)]
mod tests {
    use super::*;

    /// The reference output of pcg32_srandom(42, 54) from pcg-random.org's pcg32-demo.
    #[test]
    fn pcg32_matches_the_reference_generator() {
        let mut rng = Pcg32::seeded(42, 54);
        let first: Vec<u32> = (0..6).map(|_| rng.next_u32()).collect();
        assert_eq!(first, [0xa15c02b7, 0x7b47f409, 0xba1d3330, 0x83d2f293, 0xbfa4784b, 0xcbed606e]);
    }
}
