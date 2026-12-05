import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:gamebacklog_cloud/data/repositories/game_repository_impl.dart';
import 'package:gamebacklog_cloud/data/services/supabase_remote_service.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

class _MemoryPkceStorage extends GotrueAsyncStorage {
  final _values = <String, String>{};
  @override
  Future<String?> getItem({required String key}) async => _values[key];
  @override
  Future<void> setItem({required String key, required String value}) async {
    _values[key] = value;
  }

  @override
  Future<void> removeItem({required String key}) async {
    _values.remove(key);
  }
}

// El transporte usa el SDK real contra un servidor HTTP local de prueba.
// No inicia sesión ni accede al proyecto Supabase del usuario.
class _AuthenticatedRemote extends SupabaseRemoteService {
  _AuthenticatedRemote(SupabaseClient client) : super(client: client);
  bool authenticated = true;
  Map<String, dynamic> metadata = {};

  @override
  User? get currentUser => authenticated
      ? User(
          id: 'test-user',
          appMetadata: {},
          userMetadata: metadata,
          email: 'legacy@example.com',
          aud: 'authenticated',
          createdAt: '2026-11-09T00:00:00Z',
        )
      : null;
}

void main() {
  late HttpServer server;
  late SupabaseClient client;
  late _AuthenticatedRemote remote;
  late GameRepositoryImpl repository;
  late Object responseBody;
  late int responseStatus;
  Object Function(HttpRequest)? respond;
  late List<({String method, Uri uri, String body, String? authorization})>
  requests;

  setUp(() async {
    requests = [];
    responseStatus = 200;
    responseBody = <Object>[];
    respond = null;
    server = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
    server.listen((request) async {
      final body = await utf8.decoder.bind(request).join();
      requests.add((
        method: request.method,
        uri: request.uri,
        body: body,
        authorization: request.headers.value(HttpHeaders.authorizationHeader),
      ));
      request.response.statusCode = responseStatus;
      request.response.headers.contentType = ContentType.json;
      request.response.write(
        jsonEncode(respond?.call(request) ?? responseBody),
      );
      await request.response.close();
    });
    client = SupabaseClient(
      'http://127.0.0.1:${server.port}',
      'local-test-key',
      authOptions: AuthClientOptions(pkceAsyncStorage: _MemoryPkceStorage()),
    );
    remote = _AuthenticatedRemote(client);
    repository = GameRepositoryImpl(remote);
  });

  tearDown(() async {
    await client.dispose();
    await server.close(force: true);
  });

  Future<void> edit() async {
    await repository.actualizarSesion(
      id: 17,
      plataformaId: 4,
      minutosJugados: 45,
      notas: '  Avance editado  ',
    );
  }

  Map<String, dynamic> gameRow(int id) => {
    'id': id,
    'titulo': 'Juego $id',
    'genero': 'RPG',
    'estado': 'Pendiente',
    'plataforma': 'PC',
    'imagen_url': null,
  };

  test(
    'la biblioteca recupera más de 1000 juegos con un orden estable',
    () async {
      respond = (request) {
        const total = 1005;
        final offset = int.parse(request.uri.queryParameters['offset'] ?? '0');
        final end = (offset + 200).clamp(0, total);
        request.response.headers.set(
          'content-range',
          '$offset-${end - 1}/$total',
        );
        return [for (var id = offset; id < end; id++) gameRow(id)];
      };
      final games = await repository.getVideojuegos();
      expect(games, hasLength(1005));
      expect(games.last.id, 1004);
      expect(requests, hasLength(6));
      for (final request in requests) {
        expect(request.uri.queryParameters['user_id'], 'eq.test-user');
        expect(
          request.uri.queryParameters['order'],
          'creado_en.desc.nullslast,id.desc.nullslast',
        );
        expect(request.uri.queryParameters['limit'], '200');
      }
    },
  );

  test(
    'un límite menor del servidor no trunca las sesiones ni sus totales',
    () async {
      respond = (request) {
        final offset = int.parse(request.uri.queryParameters['offset'] ?? '0');
        final end = (offset + 2).clamp(0, 5);
        request.response.headers.set('content-range', '$offset-${end - 1}/5');
        return [
          for (var id = offset; id < end; id++)
            {
              'id': id,
              'videojuego_id': 7,
              'plataforma_id': 3,
              'minutos_jugados': 60,
              'notas': 'Avance guardado',
              'fecha': '2026-11-09T19:27:00Z',
            },
        ];
      };
      final sessions = await repository.getSesiones(videojuegoId: 7);
      expect(sessions, hasLength(5));
      expect(
        sessions.fold<int>(0, (total, s) => total + s.minutosJugados),
        300,
      );
      expect(requests.map((r) => r.uri.queryParameters['offset']), [
        '0',
        '2',
        '4',
      ]);
      for (final request in requests) {
        expect(request.uri.queryParameters['videojuego_id'], 'eq.7');
        expect(
          request.uri.queryParameters['order'],
          'fecha.desc.nullslast,id.desc.nullslast',
        );
      }
    },
  );

  test(
    'la biblioteca sigue disponible si todavía no se agregó jugar_despues',
    () async {
      respond = (request) {
        if (request.uri.queryParameters['select']!.contains('jugar_despues')) {
          request.response.statusCode = 400;
          return {
            'code': '42703',
            'message': 'column videojuegos.jugar_despues does not exist',
            'details': null,
            'hint': null,
          };
        }
        request.response.headers.set('content-range', '0-0/1');
        return [gameRow(7)];
      };
      final games = await repository.getVideojuegos();
      expect(requests, hasLength(2));
      expect(games.single.id, 7);
      expect(games.single.jugarDespues, isFalse);
    },
  );

  test(
    'la marca de Jugar después actualiza solo un pendiente de la propia cuenta',
    () async {
      responseBody = [
        {'jugar_despues': true},
      ];
      expect(await repository.marcarJugarDespues(7, true), isTrue);
      final request = requests.single;
      expect(request.method, 'PATCH');
      expect(request.uri.queryParameters, containsPair('id', 'eq.7'));
      expect(
        request.uri.queryParameters,
        containsPair('user_id', 'eq.test-user'),
      );
      expect(
        request.uri.queryParameters,
        containsPair('estado', 'eq.Pendiente'),
      );
      expect(jsonDecode(request.body), {'jugar_despues': true});
    },
  );

  test(
    'Explorar respeta rango y detecta la última página usando el conteo',
    () async {
      respond = (request) {
        final offset = int.parse(request.uri.queryParameters['offset'] ?? '0');
        request.response.headers.set('content-range', '$offset-$offset/2');
        return [
          {'titulo': 'Juego $offset'},
        ];
      };
      final first = await repository.getCatalogoGlobal(limit: 40);
      final second = await repository.getCatalogoGlobal(offset: 1, limit: 40);
      expect(first.juegos, hasLength(1));
      expect(first.hasMore, isTrue);
      expect(second.hasMore, isFalse);
      expect(requests.last.uri.queryParameters['offset'], '1');
      expect(requests.last.uri.queryParameters['limit'], '40');
    },
  );

  test(
    'crear juego usa una sola petición y devuelve el id confirmado',
    () async {
      responseBody = gameRow(77);
      final game = await repository.crearVideojuego(
        titulo: 'Juego 77',
        genero: 'RPG',
        estado: 'Pendiente',
        plataforma: 'PC',
      );
      expect(game.id, 77);
      expect(requests.single.method, 'POST');
      expect(requests.single.uri.queryParameters['select'], contains('id'));
      expect(jsonDecode(requests.single.body)['user_id'], 'test-user');
    },
  );

  test('Explorar envía el título a Supabase como búsqueda literal', () async {
    respond = (request) {
      request.response.headers.set('content-range', '0-0/1');
      return [
        {'titulo': 'Pokémon (RPG)*'},
      ];
    };
    final results = await repository.getCatalogoGlobal(
      busqueda: 'pokemon (rpg)*',
    );
    expect(results.juegos.single.titulo, 'Pokémon (RPG)*');
    final filter = requests.single.uri.queryParameters['titulo']!;
    expect(filter, startsWith('imatch.'));
    final pattern = RegExp(
      filter.substring('imatch.'.length),
      caseSensitive: false,
    );
    expect(pattern.hasMatch('Pokémon (RPG)*'), isTrue);
    expect(pattern.hasMatch('Pokémon (RPG)'), isFalse);
    expect(pattern.hasMatch('Pokémon RPG*'), isFalse);
  });

  test(
    'la actividad consulta solo el historial de la cuenta y omite las notas',
    () async {
      respond = (request) {
        request.response.headers.set('content-range', '0-0/1');
        return [
          {
            'videojuego_id': 7,
            'minutos_jugados': 60,
            'fecha': '2026-12-01T19:20:00Z',
          },
        ];
      };
      final actividad = await repository.getActividad();
      expect(actividad.single.videojuegoId, 7);
      expect(actividad.single.minutosJugados, 60);
      final query = requests.single.uri.queryParameters;
      expect(query['user_id'], 'eq.test-user');
      expect(query['select'], 'videojuego_id,minutos_jugados,fecha');
    },
  );

  test(
    'crear sesión devuelve la fecha e id del servidor sin otra lectura',
    () async {
      responseBody = {
        'id': 23,
        'videojuego_id': 7,
        'plataforma_id': 3,
        'minutos_jugados': 45,
        'notas': 'Nueva partida',
        'fecha': '2026-11-09T19:27:00Z',
      };
      final session = await repository.registrarSesion(
        videojuegoId: 7,
        plataformaId: 3,
        minutosJugados: 45,
        notas: 'Nueva partida',
      );
      expect(session.id, 23);
      expect(session.fecha.toUtc(), DateTime.utc(2026, 11, 9, 19, 27));
      expect(requests.single.method, 'POST');
    },
  );

  test('crear plataforma devuelve los datos limpios y confirmados', () async {
    responseBody = {
      'id': 4,
      'nombre': 'PC',
      'fabricante': 'Varios',
      'formato_default': 'Digital',
      'user_id': 'test-user',
    };
    final platform = await repository.crearPlataforma(
      nombre: ' PC ',
      fabricante: ' Varios ',
      formato: ' Digital ',
    );
    expect(platform.id, 4);
    expect(requests.single.method, 'POST');
    expect(jsonDecode(requests.single.body)['nombre'], 'PC');
  });

  test('nombre de usuario lee metadata y mantiene compatibilidad con cuentas antiguas', () {
    expect(repository.currentUsername, 'legacy');
    remote.metadata = {'username': '  Josue_gamer  '};
    expect(repository.currentUsername, 'Josue_gamer');
    remote.authenticated = false;
    expect(repository.currentUsername, isNull);
  });

  test('registro envía username en metadata para el trigger y no escribe profiles desde el cliente', () async {
    responseBody = {
      'id': '11111111-1111-4111-8111-111111111111',
      'aud': 'authenticated',
      'email': 'josue@example.com',
      'app_metadata': {},
      'user_metadata': {'username': 'Josue_gamer'},
      'created_at': '2026-11-10T00:00:00Z',
    };
    await repository.signUp(
      email: ' josue@example.com ',
      password: ' password123 ',
      username: ' Josue_gamer ',
    );
    expect(requests.single.method, 'POST');
    expect(requests.single.uri.path, '/auth/v1/signup');
    final body = jsonDecode(requests.single.body) as Map<String, dynamic>;
    expect(body['email'], 'josue@example.com');
    expect(body['password'], ' password123 ');
    expect(body['data'], {'username': 'Josue_gamer'});
    expect(repository.hasValidSession, isFalse);
  });

  test('registro inválido no envía solicitudes', () async {
    await expectLater(
      repository.signUp(
        email: 'josue@example.com',
        password: 'password123',
        username: ' ',
      ),
      throwsA(isA<Exception>()),
    );
    expect(requests, isEmpty);
  });

  test(
    'login traduce el rechazo real del SDK sin exponer el servidor',
    () async {
      responseStatus = 400;
      responseBody = {
        'code': 'invalid_credentials',
        'msg': 'Invalid login credentials',
      };
      await expectLater(
        repository.signIn(email: 'test@example.com', password: 'secret'),
        throwsA(
          isA<Exception>().having(
            (e) => e.toString(),
            'mensaje',
            'El correo o la contraseña son incorrectos. Revisa tus datos.',
          ),
        ),
      );
    },
  );

  test('una contraseña actual incorrecta impide pedir el borrado', () async {
    responseStatus = 400;
    responseBody = {
      'code': 'invalid_credentials',
      'msg': 'Invalid login credentials',
    };
    await expectLater(
      repository.eliminarCuentaUsuario('contraseña incorrecta'),
      throwsA(
        isA<Exception>().having(
          (error) => error.toString(),
          'mensaje',
          'La contraseña actual no es correcta.',
        ),
      ),
    );
    expect(requests.single.uri.path, '/auth/v1/token');
    expect(requests.single.uri.queryParameters['grant_type'], 'password');
  });

  test('verifica la contraseña con Auth y usa el nuevo token para confirmar el borrado', () async {
    String part(Object json) =>
        base64Url.encode(utf8.encode(jsonEncode(json))).replaceAll('=', '');
    final expiry = DateTime.now().millisecondsSinceEpoch ~/ 1000 + 3600;
    final token =
        '${part({'alg': 'HS256', 'typ': 'JWT'})}.${part({'sub': 'test-user', 'exp': expiry})}.c2ln';
    respond = (request) {
      if (request.uri.path == '/auth/v1/token') {
        return {
          'access_token': token,
          'token_type': 'bearer',
          'expires_in': 3600,
          'refresh_token': 'test-refresh',
          'user': {
            'id': 'test-user',
            'email': 'legacy@example.com',
            'aud': 'authenticated',
            'created_at': '2026-11-09T00:00:00Z',
          },
        };
      }
      return <String, dynamic>{};
    };
    await repository.eliminarCuentaUsuario(' ClaveDePrueba ');
    expect(requests.map((request) => request.uri.path), [
      '/auth/v1/token',
      '/rest/v1/rpc/delete_user_confirmed',
      '/auth/v1/logout',
    ]);
    expect(
      jsonDecode(requests[0].body),
      containsPair('password', ' ClaveDePrueba '),
    );
    expect(jsonDecode(requests[1].body), {'p_user_id': 'test-user'});
    expect(requests[1].authorization, 'Bearer $token');
    expect(repository.hasValidSession, isFalse);
  });

  test(
    'fallo desconocido de base de datos no revela SQL ni detalles',
    () async {
      responseStatus = 400;
      responseBody = {
        'code': '42703',
        'message': 'column secret_schema.internal does not exist',
        'details': 'private record',
        'hint': 'SQL SELECT',
      };
      await expectLater(
        repository.getVideojuegos(),
        throwsA(
          isA<Exception>().having(
            (e) => e.toString(),
            'mensaje',
            'No pudimos cargar tu colección. Inténtalo de nuevo.',
          ),
        ),
      );
    },
  );

  for (final entity in ['juego', 'plataforma']) {
    test('eliminar $entity sin fila confirmada no anuncia éxito', () async {
      await expectLater(
        entity == 'juego'
            ? repository.eliminarVideojuego(7)
            : repository.eliminarPlataforma(4),
        throwsA(
          isA<Exception>().having(
            (e) => e.toString(),
            'mensaje',
            contains('no tienes permiso'),
          ),
        ),
      );
      expect(requests.single.uri.queryParameters['select'], 'id');
    });
  }

  test('rechazo del trigger no se presenta como registro exitoso', () async {
    responseStatus = 500;
    responseBody = {
      'code': 'unexpected_failure',
      'msg': 'Database error saving new user',
    };
    await expectLater(
      repository.signUp(
        email: 'josue@example.com',
        password: 'password123',
        username: 'Josue_gamer',
      ),
      throwsA(
        isA<Exception>().having(
          (e) => e.toString(),
          'mensaje',
          contains('Prueba con otro nombre de usuario'),
        ),
      ),
    );
  });

  test(
    'editar juego persiste la plataforma en videojuegos sin modificar sesiones',
    () async {
      responseBody = [
        {'id': 7},
      ];
      await repository.actualizarVideojuego(
        id: 7,
        titulo: 'Hades II',
        estado: 'En progreso',
        plataforma: 'Switch',
        imagenUrl: '',
      );
      final request = requests.single;
      expect(request.method, 'PATCH');
      expect(request.uri.path, '/rest/v1/videojuegos');
      expect(request.uri.queryParameters['id'], 'eq.7');
      expect(jsonDecode(request.body), {
        'titulo': 'Hades II',
        'estado': 'En progreso',
        'plataforma': 'Switch',
        'imagen_url': null,
      });
    },
  );

  test('editar juego sin una fila confirmada no anuncia éxito', () async {
    await expectLater(
      repository.actualizarVideojuego(
        id: 7,
        titulo: 'Hades II',
        estado: 'En progreso',
        plataforma: 'Switch',
        imagenUrl: '',
      ),
      throwsA(
        isA<Exception>().having(
          (e) => e.toString(),
          'mensaje',
          contains('no tienes permiso'),
        ),
      ),
    );
  });

  test(
    'PATCH filtra por id, devuelve datos guardados y conserva juego y fecha',
    () async {
      responseBody = [
        {
          'id': 17,
          'videojuego_id': 7,
          'plataforma_id': 4,
          'minutos_jugados': 45,
          'notas': 'Avance editado',
          'fecha': '2026-11-09T19:27:00Z',
          'videojuegos': {'titulo': 'Hades II'},
          'plataformas': {'nombre': 'Switch'},
        },
      ];
      final updated = await repository.actualizarSesion(
        id: 17,
        plataformaId: 4,
        minutosJugados: 45,
        notas: '  Avance editado  ',
      );
      final request = requests.single;
      expect(request.method, 'PATCH');
      expect(request.uri.path, '/rest/v1/sesiones_juego');
      expect(request.uri.queryParameters['id'], 'eq.17');
      expect(jsonDecode(request.body), {
        'plataforma_id': 4,
        'minutos_jugados': 45,
        'notas': 'Avance editado',
      });
      expect(updated.id, 17);
      expect(updated.videojuegoId, 7);
      expect(updated.fecha.toUtc(), DateTime.utc(2026, 11, 9, 19, 27));
      expect(updated.plataformaNombre, 'Switch');
    },
  );

  test(
    'DELETE solo elimina el id elegido y solicita confirmación del servidor',
    () async {
      responseBody = [
        {'id': 17},
      ];
      await repository.eliminarSesion(17);
      expect(requests.single.method, 'DELETE');
      expect(requests.single.uri.queryParameters['id'], 'eq.17');
      expect(requests.single.uri.queryParameters['select'], 'id');
    },
  );

  for (final action in ['editar', 'eliminar']) {
    test(
      '$action no anuncia éxito si RLS oculta la fila o ya no existe',
      () async {
        await expectLater(
          action == 'editar' ? edit() : repository.eliminarSesion(17),
          throwsA(
            isA<Exception>().having(
              (e) => e.toString(),
              'mensaje',
              contains('no tienes permiso'),
            ),
          ),
        );
        expect(requests, hasLength(1));
      },
    );
  }

  test('un rechazo de permisos es un error recuperable', () async {
    responseStatus = 403;
    responseBody = {
      'code': '42501',
      'message': 'permission denied',
      'details': null,
      'hint': null,
    };
    await expectLater(
      edit(),
      throwsA(
        isA<Exception>().having(
          (e) => e.toString(),
          'mensaje',
          contains('No tienes permiso'),
        ),
      ),
    );
  });

  test('sin usuario autenticado no envía operaciones', () async {
    remote.authenticated = false;
    await expectLater(edit(), throwsA(isA<Exception>()));
    await expectLater(repository.eliminarSesion(17), throwsA(isA<Exception>()));
    expect(requests, isEmpty);
  });

  test(
    'editar plataforma usa una sola RPC con el id y los datos limpios',
    () async {
      responseBody = {
        'id': 4,
        'nombre': 'Switch OLED',
        'fabricante': 'Nintendo',
        'formato_default': 'Cartucho',
        'user_id': 'test-user',
      };
      final updated = await repository.actualizarPlataforma(
        id: 4,
        nombre: ' Switch OLED ',
        fabricante: ' Nintendo ',
        formato: ' Cartucho ',
      );
      expect(requests.single.uri.path, '/rest/v1/rpc/editar_plataforma');
      expect(jsonDecode(requests.single.body), {
        'p_id': 4,
        'p_nombre': 'Switch OLED',
        'p_fabricante': 'Nintendo',
        'p_formato': 'Cartucho',
      });
      expect(updated.id, 4);
      expect(updated.nombre, 'Switch OLED');
      expect(updated.userId, 'test-user');
    },
  );

  test('editar plataforma requiere datos válidos y autenticación', () async {
    await expectLater(
      repository.actualizarPlataforma(
        id: 4,
        nombre: ' ',
        fabricante: 'Nintendo',
        formato: 'Digital',
      ),
      throwsA(isA<Exception>()),
    );
    remote.authenticated = false;
    await expectLater(
      repository.actualizarPlataforma(
        id: 4,
        nombre: 'Switch',
        fabricante: 'Nintendo',
        formato: 'Digital',
      ),
      throwsA(isA<Exception>()),
    );
    expect(requests, isEmpty);
  });

  for (final failure in [
    ('PGRST202', 'todavía no está disponible'),
    ('42501', 'No tienes permiso'),
    ('23505', 'Ya existe un registro'),
  ]) {
    test(
      'editar plataforma traduce ${failure.$1} y no confirma éxito',
      () async {
        responseStatus = 400;
        responseBody = {
          'code': failure.$1,
          'message': 'private server details',
        };
        await expectLater(
          repository.actualizarPlataforma(
            id: 4,
            nombre: 'Switch',
            fabricante: 'Nintendo',
            formato: 'Digital',
          ),
          throwsA(
            isA<Exception>().having(
              (e) => e.toString(),
              'mensaje',
              contains(failure.$2),
            ),
          ),
        );
      },
    );
  }

  test('RPC sin fila confirmada no anuncia guardado', () async {
    responseBody = {};
    await expectLater(
      repository.actualizarPlataforma(
        id: 4,
        nombre: 'Switch',
        fabricante: 'Nintendo',
        formato: 'Digital',
      ),
      throwsA(
        isA<Exception>().having(
          (e) => e.toString(),
          'mensaje',
          contains('confirmar los cambios'),
        ),
      ),
    );
  });
}
