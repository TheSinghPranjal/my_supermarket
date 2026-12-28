# Asset Bible – Hand-Drawn Watercolour Sketch Style

## Why procedural
All artwork is **original and drawn in code** by one shared renderer
(`lib/core/sketch/`). This guarantees one consistent style across 83 products, 11 characters,
fixtures and scenes. It also gives crisp results at any resolution, a tiny app size, and lazy
rendering (only the visible scene is painted).

## Style recipe (`SketchStyle`)
1. **Paper:** warm cream `#FFF3E2` base, beige grain speckles, faint fibres (seeded noise).
2. **Watercolour fill:** 3 translucent passes of the shape, each slightly displaced, plus a
   darker pigment-pooled rim (inner stroke at 25% opacity) and a soft highlight blob.
3. **Pencil outline:** the path is resampled every ~5 px and jittered along its normal with
   deterministic noise (seed = asset id). It is drawn twice (0.9 px and 1.8 px, graphite
   `#5B4636` at 85% / 35%) so lines look slightly imperfect.
4. **Colour-pencil hatching:** short diagonal strokes on the shadow side.
5. **Soft shadows:** blurred ellipses (MaskFilter.blur).

## Palette
| Name | Hex | Usage |
|---|---|---|
| Warm cream | #FFF3E2 | paper, panels |
| Soft beige | #EBDAC1 | walls, cards |
| Produce green | #9BBE88 | produce, success |
| Tomato red | #E67B70 | accents, tomato |
| Cheese yellow | #F1CE7B | stars, bakery |
| Sky blue | #B7D9E7 | dairy, cold |
| Peach | #EBAF93 | skin tones, warm accents |
| Soft purple | #C5B4D7 | household, toys |
| Wood brown | #B18B69 | shelves, crates |
| Graphite | #5B4636 | outlines, text |

## Asset naming
`<group>/<subgroup>/<id>`, e.g. `products/fruit/apple`, `characters/customers/milo`,
`fixtures/fridge`, `scenes/checkout`. Each id maps to a painter recipe.

## Reference sizes (at 1920×1080)
| Asset | Size |
|---|---|
| Product on shelf | 96 × 96 |
| Product in list | 64 × 64 |
| Customer | 300 × 420 |
| Trolley | 260 × 220 |
| Shelf unit | 1000 × 220 per row |
| Scene background | 1920 × 1080 |

## Inventory
* **Products (83):** see PRODUCT_CATALOG_SPECIFICATION.md. Shapes: round, banana, grapes,
  watermelon, strawberry, carrot, potato, cabbage, capsicum, cucumber, pumpkin, loaf, bun,
  croissant, muffin, cookie, donut, cupcake, cake, carton, bottle, jar, tub, block, wedge,
  box, bag, packet, bar, candy, tube, toothbrush, soap, towel, spray, brush, tissue, teddy,
  car, doll, blocks, puzzle, crayons, book, pencil, notebook, eraser, schoolbag, balloon,
  candles, banner, icecream, pizza.
* **Characters (11):** 10 customers + Pip the Hamster cashier. Family variants via scale and
  accessories (bow, glasses, cap, scarf).
* **Fixtures:** wooden shelf, produce crates, fridge (door open/closed), freezer chest (lid),
  checkout counter, conveyor belt, scanner (idle/flash), cash register (drawer open/closed),
  card terminal, receipt, scale (display), bags ×4 (open/closed), trolley, basket, truck
  (door open/closed), delivery boxes ×10 (closed/open), storage racks, mop, spill, bin.
* **Scenes:** store exterior, store map, aisle (per department tint), checkout, weighing
  corner, truck bay, backroom, store manager, album.
* **Decorations:** flowers, balloons, bunting, window stars, floor tiles ×3, shelf paint ×3,
  seasonal display.
* **Department icons (11):** one per department + warehouse + checkout.
* **Audio:** see `tools/generate_audio.py` (synthesised, original, soft envelopes).
