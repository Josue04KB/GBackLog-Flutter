import 'package:flutter/material.dart';

import '../../domain/models/game_models.dart';
import '../widgets/app_network_image.dart';

class CollectionGameTile extends StatelessWidget {
  const CollectionGameTile({
    super.key,
    required this.game,
    required this.coverUrl,
    required this.compact,
    required this.onOpen,
    required this.onBookmark,
  });

  final Videojuego game;
  final String coverUrl;
  final bool compact;
  final VoidCallback onOpen;
  final VoidCallback? onBookmark;

  static const _gridPadding = 8.0;
  static const _titleSize = 15.0;
  static const _statusSize = 12.0;
  static const _lineHeight = 1.2;

  static double _titleHeight(TextScaler scaler) =>
      (2 * scaler.scale(_titleSize) * _lineHeight).ceilToDouble();

  static double gridHeight(double width, TextScaler scaler) =>
      (width - 2 * _gridPadding) * 1.5 +
      2 * _gridPadding +
      8 +
      _titleHeight(scaler) +
      4 +
      (scaler.scale(_statusSize) * _lineHeight).ceilToDouble();

  bool get _pending => game.estado == 'Pendiente';

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final dark = theme.brightness == Brightness.dark;
    return Material(
      color: dark ? const Color(0xFF181624) : Colors.white,
      clipBehavior: Clip.antiAlias,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(16),
        side: BorderSide(
          color: theme.colorScheme.outlineVariant.withValues(alpha: 0.6),
        ),
      ),
      child: InkWell(
        onTap: onOpen,
        child: compact
            ? _listContent(context, dark)
            : _gridContent(context, dark),
      ),
    );
  }

  Widget _gridContent(BuildContext context, bool dark) => Padding(
    padding: const EdgeInsets.all(_gridPadding),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Expanded(
          child: Stack(
            fit: StackFit.expand,
            children: [
              _cover(dark, compact: false),
              Positioned(
                top: 7,
                right: 7,
                left: _pending ? 50 : 7,
                child: Align(
                  alignment: Alignment.topRight,
                  child: _platform(context, overCover: true),
                ),
              ),
              if (_pending)
                Positioned(
                  top: 1,
                  left: 1,
                  child: _bookmark(context, overCover: true),
                ),
            ],
          ),
        ),
        const SizedBox(height: 8),
        SizedBox(
          height: _titleHeight(MediaQuery.textScalerOf(context)),
          child: _title(context),
        ),
        const SizedBox(height: 4),
        _status(dark),
      ],
    ),
  );

  Widget _listContent(BuildContext context, bool dark) => Padding(
    padding: const EdgeInsets.fromLTRB(9, 8, 8, 8),
    child: Row(
      children: [
        SizedBox(width: 42, height: 62, child: _cover(dark, compact: true)),
        const SizedBox(width: 11),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              _title(context),
              const SizedBox(height: 5),
              Wrap(
                crossAxisAlignment: WrapCrossAlignment.center,
                spacing: 8,
                runSpacing: 4,
                children: [_platform(context, overCover: false), _status(dark)],
              ),
            ],
          ),
        ),
        const SizedBox(width: 4),
        if (_pending)
          _bookmark(context, overCover: false)
        else
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 5),
            child: Icon(
              Icons.chevron_right_rounded,
              color: Theme.of(context).colorScheme.onSurfaceVariant,
              size: 20,
            ),
          ),
      ],
    ),
  );

  Widget _title(BuildContext context) => Text(
    game.titulo,
    maxLines: 2,
    overflow: TextOverflow.ellipsis,
    style: Theme.of(context).textTheme.titleSmall?.copyWith(
      height: _lineHeight,
      fontSize: _titleSize,
      fontWeight: FontWeight.w800,
    ),
  );

  Widget _cover(bool dark, {required bool compact}) => ClipRRect(
    borderRadius: BorderRadius.circular(compact ? 8 : 12),
    child: Stack(
      fit: StackFit.expand,
      children: [
        ColoredBox(
          color: dark ? const Color(0xFF282538) : const Color(0xFFECE8F5),
          child: Icon(
            Icons.sports_esports_outlined,
            size: compact ? 20 : 36,
            color: dark ? Colors.white38 : Colors.black45,
          ),
        ),
        AppNetworkImage(
          coverUrl,
          errorBuilder: (_, _, _) => const SizedBox.shrink(),
        ),
      ],
    ),
  );

  Widget _platform(BuildContext context, {required bool overCover}) {
    final colors = Theme.of(context).colorScheme;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
      decoration: BoxDecoration(
        color: overCover
            ? Colors.black.withValues(alpha: 0.76)
            : colors.surfaceContainerHighest,
        borderRadius: BorderRadius.circular(7),
      ),
      child: Text(
        game.plataforma,
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
        style: TextStyle(
          color: overCover ? Colors.white : colors.onSurfaceVariant,
          fontSize: 11,
          height: 1.2,
          fontWeight: FontWeight.w700,
        ),
      ),
    );
  }

  Widget _status(bool dark) {
    final color = switch (game.estado) {
      'Pendiente' => dark ? const Color(0xFFFFB454) : const Color(0xFF845000),
      'Completado' => dark ? const Color(0xFFAEAFFF) : const Color(0xFF4B53A4),
      'En progreso' ||
      'Jugando' => dark ? const Color(0xFF68CCB8) : const Color(0xFF167766),
      _ => dark ? Colors.white70 : Colors.black54,
    };
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Icon(Icons.circle, size: 7, color: color),
        const SizedBox(width: 5),
        Flexible(
          child: Text(
            game.estado,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              color: color,
              fontSize: _statusSize,
              height: _lineHeight,
              fontWeight: FontWeight.w600,
            ),
          ),
        ),
      ],
    );
  }

  Widget _bookmark(BuildContext context, {required bool overCover}) {
    final colors = Theme.of(context).colorScheme;
    return IconButton.filledTonal(
      key: ValueKey('jugar-despues-${game.id}'),
      tooltip: game.jugarDespues
          ? 'Quitar de Jugar después'
          : 'Marcar para jugar después',
      style: IconButton.styleFrom(
        backgroundColor: overCover
            ? Colors.black.withValues(alpha: 0.78)
            : null,
        foregroundColor: overCover
            ? (game.jugarDespues ? const Color(0xFFD2C5FF) : Colors.white)
            : colors.onSecondaryContainer,
      ),
      iconSize: 20,
      isSelected: game.jugarDespues,
      icon: const Icon(Icons.bookmark_border_rounded),
      selectedIcon: const Icon(Icons.bookmark_rounded),
      onPressed: onBookmark,
    );
  }
}
