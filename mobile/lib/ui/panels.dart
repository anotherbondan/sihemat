import 'package:flutter/material.dart';
import 'package:shadcn_flutter/shadcn_flutter.dart' as shad;
import 'theme.dart';

class UiHeaderBackdrop extends StatelessWidget {
  const UiHeaderBackdrop({super.key});
  @override
  Widget build(BuildContext context) => const DecoratedBox(
    decoration: BoxDecoration(gradient: hebatHeaderGradient),
    child: SizedBox.expand(),
  );
}

/// A white content sheet under the shared brick-red page header.
class UiPageBody extends StatelessWidget {
  const UiPageBody({super.key, required this.child, this.rounded = true});
  final Widget child;
  final bool rounded;
  @override
  Widget build(BuildContext context) => DecoratedBox(
    decoration: const BoxDecoration(gradient: hebatHeaderGradient),
    child: rounded
        ? Padding(
            padding: const EdgeInsets.only(top: 12),
            child: ClipRRect(
              borderRadius: const BorderRadius.vertical(
                top: Radius.circular(28),
              ),
              child: Material(color: Colors.white, child: child),
            ),
          )
        : Material(color: Colors.white, child: child),
  );
}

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
        borderRadius: BorderRadius.circular(20),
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
      constraints: const BoxConstraints(minHeight: 52, minWidth: 48),
      child: shad.PrimaryButton(
        enabled: onPressed != null,
        onPressed: onPressed,
        alignment: Alignment.center,
        child: icon == null
            ? child
            : Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  icon!,
                  const SizedBox(width: 10),
                  Flexible(child: child),
                ],
              ),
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
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(bottom: 28),
    child: Material(
      type: MaterialType.transparency,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (title != null) ...[
            Row(
              children: [
                if (icon != null) ...[
                  Container(
                    padding: const EdgeInsets.all(9),
                    decoration: BoxDecoration(
                      color: hebatSoft,
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: Icon(icon, size: 20, color: hebatPrimary),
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
    ),
  );
}
