import 'dart:io';

import 'package:supabase_flutter/supabase_flutter.dart';

import '../../core/errors/app_exception.dart';
import '../../core/errors/error_messages.dart';
import '../../domain/models/catalog_titles.dart';

typedef JsonMap = Map<String, dynamic>;
typedef JsonList = List<JsonMap>;

class SupabaseRemoteService {
  final SupabaseClient _client;
  static const _gameColumns = 'id,titulo,genero,estado,plataforma,imagen_url';
  static const _platformColumns =
      'id,nombre,fabricante,formato_default,user_id';
  static const _sessionColumns =
      'id,videojuego_id,plataforma_id,minutos_jugados,notas,fecha,videojuegos(titulo),plataformas(nombre)';

  // La biblioteca y los totales necesitan todos los registros. El conteo de la
  // primera página permite continuar incluso con un límite menor en Supabase.
  Future<JsonList> _fetchAll(PostgrestTransformBuilder<JsonList> query) async {
    const batchSize = 200;
    final first = await query.range(0, batchSize - 1).count(CountOption.exact);
    final rows = JsonList.of(first.data);
    while (rows.length < first.count) {
      final page = await query.range(rows.length, rows.length + batchSize - 1);
      if (page.isEmpty) break;
      rows.addAll(page);
    }
    return rows;
  }

  SupabaseRemoteService({SupabaseClient? client})
    : _client = client ?? Supabase.instance.client;

  Session? get currentSession => _client.auth.currentSession;
  User? get currentUser => _client.auth.currentUser;
  String? get currentUsername {
    final username = currentUser?.userMetadata?['username'];
    if (username is String && username.trim().isNotEmpty) {
      return username.trim();
    }
    // Coincide con el nombre de respaldo usado en el SQL para cuentas antiguas.
    final email = currentUser?.email;
    return email != null && email.contains('@') ? email.split('@').first : null;
  }

  String? get currentUserAvatarUrl {
    final avatarUrl = currentUser?.userMetadata?['avatar_url'];
    return avatarUrl is String && avatarUrl.isNotEmpty ? avatarUrl : null;
  }

  Future<void> signIn(String email, String password) async {
    try {
      await _client.auth.signInWithPassword(email: email, password: password);
    } catch (error) {
      throw AppException(
        userMessage(
          error,
          fallback: 'No pudimos iniciar sesión. Inténtalo de nuevo.',
        ),
      );
    }
  }

  Future<void> signUp(String email, String password, String username) async {
    try {
      await _client.auth.signUp(
        email: email,
        password: password,
        data: {'username': username},
      );
    } catch (error) {
      throw AppException(
        userMessage(
          error,
          fallback: 'No pudimos crear la cuenta. Inténtalo de nuevo.',
          operation: ErrorOperation.signUp,
        ),
      );
    }
  }

  Future<void> signOut() async {
    try {
      await _client.auth.signOut();
    } catch (error) {
      throw AppException(
        userMessage(
          error,
          fallback: 'No pudimos cerrar sesión. Inténtalo de nuevo.',
        ),
      );
    }
  }

  Future<void> refreshProfile() async {
    try {
      // Refresca también el usuario conservado por el SDK; getUser por sí solo
      // devuelve datos, pero no actualiza currentUser en esta versión.
      await _client.auth.refreshSession();
    } catch (error) {
      throw AppException(
        userMessage(
          error,
          fallback: 'No pudimos actualizar tu perfil. Inténtalo de nuevo.',
        ),
      );
    }
  }

  Future<JsonList> fetchPlataformas() async {
    try {
      return await _fetchAll(
        _client
            .from('plataformas')
            .select(_platformColumns)
            .order('id', ascending: true),
      );
    } catch (error) {
      throw AppException(
        userMessage(
          error,
          fallback: 'No pudimos cargar las plataformas. Inténtalo de nuevo.',
        ),
      );
    }
  }

  Future<JsonList> fetchVideojuegos() async {
    try {
      final userId = currentUser?.id;
      if (userId == null) {
        throw const AppException('Vuelve a iniciar sesión para continuar.');
      }

      Future<JsonList> fetch(String columns) => _fetchAll(
        _client
            .from('videojuegos')
            .select(columns)
            .eq('user_id', userId)
            .order('creado_en', ascending: false)
            .order('id', ascending: false),
      );
      try {
        return await fetch('$_gameColumns,jugar_despues');
      } on PostgrestException catch (error) {
        if (!_faltaJugarDespues(error)) rethrow;
        return await fetch(_gameColumns);
      }
    } catch (error) {
      throw AppException(
        userMessage(
          error,
          fallback: 'No pudimos cargar tu colección. Inténtalo de nuevo.',
        ),
      );
    }
  }

  bool _faltaJugarDespues(PostgrestException error) =>
      (error.code == '42703' || error.code == 'PGRST204') &&
      error.message.contains('jugar_despues');

  Future<bool> setJugarDespues(int id, bool marcado) async {
    final userId = currentUser?.id;
    if (userId == null) {
      throw const AppException('Vuelve a iniciar sesión para continuar.');
    }
    try {
      final rows = await _client
          .from('videojuegos')
          .update({'jugar_despues': marcado})
          .eq('id', id)
          .eq('user_id', userId)
          .eq('estado', 'Pendiente')
          .select('jugar_despues');
      if (rows.isEmpty) {
        throw const AppException(
          'No pudimos actualizar la marca. Actualiza tu colección y comprueba que el juego siga pendiente.',
        );
      }
      return rows.single['jugar_despues'] as bool;
    } on PostgrestException catch (error) {
      if (!_faltaJugarDespues(error)) rethrow;
      throw const AppException(
        'La lista Jugar después todavía no está habilitada en el servidor.',
      );
    }
  }

  Future<({JsonList rows, bool hasMore})> fetchCatalogoGlobal({
    int offset = 0,
    int limit = 40,
    String busqueda = '',
  }) async {
    try {
      var query = _client
          .from('catalogo_global')
          .select(
            'titulo,genero,desarrollador,lanzamiento,imagen_url,descripcion',
          );
      final patron = patronDeTitulo(busqueda);
      if (patron.isNotEmpty) query = query.filter('titulo', 'imatch', patron);
      final response = await query
          .order('titulo', ascending: true)
          .order('imagen_url', ascending: true)
          .range(offset, offset + limit - 1)
          .count(CountOption.exact);
      return (
        rows: response.data,
        hasMore:
            response.data.isNotEmpty &&
            offset + response.data.length < response.count,
      );
    } catch (error) {
      throw AppException(
        userMessage(
          error,
          fallback: 'No pudimos cargar el catálogo. Inténtalo de nuevo.',
        ),
      );
    }
  }

  Future<JsonMap> insertVideojuego(JsonMap data) async {
    try {
      return await _client
          .from('videojuegos')
          .insert(data)
          .select(_gameColumns)
          .single();
    } catch (error) {
      throw AppException(
        userMessage(
          error,
          fallback: 'No pudimos guardar el juego. Inténtalo de nuevo.',
        ),
      );
    }
  }

  Future<void> deleteVideojuego(int id) async {
    try {
      final deleted = await _client
          .from('videojuegos')
          .delete()
          .eq('id', id)
          .select('id');
      if (deleted.isEmpty) {
        throw const AppException(
          'El juego ya no existe o no tienes permiso para eliminarlo.',
        );
      }
    } catch (error) {
      throw AppException(
        userMessage(
          error,
          fallback: 'No pudimos eliminar el juego. Inténtalo de nuevo.',
          operation: ErrorOperation.deleteGame,
        ),
      );
    }
  }

  Future<void> updateVideojuego(int id, JsonMap data) async {
    try {
      final updated = await _client
          .from('videojuegos')
          .update(data)
          .eq('id', id)
          .select('id');
      if (updated.isEmpty) {
        throw const AppException(
          'El juego ya no existe o no tienes permiso para editarlo.',
        );
      }
    } catch (error) {
      throw AppException(
        userMessage(
          error,
          fallback: 'No pudimos actualizar el juego. Inténtalo de nuevo.',
        ),
      );
    }
  }

  Future<JsonList> fetchActividad() async {
    try {
      final userId = currentUser?.id;
      if (userId == null) {
        throw const AppException('Vuelve a iniciar sesión para continuar.');
      }
      return await _fetchAll(
        _client
            .from('sesiones_juego')
            .select('videojuego_id,minutos_jugados,fecha')
            .eq('user_id', userId)
            .order('fecha', ascending: false)
            .order('id', ascending: false),
      );
    } catch (error) {
      throw AppException(
        userMessage(error, fallback: 'No pudimos actualizar tu actividad.'),
      );
    }
  }

  Future<JsonList> fetchSesiones({int? videojuegoId}) async {
    try {
      var query = _client.from('sesiones_juego').select(_sessionColumns);

      if (videojuegoId != null) {
        query = query.eq('videojuego_id', videojuegoId);
      }

      return await _fetchAll(
        query.order('fecha', ascending: false).order('id', ascending: false),
      );
    } catch (error) {
      throw AppException(
        userMessage(
          error,
          fallback: 'No pudimos cargar las sesiones. Inténtalo de nuevo.',
        ),
      );
    }
  }

  Future<JsonMap> insertSesion(JsonMap data) async {
    try {
      return await _client
          .from('sesiones_juego')
          .insert(data)
          .select(_sessionColumns)
          .single();
    } catch (error) {
      throw AppException(
        userMessage(
          error,
          fallback: 'No pudimos guardar la sesión. Inténtalo de nuevo.',
        ),
      );
    }
  }

  Future<JsonMap> updateSesion(int id, JsonMap data) async {
    if (currentUser == null) {
      throw const AppException('Vuelve a iniciar sesión para continuar.');
    }
    try {
      final updated = await _client
          .from('sesiones_juego')
          .update(data)
          .eq('id', id)
          .select(_sessionColumns);
      if (updated.isEmpty) {
        throw const AppException(
          'La sesión ya no existe o no tienes permiso para editarla.',
        );
      }
      return updated.single;
    } catch (error) {
      throw AppException(
        userMessage(
          error,
          fallback: 'No pudimos actualizar la sesión. Inténtalo de nuevo.',
        ),
      );
    }
  }

  Future<void> deleteSesion(int id) async {
    if (currentUser == null) {
      throw const AppException('Vuelve a iniciar sesión para continuar.');
    }
    try {
      final deleted = await _client
          .from('sesiones_juego')
          .delete()
          .eq('id', id)
          .select('id');
      if (deleted.isEmpty) {
        throw const AppException(
          'La sesión ya no existe o no tienes permiso para eliminarla.',
        );
      }
    } catch (error) {
      throw AppException(
        userMessage(
          error,
          fallback: 'No pudimos eliminar la sesión. Inténtalo de nuevo.',
        ),
      );
    }
  }

  // --- Plataformas ---
  Future<JsonMap> insertPlataforma(JsonMap data) async {
    try {
      return await _client
          .from('plataformas')
          .insert(data)
          .select(_platformColumns)
          .single();
    } catch (error) {
      throw AppException(
        userMessage(
          error,
          fallback: 'No pudimos crear la plataforma. Inténtalo de nuevo.',
        ),
      );
    }
  }

  Future<void> deletePlataforma(int id) async {
    try {
      final deleted = await _client
          .from('plataformas')
          .delete()
          .eq('id', id)
          .select('id');
      if (deleted.isEmpty) {
        throw const AppException(
          'La plataforma ya no existe o no tienes permiso para eliminarla.',
        );
      }
    } catch (error) {
      throw AppException(
        userMessage(
          error,
          fallback: 'No pudimos eliminar la plataforma. Inténtalo de nuevo.',
          operation: ErrorOperation.deletePlatform,
        ),
      );
    }
  }

  Future<JsonMap> updatePlataforma(
    int id, {
    required String nombre,
    required String fabricante,
    required String formato,
  }) async {
    if (currentUser == null) {
      throw const AppException('Vuelve a iniciar sesión para continuar.');
    }
    try {
      // El servidor renombra también los juegos en una sola transacción.
      final result = await _client.rpc(
        'editar_plataforma',
        params: {
          'p_id': id,
          'p_nombre': nombre,
          'p_fabricante': fabricante,
          'p_formato': formato,
        },
      );
      if (result is! Map<String, dynamic> || result['id'] != id) {
        throw const AppException(
          'No pudimos confirmar los cambios. Actualiza la lista antes de volver a intentarlo.',
        );
      }
      return result;
    } on PostgrestException catch (error) {
      if (error.code == 'PGRST202' || error.code == '42883') {
        throw const AppException(
          'La edición de plataformas todavía no está disponible. Contacta al administrador.',
        );
      }
      throw AppException(
        userMessage(
          error,
          fallback: 'No pudimos actualizar la plataforma. Inténtalo de nuevo.',
        ),
      );
    } catch (error) {
      throw AppException(
        userMessage(
          error,
          fallback: 'No pudimos actualizar la plataforma. Inténtalo de nuevo.',
        ),
      );
    }
  }

  Future<String> uploadImage({
    required String localPath,
    required String prefix,
  }) async {
    try {
      final userId = currentUser?.id;
      if (userId == null) {
        throw const AppException('Vuelve a iniciar sesión para continuar.');
      }

      final file = File(localPath);
      if (!await file.exists()) {
        throw const AppException('No se encontró la imagen seleccionada.');
      }

      final extension = localPath.contains('.')
          ? localPath.split('.').last.toLowerCase()
          : 'jpg';
      final fileName =
          '$prefix-$userId-${DateTime.now().millisecondsSinceEpoch}.$extension';
      final storagePath = 'public/$fileName';

      await _client.storage
          .from('avatars')
          .upload(
            storagePath,
            file,
            fileOptions: const FileOptions(upsert: true),
          );
      return _client.storage.from('avatars').getPublicUrl(storagePath);
    } catch (error) {
      throw AppException(
        userMessage(
          error,
          fallback: 'No pudimos subir la imagen. Inténtalo de nuevo.',
        ),
      );
    }
  }

  Future<void> updateAvatarUrl(String avatarUrl) async {
    try {
      await _client.auth.updateUser(
        UserAttributes(data: {'avatar_url': avatarUrl}),
      );
    } catch (error) {
      throw AppException(
        userMessage(
          error,
          fallback:
              'No pudimos actualizar la foto de perfil. Inténtalo de nuevo.',
        ),
      );
    }
  }

  // --- Cuenta de Usuario ---
  Future<void> updatePassword(String newPassword) async {
    try {
      await _client.auth.updateUser(UserAttributes(password: newPassword));
    } catch (error) {
      throw AppException(
        userMessage(
          error,
          fallback: 'No pudimos cambiar la contraseña. Inténtalo de nuevo.',
        ),
      );
    }
  }

  Future<void> deleteAccount(String password) async {
    final user = currentUser;
    final email = user?.email;
    if (user == null || email == null || email.isEmpty) {
      throw const AppException('Vuelve a iniciar sesión para continuar.');
    }
    if (password.isEmpty) {
      throw const AppException('Escribe tu contraseña actual.');
    }
    try {
      final confirmation = await _client.auth.signInWithPassword(
        email: email,
        password: password,
      );
      if (confirmation.user?.id != user.id || confirmation.session == null) {
        throw const AppException(
          'No pudimos verificar que sea la misma cuenta.',
        );
      }
      await _client.rpc(
        'delete_user_confirmed',
        params: {'p_user_id': user.id},
      );
      try {
        await _client.auth.signOut(scope: SignOutScope.local);
      } catch (_) {
        // El borrado ya se confirmó y el SDK limpia la sesión local primero.
        if (_client.auth.currentSession != null) rethrow;
      }
    } catch (error) {
      if (error is AuthException &&
          (error.code == 'invalid_credentials' ||
              error.message.toLowerCase().contains(
                'invalid login credentials',
              ))) {
        throw const AppException('La contraseña actual no es correcta.');
      }
      if (error is PostgrestException) {
        if (error.message == 'recent_password_required') {
          throw const AppException(
            'Vuelve a confirmar tu contraseña para eliminar la cuenta.',
          );
        }
        if (error.code == 'PGRST202') {
          throw const AppException(
            'La confirmación para eliminar cuentas aún no está habilitada en el servidor.',
          );
        }
      }
      throw AppException(
        userMessage(
          error,
          fallback: 'No pudimos eliminar la cuenta. Inténtalo de nuevo.',
        ),
      );
    }
  }
}
