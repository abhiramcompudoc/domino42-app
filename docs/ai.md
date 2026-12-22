# AI, coaching, and learning

Opponents are local heuristics. There is no network model download. The human’s hidden tiles are not shown to the player, but the AI seat reads `state.hands[seat]` for its own hand, the same way a player sees their own tiles. Explanations in `AIRationale` use public table facts only.

## Decision entry points

`GameStore.stepAIOnce` runs whenever the acting seat is not the human:

1. Build `AIConfig` from settings.
2. If `adaptiveAIEnabled`, apply `AdaptiveAIPolicy` from the active profile’s stats.
3. Ask `GameAI` (or endgame lookahead for plays).
4. Clamp the result to the engine’s legal menu.
5. Optionally set `lastAIRationale`.
6. Apply the action without adding undo history.

## Bidding

`chooseBid`:

- Empty legal list → pass.
- `neverBids` → pass if legal, otherwise the lowest-rank legal bid (needed when the dealer is forced to open).
- Scores hand strength from pip total, doubles, longest suit, count points, and aggression bias.
- May open 30 as a “helping hand” when there is no 3+ suit, at least one double, count ≥ 10, strength ≥ 88, and estimated make probability for 30 is at least 0.50.
- Easy difficulty passes below strength 82 and otherwise uses a points-bid path.
- `BidEvaluator` estimates trump length, control, and a conservative numeric ceiling so raw count does not push absurd 39–41 bids.
- `learnerOpeningBidCap31` and `conservativeBidding` tighten numeric opens and raises.
- `hideRareBids` uses the same trimmed menu as the human.

Mark type (`chooseMarkBidType`) prefers Nel-O, Sevens, or Low only under hand-shape and probability gates; otherwise High when legal.

## Trump and doubles

`chooseTrump` prefers a suit with real length, using `BidEvaluator.bestSuit` when that suit is a candidate. If the best “suit” is only the double, it may choose follow-me or a second suit. Doubles handle prefers high when legal. Nel-O mode: three or more doubles → `doublesSuit`; dangerous high doubles → `ownSuitLow`; otherwise `ownSuitHigh`.

## Play

`choosePlay` branches:

- Low: lowest tile value among legal tiles.
- Splash / plunge: highest tile value.
- Sevens: closest pip total to 7.
- No trump: `choosePlayNoTrump`.
- Fourth seat: `chooseFourthPlay`.
- If tips heuristics are off: follow low, else shed low.
- If tips heuristics are on: score legal tiles for walker leads, count donation, trump-in, double tempo, and related 42 heuristics. `TableInference` can add a small trump-in bonus when an opponent previously showed a void. An optional policy overlay adds a small integer tie-break.

`playAggression` defaults softer than bid aggression: very aggressive bidding plays as aggressive; aggressive bidding plays as normal.

Preferences labels map to `apkDifficulty` as Easy → `easier`, Normal → `easy`, Hard → `normal`. `toAIConfig()` then maps both `easier` and `easy` to AI difficulty `easy`, and `normal` to AI difficulty `normal`. Easy difficulty changes bidding thresholds. Every play still has to be legal.

## Endgame lookahead

`EndgameLookahead.pickIfEndgame` runs only in play, only with at most two tiles left, only on fourth chair, and only when at least two tiles are legal. It plays a legal tile that wins the trick if one exists.

## Adaptive policy

`AdaptiveAIPolicy.from(stats:)`:

- Skill proxy: long-term contracts-made rate.
- Risk proxy: long-term open rate.
- Engagement: 1 minus long-term abandon rate.
- Confidence: `handsPlayed / 30`, capped at 1.
- Counter variant from `PatternCounter`.

`apply(to:)` does nothing until confidence ≥ 0.25. Stronger estimated skill raises aggression. Variants adjust aggression and `adaptiveDefensePlayBonus`. Tips heuristics are forced on.

`PatternCounter` stays on `baseline` until confidence and engagement are both at least 0.35. High illegal-attempt rate selects conservative defense. Other patterns select trump-hold, void-probing, or aggressive trump pull.

`StrategyBandit` exists and is unit-tested. `GameStore` does not call it; live counter selection uses `PatternCounter`.

## Events recorded from play

When adaptive AI is on:

- Human bid: open rate and bid value; aggressive if opening ≥ 33 or raising a points bid by ≥ 2; otherwise a mild points-auction sample.
- Illegal tile tap: illegal attempt rate.
- Hand end: if the human bid, contracts-made rate; if the human defended, defender-stop rate.
- Backgrounding: session seconds and whether the player left mid bidding or play.

Learning is stored per profile in `domino42_adaptive_ai_v1.json`. Preferences can create profiles and reset the active profile’s stats. The profile screen says the data stays on device.

## Coaching

`CoachTips.handSummaryMessages` adds short lines after a hand (no-trump reminder, set/made notes, marks swing). Spoiler tiers sort lighter messages first. `trickRecapMessages` exists for completed-trick recap text; the hand summary uses the hand-summary messages.

Practice goals are fixed definitions in `PracticeGoals.definitions` (play 5 hands, win 3 as Us, make a bid 3 times, and similar). The summary shows the first four rows computed from `GameStats`.

## ML and offline teachers

`GameplayPolicyScoring.playTieBreakBonus` is the overlay protocol. `NullGameplayPolicy` returns 0. `StubLearnedGameplayPolicy` is a deterministic test stub, not a trained model.

`TraceFeatureExporter.biddingRows` rebuilds bidding features while replaying a trace: seat, contract, hand pip total, doubles, suit touches, evaluator trump length and double, estimated make probability for 30.

`ShallowRolloutTeacher` scores a candidate play by finishing the current trick with random legal opponent tiles and averaging whether the candidate’s team won that trick. It is tooling, not the live opponent.

## Safety properties covered by tests

- AI actions stay inside engine menus across many games (`GameAILegalityTests`).
- `neverBids` still produces a legal forced open.
- Bid caps, partner ladder bidding, no-trump play, fourth-chair play, and mark-bid-type choices have dedicated tests.
- `GameStore` asserts legality in DEBUG and falls back if a proposal is illegal.
