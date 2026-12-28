# Product Catalogue Specification

Source of truth: `lib/features/products/data/product_catalog_data.dart` (typed Dart data,
compile-checked). There are 83 products in 12 categories.

## Rules
* `productId`: lower_snake_case, unique.
* `barcodeId`: `HC` + 6 digits, unique. It is shown only as drawn bars, never as a long number.
* `priceValue`: 1–9 Happy Coins (whole numbers, so children can count).
* `weightable` products have a deterministic `unitWeightGrams`.
* `assetPath`: `products/<category>/<productId>`, which maps to a ProductArtSpec recipe
  (shape + palette + label) drawn by `ProductArt`.
* `defaultShelfId` is assigned when the shelf layout is generated, so each product has
  exactly one home slot.
* Bag group: fresh (fruit, vegetable) · bakery & snacks · cold (dairy, frozen, beverage)
  · home & pantry (pantry, household, toys, stationery, party).

## Categories → department
| Category | Department | Examples |
|---|---|---|
| fruit | produce | apple, banana, orange, mango, grapes, watermelon, strawberry |
| vegetable | produce | carrot, tomato, potato, onion, cabbage, capsicum, cucumber, pumpkin |
| bakery | bakery | bread, buns, croissant, muffin, cookies, donut, cupcake, cake |
| dairy | dairy | milk, cheese, butter, yogurt, cream, paneer, lassi |
| beverage | drinks | water, apple/orange/mango juice, milkshake, soda, fruit drink |
| snack | snacks | biscuits, cookie pack, chocolate, candy, popcorn, chips, cereal bar, jelly |
| pantry | pantry | rice, flour, pasta, sugar, salt, oil, lentils, spices, cereal, jam, honey |
| frozen | frozen | ice cream, frozen peas, frozen berries, frozen fries, frozen pizza |
| toy | toys | teddy, toy car, doll, blocks, puzzle |
| stationery | toys | crayons, book, pencils, notebook, eraser, school bag |
| party | toys | balloons, candles, party banner |
| household | household | soap, shampoo, toothbrush, toothpaste, towel, cleaner, brush, tissues |

## Validation (ProductCatalogService.validate)
Ids and barcodes are unique, prices are 1–9, weightable products have weight > 0, every
category has a department, and every art recipe resolves.
