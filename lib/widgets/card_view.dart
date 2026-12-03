import 'package:flutter/material.dart';

import '../game/models.dart';

class CardView extends StatelessWidget {
  final GameCard card;
  final int? power;
  final double width;
  final bool faded;
  final bool selected;

  const CardView({
    super.key,
    required this.card,
    this.power,
    this.width = 64,
    this.faded = false,
    this.selected = false,
  });

  List<Color> _gradient(int cost) {
    switch (cost) {
      case 1:
        return const [Color(0xFF3A6073), Color(0xFF16222A)];
      case 2:
        return const [Color(0xFF2E7D32), Color(0xFF1B3A1E)];
      case 3:
        return const [Color(0xFF6A1B9A), Color(0xFF2A0F3D)];
      case 4:
        return const [Color(0xFFC62828), Color(0xFF3E0D0D)];
      default:
        return const [Color(0xFFF9A825), Color(0xFF4E3405)];
    }
  }

  @override
  Widget build(BuildContext context) {
    final h = width * 1.35;
    final p = power ?? card.basePower;
    final base = card.def.power;
    final powerBg = p > base
        ? Colors.green.shade600
        : p < base
        ? Colors.red.shade700
        : Colors.deepOrange;

    return Opacity(
      opacity: faded ? 0.5 : 1,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 150),
        width: width,
        height: h,
        decoration: BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: _gradient(card.cost),
          ),
          borderRadius: BorderRadius.circular(width * 0.12),
          border: Border.all(
            color: selected ? Colors.amber : Colors.white24,
            width: selected ? 2.5 : 1,
          ),
          boxShadow: selected
              ? [
                  BoxShadow(
                    color: Colors.amber.withValues(alpha: 0.6),
                    blurRadius: 10,
                  ),
                ]
              : null,
        ),
        child: Stack(
          children: [
            Center(
              child: Text(
                card.def.emoji,
                style: TextStyle(fontSize: width * 0.42),
              ),
            ),
            Positioned(
              top: 2,
              left: 2,
              child: _badge('${card.cost}', Colors.blue.shade700),
            ),
            Positioned(bottom: 2, right: 2, child: _badge('$p', powerBg)),
            if (card.def.ability != AbilityType.none)
              Positioned(
                top: 3,
                right: 3,
                child: Icon(
                  Icons.auto_awesome,
                  size: width * 0.18,
                  color: Colors.amberAccent,
                ),
              ),
            if (width >= 64)
              Positioned(
                bottom: 4,
                left: 4,
                right: width * 0.38,
                child: Text(
                  card.def.name,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: width * 0.12,
                    color: Colors.white,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }

  Widget _badge(String text, Color color) {
    final size = width * 0.3;
    return Container(
      width: size,
      height: size,
      alignment: Alignment.center,
      decoration: BoxDecoration(
        color: color,
        shape: BoxShape.circle,
        border: Border.all(color: Colors.white70, width: 1),
      ),
      child: Text(
        text,
        style: TextStyle(
          color: Colors.white,
          fontSize: size * 0.55,
          fontWeight: FontWeight.bold,
        ),
      ),
    );
  }
}
