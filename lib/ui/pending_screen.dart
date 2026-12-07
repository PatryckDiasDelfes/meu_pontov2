import 'package:flutter/material.dart';

import '../theme/app_chrome.dart';
import '../theme/app_colors.dart';

class PendingScreen extends StatelessWidget {
  const PendingScreen({super.key, required this.title});

  final String title;

  @override
  Widget build(BuildContext context) {
    final colors = AppColors.of(context);
    return ChromeScope(
      top: colors.background,
      bottom: colors.background,
      child: Scaffold(
        body: Center(
          child: Text(
            'Em seguida: $title',
            style: Theme.of(
              context,
            ).textTheme.titleMedium?.copyWith(color: colors.muted),
          ),
        ),
      ),
    );
  }
}
