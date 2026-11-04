import 'package:flutter/material.dart';
import '../../ui/theme.dart';
import '../ledger/ledger_repository.dart';

/// Exact input normalization only; preserves the previous decimal wire format.
String? projectionMoneyInput(String value) {
  var text = value.trim();
  if (RegExp(r'^[1-9][0-9]{0,2}(\.[0-9]{3})+(,[0-9]{1,2})?$').hasMatch(text)) {
    text = text.replaceAll('.', '').replaceFirst(',', '.');
  } else {
    text = text.replaceFirst(',', '.');
  }
  final canonical = canonicalMoneyInput(text);
  return canonical == null || canonical.startsWith('-') || canonical == '0.00'
      ? null
      : canonical;
}

class ProjectionForm extends StatelessWidget {
  const ProjectionForm({super.key, required this.children});
  final List<Widget> children;
  @override
  Widget build(BuildContext context) {
    final border = OutlineInputBorder(
      borderRadius: BorderRadius.circular(12),
      borderSide: const BorderSide(color: Color(0xFFD1C4C9)),
    );
    final theme = Theme.of(context);
    return Material(
      type: MaterialType.transparency,
      child: Theme(
        data: theme.copyWith(
          textButtonTheme: TextButtonThemeData(
            style: TextButton.styleFrom(
              foregroundColor: const Color(0xFF786B70),
            ),
          ),
          textTheme: theme.textTheme.copyWith(
            labelMedium: theme.textTheme.bodyMedium?.copyWith(
              fontWeight: FontWeight.w600,
              color: hebatInk,
            ),
          ),
          inputDecorationTheme: theme.inputDecorationTheme.copyWith(
            contentPadding: const EdgeInsets.symmetric(
              horizontal: 14,
              vertical: 14,
            ),
            border: border,
            enabledBorder: border,
            focusedBorder: border.copyWith(
              borderSide: const BorderSide(color: hebatPrimary, width: 1.5),
            ),
          ),
        ),
        child: Padding(
          padding: const EdgeInsets.only(top: 16, bottom: 20),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              for (var i = 0; i < children.length; i++) ...[
                if (i > 0) const SizedBox(height: 20),
                children[i],
              ],
            ],
          ),
        ),
      ),
    );
  }
}

class ProjectionNotice extends StatelessWidget {
  const ProjectionNotice({super.key, required this.text});
  final String text;
  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.all(14),
    decoration: BoxDecoration(
      color: hebatSoft,
      borderRadius: BorderRadius.circular(14),
    ),
    child: Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Icon(Icons.info_outline, size: 18, color: Color(0xFF786B70)),
        const SizedBox(width: 12),
        Expanded(
          child: Text(
            text,
            style: const TextStyle(color: Color(0xFF58494E), height: 1.5),
          ),
        ),
      ],
    ),
  );
}
