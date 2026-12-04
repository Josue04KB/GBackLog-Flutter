import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:provider/provider.dart';

import '../../domain/models/game_models.dart';
import '../sessions/session_navigation.dart';
import '../widgets/app_network_image.dart';
import 'actividad_view_model.dart';

class ContinuarJugando extends StatelessWidget {
  const ContinuarJugando({super.key, required this.juegos});

  final List<Videojuego> juegos;

  @override
  Widget build(BuildContext context) {
    final sesiones = context.watch<ActividadViewModel>().sesiones;
    if (sesiones == null || sesiones.isEmpty) return const SizedBox.shrink();

    final enProgreso = {
      for (final juego in juegos)
        if (juego.estado == 'En progreso' || juego.estado == 'Jugando')
          juego.id: juego,
    };
    final recientes = <({Videojuego juego, DateTime fecha})>[];
    if (enProgreso.isEmpty) return const SizedBox.shrink();
    for (final sesion in sesiones) {
      final juego = enProgreso.remove(sesion.videojuegoId);
      if (juego == null) continue;
      recientes.add((juego: juego, fecha: sesion.fecha));
      if (recientes.length == 3 || enProgreso.isEmpty) break;
    }
    if (recientes.isEmpty) return const SizedBox.shrink();

    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final dark = theme.brightness == Brightness.dark;
    final dateFormat = DateFormat('dd/MM/yyyy');

    return Padding(
      padding: const EdgeInsets.only(bottom: 20),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 20),
            child: Text(
              'Continuar jugando',
              style: theme.textTheme.titleMedium?.copyWith(
                fontWeight: FontWeight.w800,
              ),
            ),
          ),
          const SizedBox(height: 10),
          SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            padding: const EdgeInsets.symmetric(horizontal: 16),
            child: Row(
              children: [
                for (final (index, item) in recientes.indexed) ...[
                  if (index > 0) const SizedBox(width: 10),
                  SizedBox(
                    width: 236,
                    child: Material(
                      color: dark ? const Color(0xFF181624) : Colors.white,
                      clipBehavior: Clip.antiAlias,
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(16),
                        side: BorderSide(color: colors.outlineVariant),
                      ),
                      child: Padding(
                        padding: const EdgeInsets.fromLTRB(10, 8, 10, 4),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            ListTile(
                              contentPadding: EdgeInsets.zero,
                              leading: ClipRRect(
                                borderRadius: BorderRadius.circular(8),
                                child: SizedBox(
                                  width: 42,
                                  height: 48,
                                  child:
                                      item.juego.imagenUrl?.isNotEmpty == true
                                      ? AppNetworkImage(
                                          item.juego.imagenUrl!,
                                          errorBuilder: (_, _, _) =>
                                              const _CoverFallback(),
                                        )
                                      : const _CoverFallback(),
                                ),
                              ),
                              title: Text(
                                item.juego.titulo,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: const TextStyle(
                                  fontWeight: FontWeight.bold,
                                ),
                              ),
                              subtitle: Text(
                                'Última sesión: ${dateFormat.format(item.fecha.toLocal())}',
                                style: theme.textTheme.bodySmall,
                              ),
                              onTap: () => abrirSesiones(context, item.juego),
                            ),
                            TextButton.icon(
                              key: ValueKey(
                                'registrar-reciente-${item.juego.id}',
                              ),
                              onPressed: () => abrirSesiones(
                                context,
                                item.juego,
                                registrar: true,
                              ),
                              icon: const Icon(Icons.add, size: 18),
                              label: const Text('Registrar sesión'),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                ],
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _CoverFallback extends StatelessWidget {
  const _CoverFallback();

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    return ColoredBox(
      color: colors.primaryContainer,
      child: Icon(
        Icons.sports_esports_outlined,
        color: colors.onPrimaryContainer,
      ),
    );
  }
}
