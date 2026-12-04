import 'package:flutter/material.dart';

import '../../core/errors/error_messages.dart';

/// Indicador compartido: la petición real determina cuánto tiempo permanece visible.
class AppRefresh extends StatelessWidget {
  const AppRefresh({super.key, required this.onRefresh, required this.child});

  final Future<void> Function() onRefresh;
  final Widget child;
  static const physics = AlwaysScrollableScrollPhysics(
    parent: ClampingScrollPhysics(),
  );

  @override
  Widget build(BuildContext context) => RefreshIndicator(
    color: const Color(0xFF7C5CFF),
    backgroundColor: Theme.of(context).brightness == Brightness.dark
        ? const Color(0xFF211E30)
        : Colors.white,
    displacement: 44,
    strokeWidth: 2.5,
    semanticsLabel: 'Actualizar información',
    onRefresh: () async {
      try {
        await onRefresh();
      } catch (error) {
        if (!context.mounted) return;
        ScaffoldMessenger.of(context)
          ..hideCurrentSnackBar()
          ..showSnackBar(
            SnackBar(
              content: Text(
                userMessage(
                  error,
                  fallback: 'No pudimos actualizar la información. Inténtalo de nuevo.',
                ),
              ),
            ),
          );
      }
    },
    child: child,
  );
}

/// Permite arrastrar también en los estados vacío, error y carga inicial.
class RefreshPlaceholder extends StatelessWidget {
  const RefreshPlaceholder({super.key, required this.child});
  final Widget child;

  @override
  Widget build(BuildContext context) => CustomScrollView(
    physics: AppRefresh.physics,
    slivers: [SliverFillRemaining(hasScrollBody: false, child: child)],
  );
}
