import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

/// Standard back + home actions for pushed screens.
PreferredSizeWidget meuPontoAppBar(
  BuildContext context, {
  required String title,
  List<Widget>? actions,
}) {
  return AppBar(
    title: Text(title),
    leading: IconButton(
      tooltip: 'Voltar',
      icon: const Icon(Icons.arrow_back),
      onPressed: () {
        if (context.canPop()) {
          context.pop();
        } else {
          context.go('/home');
        }
      },
    ),
    actions: [
      ...?actions,
      IconButton(
        tooltip: 'Início',
        icon: const Icon(Icons.home_outlined),
        onPressed: () => context.go('/home'),
      ),
    ],
  );
}

Widget homeNavButton(BuildContext context) {
  return IconButton(
    tooltip: 'Início',
    icon: const Icon(Icons.home_outlined),
    onPressed: () => context.go('/home'),
  );
}
