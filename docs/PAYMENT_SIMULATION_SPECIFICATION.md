# Payment Simulation Specification

Fictional currency: **Happy Coins (HC)**. Coins: 1, 2, 5 · Notes: 10, 20.
There is no real currency, no card numbers, no PINs and no network.

| Method | Flow | Completion |
|---|---|---|
| auto | “The customer pays” animation | immediately |
| coins | tap coins from the customer’s purse into the drawer | inserted ≥ total |
| notes | tap notes (and coins) | inserted ≥ total |
| card | drag the smiley “Happy Card” to the terminal → beep | immediately |
| change | the customer hands over the smallest note ≥ total; the player picks change from the drawer | change selected = changeDue |

* `changeDue = amountGiven − total`. Picking change that is too much or too little shows a
  hint (“A little more!” / “Too much, take one back”). Nothing is penalised.
* **Help me:** fills in the exact pieces (greedy largest-first).
* `complete()` is idempotent. A second call returns `alreadyComplete` and changes nothing.
* Junior: coins mode shows the exact coin pictures to match, and the auto-pay button is
  always visible.
