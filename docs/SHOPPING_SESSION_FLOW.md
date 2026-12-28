# Shopping Session Flow

```
start(run) → session(list, empty trolley, dept = first needed)
  ├─ pickFromShelf(shelf, slot)
  │    ├─ slot empty ............................ outcome: emptySlot (hint: restock)
  │    ├─ mission & product not on list ........ outcome: notOnList (product returns, hint)
  │    ├─ mission & line already complete ...... outcome: alreadyEnough (returns, hint)
  │    ├─ trolley full ......................... outcome: trolleyFull
  │    └─ ok: shelf−1, trolley+1, list.collected+1 (≤ required), outcome: added / lineComplete / listComplete
  ├─ removeFromTrolley(productId) → trolley−1, list.collected−1 (if counted), back to home shelf
  └─ list complete → “Go to checkout” (or weighing first if the mission needs it)
```
* **Free Shopping:** there is no list and anything can be picked. Items go in the trolley as
  extras, which are never counted against a list.
* **Junior mode:** mission lists are trimmed to 3 lines with quantity ≤ 3.
* Tap and drag both work: tapping a product flies it into the trolley, and dragging it onto
  the trolley does the same thing.
