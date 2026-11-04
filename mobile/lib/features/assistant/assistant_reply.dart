import 'package:flutter/material.dart';

/// Small, local display formatter. Unsupported markup remains literal text.
class AssistantReply extends StatelessWidget {
  const AssistantReply({super.key, required this.text});
  final String text;

  @override
  Widget build(BuildContext context) {
    final base = Theme.of(context).textTheme.bodyLarge!.copyWith(height: 1.5);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: text.split('\n').map((line) {
        if (line.trim().isEmpty) return const SizedBox(height: 10);
        final heading = RegExp(r'^#{1,3}\s+(.+)$').firstMatch(line);
        final value = heading?[1] ?? line;
        final style = heading == null
            ? base
            : base.copyWith(fontWeight: FontWeight.w600);
        final spans = <TextSpan>[];
        var start = 0;
        for (final match in RegExp(r'\*\*([^*]+)\*\*').allMatches(value)) {
          spans.add(TextSpan(text: value.substring(start, match.start)));
          spans.add(
            TextSpan(
              text: match[1],
              style: const TextStyle(fontWeight: FontWeight.w700),
            ),
          );
          start = match.end;
        }
        spans.add(TextSpan(text: value.substring(start)));
        return Padding(
          padding: EdgeInsets.only(bottom: heading == null ? 4 : 8),
          child: Text.rich(TextSpan(style: style, children: spans)),
        );
      }).toList(),
    );
  }
}
