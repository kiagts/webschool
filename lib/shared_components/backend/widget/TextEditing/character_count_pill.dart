import 'dart:math';

import 'package:material_ui/material_ui.dart';

class CharacterCountPill extends StatelessWidget {
  const CharacterCountPill({
    super.key,
    required this.visible,
    required this.count,
    required this.maxCount,
  });

  final bool visible;
  final int count;
  final int maxCount;

  @override
  Widget build(BuildContext context) {
    return Transform.rotate(
      angle: -5 * pi / 180,
      child: Material(
        color: Colors.transparent,
        child: AnimatedOpacity(
          opacity: visible ? 1.0 : 0.0,
          duration: Duration(milliseconds: 200),
          child: Container(
            decoration: BoxDecoration(
              color: count >= maxCount ? Colors.redAccent : Colors.grey,
              borderRadius: BorderRadius.circular(20),
            ),
            alignment: Alignment.center,
            padding: const EdgeInsets.symmetric(
              horizontal: 12,
              vertical: 6.0,
            ),
            child: Text(
              '$count / $maxCount',
              style: TextStyle(color: Colors.white),
            ),
          ),
        ),
      ),
    );
  }
}
