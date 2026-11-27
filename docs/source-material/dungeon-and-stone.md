# Dungeon and Stone: Mechanics and Setting Reference for a Game Design Document

Dungeon and Stone is the game inside the Korean web novel 게임 속 바바리안으로 살아남기 (*Surviving the Game as a Barbarian*) by Jung Yoon-kang (정윤강), first serialised on Naver Series on 31 March 2021. Its core loop is complete enough to reproduce:
- the labyrinth opens once a month and every floor has its own timer;
- experience is paid only for the first kill of each monster type;
- your level equals your number of essence slots;
- essences are rare, colour-coded drops, each with a fixed set of stats plus one passive and one active skill;
- rifts are instanced boss fights with fixed patterns and three loot rolls;
- explorers live in a walled city where mana stones are the currency and missing the yearly tax means death.

What you will mostly have to invent is the exact numbers: damage formulas, cooldowns, soul-power costs, the XP curve, monster HP and most essence stat lines.

**Source tags used below.**
- **[T]**: chapter text read directly (translated chapters 22, 31 and 106, plus the chapter-1 status-window excerpt).
- **[NW]**: Namu Wiki, read through its Korean pages and mirrors. It is a fan-edited summary of the novel that usually paraphrases or quotes it, and it is the most complete source.
- **[FD]**: the English Fandom wiki.
- **[TT]**: TV Tropes.
- **[FA]**: the deokhu.com fan archive, which mixes facts from the text with its own estimates.
- **[INF]**: my own inference.

Namu Wiki revisions sometimes disagree, and the author has admitted to some continuity errors. Both are flagged where they matter.

## TL;DR
- **The core loop to copy.** There are 9 monster grades. XP comes only from first kills: grade 9 = 1, grade 8 = 2, grade 7 = 3, rift guardian +3, floor lord +15. Each level adds one essence slot and some soul power (+10 per level up to level 5, +30 after). The original game caps at level 11. Essences drop about 0.01% of the time, cannot be duplicated, and cost 5,000,000 stone to delete, doubling each time. A rift guardian drops an essence 33% of the time, a numbered item 33% and a rift stone 66%. Floors 1 to 5 reset every month, and every floor has a fixed closing timer.
- **Your game's principles are already in the source.** One misjudgment kills even high-grade characters. Knowing the patterns ("hidden pieces") matters more than gear. Bosses have fixed patterns you can learn. The classic party is 5: tank, melee DPS, priest, mage, and archer-scout. The original game is a 2D pixel, vertically scrolling roguelike where death is permanent, which is very close to what you are building.
- **What you must invent.** No damage, armour or aggro formula is given. Most monster HP and behaviour, the full XP table and most essence stat lines are missing. Floors 8 to 10 are thinly described. Treat floors 9 and 10 and the final boss as open design space.

## Key Findings

1. **The status window is hierarchical.** It shows three main stats: Body (육체), Mind (정신) and Ability (이능). A "[+]" button expands each into "thousands" of sub-stats [NW]. Each sub-stat feeds its main stat by a fixed coefficient; for example, dexterity counts 0.5 per point and mana resistance counts 3 [NW]. One status window early in the novel reads "Body: 46 / Mind: 36 / Ability: 4" [T]. This fits your fixed stat budget directly: sub-stats carry the function, and main stats act as the budget totals.
2. **Progress is gated by discovery, not grinding.** "The same monster gives XP only once" [NW]. Opening a portal for the first time gives 2 XP, and portal XP keeps adding up, which makes speed-running the late-game XP source [NW]. TV Tropes calls this anti-grinding outright [TT].
3. **Power is bounded.**
   - Essence slots are capped by level.
   - Multiplier buffs are capped; an orc shaman's ×3 physical resistance stops at 300.
   - Duplicate essences are impossible.
   - Floor-lord essences are limited to one per character [NW].
   - In a fan tally, the protagonist's late build reaches about 523 total mana resistance [FA], which shows how far a whole run of essences can move one stat.
4. **The labyrinth is time-boxed and dangerous.** By the city's calendar it opens once a month. Everyone comes back at noon the next day, however long they spent inside [NW]. The only normal way out is to wait for your floor to close [NW]. There is no safe early extraction, so the "extraction" in your design would be your own addition [INF].
5. **The economy can kill you.** Tax starts at age 20, and failing to pay means public execution by guillotine. A non-human pays 700,000 stone in the first year and 800,000 in the second, rising after that [NW]. Newcomers often die for lack of about 1,000,000 stone [NW].

## Details

### 1. Stats

**Main stats and display**
- The three main stats are Body, Mind and Ability, with sub-stats behind the "[+]" button. The story's example: strength raises carry weight and physical attack [NW].
- When a character is created, base values are rolled at random within fixed ranges. Sixth sense, for example, rolls between 0 and 50 [NW].
- Each sub-stat has a coefficient into its main stat. Rare stats (natural regeneration, mana resistance, physical resistance, soul power, mana sensitivity) usually come in small numbers [NW].
- Library records kept by locals show stats only as Low, Medium or High. The protagonist estimates that 21 or more reads as "Medium" [NW][FD].
- Fifteen or more stacked curses permanently lower physical stats unless a priest or mage cures them [NW].
- The game has an "item level" and an "overall combat index". Hidden stats such as fame do not count towards the combat index [NW]. The fan archive's figures (item level 39,110, combat index about 23,699) are its own estimates [FA].

**Sub-stats [NW unless noted]**

| Stat (KR) | Effect | Notes and design role |
|---|---|---|
| Strength (근력) | Physical damage, carry weight | Top-tier stat |
| Agility (민첩성) | Movement speed, reflexes | Top-tier stat |
| Flexibility (유연성) | Small bonus to evasion and crit; fitting through tight spaces; landing | Negative values stiffen the body |
| Physical resistance (물리 내성) | Defence | Essential for tanks |
| Bone strength (골강도) | Defence | Upper-tier defensive stat |
| Bone density (골밀도) | Shrinks height and face (cosmetic) | Nobles eat essences to change their looks |
| Vision (시각) | Ranged weapon range and view distance | Archer stat |
| Field of view (시야) | Viewing angle; evasion bonus | — |
| Weight (체중) | Knockback; blunt damage | [T] ch.31 |
| Appetite (식욕) | Hunger comes sooner | Hunger exists only inside the labyrinth |
| Cognition (인지력) | Kinetic vision, decision speed | A negative value makes the body sluggish |
| Pain tolerance (고통내성) | Reduces pain | Matters a lot in "reality" |
| Natural regeneration (자연 재생력) | Heals wounds; can slowly regrow fingers | Rare |
| Fighting spirit (투쟁심) | Helps resist fear | — |
| Stamina (기력) | Stamina gauge; below 10% the character cannot move | Separate from HP; a stamina-regen scroll is "essential" in long raids |
| Endurance (지구력) | Maximum stamina and its regeneration | — |
| Mana resistance (항마력) | Magic resistance; resisting status effects | 400+ gives **suppression immunity**; coefficient 3 |
| Mental strength (정신력) | Resists mental magic and status effects | — |
| Soul power (영혼력) | The MP resource | Raised only by levels and a few essences; regenerates in proportion to its maximum |
| Soul regeneration (영혼 재생력) | MP regeneration | Hardest stat to obtain |
| Sixth sense (육감) | Intuition; finds hidden spaces | — |
| Element sensitivities (감응도: cold, fire, etc.) | Elemental damage | Core stat for elemental DPS |
| All-element sensitivity (모든 속성 감응도) | Boosts every element | Very valuable |
| Element resistances (내성: fire, lightning, earth, cold, poison, holy, dark) | Elemental defence | Poison resistance 100+ downgrades heavy poisoning to light |
| Cutting force (절삭력) | Sword damage | Swordsman stat |
| Jump (도약력) | Jump height | — |
| Muscle mass (근질량) | Each point adds +1% to total strength | Super-rare; only some grade-3+ monsters give it |
| Luck (행운) | Crit and random rolls | — |
| Control (통제력) | Resists mental effects and fear | — |
| Adaptability (적응력) | Debuffs weaken the longer they last | — |
| Restoration (수복력) | Scales all healing, including MP | — |
| Smell (후각) / hearing (청각) | Tracking; smelling mana to find paths | — |
| Others seen in essence lines | Lung capacity, patience, mana sensitivity, accuracy, perception hindrance, obsession (function unknown even to the protagonist), height, cold sensitivity, absorption, dexterity, digestion | [NW][FD][T] |

**Special stats [NW]**
- **Fame** gives random quests, higher NPC favour and access to District 1. It does not count towards the combat index.
- **Support** appears once you become a leader and drives "domestic" tribe management.

**Permanent stat sources**
- Essences.
- Level-ups (soul power).
- Hidden-piece consumables, which do not stack. From the Iron Grave rift: Mercurial Liquid gives +3 mana resistance, and Iron Blessing gives +3 physical resistance [NW][FD].
- Achievements. Reaching floor 5 for the first time gives +20 soul power [NW]. The fan archive lists more, such as reaching floor 8 (+50) and killing the first floor lord (+50) [FA].
- Blessings. The Dragon's Blessing raises stats. Sources disagree on the earth-dragon blessing: an older Namu revision says 20% of all stats, and the fan archive says 30% [FA][NW older revision].

### 2. Levelling and experience
- **Level-up:** soul power +10 per level up to level 5 and +30 after, plus one essence slot [NW]. Chapter 22 shows "First portal opened. EXP +2", followed by "Soul Power rises by +10. Maximum absorbable essences rises by +1" [T]. Health is not refilled on level-up [TT].
- **XP per kill:**
  - grade 9 = 1, grade 8 = 2, grade 7 = 3;
  - high mutant +1;
  - guardian +3, earned again on repeat kills; guardians on floor 8+ give +5;
  - floor lord +15;
  - special finales give 100 (Riakis, and Dreadfear's hidden route) [NW].
- **The XP curve grows explosively.** Killing every monster up to floor 4 is not quite enough for level 5, yet you need 5 essences to hunt floor 5 safely. Half of floor 6 can take a character to level 7 [NW]. Guild statistics put the average time from level 7 to level 8 at about 6 years [NW].
- **Level cap:**
  - 11 in the original game. Reaching it needs about 14,000 more XP plus the item "Dreaming Soul", which comes from a 0.001% golden chest inside the Fortress of Souls rift [NW].
  - The cheat version of the game allows level 30 [NW].
  - TV Tropes says "10 (11 with a rare item)" [TT], which agrees.
- **Level loss:** some events drain levels, and each lost level locks a random essence slot [NW].
- **Explorer grades:**
  - Measured by "the total essence engraved on the soul" [T ch.22]. The guild looks only at the average essence grade and ignores synergy [NW].
  - Grade 6 is mid-tier, 5 is upper, 4 is top, and 2 is the "near-strongest" line.
  - The guild reviews promotions from grade 6 and holds exams from grade 5. Exams need guild merit from completed requests.
  - Team grade is recognised only from grade 6 up [NW].
  - About 30% of explorers reach floor 5 [NW].

### 3. Essences

**Drops and absorption**
- The normal drop rate is 0.01%, rising a little with grade. Some grade-3 monsters drop at 5% [NW].
- An essence appears as a fist-sized floating orb of light and is absorbed by touching skin [NW]. It vanishes after 30 minutes [FD].
- **Colour decides which active skill you get.** From grade 3 up, a monster has 5 or 6 possible colours [NW].
- You get the stats, the passive and one active [NW]. Skills are weaker than when the monster uses them, and a monster's unique traits are never passed on [NW].

**Restrictions**
- No duplicates: any overlap in skills blocks absorption.
- A normal essence can be upgraded into its guardian version [NW].
- With no free slot, the orb passes straight through you [NW].

**Guardian essences**
- Rainbow-coloured, with ×1.5 stats and **every** active skill.
- 33% drop chance in the game [NW].
- Grade 5+ guardian essences are "graduation" essences, i.e. endgame-final. Floor-5 guardian essences sell for hundreds of millions of stone [NW].

**Floor-lord essences**
- They soak more deeply into the soul, are limited to one per character and cannot be deleted.
- The Chaos essence was appraised at 4.27 billion stone [NW].

**Deletion**
- Done at a temple: 5,000,000 stone the first time, then about double each time [NW].
- In the ritual, which needs a bishop-level priest, you cut a "thread of light" to the caged beast. Only temples or saints can do it [NW].

**Variant and custom essences**
- Variant monsters on the basement floor carry other monsters' skills [NW].
- A synthesis machine in the basement lab takes 3 mana stones: slot A sets the stats, B the passive and C the active. Killing the resulting monster drops a fused essence [NW].
- Some grade-1 essences have two passives and two actives in two colours [NW].

**Loot rule**
- Whoever wants the essence pays the others the guild's posted average price; if several want it, it goes to auction within the party.
- If nobody can pay, the party waits 30 minutes for it to vanish [NW].

**Market**
- Grade 5+ essences cost tens of millions of stone [NW].
- Information on grade-9 essences is in the library; information on grade 8+ is sold by the guild [NW].
- A mage's test tube (15,000,000 stone) can carry an essence out of the labyrinth [NW].

**Other rules**
- Skill effects from different essences mostly **multiply** [NW].
- Some essences only work for certain races [NW].
- Essence stats can change a person's personality [NW].

**Notable essences** (P = passive, A = active; stats from [NW]/[FD]/[T] unless marked)

| Grade | Essence | Key stats | Passive / Active | Design role |
|---|---|---|---|---|
| 9 | Goblin | Low-tier utility | P: paralytic poison on melee; A: create trap | Starter poison |
| 9 | Goblin Archer | AGI+2, Flex+4, Vision+6, Accuracy+8, Perception-hindrance+6, Poison-res+4, Obsession+7 | P: poison arrows; A: stealth walk | Archer starter |
| 9 | Gnome | — | A: blend into surroundings within 3 m; cannot move | Ambush, hiding |
| 9 | Slime | Lowers physical stats | — | "Worst" trap essence |
| 9 | Blade Wolf | — | Scent tracking | Tracker |
| 8 | Stone Golem | — | A: suppress (target cannot move until any damage lands; resisted by high mana resistance) | Crowd control |
| 8 | Death Fiend | — | P: strong regeneration; A: summon ghouls | Best early essence |
| 8 | Living Armor | — | A: restore equipment to its state 5 minutes ago, including numbered-item uses | Dwarf combo to reset cooldowns |
| 8 | Orc Shaman | — | A: one target's physical resistance ×3 for 10 s, capped at 300 | Support |
| 8 | Lizardman Scout | — | A: thermal vision that reveals stealthed targets | Scout |
| 8 | Iron Hill Chaser | Jump and agility medium | P: bonus penetration after an ambush; A by colour: piercing arrow (red), terrain burst (blue), weak point (yellow) | Shows colour = active |
| 7 | Corpse Golem | Pain tolerance+70, Bone strength+55, Poison-res+12, STR+15, Cognition-5, Appetite+9, Weight+21 | P: acidic blood; A: flesh burst | Tank starter [T ch.31] |
| 7 | Bone Knight | Cutting+12, Bone density+55, AGI+15, END+15, Flex-7, Height-25 | P: halves poison, bleed and decay; A: life drain on hit | 3 subtypes with different actives |
| 7 | Yeti | STR+10, AGI+10, Bone strength+15, Cold-res+25, Cold-sense+15 | — | Ice melee [T ch.106] |
| 7 | Iron Tusk (아이안트로) | — | A: knockback immunity while feet are grounded | Tank |
| 7 | Mimic | Sixth sense+50, Luck+20 | P: +30% mana-stone drops; A: personal storage space | Economy |
| 7 | Nameless Statue | — | A: temporary random essence of grade ≤5 (mostly fails) | Gamble; considered "trash" |
| 6 | Death Knight | — | A: aura that cuts enemy healing | Anti-heal |
| 6 | (unnamed) | — | P: "Prophet of Misfortune", random prophecy logs | Information |
| 5 | Vampire (guardian) | NR+45, STR+15, AGI+15, MR+30, PR+12, Soul power+21, Mana-sense+30, Dark-res+12, Solar-res-12 | P: cannot die while the heart is intact; A: blood-mark buff; regen that grows as HP falls; temporarily steal a skill | Sustain |
| 5 | Orc Hero | STR+70, AGI+35, Fighting spirit+40, PR+20, Bone strength+30 | P: resistances rise below 50% HP, maximum at 20%; A: war cry (red) / banner that cuts stamina cost (blue) / **Gigantify** (green), raising threat and Body stats | Core tank; 3 colours |
| 5 | Troll | — | A: frenzy; targeted super-regeneration | Bruiser |
| 5 | Bloodroar | — | P: cannot die from bleeding; A: grant your own skills to others | Support |
| 5 | Drake | — | A: stop all regeneration on a target | Anti-heal |
| 5 | (unnamed) | — | P "Impure One": −1 essence slot, all actives ×1.5 | Trade-off example |
| 4 | Hausiel (guardian) | — | P: instant level 8 but no more XP ever; A: summon labyrinth defences; A: target mark that drops aggro | Trap for new players |
| 4 | Uumdal | — | P: binds the first item you obtain and gives it bonuses | Shield-dwarf core |
| 4 | Guano Sea Serpent | — | P: aura that doubles damage over time and blocks cleanses; A: suicide spirits that inflict scurvy | Curser core |
| 4 | Sea Merchant | — | A: binding unfair contract | Rare utility |
| 3 | Ogre | STR+140, MR+80, PR+40, All-res+10, NR-40, Cognition-20 [FA] | P: physical resistance ×2, ×4 against slashing; A: Swing (red), blunt power scaling with strength; A: Crouch (navy), resistances and regen ×20 for 3 minutes | Tank keystone |
| 3 | Storm Gush | STR+90, AGI+55, PR+75, NR+50, Lung+40, Lightning-res-30 | P: regen in seawater; A: pull enemies within 5 m (fails above 1,000 kg); A: 2 s stun within 10 m; more | Control tank |
| 3 | Bellarios | MR+200, All-element sense+30 | P: chance of a stat gain when grade-3+ monsters die nearby; A: "Scales of Greed" (MR 500+ halves magic damage, 1500+ gives immunity); A: "Dragon Orb", ×12 resource drain on everyone | Anti-mage |
| 3 | Vol-Herchan | PR+70/+75 (sources conflict), Poison-res+120, Bone strength+80, Muscle mass+15, AGI-30, Flex-50 | P: evolving hide | Tank |
| 3 | Deep Sea Giant | STR+55, PR+35, NR+35, MR+35, Dark-res+55, END+40, Adapt+70 | P: transformation skills cost half soul power; highest stat ×1.5 | Shape-shifter |
| 3 | Death Lord | — | A: cannot die for 1 minute; Mind and Ability converted to Body | Top-tier invulnerability |
| 3 | Machine Giant | — | P: eat mana stones to restore soul power | Money buys MP |
| 2 | Man-faced Bird | — | P: unsummoning refunds 80% of soul power and cuts the cooldown 80%; A: target loses 1% HP per second, stackable | Necromancer core |
| 2 | Evilus (guardian) | — | A: altar that revives you up to 3 times | One of the few revives |
| 1 | Tol-Lapupa | — | P: blocks all projectiles at a soul-power cost | — |
| 1 | Kashan | — | P: luck aura of −200; A: damage +200% per 10 luck | — |
| 1 | Taurburd (9th-floor guardian) | — | 7 "eye" actives: shield, beam, blink, time-stop illusion, illusion | "Everything in one" |
| Floor lord | Tears (Tetrasea) | NR+1500, Pain-res-150, Mental-150, Stamina+150 [FA] | — | Endgame sustain |

**Builds as archetypes**
- **Bjorn, shield barbarian ("수호자", level 9).**
  - Path [FA][NW]: Corpse Golem → Vampire guardian → Orc Hero at level 4 → Ogre (swapped in for the Vampire through a floor-4 hidden piece) → Manticore at level 5 → Storm Gush → Vol-Herchan plus Gachabon at level 7 → Gachabon removed and Bellarios added at level 8 → a custom essence (Arbet + Uumdal + Orc Hero).
  - Final set: Ogre, Storm Gush, the custom essence, Vol-Herchan, Deep Sea Giant, Bayon, Bellarios, and the Tears floor-lord essence.
- **Hikurod, dwarf tank.** Iron Tusk (knockback immunity), Illatrek (lightning), Release (fires that energy as a projectile), and Living Armor to reset numbered-item cooldowns [NW][FD].
- **Missha, beastfolk ice dual-blade.** Yeti, Vitol, Tyrant Tarunbas [NW][FD].
- **Erwen, fairy spirit archer and scout.** Chaos floor-lord essence [NW].
- **Ainar, barbarian spear.** Bone Knight, Berthas, Titanus [FD][FA].
- **Abed, poison necromancer.** Medusa, Death Lord, Puppeteer, Corpse Explosion [FD].

### 4. Skills and combat
- **Resources:** soul power is the MP for active skills [T ch.22]; stamina is separate [NW]. Exact costs and cooldowns are not published, apart from scattered cases: a 3-minute cooldown on Revenge, Storm's Eye lasting 5 s, Tyrant's Roar stunning for 2 s [NW].
- **Aggro:** there is a "threat" value. Gigantify raises it, "Coffin of Sacrifice" raises it a lot, and Target Designation dumps it [NW]. Bosses target whoever is nearest; Dreadfear, for example, attacks "the closest person, ranged or melee" [NW]. No formula is given **[must invent]**.
- **Damage types:** physical (slashing, blunt, piercing), magic, fixed damage, and the elements fire, lightning, earth, cold, poison, holy, dark, solar and chaos [NW].
- **Monster types and weaknesses:**
  - Ethereal monsters are immune to physical damage.
  - Undead die when their core is destroyed and are weak to holy, then fire.
  - Ice and beast monsters are weak to lightning; dark monsters are weak to solar.
  - Fliers counter melee; tower-type monsters cannot move; caster monsters have weak basic attacks.
  - "Affinity" is described as the core of the game [NW].
- **Status effects:**
  - paralysis, poison (light or heavy), bleeding;
  - hypothermia: on the Glacier Cave field, agility is "greatly reduced" and cold damage doubled [T ch.106];
  - confusion, fear, petrification, stun, charm, suppression;
  - lethargy: no MP regeneration and casts are interrupted;
  - exhaustion: Body −30%, and actions cost MP [NW].
- **Party roles:** the "classic" line-up is guardian (tank), melee DPS, priest, mage, and an archer who doubles as scout. "Maximum efficiency is when everyone carries one person's share." Tanks "cannot be replaced" [NW].
- **Why parties are 5:** the in-world reason is the Bond spell (결속). Bond puts a party at the same starting point and lasts 24 hours. It "is limited to 5"; a 6-person version is researched later in the story [NW].
  - Costs: 15,000 stone for 2 grade-9 explorers, and about 100,000 for 5 explorers averaging grade 6.5 [NW].
  - The Witch's Hut rest area also admits at most 5 [NW].

### 5. Races [NW unless noted]

| Race | Traits | Unique mechanic | Social standing and tax |
|---|---|---|---|
| Human | Can use aura and become a spirit user, mage or priest; strong late-game potential; no summoning synergy | Knights, Three-God church | Lower tax; 20-year tax cut after having a child; priests and paladins exempt |
| Barbarian | 2 m+ tall, huge strength | **Spirit engraving** (혼령각인) tattoos: stage 1 costs 550,000 stone and 12 hours of pain, stage 2 costs 1,000,000 and 10 minutes, stage 3 costs 2,000,000 and branches into flame, steel or wild (later stages run to 8 or 9). **Soul inheritance**: pass one essence to a descendant, and the giver dies | Higher tax; 2-year tax cut after a birth; given only a weapon; pays double coach fare (500 vs 250) |
| Dwarf | Builders and smiths | **Blessing of Arms**: numbered items ×1.5 | Smiths get a tax reduction |
| Beastfolk | High base agility and smell; 7 tribes (Red Cat, Black Bear, White Rabbit, Blue Wolf…) | **Soul beast** contract (talented individuals only): summon, empower or ability type; the beast grows and awakens | 2-year interest-free tax loan from the race |
| Fairy (elf) | Sharp hearing; senses traps; moves silently through brush | **Spirit arts**: four elemental spirits plus rare dark and light ones; uses "elemental/natural force" as its resource | 3-year interest-free tax loan; feud with barbarians |
| Dragonkin | High base stats; long-lived; very few in number | Dragon Words; passive Dragon Fear; power held in the heart; forges Ark metal once a year; the **Dragon's Blessing** can be given to other races through a hidden quest | No tax at all; landed, near-noble status |

Beastfolk, dragonkin and dwarves have good synergy with summoning; humans have none [NW]. Six "creation treasures", one held by each race, are needed to enter the final floor [NW].

### 6. Classes and non-essence powers
- **Mages:**
  - Cannot eat essences and use no soul power.
  - Highest damage and strong area attacks, but fragile.
  - Count as one explorer grade higher, and may train before age 20.
  - Spells are graded 9 to 1. Learning grade 6+ effectively requires the Mage Tower. Examples: Fireball (grade 6), Chain Lightning (grade 4), Multi-teleport (grade 4, up to 20 people), Dimension Door (grade 1, up to 30 people, early return to the city) [NW].
- **Priests (Three-God church):** humans only and tax-free. Divine power heals and cleanses. To have a priest assigned, a team needs 3+ explorers of grade 5 or better plus merit with the temple [NW].
- **Knights and aura:** knights reach level 5 with an elixir and then buy high-grade essences. "Knights are a counter to tanks", because aura ignores defence [NW].
- **Achievements ("baptism"):** raise divine power for priests and mana for mages instead of soul power [NW].
- **Hidden class:** the Karui priest, which combines divine and dark magic [NW].

### 7. The labyrinth

**General rules**
- Opens monthly. Your starting point is random unless you have Bond [NW][T].
- Closing timers: floor 1 168 h, floor 2 240 h, floor 3 15 days, floor 4 23 days, floor 5 30 days, floor 6 60 days, floor 7 75 days [NW][FD].
- Floors 1 to 5 reset every month; floors 6+ keep their own continuous time [NW].
- From floor 2 the darkness "eats light", so you cannot see past about 10 m [NW].
- Information about floor 5+ is closely guarded [NW].

| Floor | Name and layout | Monsters and grades | Features |
|---|---|---|---|
| B1 | Archive (기록 보관소) | Variants; natives (absorb 3 to 7 essences, cannot level) | Entry needs 3 fragments from floor 3 plus a floor-1 portal; max 60 people; after day 7, time runs as it does outside; synthesis lab; floor lord Rekardo |
| 1 | Crystal Cave: crystals give light; 4 directional zones | Grade 9: goblin (north), ghoul (west), gnome (south), blade wolf (east); all four at the centre | Great Sage monument; dark outer edge; floor-2 portal found in about a day with a compass; floor lords Dreadfear (Fear) and Berzak (Abyss) |
| 2 | 4 regions (Beast's Den in the east, Land of the Dead, Rock Desert, a marsh); starlit ceiling | Packs of 10 to 15, variants and higher grades (sabre-tooth tiger and werewolf at grade 8; Death Fiend) | Hidden bosses Orc Hero and Orc Lord; rifts stop opening after day 7 |
| 3 | Pilgrim's Path: every route converges; huge | Witch's Forest: grade-9 fairy, wraith, witch-lamp; grade-8 owlbear, dryad, homunculus | Witch's Hut (max 5); floor lord Riakis; a single rift, the White Temple, until day 13 |
| 4 | Sky Tower: stage-based | Floor-3 monsters in random packs; rare grade 6 (about once every 3 days) | Rifts only at stage 25+; hidden field "Labyrinth of Larcaz" with equal-grade essence swaps |
| 5 | Great Demon Realm: open world with named fields (Hellfire Canyon, Ashen Mountains, Lava Lake, Frost Canyon) | From grade-8 fire dead up to grade-5 Ifrit and Hell Flame | Clans "control" hunting grounds; first arrival +20 soul power; 12 rift types; floor lord Siliat (seals every essence skill in range) |
| 6 | Great Sea: real sky, islands, ships, navigators | Up to grade 3 (Storm Gush); grade-4 siren queen | Starting island; Treasure Island (its mimic always drops numbered items); Skull Island hidden piece; floor lord Tetrasea |
| 7 | Dark Continent / Icerock | Grade-3 Bellarios; machine-type monsters at the ruins | Two floor lords, including Deadred (Darkness) |
| 8 | Land of Dawn: the "deep layer" starts here; small | — | Every rift has a high mutant as guardian; a clear offers a portal to floor 9 or back; Frostlord's Palace rift; floor lord of Hope |
| 9 | Star Grave: ruins | — | Hell Castle rift (Taurburd); hundreds of explorers worked this floor in the "golden era" |
| 10 | Gate of the Abyss | — | Needs the six creation treasures; one party (6 people) |

**Dimensional collapse** is "the real disaster": more dangerous than any floor lord, and it comes without warning. It wiped out the golden-era explorers [NW]. **Not found:** clear rules for what triggers it.

### 8. Rifts
- An instanced "labyrinth within the labyrinth". The ground shakes and a portal appears at a random spot. There are "more than 100" types [NW].
- The essence drop rate rises "exponentially" inside [FD].
- **Guardian loot:** essence 33%, numbered item 33%, rift stone 66% [NW]. In chapter 375 the protagonist instead says 33.3% each, an acknowledged inconsistency [NW].
- A guardian kill gives +3 XP, and you can earn it again on repeat kills [NW].
- Guardians have **fixed patterns** that change only at HP thresholds or when a device is triggered [NW].
- Floor 1 has 4 rifts, and a rift takes at least 3 monthly cycles to reopen. A grade-8 mana stone placed on the monument biases which rift opens; a sandworm stone favours the Iron Grave [FD][NW].

| Floor | Rift | Guardian | Notes |
|---|---|---|---|
| 1 | Bloody Citadel | Cursed Knight Blatter, or Vampire Duke Cambormir (variant) | Opened by placing a grade-8 mana stone from the Land of the Dead on the monument |
| 1 | Glacier Cave | Tyrant Tarunbas, or Kirdui (troll variant) | Hypothermia field |
| 1 | Green Mine | (unnamed) | Hidden side tunnel |
| 1 | Iron Grave | Iron Man Ildium | +3 permanent-stat consumables |
| 3 | White Temple | Knight of the End (grade-5 high mutant) | **Competitive:** only the first team reaches the boss; a failure opens the next team's door |
| 4 | Golden Ruins / Doppelganger Forest | Doppelganger, whose crystallise move cuts magic damage by 99% and physical by 90% | Up to 3 teams (15 people) |
| 5 | Fortress of Souls | Hausiel, a maze-type guardian that grows stronger over time | Level-drain event (0.001%); golden chest with Dreaming Soul |
| 8 | Frostlord's Palace and others | — | — |
| 9 | Hell Castle | Taurburd (grade 1) | — |

A floor lord's **floor stone** opens a rift on its floor once. The double-digit numbered item No.18 opens rifts using rift stones [NW].

### 9. Monsters
- **Classes [NW]:**
  - Mutant: same race, different class.
  - Higher species: a grade above the floor's average.
  - Rare species: only in rifts, or very rare like the mimic.
  - High mutant: named, has memory, uses *other monsters'* abilities, gives +1 XP and can drop numbered items.
- **On death:** the body breaks into light and drops loot. Monsters respawn, and roaming packs grow the longer a floor stays open. Monsters ignore corpses [NW]. The "Distortion" spell keeps the carcass and materials [NW].
- **Floor lords:** +15 XP. They drop a floor treasure (above numbered items), a floor stone and a floor essence. On upper floors they take months to years to respawn. By law, hunting one needs an application at the guild [NW].
  - **Dreadfear** (floor 1, respawns every 6 hours): has a chance to appear once 5+ explorers group together, from day 3. It fights in 4 phases with stacking buffs, including a "Veil of Betrayal" phase where allies turn invisible and friendly fire does ×5 damage. Only 10 five-person clears are on record [NW].
  - **Riakis** (floor 3): 4 phases. It closes the portals and corrupts the floor, and you must corrupt 12 of its 36 body parts within about 10 minutes [NW].
  - **Tetrasea** (floor 6): a sea raid fought from ships [NW].

### 10. Items and equipment
- **Mana stones:** grade 9 is worth about 20 stone (one loaf of stone-bread), grade 8 about 100; a grade-7 stone is fist-sized. Alchemists turn them into food and steel, and their raw material is "life force" [NW].
- **Numbered items ("Numbers"):**
  - Come mainly from rift guardians, and each has a unique effect.
  - They come from a 10,000-entry catalogue. Lower numbers are stronger, grouped into single-, double- and triple-digit tiers plus "secret" ones.
  - Described as "the easiest way to power up once growth hits its limit" [NW].
  - Examples [NW]:
    - No.8820 Iron Wall boots: physical and mana resistance ×2 for 3 s.
    - No.3112 Guardian's Bracer: −5% damage taken; active knockback plus debuff immunity; about 50M stone.
    - No.7611 Necromancer's Deceit: survive lethal damage 3 times.
    - No.1911: cooldowns −70% for 5 minutes.
    - No.687 Siege Slayer: +40% strength, −80% agility.
    - No.7777 Garpas Necklace: a mana-stone gacha.
    - No.9425 Frost Spirit Ring: seals one essence's skill.
- **Consumables and tools [NW]:**
  - Torch: 10,000 stone, lasts 3 days. Flare: lights 50 m.
  - Expandable backpack: 2,500,000 stone, with auto-sort, single-item retrieval and weight reduction.
  - Subspace ring: "millions" of stone.
  - Message stone: about 300 m range.
  - High-grade potion 200,000 stone; top-grade potion 1,030,000, which regrows limbs. Potions are painful and do nothing for the dead.
- **Gear tiers:** equipment materials are graded, with grade-6 Ark ingots at the top. Grade-2 materials need a floor-4 explorer. Adamantium is grade 5 [NW]. **Not found:** crafting or enchanting rules.

### 11. Economy and the city
- **Rafdonia** is the only walled city, divided into 14 districts [NW]:
  - District 1, Karnon: royals and nobles; you need fame to enter.
  - Districts 2 to 5, Commelby: commerce.
  - District 6, Gnome Tree: farms and nobles' resorts.
  - Districts 7 to 13, Rabigion: a portal plaza in each district; 70% of the population.
  - District 14, Bifron: exile slum.
- **Noark** is the rival faction, living underground and outside the walls [NW].
- **Costs [NW]:** a meal about 300 stone; a month's living about 70,000; an inn 9,000 a night; a cheap steel vest 360,000; a fine of about 300,000 for using abilities in the city.
- **Guild:** sells Bond, essence prices and information; handles bounties, requests and disaster aid; runs a separate exchange office for each grade [NW].
- **Other facilities [NW]:**
  - Alminus Exchange: 3,000 stone per search, 300,000 per appraisal.
  - Bank: lets you name an heir and offers anonymous lockers.
  - Sky Auction: blind, free bidding.
  - Temples: healing and essence deletion.
  - Training ground: the only place in the city where abilities may be used.
  - Library: grade-9 information.
- **Income:** low-floor explorers earn in units of about 10,000 stone, while robbing gear pays far more, so looting is tempting [NW]. A human who reaches floor 5 has effectively stopped worrying about tax, and a floor-5 explorer is considered the "best spouse" [NW].

### 12. Social systems
- **Clans:** registered with the guild by submitting rules and a leaving clause. They start at grade 5, and real benefits (for example, a dedicated checkpoint) begin at grade 4. Killing Dreadfear is one way to get promoted. Clans are recommended from floor 6, and leaving one is costly [NW].
- **Nobility:** barons may have several wives, and nobles are judged only under noble law [NW].
- **Evil spirits (players):** hunted and executed when caught [NW].
  - The Ghost Busters community, a secret spirit-world forum for players, meets monthly. An hour there is one second in the world, and 100,000 GP equals 2,000,000 stone [NW].
  - The Round Table has a gem that glows green when a claim is new to most of the room and red when most already know it [NW].

### 13. Death and risk
- One mistake can kill a high-grade explorer [NW]. In the original game, death means starting a new character [NW].
- Corpses count as objects and cannot be carried out without Distortion [NW].
- **Looters:** executed the moment they return to the city if caught. They ambush parties at portal exits by luring monsters there. The guild only acts on reports [NW].
- **Revival:** only the rare Evilus altar (up to 3 revives) and Necromancer's Deceit [NW]. **Not found:** any general resurrection service.

### 14. Progression arc
- Floors 1 to 2: starter essences and first rifts.
- Floor 3: the White Temple.
- Floor 4: rifts at stage 25+.
- Floor 5: the check is 5 essences and level 5; clans control hunting grounds.
- Floor 6: ships and clan scale.
- Floors 7 to 8: grade-3 essences.
- Floors 9 to 10: collect the six creation treasures, then the Gate of the Abyss [NW][INF].
- Planning the route to the final build matters "several times more" than the final build itself [NW].
- **Endgame:** floor-lord raids from floor 6 up, with grade-1 monsters (Leviathan, Kashan) as named challenges [NW]. **Not found:** what lies beyond the Gate of the Abyss.

### 15. Other systems
- Hidden pieces are central to the game; hunger is active only inside the labyrinth; achievements give permanent stats [NW].
- The "Room of Balance" hidden piece lets you swap an essence for one from a chosen category (Body, Mind or Ability). Sacrificing a guardian essence raises the grade offered, and offering an essence nobody has owned can unlock a rainbow essence one grade higher [NW].

## Design-support research
- **Party scaling, Risk of Rain 2.** From the riskofrain2.wiki.gg "Difficulty" page:
  - difficulty coefficient = (playerFactor + minutes × timeFactor) × stageFactor
  - playerFactor = 1 + 0.3 × (playerCount − 1)
  - timeFactor = 0.0506 × difficultyValue × playerCount^0.2
  - stageFactor = 1.15^stagesCompleted
  - "difficultyValue is equal to 1 for Drizzle, 2 for Rainstorm, and 3 for Monsoon"
  - Disconnected players still count, and chest costs scale with the same coefficient.
  - Use this shape for 1 to 5 players, but make it tick-based and integer-only.
- **Not researched in this pass:** Monster Hunter, Tarkov, Hades, Dark and Darker and Diablo. Anything about them would be general knowledge only.
- **Lockstep networking.** Bettner and Terrano's "1500 Archers on a 28.8" (Gamasutra, 2001) describes Age of Empires: "Turns were typically 200 msec in length … sent out for execution two turns in the future." In their testing, "250 milliseconds (ms) not noticed; 250-500 ms playable." The standard techniques:
  - exchange only inputs, each scheduled to apply at tick + delay;
  - hash the full state every tick or periodically, and halt on a mismatch;
  - use fixed-point arithmetic (e.g. 32.32), a seeded RNG and ordered collections;
  - a headless server replays the recorded inputs and compares hashes.
- **Copyright.** US §102(b) excludes ideas, systems and methods of operation.
  - *Tetris Holding v. Xio Interactive*, 863 F.Supp.2d 394 (D.N.J., 30 May 2012), Judge Freda L. Wolfson, ruled for Tetris: "Tetris Holding cannot copyright a method of operation, but may copyright an expression of a method of operation if it is distinguished from the method itself."
  - *Spry Fox v. Lolapps*, No. 2:12-cv-00147-RAJ (W.D. Wash., 18 Sept 2012), denied 6Waves' motion to dismiss: "No one would deny the many similarities between Triple Town and Yeti Town." The case settled in October 2012, and the Yeti Town IP was transferred to Spry Fox.
  - In practice: copy the functions (essence slots, first-kill XP, graded monsters) and rename everything specific (Dreadfear, Bellarios, "Numbers", Rafdonia). This is general information, not legal advice.

## Recommendations
1. **Map sub-stats onto your fixed stat budget.** Treat each essence as a fixed trade-off bundle; the source already uses negatives, such as Ogre's −40 natural regeneration. Cap multipliers the way the orc shaman's buff is capped at 300. *(My decision; the discarded alternative is an open-ended main-stat system.)*
2. **Reuse first-kill XP and slot-capped levels.** Keep the level cap low (about 10), so that gear and essences only widen margins and skill decides results.
3. **Build the staked "rift pass" like the competitive White Temple,** where the first verified clear wins. Fixed guardian patterns suit deterministic replay well.
4. **Keep the 5-person cap,** justified in-world by a spell like Bond.
5. **Invent these yourself:** damage, armour and aggro formulas; costs and cooldowns; the XP table; HP per grade; and the content of floors 8 to 10.

## Caveats
- Almost everything here comes from fan wiki summaries. Most Namu Wiki pages blocked direct access, so I read them through mirrors and search snippets. I read chapter text directly only for a few early chapters.
- Some numbers vary between revisions and sources:
  - rift drop rates;
  - Vol-Herchan's physical resistance;
  - whether floor 2's Land of the Dead lies west or south;
  - the earth-dragon blessing (20% or 30%).
- Fan-archive totals (item level, combat index) are estimates.
- The manhwa covers only the early arcs. It was adapted by Han Tae-su with art by MIDNIGHT STUDIO and launched on Naver Series on 19 April 2023, with the English version following on 12 August 2023.
- I could not access your Obsidian vault, so nothing here is linked to it.