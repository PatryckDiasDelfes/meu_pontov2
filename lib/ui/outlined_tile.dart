import 'package:flutter/material.dart';

import '../motion/app_pressable.dart';
import '../theme/app_colors.dart';

class OutlinedTile extends StatelessWidget {
  const OutlinedTile({
    super.key,
    required this.child,
    this.padding,
    this.onTap,
    this.color,
    this.borderColor,
  });

  final Widget child;
  final EdgeInsetsGeometry? padding;
  final VoidCallback? onTap;
  final Color? color;
  final Color? borderColor;

  @override
  Widget build(BuildContext context) {
    final colors = AppColors.of(context);
    final box = DecoratedBox(
      decoration: BoxDecoration(
        color: color ?? colors.surface,
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: borderColor ?? colors.line),
      ),
      child: Padding(
        padding: padding ?? const EdgeInsets.all(16),
        child: child,
      ),
    );
    if (onTap == null) return box;
    return AppPressable(onTap: onTap!, child: box);
  }
}
