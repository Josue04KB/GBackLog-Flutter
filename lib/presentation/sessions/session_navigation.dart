import 'package:flutter/widgets.dart';
import 'package:go_router/go_router.dart';

import '../../domain/models/game_models.dart';

void abrirSesiones(
  BuildContext context,
  Videojuego juego, {
  bool registrar = false,
}) {
  final uri = Uri(
    path: '/sesiones',
    queryParameters: {'juegoId': '${juego.id}', 'titulo': juego.titulo},
  );
  FocusManager.instance.primaryFocus?.unfocus();
  context.push(uri.toString(), extra: registrar ? true : null);
}
