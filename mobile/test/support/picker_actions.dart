import 'dart:math' as math;
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

/// Exercise the 24-hour Material dial with taps, without keyboard input.
Future<void> selectClock(WidgetTester t, int hour, int minute) async {
  final dial = find.byWidgetPredicate(
    (w) =>
        w is CustomPaint && w.painter.runtimeType.toString() == '_DialPainter',
  );
  final center = t.getCenter(dial);
  final width = t.getSize(dial).width;
  final radius = width * (hour >= 12 ? 0.27 : 0.4);
  final angle = (hour % 12) * math.pi / 6;
  await t.tapAt(
    center + Offset(math.sin(angle) * radius, -math.cos(angle) * radius),
  );
  await t.pumpAndSettle();
  final minuteAngle = minute * math.pi / 30;
  await t.tapAt(
    t.getCenter(dial) +
        Offset(
          math.sin(minuteAngle) * width * 0.4,
          -math.cos(minuteAngle) * width * 0.4,
        ),
  );
  await t.pumpAndSettle();
}
