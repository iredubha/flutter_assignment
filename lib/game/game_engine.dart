import 'dart:async';
import 'dart:math';

import 'package:flutter/foundation.dart';

import 'card_library.dart';
import 'models.dart';

enum GamePhase { planning, revealing, gameOver }

enum MatchResult { win, lose, draw, retreat, opponentRetreat }

class PlannedPlay {
  final GameCard card;
  final int location;
  PlannedPlay(this.card, this.location);
}

class GameEngine extends ChangeNotifier {
  static const int maxTurns = 6;
  static const int deckSize = 12;
  static const int handLimit = 7;

  final Random _rng = Random();
  int _nextUid = 0;
  bool _disposed = false;

  final List<GameCard> playerDeck = [];
  final List<GameCard> aiDeck = [];
  final List<GameCard> playerHand = [];
  final List<GameCard> aiHand = [];
  final List<PlannedPlay> playerPlans = [];
  late final List<Location> locations;

  int turn = 0;
  int playerEnergy = 0;
  int aiEnergy = 0;
  int _playerBonusEnergy = 0;
  int _aiBonusEnergy = 0;

  GamePhase phase = GamePhase.planning;
  int cubes = 1;
  bool playerSnapped = false;
  bool aiSnapped = false;
  MatchResult? result;
  int cubeDelta = 0;
  int aiPlayedLastTurn = 0;
  GameCard? selected;
  final List<String> log = [];

  GameEngine() {
    _setup();
  }

  // ───────── Бэлтгэл ─────────

  void _setup() {
    playerDeck.addAll(_buildDeck(true));
    aiDeck.addAll(_buildDeck(false));
    final locs = List.of(locationLibrary)..shuffle(_rng);
    locations = locs.take(3).map(Location.new).toList();
    for (var i = 0; i < 3; i++) {
      _draw(true);
      _draw(false);
    }
    _startTurn();
  }

  List<GameCard> _buildDeck(bool isPlayer) {
    final defs = List.of(cardLibrary)..shuffle(_rng);
    return defs
        .take(deckSize)
        .map((d) => GameCard(d, _nextUid++, isPlayer))
        .toList()
      ..shuffle(_rng);
  }

  void _draw(bool isPlayer) {
    final deck = isPlayer ? playerDeck : aiDeck;
    final hand = isPlayer ? playerHand : aiHand;
    if (deck.isEmpty || hand.length >= handLimit) return;
    hand.add(deck.removeLast());
  }

  // ───────── Хүчний тооцоо ─────────

  int cardPower(GameCard c, int locIndex) {
    final loc = locations[locIndex];
    var p = c.basePower;
    if (loc.def.effect == LocationEffect.fortress) p += 1;
    if (loc.def.effect == LocationEffect.cursed) p -= 1;

    final allies = c.isPlayer ? loc.player : loc.ai;
    final enemies = c.isPlayer ? loc.ai : loc.player;
    for (final a in allies) {
      if (!identical(a, c) &&
          a.revealed &&
          a.def.ability == AbilityType.ongoingBuffHere) {
        p += a.def.value;
      }
    }
    for (final e in enemies) {
      if (e.revealed && e.def.ability == AbilityType.ongoingDebuffEnemyHere) {
        p -= e.def.value;
      }
    }
    return p;
  }

  int locationPower(int i, {required bool player}) {
    final loc = locations[i];
    final cards = player ? loc.player : loc.ai;
    return cards.fold(0, (sum, c) => sum + cardPower(c, i));
  }

  int _leadCount({required bool player}) {
    var n = 0;
    for (var i = 0; i < 3; i++) {
      final p = locationPower(i, player: true);
      final a = locationPower(i, player: false);
      if (player ? p > a : a > p) n++;
    }
    return n;
  }

  // ───────── Тоглогчийн үйлдэл ─────────

  int get playerEnergyLeft =>
      playerEnergy - playerPlans.fold(0, (s, p) => s + p.card.cost);

  int slotsUsed(int i, {required bool player}) => player
      ? locations[i].player.length +
            playerPlans.where((p) => p.location == i).length
      : locations[i].ai.length;

  bool canPlay(GameCard c, int i) =>
      phase == GamePhase.planning &&
      playerHand.contains(c) &&
      c.cost <= playerEnergyLeft &&
      slotsUsed(i, player: true) < locations[i].capacity;

  bool tryPlay(GameCard c, int i) {
    if (!canPlay(c, i)) return false;
    playerHand.remove(c);
    playerPlans.add(PlannedPlay(c, i));
    selected = null;
    _notify();
    return true;
  }

  void undoPlan(PlannedPlay p) {
    if (phase != GamePhase.planning) return;
    if (playerPlans.remove(p)) {
      playerHand.add(p.card);
      _notify();
    }
  }

  void select(GameCard c) {
    selected = c;
    _notify();
  }

  void toggleSelect(GameCard c) {
    selected = identical(selected, c) ? null : c;
    _notify();
  }

  void clearSelection() {
    selected = null;
    _notify();
  }

  bool get canSnap => phase == GamePhase.planning && !playerSnapped;

  void snap() {
    if (!canSnap) return;
    playerSnapped = true;
    cubes *= 2;
    _addLog('⚡ Та SNAP хийлээ! Бооцоо: $cubes куб');
    _notify();
  }

  void retreat() {
    if (phase == GamePhase.gameOver) return;
    _addLog('🏳️ Та ухарлаа');
    _end(MatchResult.retreat, -cubes);
  }

  // ───────── Тойргийн явц ─────────

  Future<void> endTurn() async {
    if (phase != GamePhase.planning) return;
    phase = GamePhase.revealing;
    selected = null;
    final aiPlans = _aiChoosePlays();
    aiPlayedLastTurn = aiPlans.length;
    final playerFirst = _playerRevealsFirst();
    _addLog(playerFirst ? 'Та эхэлж илчилнэ' : 'Өрсөлдөгч эхэлж илчилнэ');
    _notify();

    if (playerFirst) {
      await _revealPlans(List.of(playerPlans), true);
      await _revealPlans(aiPlans, false);
    } else {
      await _revealPlans(aiPlans, false);
      await _revealPlans(List.of(playerPlans), true);
    }
    if (_disposed || phase == GamePhase.gameOver) return;

    await Future.delayed(const Duration(milliseconds: 400));
    if (_disposed || phase == GamePhase.gameOver) return;

    if (turn >= maxTurns) {
      _finish();
    } else {
      _startTurn();
    }
  }

  Future<void> _revealPlans(List<PlannedPlay> plans, bool isPlayer) async {
    for (final p in plans) {
      await Future.delayed(const Duration(milliseconds: 550));
      if (_disposed || phase == GamePhase.gameOver) return;
      if (isPlayer) playerPlans.remove(p);
      _reveal(p, isPlayer);
      _notify();
    }
  }

  bool _playerRevealsFirst() {
    final p = _leadCount(player: true);
    final a = _leadCount(player: false);
    if (p != a) return p > a;
    var pt = 0, at = 0;
    for (var i = 0; i < 3; i++) {
      pt += locationPower(i, player: true);
      at += locationPower(i, player: false);
    }
    if (pt != at) return pt > at;
    return _rng.nextBool();
  }

  void _reveal(PlannedPlay p, bool isPlayer) {
    final loc = locations[p.location];
    final allies = isPlayer ? loc.player : loc.ai;
    final enemies = isPlayer ? loc.ai : loc.player;
    final hand = isPlayer ? playerHand : aiHand;
    final card = p.card;

    if (allies.length >= loc.capacity) {
      hand.add(card);
      return;
    }

    allies.add(card);
    card.revealed = true;
    _addLog(
      '${isPlayer ? 'Та' : 'Өрсөлдөгч'}: ${card.def.emoji} ${card.def.name} → ${loc.def.name}',
    );

    switch (loc.def.effect) {
      case LocationEffect.arena:
        card.bonus += 2;
      case LocationEffect.mine:
        if (isPlayer) {
          _playerBonusEnergy++;
        } else {
          _aiBonusEnergy++;
        }
      case LocationEffect.archive:
        _draw(isPlayer);
      default:
        break;
    }

    final v = card.def.value;
    switch (card.def.ability) {
      case AbilityType.onRevealBuffHere:
        for (final a in allies) {
          if (!identical(a, card)) a.bonus += v;
        }
      case AbilityType.onRevealDebuffEnemyHere:
        for (final e in enemies) {
          e.bonus -= v;
        }
      case AbilityType.onRevealDraw:
        for (var i = 0; i < v; i++) {
          _draw(isPlayer);
        }
      case AbilityType.onRevealEnergy:
        if (isPlayer) {
          _playerBonusEnergy += v;
        } else {
          _aiBonusEnergy += v;
        }
      case AbilityType.onRevealPowerPerAlly:
        card.bonus += v * (allies.length - 1);
      case AbilityType.onRevealBuffHand:
        for (final h in hand) {
          h.bonus += v;
        }
      case AbilityType.onRevealDestroyWeakEnemy:
        GameCard? target;
        int? lowest;
        for (final e in enemies) {
          final pw = cardPower(e, p.location);
          if (pw <= v && (lowest == null || pw < lowest)) {
            target = e;
            lowest = pw;
          }
        }
        if (target != null) {
          enemies.remove(target);
          _addLog('💥 ${target.def.name} устгагдлаа!');
        }
      default:
        break;
    }
  }

  void _startTurn() {
    turn++;
    playerEnergy = turn + _playerBonusEnergy;
    aiEnergy = turn + _aiBonusEnergy;
    _playerBonusEnergy = 0;
    _aiBonusEnergy = 0;
    _draw(true);
    _draw(false);
    phase = GamePhase.planning;
    _addLog(turn == maxTurns ? '— Сүүлийн тойрог! —' : '— Тойрог $turn —');
    _aiConsiderSnapOrRetreat();
    _notify();
  }

  void _finish() {
    var pWins = 0, aWins = 0, pTotal = 0, aTotal = 0;
    for (var i = 0; i < 3; i++) {
      final p = locationPower(i, player: true);
      final a = locationPower(i, player: false);
      pTotal += p;
      aTotal += a;
      if (p > a) {
        pWins++;
      } else if (a > p) {
        aWins++;
      }
    }
    cubes *= 2;
    if (pWins > aWins || (pWins == aWins && pTotal > aTotal)) {
      _end(MatchResult.win, cubes);
    } else if (aWins > pWins || aTotal > pTotal) {
      _end(MatchResult.lose, -cubes);
    } else {
      _end(MatchResult.draw, 0);
    }
  }

  void _end(MatchResult r, int delta) {
    result = r;
    cubeDelta = delta;
    phase = GamePhase.gameOver;
    selected = null;
    _notify();
  }

  // ───────── AI ─────────

  void _aiConsiderSnapOrRetreat() {
    final lead = _leadCount(player: false);
    if (!aiSnapped && turn >= 3 && lead >= 2 && _rng.nextDouble() < 0.6) {
      aiSnapped = true;
      cubes *= 2;
      _addLog('⚡ Өрсөлдөгч SNAP хийлээ! Бооцоо: $cubes куб');
    } else if (turn == maxTurns &&
        cubes >= 4 &&
        lead == 0 &&
        _rng.nextDouble() < 0.7) {
      _addLog('🏳️ Өрсөлдөгч ухарлаа');
      _end(MatchResult.opponentRetreat, cubes);
    }
  }

  List<PlannedPlay> _aiChoosePlays() {
    var energy = aiEnergy;
    final plays = <PlannedPlay>[];
    final slots = List<int>.generate(3, (i) => locations[i].ai.length);
    final extra = List<int>.filled(3, 0);
    final hand = List.of(aiHand)..sort((a, b) => b.cost.compareTo(a.cost));

    for (final c in hand) {
      if (c.cost > energy) continue;
      var best = -1;
      var bestScore = double.negativeInfinity;

      for (var i = 0; i < 3; i++) {
        if (slots[i] >= locations[i].capacity) continue;
        final diff =
            locationPower(i, player: true) -
            locationPower(i, player: false) -
            extra[i];

        double s;
        if (diff >= 0 && diff < c.basePower + 3) {
          s = 10.0 - diff;
        } else if (diff < 0) {
          s = 4.0 + diff / 4;
        } else {
          s = 1.0;
        }

        switch (c.def.ability) {
          case AbilityType.onRevealBuffHere:
          case AbilityType.ongoingBuffHere:
          case AbilityType.onRevealPowerPerAlly:
            s += slots[i] * 1.5;
          case AbilityType.onRevealDebuffEnemyHere:
          case AbilityType.ongoingDebuffEnemyHere:
          case AbilityType.onRevealDestroyWeakEnemy:
            s += locations[i].player.length * 1.5;
          default:
            break;
        }

        final eff = locations[i].def.effect;
        if (eff == LocationEffect.arena || eff == LocationEffect.fortress)
          s += 1;
        if (eff == LocationEffect.cursed) s -= 1;
        s += _rng.nextDouble() * 2;

        if (s > bestScore) {
          bestScore = s;
          best = i;
        }
      }

      if (best < 0) continue;
      plays.add(PlannedPlay(c, best));
      aiHand.remove(c);
      energy -= c.cost;
      slots[best]++;
      extra[best] += c.basePower;
    }
    return plays;
  }

  // ───────── Туслах ─────────

  void _addLog(String s) {
    log.insert(0, s);
    if (log.length > 40) log.removeLast();
  }

  void _notify() {
    if (!_disposed) notifyListeners();
  }

  @override
  void dispose() {
    _disposed = true;
    super.dispose();
  }
}
