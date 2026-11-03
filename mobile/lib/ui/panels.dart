import 'package:flutter/material.dart';
import 'package:shadcn_flutter/shadcn_flutter.dart' as shad;
import 'theme.dart';

class UiSurface extends StatelessWidget {
  const UiSurface({
    super.key,
    required this.child,
    this.padding = EdgeInsets.zero,
    this.margin = EdgeInsets.zero,
    this.color,
    this.clipBehavior = Clip.none,
  });
  final Widget child;
  final EdgeInsetsGeometry padding, margin;
  final Color? color;
  final Clip clipBehavior;

  @override
  Widget build(BuildContext context) => Padding(
    padding: margin,
    child: HebatShadcn(
      child: shad.Card(
        padding: padding,
        filled: color != null,
        fillColor: color,
        clipBehavior: clipBehavior,
        child: Material(type: MaterialType.transparency, child: child),
      ),
    ),
  );
}

class UiButton extends StatelessWidget {
  const UiButton({super.key, required this.onPressed, required this.child})
    : icon = null;
  const UiButton.icon({
    super.key,
    required this.onPressed,
    required this.icon,
    required Widget label,
  }) : child = label;
  final VoidCallback? onPressed;
  final Widget child;
  final Widget? icon;

  @override
  Widget build(BuildContext context) => HebatShadcn(
    child: ConstrainedBox(
      constraints: const BoxConstraints(minHeight: 48, minWidth: 48),
      child: shad.PrimaryButton(
        enabled: onPressed != null,
        onPressed: onPressed,
        leading: icon,
        child: child,
      ),
    ),
  );
}

class UiPanel extends StatelessWidget {
  const UiPanel({super.key, this.title, this.icon, required this.children});
  final String? title;
  final IconData? icon;
  final List<Widget> children;
  @override
  Widget build(BuildContext context) => UiSurface(
    padding: const EdgeInsets.all(16),
    margin: const EdgeInsets.only(bottom: 16),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (title != null) ...[
          Row(
            children: [
              if (icon != null) ...[
                Icon(
                  icon,
                  size: 22,
                  color: Theme.of(context).colorScheme.primary,
                ),
                const SizedBox(width: 10),
              ],
              Expanded(
                child: Text(
                  title!,
                  style: Theme.of(context).textTheme.titleMedium?.copyWith(
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 14),
        ],
        for (var i = 0; i < children.length; i++) ...[
          if (i > 0) const SizedBox(height: 12),
          children[i],
        ],
      ],
    ),
  );
}
