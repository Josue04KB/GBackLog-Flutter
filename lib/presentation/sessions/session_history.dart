import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import '../../domain/models/game_models.dart';

class SessionOverview extends StatelessWidget {
  const SessionOverview({
    super.key,
    required this.cover,
    required this.platform,
    required this.status,
    required this.duration,
    required this.sessionCount,
  });

  final Widget cover;
  final String platform;
  final String status;
  final String duration;
  final int sessionCount;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final dark = theme.brightness == Brightness.dark;
    final statusColor = switch (status) {
      'Jugando' ||
      'En progreso' => dark ? const Color(0xFF63C5AF) : const Color(0xFF167767),
      'Pendiente' => dark ? const Color(0xFFFFBF64) : const Color(0xFF8C5200),
      _ => colors.primary,
    };

    return Container(
      margin: const EdgeInsets.fromLTRB(16, 14, 16, 16),
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: dark ? const Color(0xFF181624) : Colors.white,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: colors.outlineVariant),
      ),
      child: Row(
        children: [
          ClipRRect(borderRadius: BorderRadius.circular(10), child: cover),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Wrap(
                  spacing: 10,
                  runSpacing: 5,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  children: [
                    DecoratedBox(
                      decoration: BoxDecoration(
                        color: colors.primaryContainer,
                        borderRadius: BorderRadius.circular(7),
                      ),
                      child: Padding(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 8,
                          vertical: 4,
                        ),
                        child: Text(
                          platform,
                          style: theme.textTheme.labelSmall?.copyWith(
                            color: colors.onPrimaryContainer,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ),
                    ),
                    Text(
                      status,
                      style: theme.textTheme.labelMedium?.copyWith(
                        color: statusColor,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 9),
                Wrap(
                  spacing: 22,
                  runSpacing: 7,
                  children: [
                    _Metric(value: duration, label: 'Tiempo jugado'),
                    _Metric(
                      value: '$sessionCount',
                      label: sessionCount == 1 ? 'Sesión' : 'Sesiones',
                    ),
                  ],
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _Metric extends StatelessWidget {
  const _Metric({required this.value, required this.label});

  final String value;
  final String label;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          value,
          style: theme.textTheme.titleMedium?.copyWith(
            fontWeight: FontWeight.w800,
          ),
        ),
        Text(
          label,
          style: theme.textTheme.bodySmall?.copyWith(
            color: theme.colorScheme.onSurfaceVariant,
          ),
        ),
      ],
    );
  }
}

class SessionHistory extends StatelessWidget {
  const SessionHistory({
    super.key,
    required this.sessions,
    required this.onSessionMenu,
  });

  final List<SesionJuego> sessions;
  final ValueChanged<SesionJuego>? onSessionMenu;

  static const _months = [
    'enero',
    'febrero',
    'marzo',
    'abril',
    'mayo',
    'junio',
    'julio',
    'agosto',
    'septiembre',
    'octubre',
    'noviembre',
    'diciembre',
  ];

  String _dayLabel(DateTime date, DateTime now) {
    if (DateUtils.isSameDay(date, now)) return 'Hoy';
    final yesterday = DateTime(now.year, now.month, now.day - 1);
    if (DateUtils.isSameDay(date, yesterday)) return 'Ayer';
    final day = '${date.day} de ${_months[date.month - 1]}';
    return date.year == now.year ? day : '$day de ${date.year}';
  }

  @override
  Widget build(BuildContext context) {
    final today = DateTime.now();
    final theme = Theme.of(context);
    final time = DateFormat('HH:mm');

    return SliverPadding(
      padding: const EdgeInsets.fromLTRB(16, 2, 16, 90),
      sliver: SliverList.builder(
        itemCount: sessions.length,
        itemBuilder: (context, index) {
          final session = sessions[index];
          final date = session.fecha.toLocal();
          final startsDay =
              index == 0 ||
              !DateUtils.isSameDay(sessions[index - 1].fecha.toLocal(), date);
          return Column(
            key: ValueKey('dia-sesion-${session.id}'),
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              if (startsDay)
                Padding(
                  padding: EdgeInsets.fromLTRB(6, index == 0 ? 6 : 12, 6, 7),
                  child: Semantics(
                    header: true,
                    child: Text(
                      _dayLabel(date, today),
                      style: theme.textTheme.labelLarge?.copyWith(
                        color: theme.colorScheme.onSurfaceVariant,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                ),
              _SessionCard(
                key: ValueKey('sesion-${session.id}'),
                session: session,
                time: time.format(date),
                onLongPress: onSessionMenu == null
                    ? null
                    : () => onSessionMenu!(session),
              ),
            ],
          );
        },
      ),
    );
  }
}

class _SessionCard extends StatelessWidget {
  const _SessionCard({
    super.key,
    required this.session,
    required this.time,
    required this.onLongPress,
  });

  final SesionJuego session;
  final String time;
  final VoidCallback? onLongPress;

  void _openNote(BuildContext context) {
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      showDragHandle: true,
      constraints: const BoxConstraints(maxWidth: 600),
      builder: (context) {
        final theme = Theme.of(context);
        final when = DateFormat('dd/MM/yyyy').format(session.fecha.toLocal());
        return SafeArea(
          top: false,
          child: ConstrainedBox(
            constraints: BoxConstraints(
              maxHeight: MediaQuery.sizeOf(context).height * 0.68,
            ),
            child: SingleChildScrollView(
              padding: const EdgeInsets.fromLTRB(22, 0, 22, 24),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Expanded(
                        child: Text(
                          'Nota de la sesión',
                          style: theme.textTheme.titleLarge,
                        ),
                      ),
                      IconButton(
                        tooltip: 'Cerrar nota',
                        onPressed: () => Navigator.of(context).pop(),
                        icon: const Icon(Icons.close_rounded),
                      ),
                    ],
                  ),
                  Text(
                    '$when · $time · ${session.minutosJugados} min',
                    style: theme.textTheme.bodySmall?.copyWith(
                      color: theme.colorScheme.onSurfaceVariant,
                    ),
                  ),
                  const SizedBox(height: 14),
                  SelectableText(
                    session.notas,
                    style: theme.textTheme.bodyLarge?.copyWith(height: 1.45),
                  ),
                ],
              ),
            ),
          ),
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final dark = theme.brightness == Brightness.dark;
    final hasNote = session.notas.trim().isNotEmpty;

    return Card(
      elevation: 0,
      color: dark ? const Color(0xFF181624) : Colors.white,
      margin: const EdgeInsets.only(bottom: 8),
      clipBehavior: Clip.antiAlias,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(14),
        side: BorderSide(color: colors.outlineVariant),
      ),
      child: InkWell(
        onTap: hasNote ? () => _openNote(context) : null,
        onLongPress: onLongPress,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(13, 9, 13, 10),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Expanded(
                    child: Align(
                      alignment: Alignment.centerLeft,
                      child: DecoratedBox(
                        decoration: BoxDecoration(
                          color: colors.primaryContainer,
                          borderRadius: BorderRadius.circular(8),
                        ),
                        child: Padding(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 8,
                            vertical: 4,
                          ),
                          child: Text(
                            '${session.minutosJugados} min',
                            style: theme.textTheme.labelMedium?.copyWith(
                              color: colors.onPrimaryContainer,
                              fontWeight: FontWeight.w800,
                            ),
                          ),
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  Text(
                    time,
                    style: theme.textTheme.bodySmall?.copyWith(
                      color: colors.onSurfaceVariant,
                    ),
                  ),
                ],
              ),
              if (hasNote) ...[
                const SizedBox(height: 7),
                Row(
                  children: [
                    Expanded(
                      child: Text(
                        session.notas,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: theme.textTheme.bodyMedium,
                      ),
                    ),
                    const SizedBox(width: 5),
                    Icon(
                      Icons.chevron_right_rounded,
                      size: 20,
                      color: colors.onSurfaceVariant,
                    ),
                  ],
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}
