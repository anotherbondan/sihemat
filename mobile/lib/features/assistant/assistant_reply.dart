import 'package:flutter/material.dart';

/// Deliberately small Markdown subset; unsupported syntax stays readable text.
class AssistantReply extends StatelessWidget {
  const AssistantReply({super.key, required this.text});
  final String text;

  static List<InlineSpan> _inline(String value) {
    final spans = <InlineSpan>[];
    final pattern = RegExp(
      r'\\(.)|\*\*([^*\n]+)\*\*|\*([^*\n]+)\*|_([^_\n]+)_',
    );
    var start = 0;
    for (final match in pattern.allMatches(value)) {
      spans.add(TextSpan(text: value.substring(start, match.start)));
      spans.add(
        TextSpan(
          text: match[1] ?? match[2] ?? match[3] ?? match[4],
          style: match[1] != null
              ? null
              : match[2] != null
              ? const TextStyle(fontWeight: FontWeight.w700)
              : const TextStyle(fontStyle: FontStyle.italic),
        ),
      );
      start = match.end;
    }
    spans.add(TextSpan(text: value.substring(start)));
    return spans;
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final base = theme.textTheme.bodyLarge!.copyWith(height: 1.5);
    final children = <Widget>[];
    final paragraph = <String>[];
    var previousList = false;
    void add(String value, {int? heading, String? marker}) {
      final style = heading == null
          ? base
          : (heading == 1
                    ? theme.textTheme.titleLarge
                    : theme.textTheme.titleMedium)!
                .copyWith(fontWeight: FontWeight.w600, height: 1.5);
      final content = Text.rich(
        TextSpan(style: style, children: _inline(value)),
      );
      children.add(
        Padding(
          padding: EdgeInsets.only(
            top: children.isEmpty
                ? 0
                : heading != null
                ? 20
                : marker != null && previousList
                ? 6
                : 12,
          ),
          child: marker == null
              ? content
              : Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Padding(
                      padding: const EdgeInsets.only(right: 8),
                      child: Text(marker, style: base),
                    ),
                    Expanded(child: content),
                  ],
                ),
        ),
      );
      previousList = marker != null;
    }

    void flush() {
      if (paragraph.isEmpty) return;
      add(paragraph.join('\n'));
      paragraph.clear();
    }

    for (final line in text.replaceAll('\r\n', '\n').split('\n')) {
      final heading = RegExp(r'^(#{1,3})\s+(.+)$').firstMatch(line);
      final item = RegExp(r'^\s*(?:([-+*])|(\d+)\.)\s+(.+)$').firstMatch(line);
      if (line.trim().isEmpty) {
        flush();
        previousList = false;
      } else if (heading != null) {
        flush();
        add(heading[2]!, heading: heading[1]!.length);
      } else if (item != null) {
        flush();
        add(item[3]!, marker: item[2] == null ? '•' : '${item[2]}.');
      } else {
        paragraph.add(line);
      }
    }
    flush();
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: children,
    );
  }
}
