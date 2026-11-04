import 'package:flutter/material.dart';

/// Persistent labels sit above the input rather than cutting into its border.
class UiFieldLabel extends StatelessWidget {
  const UiFieldLabel({
    super.key,
    required this.label,
    required this.child,
    this.style,
  });
  final String label;
  final Widget child;
  final TextStyle? style;

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      ExcludeSemantics(
        child: Text(
          label,
          style:
              style ??
              Theme.of(context).textTheme.labelMedium?.copyWith(
                fontWeight: FontWeight.w500,
                color: Theme.of(context).colorScheme.onSurfaceVariant,
              ),
        ),
      ),
      const SizedBox(height: 7),
      Semantics(label: label, child: child),
    ],
  );
}

class UiTextField extends StatelessWidget {
  // Keep existing keys on the editable control for focus, tests and automation.
  const UiTextField({
    super.key,
    this.inputKey,
    this.labelStyle,
    this.controller,
    this.enabled,
    this.keyboardType,
    this.textInputAction,
    this.onSubmitted,
    this.style,
    this.onChanged,
    this.minLines,
    this.maxLines = 1,
    this.maxLength,
    this.readOnly = false,
    this.onTap,
    this.decoration = const InputDecoration(),
  });

  final Key? inputKey;
  final TextStyle? labelStyle;
  final TextEditingController? controller;
  final bool? enabled;
  final TextInputType? keyboardType;
  final TextInputAction? textInputAction;
  final ValueChanged<String>? onSubmitted, onChanged;
  final TextStyle? style;
  final int? minLines, maxLines, maxLength;
  final bool readOnly;
  final VoidCallback? onTap;
  final InputDecoration decoration;

  @override
  Widget build(BuildContext context) {
    final label = decoration.labelText;
    final input = TextField(
      key: inputKey,
      controller: controller,
      enabled: enabled,
      keyboardType: keyboardType,
      textInputAction: textInputAction,
      onSubmitted: onSubmitted,
      style: style,
      onChanged: onChanged,
      minLines: minLines,
      maxLines: maxLines,
      maxLength: maxLength,
      readOnly: readOnly,
      onTap: onTap,
      decoration: label == null
          ? decoration
          : InputDecoration(
              floatingLabelBehavior: FloatingLabelBehavior.always,
              hintText: decoration.hintText,
              helperText: decoration.helperText,
              helperMaxLines: decoration.helperMaxLines,
              errorText: decoration.errorText,
              errorMaxLines: decoration.errorMaxLines,
              prefixText: decoration.prefixText,
              suffixIcon: decoration.suffixIcon,
              counterText: decoration.counterText,
            ),
    );
    return label == null
        ? input
        : UiFieldLabel(label: label, style: labelStyle, child: input);
  }
}
