import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_svg/flutter_svg.dart';
import 'package:go_router/go_router.dart';

import '../../assets/app_assets.dart';
import '../../core/domain/enums.dart';
import '../../core/domain/models.dart';
import '../../core/extensions/duration_format.dart';
import '../../core/providers/app_providers.dart';
import '../../motion/app_pressable.dart';
import '../../theme/app_colors.dart';
import '../home/punch_confirm_sheet.dart';

class AppShell extends ConsumerWidget {
  const AppShell({super.key, required this.navigationShell});

  final StatefulNavigationShell navigationShell;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final colors = AppColors.of(context);
    final index = navigationShell.currentIndex;

    return Scaffold(
      body: navigationShell,
      bottomNavigationBar: DecoratedBox(
        decoration: BoxDecoration(
          color: colors.surface,
          border: Border(top: BorderSide(color: colors.line)),
        ),
        child: SafeArea(
          top: false,
          child: SizedBox(
            height: 72,
            child: Row(
              children: [
                _NavItem(
                  asset: AppAssets.navHome,
                  label: 'Hoje',
                  selected: index == 0,
                  onTap: () => navigationShell.goBranch(0),
                ),
                _NavItem(
                  asset: AppAssets.navCalendar,
                  label: 'Calendário',
                  selected: index == 1,
                  onTap: () => navigationShell.goBranch(1),
                ),
                Expanded(
                  child: Center(
                    heightFactor: 1,
                    child: _CentrePunchButton(
                      onTap: () => _onCentrePunch(context, ref),
                    ),
                  ),
                ),
                _NavItem(
                  asset: AppAssets.navHistory,
                  label: 'Histórico',
                  selected: index == 2,
                  onTap: () => navigationShell.goBranch(2),
                ),
                _NavItem(
                  asset: AppAssets.navMore,
                  label: 'Mais',
                  selected: index == 3,
                  onTap: () => navigationShell.goBranch(3),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Future<void> _onCentrePunch(BuildContext context, WidgetRef ref) async {
    final db = await ref.read(databaseProvider.future);
    if (!context.mounted) return;
    final now = DateTime.now();
    final day =
        punchDayFor(
          db.readAllDays(),
          now,
          allowOvernight: db.readSettings().allowOvernight,
        ) ??
        WorkDay(id: '', date: now.dateOnly, status: DayStatusKind.normal);
    if (day.phase == PunchPhase.completed) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Jornada de hoje já está concluída.')),
      );
      return;
    }
    await showPunchConfirmSheet(context, ref, day);
  }
}

class _CentrePunchButton extends StatelessWidget {
  const _CentrePunchButton({required this.onTap});

  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return AppPressable(
      onTap: onTap,
      semanticLabel: 'Registrar ponto',
      child: Container(
        width: 58,
        height: 58,
        decoration: BoxDecoration(
          color: AppColors.primary,
          shape: BoxShape.circle,
          border: Border.all(color: AppColors.primaryDark, width: 1),
          boxShadow: [
            BoxShadow(
              color: AppColors.primary.withValues(alpha: 0.35),
              blurRadius: 12,
              offset: const Offset(0, 4),
            ),
          ],
        ),
        alignment: Alignment.center,
        child: SvgPicture.asset(
          AppAssets.navPunch,
          width: 26,
          height: 26,
          colorFilter: const ColorFilter.mode(Colors.white, BlendMode.srcIn),
        ),
      ),
    );
  }
}

class _NavItem extends StatelessWidget {
  const _NavItem({
    required this.asset,
    required this.label,
    required this.selected,
    required this.onTap,
  });

  final String asset;
  final String label;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final color = selected ? AppColors.primaryDark : AppColors.muted;
    return Expanded(
      child: AppPressable(
        onTap: onTap,
        semanticLabel: label,
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            SvgPicture.asset(
              asset,
              width: 22,
              height: 22,
              colorFilter: ColorFilter.mode(color, BlendMode.srcIn),
            ),
            const SizedBox(height: 4),
            Text(
              label,
              style: Theme.of(context).textTheme.labelSmall?.copyWith(
                color: color,
                fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
