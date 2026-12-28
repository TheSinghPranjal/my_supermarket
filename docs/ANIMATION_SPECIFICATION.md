# Animation Specification

All animations use `AnimationController` / implicit animations, and controllers are disposed
in `dispose()`. Durations are gentle (250–900 ms) with ease-out-back for “bouncy” toy feel.

| Area | Animation | Implementation |
|---|---|---|
| Shopping | product lifts & flies to trolley | `FlyingProduct` overlay: quadratic arc, 550 ms |
| | product lands & trolley bounces | trolley scale 1 → 1.08 → 1 |
| | list tick | scale-in green check |
| | wrong product | shelf item wiggle (sin shake 400 ms) + bubble |
| Shelves | product snaps into slot | scale 0.6 → 1 + sparkle burst |
| | fridge door / freezer lid | rotation/height tween 350 ms |
| Delivery | truck drives in | translate from right 1.2 s + wheel spin |
| | box opens | flap rotation 400 ms, items pop up staggered |
| Checkout | conveyor | moving stripe phase (looping) |
| | scanner flash | red → white flash 200 ms + beep |
| | price display | text tween |
| | receipt printing | height grows line by line |
| | cash drawer | slide out 300 ms |
| Weighing | needle / digits roll | value tween 600 ms |
| | label prints | slide-up 400 ms |
| Bagging | item drops into bag | scale/fade into bag |
| | handles fold | rotation 400 ms, bag slides to customer |
| Customer | idle breathing, walk sway, happy hop, thankful bow, surprised pop, leave slide | `CustomerAvatar` single controller |
| Rewards | coins & stars burst, sticker flip, unlock banner | staggered tweens |

No full-screen particle storms. Bursts use ≤ 12 small particles.
