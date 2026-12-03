enum AbilityType {
  none,
  onRevealBuffHere,
  onRevealDebuffEnemyHere,
  onRevealDraw,
  onRevealEnergy,
  onRevealPowerPerAlly,
  onRevealBuffHand,
  onRevealDestroyWeakEnemy,
  ongoingBuffHere,
  ongoingDebuffEnemyHere,
}

enum LocationEffect { none, fortress, cursed, narrow, mine, arena, archive }

class CardDef {
  final String id;
  final String name;
  final String emoji;
  final int cost;
  final int power;
  final AbilityType ability;
  final int value;
  final String description;

  const CardDef({
    required this.id,
    required this.name,
    required this.emoji,
    required this.cost,
    required this.power,
    this.ability = AbilityType.none,
    this.value = 0,
    this.description = 'Чадваргүй.',
  });
}

class GameCard {
  final CardDef def;
  final int uid;
  final bool isPlayer;
  int bonus = 0;
  bool revealed = false;

  GameCard(this.def, this.uid, this.isPlayer);

  int get cost => def.cost;
  int get basePower => def.power + bonus;
}

class LocationDef {
  final String name;
  final String emoji;
  final LocationEffect effect;
  final String description;

  const LocationDef({
    required this.name,
    required this.emoji,
    required this.effect,
    required this.description,
  });
}

class Location {
  final LocationDef def;
  final List<GameCard> player = [];
  final List<GameCard> ai = [];

  Location(this.def);

  int get capacity => def.effect == LocationEffect.narrow ? 2 : 4;
}
