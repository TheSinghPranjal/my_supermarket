import 'package:flutter/painting.dart' show Color;

enum Species { panda, bunny, cat, puppy, turtle, fox, lion, penguin, mouse, bear, hamster }

enum EarType { round, long, pointy, floppy, none, bigRound, small }

/// Life-stage variant used to build families from one character design.
enum AgeVariant { adult, child, elder }

/// The ten animation poses every character supports.
enum CustomerPose {
  idle,
  walking,
  shopping,
  carryingBasket,
  pushingTrolley,
  waiting,
  happy,
  surprised,
  thankful,
  leaving,
}

/// Visual definition of a character (the "model sheet").
class CharacterSpec {
  const CharacterSpec({
    required this.characterId,
    required this.name,
    required this.species,
    required this.fur,
    required this.face,
    required this.ear,
    required this.outfit,
    this.earInner,
    this.accent,
  });

  final String characterId;
  final String name;
  final Species species;
  final Color fur;
  final Color face;
  final EarType ear;
  final Color outfit;
  final Color? earInner;
  final Color? accent;
}

enum CustomerType { family, single, child }

/// A customer who visits the shop: one character in a family role.
class Customer {
  const Customer({
    required this.customerId,
    required this.characterId,
    required this.familyId,
    required this.name,
    required this.customerType,
    required this.variant,
    required this.story,
    this.animationProfile = 'bouncy',
    this.companionCharacterId,
    this.companionVariant,
  });

  final String customerId;
  final String characterId;
  final String familyId;
  final String name;
  final CustomerType customerType;
  final AgeVariant variant;
  final String story;
  final String animationProfile;
  final String? companionCharacterId;
  final AgeVariant? companionVariant;
}
