import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';

void installBuildFailureView() {
  ErrorWidget.builder = (details) {
    if (kDebugMode) {
      debugPrint('HEBAT build failure: ${details.exception.runtimeType}');
    }
    return const BuildFailureView();
  };
}

/// Independent of the failed subtree's theme and directionality.
class BuildFailureView extends StatelessWidget {
  const BuildFailureView({super.key});
  static const message =
      'Tampilan belum tersedia. Tutup dan buka kembali aplikasi.';
  @override
  Widget build(BuildContext context) => Directionality(
    textDirection: TextDirection.ltr,
    child: Theme(
      data: ThemeData(
        useMaterial3: true,
        colorSchemeSeed: const Color(0xFF641F2D),
      ),
      child: Material(
        color: const Color(0xFFFAF5F6),
        child: LayoutBuilder(
          builder: (context, constraints) {
            final width = constraints.hasBoundedWidth
                ? constraints.maxWidth
                : 320.0;
            final height = constraints.hasBoundedHeight
                ? constraints.maxHeight
                : 160.0;
            const style = TextStyle(fontSize: 16, color: Color(0xFF291E21));
            final measure = TextPainter(
              text: const TextSpan(text: message, style: style),
              textDirection: TextDirection.ltr,
              textScaler:
                  MediaQuery.maybeTextScalerOf(context) ?? TextScaler.noScaling,
            )..layout(maxWidth: (width - 32).clamp(1, double.infinity));
            final large = width >= 240 && height >= measure.height + 32;
            measure.dispose();
            final iconSize = width
                .clamp(0, 24)
                .toDouble()
                .clamp(0, height)
                .toDouble();
            return SizedBox(
              width: width,
              height: height,
              child: Semantics(
                label: message,
                child: ExcludeSemantics(
                  child: large
                      ? Center(
                          child: Padding(
                            padding: const EdgeInsets.all(16),
                            child: Text(
                              message,
                              textAlign: TextAlign.center,
                              style: const TextStyle(
                                fontSize: 16,
                                color: Color(0xFF291E21),
                              ),
                            ),
                          ),
                        )
                      : Center(
                          child: SizedBox(
                            width: iconSize,
                            height: iconSize,
                            child: const FittedBox(
                              child: Icon(
                                Icons.error_outline,
                                color: Color(0xFF641F2D),
                              ),
                            ),
                          ),
                        ),
                ),
              ),
            );
          },
        ),
      ),
    ),
  );
}
