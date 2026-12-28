# Cashier & Checkout Flow

1. **Unload:** each trolley unit becomes a conveyor unit `{unitId, productId}` (so 3 apples
   become 3 units).
2. **Scan:** drag a unit across the scanner. `BarcodeScannerService.scan(barcodeId)` resolves
   the product. `CheckoutService.scanUnit(unitId)`:
   * unknown unit / barcode → `invalid`
   * already scanned → `duplicate` (no second charge)
   * weighable, weighing required and not weighed → `needsWeighing`
   * ok → receipt line (grouped by product) and subtotal += price.
3. **Junior helper:** “Auto-scan” scans the remaining units one by one with the animation.
4. **Total:** the receipt prints and shows the total.
5. **CheckoutValidator** before payment: every unit is scanned, unit counts equal trolley
   counts, required weighables are weighed, and subtotal = Σ price × qty.
6. **Payment** (see PAYMENT_SIMULATION_SPECIFICATION.md).
7. **Bagging** (see BAGGING_SYSTEM.md).
8. **CheckoutValidator.finalCheck:** payment is complete and every unit is bagged. Then the
   bags are handed over and the reward is applied once.
