import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../game/game_engine.dart';
import '../game/models.dart';
import '../services/game_service.dart';
import '../widgets/card_view.dart';

class GameScreen extends StatefulWidget {
  const GameScreen({super.key});

  @override
  State<GameScreen> createState() => _GameScreenState();
}

class _GameScreenState extends State<GameScreen> {
  final GameEngine _engine = GameEngine();
  final GameService _gameService = GameService();
  bool _handled = false;
  Future<void>? _saveFuture;

  @override
  void initState() {
    super.initState();
    _engine.addListener(_onEngine);
  }

  @override
  void dispose() {
    _engine.removeListener(_onEngine);
    _engine.dispose();
    super.dispose();
  }

  void _onEngine() {
    if (_engine.phase == GamePhase.gameOver && !_handled) {
      _handled = true;
      _saveFuture = _save();
      WidgetsBinding.instance.addPostFrameCallback((_) => _showResult());
    }
  }

  Future<void> _save() async {
    try {
      await _gameService.saveMatch(
        result: _engine.result!,
        cubeDelta: _engine.cubeDelta,
        turns: _engine.turn,
      );
    } catch (e) {
      debugPrint('Тоглолт хадгалахад алдаа: $e');
    }
  }

  Future<void> _showResult() async {
    if (!mounted) return;
    final r = _engine.result!;
    final delta = _engine.cubeDelta;
    final (title, color) = switch (r) {
      MatchResult.win => ('🏆 Ялалт!', Colors.amber),
      MatchResult.opponentRetreat => ('🏆 Өрсөлдөгч ухарлаа!', Colors.amber),
      MatchResult.lose => ('💀 Ялагдал', Colors.redAccent),
      MatchResult.retreat => ('🏳️ Ухарлаа', Colors.grey),
      MatchResult.draw => ('🤝 Тэнцээ', Colors.lightBlueAccent),
    };

    await showDialog<void>(
      context: context,
      barrierDismissible: false,
      builder: (ctx) => AlertDialog(
        backgroundColor: const Color(0xFF221C44),
        title: Text(
          title,
          textAlign: TextAlign.center,
          style: TextStyle(color: color),
        ),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              '🧊 ${delta > 0 ? '+' : ''}$delta куб',
              style: const TextStyle(fontSize: 28, fontWeight: FontWeight.bold),
            ),
            const SizedBox(height: 12),
            for (var i = 0; i < 3; i++)
              Text(
                '${_engine.locations[i].def.emoji} ${_engine.locations[i].def.name}: '
                '${_engine.locationPower(i, player: true)} – ${_engine.locationPower(i, player: false)}',
              ),
          ],
        ),
        actions: [
          FilledButton(
            onPressed: () async {
              await _saveFuture;
              if (!ctx.mounted) return;
              Navigator.of(ctx).pop();
              if (mounted) Navigator.of(context).pop(true);
            },
            child: const Text('Нүүр хуудас'),
          ),
        ],
      ),
    );
  }

  Future<void> _confirmRetreat() async {
    if (_engine.phase == GamePhase.gameOver) return;
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Ухрах уу?'),
        content: Text('Та ${_engine.cubes} куб алдана.'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Үгүй'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Ухрах'),
          ),
        ],
      ),
    );
    if (ok == true) _engine.retreat();
  }

  void _showDetails(GameCard c, int? locIndex) {
    final power = locIndex == null
        ? c.basePower
        : _engine.cardPower(c, locIndex);
    showDialog<void>(
      context: context,
      builder: (_) => AlertDialog(
        backgroundColor: const Color(0xFF221C44),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            CardView(card: c, power: power, width: 120),
            const SizedBox(height: 12),
            Text(
              c.def.name,
              style: const TextStyle(fontSize: 20, fontWeight: FontWeight.bold),
            ),
            Text(
              'Энерги: ${c.cost} · Хүч: $power',
              style: const TextStyle(color: Colors.white70),
            ),
            const SizedBox(height: 8),
            Text(c.def.description, textAlign: TextAlign.center),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: _engine,
      builder: (context, _) {
        final e = _engine;
        return PopScope(
          canPop: e.phase == GamePhase.gameOver,
          onPopInvokedWithResult: (didPop, _) {
            if (!didPop) _confirmRetreat();
          },
          child: Scaffold(
            backgroundColor: const Color(0xFF14112B),
            body: SafeArea(
              child: Column(
                children: [
                  _topBar(e),
                  _opponentInfo(e),
                  Expanded(
                    child: Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 4),
                      child: Row(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          for (var i = 0; i < 3; i++)
                            Expanded(
                              child: _LocationColumn(
                                engine: e,
                                index: i,
                                onCardTap: _showDetails,
                              ),
                            ),
                        ],
                      ),
                    ),
                  ),
                  _logLine(e),
                  _handBar(e),
                ],
              ),
            ),
          ),
        );
      },
    );
  }

  Widget _topBar(GameEngine e) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(4, 4, 8, 0),
      child: Row(
        children: [
          IconButton(
            tooltip: 'Ухрах',
            icon: const Icon(Icons.flag_outlined),
            onPressed: e.phase == GamePhase.gameOver ? null : _confirmRetreat,
          ),
          Text(
            'Тойрог ${e.turn}/${GameEngine.maxTurns}',
            style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 16),
          ),
          const Spacer(),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
            decoration: BoxDecoration(
              color: Colors.cyan.withValues(alpha: 0.15),
              borderRadius: BorderRadius.circular(20),
              border: Border.all(color: Colors.cyanAccent),
            ),
            child: Text(
              '🧊 ${e.cubes}',
              style: const TextStyle(fontWeight: FontWeight.bold),
            ),
          ),
          const SizedBox(width: 8),
          FilledButton(
            style: FilledButton.styleFrom(
              backgroundColor: Colors.deepPurpleAccent,
            ),
            onPressed: e.canSnap ? e.snap : null,
            child: Text(e.playerSnapped ? 'SNAP ✓' : 'SNAP'),
          ),
        ],
      ),
    );
  }

  Widget _opponentInfo(GameEngine e) {
    final status = e.phase == GamePhase.revealing ? ' · Илчилж байна…' : '';
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 2),
      child: Text(
        '🤖 Өрсөлдөгч · гарт ${e.aiHand.length} карт'
        '${e.aiSnapped ? ' · ⚡SNAP' : ''}$status',
        style: const TextStyle(color: Colors.white70, fontSize: 12),
      ),
    );
  }

  Widget _logLine(GameEngine e) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
      child: Text(
        e.log.isNotEmpty ? e.log.first : '',
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
        style: const TextStyle(color: Colors.amberAccent, fontSize: 12),
      ),
    );
  }

  Widget _handBar(GameEngine e) {
    final planning = e.phase == GamePhase.planning;
    return Container(
      height: 140,
      padding: const EdgeInsets.all(8),
      decoration: const BoxDecoration(
        color: Color(0xFF0D0B1E),
        border: Border(top: BorderSide(color: Colors.white12)),
      ),
      child: Row(
        children: [
          _energyOrb(e.playerEnergyLeft),
          const SizedBox(width: 8),
          Expanded(
            child: ListView.separated(
              scrollDirection: Axis.horizontal,
              itemCount: e.playerHand.length,
              separatorBuilder: (_, __) => const SizedBox(width: 6),
              itemBuilder: (ctx, i) {
                final c = e.playerHand[i];
                final canAfford = planning && c.cost <= e.playerEnergyLeft;
                final view = CardView(
                  card: c,
                  width: 70,
                  selected: identical(e.selected, c),
                  faded: !canAfford,
                );
                return Center(
                  child: Draggable<GameCard>(
                    data: c,
                    affinity: Axis.vertical,
                    maxSimultaneousDrags: canAfford ? 1 : 0,
                    feedback: Material(
                      color: Colors.transparent,
                      child: CardView(card: c, width: 84),
                    ),
                    childWhenDragging: Opacity(opacity: 0.3, child: view),
                    onDragStarted: () => e.select(c),
                    onDraggableCanceled: (_, __) => e.clearSelection(),
                    child: GestureDetector(
                      onTap: planning ? () => e.toggleSelect(c) : null,
                      onLongPress: () => _showDetails(c, null),
                      child: view,
                    ),
                  ),
                );
              },
            ),
          ),
          const SizedBox(width: 8),
          SizedBox(
            width: 84,
            height: 64,
            child: FilledButton(
              style: FilledButton.styleFrom(
                backgroundColor: Colors.orange.shade700,
                padding: EdgeInsets.zero,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(12),
                ),
              ),
              onPressed: planning ? e.endTurn : null,
              child: Text(
                planning ? 'Дуусгах' : '…',
                textAlign: TextAlign.center,
                style: const TextStyle(fontWeight: FontWeight.bold),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _energyOrb(int energy) {
    return Container(
      width: 52,
      height: 52,
      alignment: Alignment.center,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        gradient: const RadialGradient(
          colors: [Color(0xFF4FC3F7), Color(0xFF0D47A1)],
        ),
        boxShadow: [
          BoxShadow(color: Colors.blue.withValues(alpha: 0.5), blurRadius: 12),
        ],
      ),
      child: Text(
        '$energy',
        style: const TextStyle(fontSize: 24, fontWeight: FontWeight.bold),
      ),
    );
  }
}

class _LocationColumn extends StatelessWidget {
  final GameEngine engine;
  final int index;
  final void Function(GameCard card, int? locIndex) onCardTap;

  const _LocationColumn({
    required this.engine,
    required this.index,
    required this.onCardTap,
  });

  @override
  Widget build(BuildContext context) {
    final loc = engine.locations[index];
    final sel = engine.selected;
    final playable = sel != null && engine.canPlay(sel, index);
    final pPow = engine.locationPower(index, player: true);
    final aPow = engine.locationPower(index, player: false);
    final plans = engine.playerPlans.where((p) => p.location == index).toList();

    return DragTarget<GameCard>(
      onWillAcceptWithDetails: (d) => engine.canPlay(d.data, index),
      onAcceptWithDetails: (d) => engine.tryPlay(d.data, index),
      builder: (context, candidates, rejected) {
        final highlight = playable || candidates.isNotEmpty;
        return GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTap: () {
            if (sel != null) engine.tryPlay(sel, index);
          },
          child: AnimatedContainer(
            duration: const Duration(milliseconds: 150),
            margin: const EdgeInsets.all(3),
            padding: const EdgeInsets.all(3),
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(12),
              color: highlight
                  ? Colors.amber.withValues(alpha: 0.12)
                  : Colors.white.withValues(alpha: 0.03),
              border: Border.all(
                color: highlight ? Colors.amber : Colors.white12,
              ),
            ),
            child: LayoutBuilder(
              builder: (context, c) {
                final cardW = math.min(52.0, (c.maxWidth - 6) / 2);

                Widget area(
                  List<Widget> cards,
                  Alignment align,
                  VerticalDirection dir,
                ) {
                  return Expanded(
                    child: Align(
                      alignment: align,
                      child: FittedBox(
                        fit: BoxFit.scaleDown,
                        alignment: align,
                        child: SizedBox(
                          width: c.maxWidth,
                          child: Wrap(
                            alignment: WrapAlignment.center,
                            verticalDirection: dir,
                            spacing: 3,
                            runSpacing: 3,
                            children: cards,
                          ),
                        ),
                      ),
                    ),
                  );
                }

                return Column(
                  children: [
                    area(
                      [
                        for (final card in loc.ai)
                          GestureDetector(
                            onTap: () => onCardTap(card, index),
                            child: CardView(
                              card: card,
                              width: cardW,
                              power: engine.cardPower(card, index),
                            ),
                          ),
                      ],
                      Alignment.bottomCenter,
                      VerticalDirection.up,
                    ),
                    const SizedBox(height: 4),
                    _tile(loc, pPow, aPow),
                    const SizedBox(height: 4),
                    area(
                      [
                        for (final card in loc.player)
                          GestureDetector(
                            onTap: () => onCardTap(card, index),
                            child: CardView(
                              card: card,
                              width: cardW,
                              power: engine.cardPower(card, index),
                            ),
                          ),
                        for (final p in plans)
                          GestureDetector(
                            onTap: () => engine.undoPlan(p),
                            child: CardView(
                              card: p.card,
                              width: cardW,
                              faded: true,
                            ),
                          ),
                      ],
                      Alignment.topCenter,
                      VerticalDirection.down,
                    ),
                  ],
                );
              },
            ),
          ),
        );
      },
    );
  }

  Widget _tile(Location loc, int pPow, int aPow) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.symmetric(vertical: 6, horizontal: 4),
      decoration: BoxDecoration(
        color: const Color(0xFF2A2350),
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: Colors.white24),
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          _powerPill(aPow, aPow > pPow, Colors.redAccent),
          const SizedBox(height: 4),
          Text(
            '${loc.def.emoji} ${loc.def.name}',
            textAlign: TextAlign.center,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 11),
          ),
          Text(
            loc.def.description,
            textAlign: TextAlign.center,
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
            style: const TextStyle(fontSize: 9, color: Colors.white70),
          ),
          const SizedBox(height: 4),
          _powerPill(pPow, pPow > aPow, Colors.lightBlueAccent),
        ],
      ),
    );
  }

  Widget _powerPill(int value, bool leading, Color color) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 2),
      decoration: BoxDecoration(
        color: leading ? color.withValues(alpha: 0.35) : Colors.black26,
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: leading ? color : Colors.white24),
      ),
      child: Text(
        '$value',
        style: TextStyle(
          fontWeight: FontWeight.bold,
          color: leading ? Colors.white : Colors.white70,
        ),
      ),
    );
  }
}
