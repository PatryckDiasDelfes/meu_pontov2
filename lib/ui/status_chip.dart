import 'package:flutter/material.dart';

import '../core/domain/enums.dart';
import '../theme/app_colors.dart';

class StatusChip extends StatelessWidget {
  const StatusChip({super.key, required this.status, this.label});

  final DayStatusKind status;
  final String? label;

  Color _color(AppColorRoles colors) {
    switch (status) {
      case DayStatusKind.dayOff:
      case DayStatusKind.holiday:
        return AppColors.info;
      case DayStatusKind.vacation:
      case DayStatusKind.medicalLeave:
        return AppColors.info;
      case DayStatusKind.absence:
        return colors.danger;
      case DayStatusKind.compensation:
      case DayStatusKind.timeBank:
        return AppColors.primary;
      default:
        return colors.muted;
    }
  }

  @override
  Widget build(BuildContext context) {
    final colors = AppColors.of(context);
    final c = _color(colors);
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
      decoration: BoxDecoration(
        color: c.withValues(alpha: 0.12),
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: c.withValues(alpha: 0.35)),
      ),
      child: Text(
        label ?? status.labelPt,
        style: Theme.of(context).textTheme.labelMedium?.copyWith(
          color: c,
          fontWeight: FontWeight.w600,
        ),
      ),
    );
  }
}
