//! The deal in native Rust (the same source the program runs in `reveal_character`), checked
//! against the TypeScript port's test vectors, against the rules of the Character Creation note
//! on thousands of seeds, and the hand-written tables against the sim lane's game/data.

use {
    noonfall::{
        constants::*,
        deal::{deal, Pcg32},
    },
    serde_json::Value,
    solana_keypair::Keypair,
    solana_signer::Signer,
    std::path::PathBuf,
};

fn repo() -> PathBuf {
    PathBuf::from(env!("CARGO_MANIFEST_DIR")).join("../..")
}

/// game/data, or another copy of it named by NOONFALL_GAME_DATA (to check a sim branch's data).
fn game_data(file: &str) -> PathBuf {
    match std::env::var("NOONFALL_GAME_DATA") {
        Ok(dir) => PathBuf::from(dir).join(file),
        Err(_) => repo().join("game/data").join(file),
    }
}

fn json(path: &str) -> Value {
    let full = match path.strip_prefix("game/data/") {
        Some(file) => game_data(file),
        None => repo().join(path),
    };
    let text = std::fs::read_to_string(&full).unwrap_or_else(|e| panic!("{}: {e}", full.display()));
    serde_json::from_str(&text).unwrap()
}

fn hex32(text: &str) -> [u8; 32] {
    assert_eq!(text.len(), 64, "{text}");
    core::array::from_fn(|i| u8::from_str_radix(&text[2 * i..2 * i + 2], 16).unwrap())
}

fn sha(parts: &[&[u8]]) -> [u8; 32] {
    solana_sha256_hasher::hashv(parts).to_bytes()
}

/// The chain lane's copy of the vectors, written by server/scripts/deal-vectors.ts.
const VECTORS: &str = "server/test/chain/vectors/deal.json";

#[test]
fn the_rust_deal_reproduces_the_typescript_vectors() {
    let v = json(VECTORS);
    assert_eq!(v["program"].as_str().unwrap(), noonfall::id().to_string());
    let cases = v["cases"].as_array().unwrap();
    assert!(cases.len() >= 20);
    let mut races = [0; RACE_COUNT];
    for case in cases {
        // The roll's inputs: the owner's key, its first asset address, the slot hash.
        let owner = Keypair::new_from_array(hex32(case["ownerSeed"].as_str().unwrap())).pubkey();
        assert_eq!(owner.to_string(), case["owner"].as_str().unwrap());
        let asset = anchor_lang::prelude::Pubkey::find_program_address(
            &[ASSET_SEED, owner.as_ref(), &0u32.to_le_bytes()],
            &noonfall::id(),
        )
        .0;
        assert_eq!(asset.to_string(), case["asset"].as_str().unwrap());
        let seed = sha(&[CREATE_PREFIX, asset.as_ref(), &hex32(case["slotHash"].as_str().unwrap())]);
        assert_eq!(seed, hex32(case["creationSeed"].as_str().unwrap()), "case {}", case["i"]);

        let dealt = deal(&seed);
        let account = &case["account"];
        let stats: Vec<u8> = account["stats"].as_array().unwrap().iter().map(|n| n.as_u64().unwrap() as u8).collect();
        assert_eq!(
            (dealt.race as u64, dealt.attuned as u64, dealt.warded as u64, dealt.zone as u64),
            (
                account["race"].as_u64().unwrap(),
                account["attuned"].as_u64().unwrap(),
                account["warded"].as_u64().unwrap(),
                account["zone"].as_u64().unwrap()
            ),
            "case {}",
            case["i"]
        );
        assert_eq!(dealt.stats.to_vec(), stats, "case {}", case["i"]);
        // The sim port's form: content ids and codes.
        let d = &case["deal"];
        assert_eq!(d["race"].as_str().unwrap(), RACES[dealt.race as usize - 1].code);
        let talents: Vec<&str> = d["talents"].as_array().unwrap().iter().map(|t| t.as_str().unwrap()).collect();
        assert_eq!(talents, [STAT_CODES[dealt.talents[0] as usize], STAT_CODES[dealt.talents[1] as usize]]);
        for (i, &points) in dealt.stats.iter().enumerate() {
            assert_eq!(d["stats"][STAT_CODES[i]].as_u64().unwrap_or(0), points as u64, "case {} {}", case["i"], STAT_CODES[i]);
        }
        races[dealt.race as usize - 1] += 1;
    }
    assert!(races.iter().all(|&n| n >= 2), "every race is in the cases: {races:?}");

    let seeds = v["seeds"].as_array().unwrap();
    assert_eq!(seeds.len(), 200);
    for row in seeds {
        let row = row.as_array().unwrap();
        let dealt = deal(&hex32(row[0].as_str().unwrap()));
        let n = |k: usize| row[k].as_u64().unwrap();
        assert_eq!((dealt.race as u64, dealt.attuned as u64, dealt.warded as u64, dealt.zone as u64), (n(1), n(2), n(3), n(4)));
        let stats: Vec<u8> = row[5].as_array().unwrap().iter().map(|n| n.as_u64().unwrap() as u8).collect();
        assert_eq!(dealt.stats.to_vec(), stats, "seed {}", row[0]);
    }
}

/// C6 and C10 name docs/vectors/deal.json (the sim lane's folder). Until the sim lane commits it,
/// the chain copy is the reference; once it exists the two must be the same bytes.
#[test]
fn docs_vectors_match_the_chain_copy_when_present() {
    let docs = repo().join("docs/vectors/deal.json");
    if let Ok(text) = std::fs::read_to_string(&docs) {
        let ours = std::fs::read_to_string(repo().join(VECTORS)).unwrap();
        assert_eq!(text.replace("\r\n", "\n"), ours.replace("\r\n", "\n"), "docs/vectors/deal.json differs from {VECTORS}");
    }
}

/// The note's promises, on 5,000 seeds: every deal spends exactly 900 bp, BON is at least 10,
/// the edge is 10 to 19, no creation cap is passed and no floor is missed.
#[test]
fn every_deal_is_legal() {
    let mut races = [0u32; RACE_COUNT];
    let mut zones = [0u32; 4];
    let mut elements = [0u32; 7];
    for i in 0u32..5_000 {
        let seed = sha(&[b"property", &i.to_le_bytes()]);
        let d = deal(&seed);
        assert_eq!(d, deal(&seed), "a seed gives one character");
        assert!((1..=RACE_COUNT as u8).contains(&d.race));
        assert_eq!(d.bp(), 900, "seed {i}");
        assert!(d.stats[stat::BON as usize] >= 10, "seed {i}");
        assert!((10..=19).contains(&d.edge()), "seed {i}: edge {}", d.edge());
        let race = &RACES[d.race as usize - 1];
        for s in 0..STAT_COUNT {
            assert!(d.stats[s] <= CREATION_CAP[s].max(DEAL_FLOOR[s]), "seed {i}: {} above its cap", STAT_CODES[s]);
            assert!(d.stats[s] >= DEAL_FLOOR[s], "seed {i}: {} below the floor", STAT_CODES[s]);
        }
        for &(s, points) in race.floors {
            assert!(d.stats[s as usize] >= points, "seed {i}: race floor {}", STAT_CODES[s as usize]);
        }
        assert_ne!(d.talents[0], d.talents[1]);
        assert!(d.attuned < ELEMENT_COUNT && d.warded < ELEMENT_COUNT && d.zone < ZONE_COUNT);
        races[d.race as usize - 1] += 1;
        zones[d.zone as usize] += 1;
        elements[d.attuned as usize] += 1;
    }
    // The race weights are 30, 20, 15, 15, 15, 5: each lands within a few points of its share.
    for (r, def) in RACES.iter().enumerate() {
        let share = races[r] as f64 / 50.0;
        assert!((share - def.weight as f64).abs() < 3.0, "{}: {share}% for a weight of {}", def.code, def.weight);
    }
    assert!(zones.iter().all(|&n| n > 1_100) && elements.iter().all(|&n| n > 600), "{zones:?} {elements:?}");
}

#[test]
fn streams_are_seeded_as_c10_says() {
    // d = SHA-256(seed ‖ name); state = d[0..8], selector = d[8..16], both little-endian.
    let seed = [5u8; 32];
    let d = sha(&[&seed, b"zone"]);
    let mut by_hand = Pcg32::seeded(u64::from_le_bytes(d[0..8].try_into().unwrap()), u64::from_le_bytes(d[8..16].try_into().unwrap()));
    let mut stream = Pcg32::stream(&seed, b"zone");
    for _ in 0..8 {
        assert_eq!(stream.next_u32(), by_hand.next_u32());
    }
}

// ------------------------------------------------------------------------------------------------
// The hand-written tables against the sim lane's data (C6: "a cargo test reads game/data/stats.json
// and races.json and fails if they differ").

#[test]
fn constants_match_game_data() {
    let stats = json("game/data/stats.json");
    let rows = stats["stats"].as_array().unwrap();
    assert_eq!(rows.len(), STAT_COUNT);
    for row in rows {
        let i = row["index"].as_u64().unwrap() as usize;
        let code = row["code"].as_str().unwrap();
        assert_eq!(STAT_CODES[i], code, "index {i}");
        assert_eq!(BP_PER_POINT[i] as u64, row["bp"].as_u64().unwrap(), "{code} bp");
        assert_eq!(CREATION_CAP[i] as u64, row["cap"].as_u64().unwrap(), "{code} cap");
        assert_eq!(DEAL_FLOOR[i] as u64, row["floor"].as_u64().unwrap_or(0), "{code} floor");
    }
    let index = |code: &str| STAT_CODES.iter().position(|c| *c == code).unwrap_or_else(|| panic!("unknown code {code}")) as u8;

    let races = json("game/data/races.json");
    let races = races.as_object().unwrap();
    assert_eq!(races.len(), RACE_COUNT);
    for (id, race) in races {
        let number = race["number"].as_u64().unwrap() as usize;
        let def = &RACES[number - 1];
        assert_eq!(def.code, id, "race {number}");
        assert_eq!(def.weight as u64, race["weight"].as_u64().unwrap(), "{id} weight");
        let groups = &race["groups"];
        assert_eq!(
            def.groups.map(|g| g as u64),
            [groups["body"].as_u64().unwrap(), groups["mind"].as_u64().unwrap(), groups["spirit"].as_u64().unwrap()],
            "{id} groups"
        );
        let favoured: Vec<u8> = race["favoured"].as_array().unwrap().iter().map(|c| index(c.as_str().unwrap())).collect();
        assert_eq!(def.favoured.to_vec(), favoured, "{id} favoured");
        let mut floors: Vec<(u8, u8)> = race["floors"].as_object().map_or(vec![], |m| {
            m.iter().map(|(c, p)| (index(c), p.as_u64().unwrap() as u8)).collect()
        });
        let mut ours = def.floors.to_vec();
        floors.sort();
        ours.sort();
        assert_eq!(ours, floors, "{id} floors");
        for s in 0..STAT_COUNT {
            let wanted = race["ceilings"].get(STAT_CODES[s]).and_then(Value::as_u64).unwrap_or(NO_CEILING as u64);
            assert_eq!(RACE_CEILING[number - 1][s] as u64, wanted, "{id} ceiling {}", STAT_CODES[s]);
        }
    }
    assert_eq!(RACES.iter().map(|r| r.weight as u32).sum::<u32>(), 100);

    // The deal's own numbers, once stats.json carries them (sim/T-010 adds "deal").
    if let Some(deal) = stats.get("deal") {
        assert_eq!(deal["chips"].as_u64(), Some(DEAL_CHIPS as u64));
        assert_eq!(deal["chip_bp"].as_u64(), Some(DEAL_CHIP_BP as u64));
        assert_eq!(deal["edge_max"].as_u64(), Some(DEAL_EDGE_MAX as u64));
        let names = |k: &str| -> Vec<String> { deal[k].as_array().unwrap().iter().map(|s| s.as_str().unwrap().to_string()).collect() };
        assert_eq!(names("elements"), ["fire", "cold", "lightning", "earth", "poison", "holy", "dark"]);
        assert_eq!(names("zones"), ["north", "east", "south", "west"]);
        assert_eq!(names("groups"), ["body", "mind", "spirit"]);
        for (g, name) in ["body", "mind", "spirit"].iter().enumerate() {
            let table: Vec<(u8, u16)> = deal["tables"][name]
                .as_array()
                .unwrap()
                .iter()
                .map(|e| {
                    let code = e[0].as_str().unwrap();
                    let code = match code {
                        "SEN" => DEAL_SEN,
                        "RES" => DEAL_RES,
                        c => index(c),
                    };
                    (code, e[1].as_u64().unwrap() as u16)
                })
                .collect();
            assert_eq!(DEAL_TABLES[g].to_vec(), table, "{name} table");
        }
    }
    for table in DEAL_TABLES {
        assert_eq!(table.iter().map(|e| e.1 as u32).sum::<u32>(), 100);
    }

    let classes = json("game/data/classes.json");
    for (id, number) in [("vanguard", 1), ("striker", 2), ("ranger", 3), ("mender", 4), ("caster", 5)] {
        assert_eq!(classes[id]["number"].as_u64(), Some(number), "{id}");
    }
    // choose_class accepts exactly the numbers classes.json defines: 1 to MAX_CLASS, no gaps.
    let mut numbers: Vec<u64> = classes.as_object().unwrap().values().map(|c| c["number"].as_u64().unwrap()).collect();
    numbers.sort();
    assert_eq!(numbers, (CLASS_FIRST as u64..=MAX_CLASS as u64).collect::<Vec<_>>(), "MAX_CLASS against classes.json");
    // The bands, once game/data has them (sim/T-010 adds bands.json).
    if let Ok(text) = std::fs::read_to_string(game_data("bands.json")) {
        let bands: Value = serde_json::from_str(&text).unwrap();
        for b in 1..=5usize {
            let band = &bands[b.to_string()];
            assert_eq!(band["entry_level"].as_u64(), Some(BAND_ENTRY_LEVEL[b - 1] as u64), "band {b}");
            assert_eq!(band["level_cap"].as_u64(), Some(BAND_LEVEL_CAP[b - 1] as u64), "band {b}");
            assert_eq!(band["best_grade"].as_u64(), Some(BAND_BEST_GRADE[b - 1] as u64), "band {b}");
        }
    }
}
