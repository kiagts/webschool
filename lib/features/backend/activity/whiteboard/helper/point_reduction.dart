// ── utils/helpers/point_reduction.dart ─────────────────────
import 'dart:math';

import 'package:material_ui/material_ui.dart';

class PointReduction {
  static List<Offset> reducePoints(List<Offset> points, double tolerance) {
    if (points.length < 3) return points;

    int first = 0;
    int last = points.length - 1;
    List<int> indexList = [first, last];
    List<Offset> reduced = [];

    while (true) {
      double maxDist = 0;
      int index = first;

      for (int i = first + 1; i < last; i++) {
        double dist = _perpendicularDistance(points[i], points[first], points[last]);
        if (dist > maxDist) {
          maxDist = dist;
          index = i;
        }
      }

      if (maxDist > tolerance) {
        indexList.add(index);
      } else {
        break;
      }

      first = index;
    }

    indexList.sort();
    for (int i in indexList) {
      reduced.add(points[i]);
    }

    return reduced;
  }

  static double _perpendicularDistance(Offset point, Offset lineStart, Offset lineEnd) {
    if (lineStart == lineEnd) {
      return _distance(point, lineStart);
    }

    final dx = lineEnd.dx - lineStart.dx;
    final dy = lineEnd.dy - lineStart.dy;
    final mag = sqrt(dx * dx + dy * dy);
    if (mag < 1e-6) return _distance(point, lineStart);

    final pvx = point.dx - lineStart.dx;
    final pvy = point.dy - lineStart.dy;
    final pvdot = dx * pvx + dy * pvy;
    final ds = pvdot / mag;

    if (ds < 0) return _distance(point, lineStart);
    if (ds > mag) return _distance(point, lineEnd);

    final ax = lineStart.dx + ds * (dx / mag);
    final ay = lineStart.dy + ds * (dy / mag);
    return _distance(point, Offset(ax, ay));
  }

  // Helper: Euclidean distance between two Offsets
  static double _distance(Offset a, Offset b) {
    final dx = a.dx - b.dx;
    final dy = a.dy - b.dy;
    return sqrt(dx * dx + dy * dy);
  }
}
