---
id: T-032
title: "choose_class and train"
lane: chain
status: open
owner: ""
claimed: 
touches: [programs/]
depends: [T-031, T-023]
---

## Goal

Meets C6 and C10. choose_class(class, name, look): owner, state dealt, class 1 to 3, a name of 1 to 24 UTF-8 bytes, look 0 to 3; dealt to alive. train(spend): owner, alive and not in a descent, stat index below 37, points x BP_PER_POINT within training_unspent, each new value within RACE_CEILING (creation caps do not bind training); nothing lowers a stat. constants.rs is checked against game/data/stats.json and races.json by a cargo test. Plan - Nutsa P3, hours 8 to 10.

## Definition of done

- [ ] Tests for every refusal (NotOwner, NotDealt, ClassNotAvailable, InvalidChoice, InDescent, NotAlive, InvalidStat, NotEnoughTraining, AboveCeiling); 30 bp spent on BON adds 3 points; the constants test passes against the sim lane's data

## Notes

