import 'package:flutter/painting.dart' show Color;

import '../../../core/sketch/palette.dart';

enum UpgradeKind { upgrade, decoration }

class StoreItem {
  const StoreItem({
    required this.id,
    required this.name,
    required this.description,
    required this.cost,
    required this.kind,
    this.starsNeeded = 0,
    this.iconProductId,
    this.color = Palette.cheese,
  });

  final String id;
  final String name;
  final String description;
  final int cost;
  final int starsNeeded;
  final UpgradeKind kind;
  final String? iconProductId;
  final Color color;
}

const storeUpgrades = <StoreItem>[
  StoreItem(id: 'bigger_fruit', name: 'Bigger Fruit Stand', description: 'Fruit & Veg crates hold 2 more.',
      cost: 30, kind: UpgradeKind.upgrade, iconProductId: 'watermelon', color: Palette.green),
  StoreItem(id: 'bigger_bakery', name: 'Larger Bakery', description: 'Bakery shelves hold 2 more.',
      cost: 40, kind: UpgradeKind.upgrade, iconProductId: 'cake', color: Palette.cheese),
  StoreItem(id: 'big_trolley', name: 'Bigger Trolley', description: 'Room for 40 items.',
      cost: 40, kind: UpgradeKind.upgrade, starsNeeded: 15, color: Palette.tomato),
  StoreItem(id: 'bigger_fridge', name: 'Bigger Fridge', description: 'Fridge and freezer hold 2 more.',
      cost: 60, kind: UpgradeKind.upgrade, starsNeeded: 30, iconProductId: 'milk', color: Palette.sky),
  StoreItem(id: 'bigger_shelves', name: 'Taller Shelves', description: 'Every other shelf holds 2 more.',
      cost: 80, kind: UpgradeKind.upgrade, starsNeeded: 45, iconProductId: 'cereal', color: Palette.wood),
  StoreItem(id: 'bigger_warehouse', name: 'Big Store Room', description: 'Delivery boxes carry 8 items.',
      cost: 90, kind: UpgradeKind.upgrade, starsNeeded: 60, color: Palette.orange),
  StoreItem(id: 'second_checkout', name: 'Second Checkout', description: 'A second till for busy days.',
      cost: 120, kind: UpgradeKind.upgrade, starsNeeded: 90, color: Palette.purple),
  StoreItem(id: 'second_floor', name: 'Second Floor', description: 'Build upstairs! The shop grows taller.',
      cost: 250, kind: UpgradeKind.upgrade, starsNeeded: 150, color: Palette.peach),
];

const storeDecorations = <StoreItem>[
  StoreItem(id: 'flowers', name: 'Flower Pots', description: 'Pretty flowers by the door.',
      cost: 15, kind: UpgradeKind.decoration, color: Palette.pink),
  StoreItem(id: 'balloons', name: 'Balloons', description: 'Bunches of happy balloons.',
      cost: 20, kind: UpgradeKind.decoration, color: Palette.tomato),
  StoreItem(id: 'bunting', name: 'Bunting Banner', description: 'Flags across the ceiling.',
      cost: 20, kind: UpgradeKind.decoration, color: Palette.cheese),
  StoreItem(id: 'window_stars', name: 'Window Stars', description: 'Golden stars on the windows.',
      cost: 15, kind: UpgradeKind.decoration, color: Palette.sun),
  StoreItem(id: 'welcome_mat', name: 'Welcome Mat', description: 'A cosy mat at the entrance.',
      cost: 10, kind: UpgradeKind.decoration, color: Palette.tomato),
  StoreItem(id: 'seasonal', name: 'Seasonal Display', description: 'A pumpkin and a snowman friend.',
      cost: 35, kind: UpgradeKind.decoration, color: Palette.orange),
  StoreItem(id: 'floor_checker', name: 'Checker Floor', description: 'Blue and cream floor tiles.',
      cost: 30, kind: UpgradeKind.decoration, color: Palette.sky),
  StoreItem(id: 'floor_wood', name: 'Wooden Floor', description: 'Warm wooden boards.',
      cost: 30, kind: UpgradeKind.decoration, color: Palette.wood),
  StoreItem(id: 'shelf_mint', name: 'Mint Shelves', description: 'Paint the shelves mint green.',
      cost: 25, kind: UpgradeKind.decoration, color: Color(0xFF9FCDB5)),
  StoreItem(id: 'shelf_lilac', name: 'Lilac Shelves', description: 'Paint the shelves lilac.',
      cost: 25, kind: UpgradeKind.decoration, color: Palette.purple),
];

class BadgeDef {
  const BadgeDef(this.id, this.name, this.description, this.color);
  final String id, name, description;
  final Color color;
}

const badgeDefs = <BadgeDef>[
  BadgeDef('first_trip', 'First Shopping Trip', 'Finished your first mission.', Palette.green),
  BadgeDef('fruit_expert', 'Fruit Expert', 'Picked 30 fruits and vegetables.', Palette.tomato),
  BadgeDef('bakery_helper', 'Bakery Helper', 'Picked 15 bakery treats.', Palette.cheese),
  BadgeDef('checkout_helper', 'Checkout Helper', 'Scanned your first item.', Palette.sky),
  BadgeDef('bag_packer', 'Best Bag Packer', 'Packed 10 shopping orders.', Palette.purple),
  BadgeDef('shelf_organizer', 'Shelf Organiser', 'Restocked your first shelf.', Palette.wood),
  BadgeDef('super_stocker', 'Super Stocker', 'Put 100 items on shelves.', Palette.orange),
  BadgeDef('scale_star', 'Scale Star', 'Weighed 10 kinds of produce.', Palette.leaf),
  BadgeDef('coin_counter', 'Coin Counter', 'Finished 10 payments.', Palette.sun),
  BadgeDef('hero', 'Happy Customer Hero', 'Made 50 customers happy.', Palette.pink),
];
