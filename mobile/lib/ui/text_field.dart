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

class UiTextField extends StatefulWidget {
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
  State<UiTextField> createState() => _UiTextFieldState();
}

class _UiTextFieldState extends State<UiTextField> {
  late final node = FocusNode(debugLabel: 'hebat-editable');
  @override
  void dispose() {
    node.dispose();
    super.dispose();
  }

  void nextEditable() {
    final nodes = _EditableTraversal()
        .ordered(FocusScope.of(context).traversalDescendants, node)
        .where((n) => n.debugLabel == 'hebat-editable' && !n.skipTraversal)
        .toList();
    final index = nodes.indexOf(node);
    if (index >= 0 && index + 1 < nodes.length) nodes[index + 1].requestFocus();
  }

  @override
  Widget build(BuildContext context) {
    node.skipTraversal = widget.readOnly || widget.enabled == false;
    final label = widget.decoration.labelText;
    final input = TextField(
      key: widget.inputKey,
      focusNode: node,
      controller: widget.controller,
      enabled: widget.enabled,
      keyboardType: widget.keyboardType,
      textInputAction:
          widget.textInputAction ??
          (widget.maxLines == 1
              ? TextInputAction.next
              : TextInputAction.newline),
      onSubmitted: widget.onSubmitted,
      onEditingComplete: () {
        if (widget.textInputAction == TextInputAction.done) {
          node.unfocus();
        } else if (widget.maxLines == 1) {
          nextEditable();
        }
      },
      style: widget.style,
      onChanged: widget.onChanged,
      minLines: widget.minLines,
      maxLines: widget.maxLines,
      maxLength: widget.maxLength,
      readOnly: widget.readOnly,
      onTap: widget.onTap,
      decoration: label == null
          ? widget.decoration
          : InputDecoration(
              floatingLabelBehavior: FloatingLabelBehavior.always,
              hintText: widget.decoration.hintText,
              helperText: widget.decoration.helperText,
              helperMaxLines: widget.decoration.helperMaxLines,
              errorText: widget.decoration.errorText,
              errorMaxLines: widget.decoration.errorMaxLines,
              prefixText: widget.decoration.prefixText,
              suffixIcon: widget.decoration.suffixIcon,
              counterText: widget.decoration.counterText,
            ),
    );
    return label == null
        ? input
        : UiFieldLabel(label: label, style: widget.labelStyle, child: input);
  }
}

class _EditableTraversal extends ReadingOrderTraversalPolicy {
  Iterable<FocusNode> ordered(
    Iterable<FocusNode> descendants,
    FocusNode current,
  ) => sortDescendants(descendants, current);
}
