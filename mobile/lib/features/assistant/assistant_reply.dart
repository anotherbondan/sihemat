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
    final sections = RegExp(
      r'^### (.+)$',
      multiLine: true,
    ).allMatches(text).toList();
    const collapsible = [
      'Rincian per bulan',
      'Dasar perhitungan',
      'Fokus penilaian',
    ];
    if (sections.any((m) => collapsible.contains(m[1]))) {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (sections.first.start > 0)
            AssistantReply(text: text.substring(0, sections.first.start)),
          for (var i = 0; i < sections.length; i++)
            if (collapsible.contains(sections[i][1]))
              ExpansionTile(
                title: Text(sections[i][1]!),
                tilePadding: EdgeInsets.zero,
                children: [
                  AssistantReply(
                    text: text
                        .substring(
                          sections[i].end,
                          i + 1 < sections.length
                              ? sections[i + 1].start
                              : text.length,
                        )
                        .trim(),
                  ),
                ],
              )
            else
              AssistantReply(
                text: text.substring(
                  sections[i].start,
                  i + 1 < sections.length ? sections[i + 1].start : text.length,
                ),
              ),
        ],
      );
    }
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
                .copyWith(
                  fontSize: heading == 1
                      ? 20
                      : heading == 2
                      ? 18
                      : 16,
                  fontWeight: FontWeight.w600,
                  height: 1.3,
                );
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
