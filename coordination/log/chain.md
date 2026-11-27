# chain lane log

Newest at the bottom. Only the chain lane writes here.

- 2026-11-27 17:06 UTC [nutsa+claude] T-004 to review: program builds (anchor build --arch v0) and 22 LiteSVM tests pass, including examples 3 and 4 of Payout Examples paid on-chain and a property test fed by a second copy of the rule. Derived refund, co-signed entry, floor/places/first-place/split checks on-chain. payout.ts switched from the 1/place^1.1 table to the notes' 10,000/place weights and to sequence-number tie-breaks; place-weights.ts removed. pay_out is now pay_out(amount) as in C6 (slot found from the wallet). C6 needs a CR for the co-signer and derived refund (T-022).
