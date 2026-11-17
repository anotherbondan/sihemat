import 'dart:math' as math;
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

const stableDigits = [FontFeature.tabularFigures()];
String displayValue(String? value, {String fallback = 'Belum diisi'}) {
  final trimmed = value?.trim();
  return trimmed == null || trimmed.isEmpty || trimmed == 'null'
      ? fallback
      : value!;
}

double bottomSpacing(BuildContext context, {double minimum = 24}) =>
    math.max(minimum, MediaQuery.viewPaddingOf(context).bottom);

/// Horizontal viewports own their padding; ordinary page content stays inset.
List<Widget> insetPageChildren(
  List<Widget> children, {
  double horizontal = 24,
  required bool Function(Widget) fullWidth,
}) => [
  for (final child in children)
    if (fullWidth(child))
      child
    else
      Padding(
        padding: EdgeInsets.symmetric(horizontal: horizontal),
        child: child,
      ),
];

abstract final class AndroidFeedback {
  static Future<void> _emit(Future<void> Function() feedback) async {
    if (kIsWeb || defaultTargetPlatform != TargetPlatform.android) return;
    try {
      await feedback();
    } catch (_) {
      /* Feedback is best effort. */
    }
  }

  static Future<void> selection() => _emit(HapticFeedback.selectionClick);
  static Future<void> success() => _emit(HapticFeedback.lightImpact);
  static Future<void> failure() => _emit(HapticFeedback.mediumImpact);
}

class HebatScrollBehavior extends MaterialScrollBehavior {
  const HebatScrollBehavior();
  @override
  Widget buildScrollbar(
    BuildContext context,
    Widget child,
    ScrollableDetails details,
  ) {
    if (getPlatform(context) == TargetPlatform.android &&
        axisDirectionToAxis(details.direction) == Axis.vertical) {
      return Scrollbar(controller: details.controller, child: child);
    }
    return super.buildScrollbar(context, child, details);
  }
}

/// Alpha-only hints update on scrolling, resizing and content changes.
class HorizontalFade extends StatefulWidget {
  const HorizontalFade({super.key, required this.child});
  final Widget child;
  @override
  State<HorizontalFade> createState() => _HorizontalFadeState();
}

class _HorizontalFadeState extends State<HorizontalFade> {
  bool before = false, after = false;
  void update(ScrollMetrics metrics) {
    if (metrics.axis != Axis.horizontal) return;
    final leading = metrics.extentBefore > 0.5;
    final trailing = metrics.extentAfter > 0.5;
    if (before != leading || after != trailing) {
      setState(() {
        before = leading;
        after = trailing;
      });
    }
  }

  @override
  Widget build(BuildContext context) =>
      NotificationListener<ScrollMetricsNotification>(
        onNotification: (n) {
          update(n.metrics);
          return false;
        },
        child: NotificationListener<ScrollNotification>(
          onNotification: (n) {
            update(n.metrics);
            return false;
          },
          child: ShaderMask(
            blendMode: BlendMode.dstIn,
            shaderCallback: (bounds) => LinearGradient(
              colors: [
                before ? Colors.transparent : Colors.white,
                Colors.white,
                Colors.white,
                after ? Colors.transparent : Colors.white,
              ],
              stops: const [0, 0.12, 0.88, 1],
            ).createShader(bounds),
            child: widget.child,
          ),
        ),
      );
}
