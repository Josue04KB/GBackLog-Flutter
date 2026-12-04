import 'dart:async';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:gamebacklog_cloud/domain/models/game_models.dart';
import 'package:gamebacklog_cloud/domain/repositories/game_repository.dart';
import 'package:gamebacklog_cloud/domain/use_cases/registrar_sesion_use_case.dart';
import 'package:gamebacklog_cloud/presentation/catalog/catalog_view_model.dart';
import 'package:gamebacklog_cloud/presentation/sessions/session_view_model.dart';
import 'package:gamebacklog_cloud/presentation/widgets/ui_state.dart';

Videojuego _game(int id, {String platform = 'PC'}) => Videojuego(
  id: id,
  titulo: 'Juego $id',
  genero: 'RPG',
  estado: 'Pendiente',
  plataforma: platform,
);
Plataforma _platform(String name) => Plataforma(
  id: 3,
  nombre: name,
  fabricante: 'Varios',
  formatoDefault: 'Digital',
);
SesionJuego _session(int id, int game, {int minutes = 60}) => SesionJuego(
  id: id,
  videojuegoId: game,
  plataformaId: 3,
  minutosJugados: minutes,
  notas: 'Avance guardado',
  fecha: DateTime(2026, 11, id),
);
JuegoCatalogo _catalogGame(int id) => JuegoCatalogo(
  titulo: 'Catálogo $id',
  genero: 'RPG',
  desarrollador: 'Estudio',
  lanzamiento: '2026',
  imagenUrl: '',
  descripcion: 'Descripción',
);

class _Repository implements GameRepository {
  int gameReads = 0;
  int platformReads = 0;
  int sessionReads = 0;
  int inserts = 0;
  bool failChanges = false;
  Future<List<Videojuego>> Function()? readGames;
  Future<List<Plataforma>> Function()? readPlatforms;
  Future<List<SesionJuego>> Function(int?)? readSessions;
  Future<CatalogPage> Function(int)? readCatalog;
  Completer<Videojuego>? pendingGame;
  Completer<SesionJuego>? pendingSession;
  final offsets = <int>[];

  @override
  Future<List<Videojuego>> getVideojuegos() {
    gameReads++;
    return readGames?.call() ?? Future.value([_game(1)]);
  }

  @override
  Future<List<Plataforma>> getPlataformas() {
    platformReads++;
    return readPlatforms?.call() ?? Future.value([_platform('PC')]);
  }

  @override
  Future<CatalogPage> getCatalogoGlobal({
    int offset = 0,
    int limit = 40,
    String busqueda = '',
  }) {
    offsets.add(offset);
    return readCatalog!(offset);
  }

  @override
  Future<Videojuego> crearVideojuego({
    required String titulo,
    required String genero,
    required String estado,
    required String plataforma,
    String? imagenUrl,
  }) async {
    inserts++;
    return pendingGame?.future ?? Future.value(_game(2));
  }

  @override
  Future<List<SesionJuego>> getSesiones({int? videojuegoId}) {
    sessionReads++;
    return readSessions?.call(videojuegoId) ?? Future.value([_session(1, 7)]);
  }

  @override
  Future<SesionJuego> registrarSesion({
    required int videojuegoId,
    required int plataformaId,
    required int minutosJugados,
    required String notas,
  }) async {
    inserts++;
    if (failChanges) throw const SocketException('offline');
    return pendingSession?.future ??
        Future.value(_session(2, videojuegoId, minutes: minutosJugados));
  }

  @override
  Future<SesionJuego> actualizarSesion({
    required int id,
    required int plataformaId,
    required int minutosJugados,
    required String notas,
  }) async {
    if (failChanges) throw const SocketException('offline');
    return _session(id, 7, minutes: minutosJugados);
  }

  @override
  Future<void> eliminarSesion(int id) async {
    if (failChanges) throw const SocketException('offline');
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

void main() {
  late _Repository repo;
  late CatalogViewModel catalog;
  late SessionViewModel sessions;
  setUp(() {
    repo = _Repository();
    catalog = CatalogViewModel(repo);
    sessions = SessionViewModel(repo, RegistrarSesionUseCase(repo));
  });
  tearDown(() {
    catalog.dispose();
    sessions.dispose();
  });

  test(
    'un fallo al refrescar conserva las sesiones y los totales visibles',
    () async {
      await sessions.cargarSesiones(videojuegoId: 7);
      repo.readSessions = (_) async => throw const SocketException('offline');
      await sessions.cargarSesiones(videojuegoId: 7);
      expect(sessions.state, ViewState.success);
      expect(sessions.sesiones, hasLength(1));
      expect(sessions.totalMinutos, 60);
      expect(sessions.errorMessage, isNotNull);
    },
  );

  test(
    'refrescar durante otra página espera y reemplaza el catálogo una sola vez',
    () async {
      repo.readCatalog = (_) async =>
          CatalogPage(juegos: [_catalogGame(1)], hasMore: true);
      await catalog.cargarCatalogoGlobal();
      final next = Completer<CatalogPage>();
      repo.readCatalog = (offset) => offset == 1
          ? next.future
          : Future.value(
              CatalogPage(juegos: [_catalogGame(9)], hasMore: false),
            );
      final more = catalog.cargarMasCatalogo();
      final refresh = catalog.refrescarCatalogoGlobal();
      final duplicate = catalog.refrescarCatalogoGlobal();
      next.complete(CatalogPage(juegos: [_catalogGame(2)], hasMore: false));
      await Future.wait([more, refresh, duplicate]);
      expect(repo.offsets, [0, 1, 0]);
      expect(catalog.catalogoGlobal.single.titulo, 'Catálogo 9');
    },
  );

  Future<bool> addGame() => catalog.agregarVideojuego(
    titulo: 'Juego 2',
    genero: 'RPG',
    estado: 'Pendiente',
    plataforma: 'PC',
  );
  Future<bool> addSession() => sessions.registrarNuevaSesion(
    videojuegoId: 7,
    plataformaId: 3,
    minutosJugados: 30,
    notas: 'Nueva partida',
  );

  test(
    'inicia juegos y plataformas en paralelo y comparte cargas simultáneas',
    () async {
      final games = Completer<List<Videojuego>>();
      final platforms = Completer<List<Plataforma>>();
      repo.readGames = () => games.future;
      repo.readPlatforms = () => platforms.future;
      final first = catalog.cargarMaestros();
      final second = catalog.cargarMaestros();
      expect(repo.gameReads, 1);
      expect(repo.platformReads, 1);
      platforms.complete([_platform('PC')]);
      games.complete([_game(1)]);
      expect(await first, isTrue);
      expect(await second, isTrue);
    },
  );

  test(
    'crear usa la respuesta confirmada sin recargar juegos ni plataformas',
    () async {
      await catalog.cargarMaestros();
      repo.readGames = () async => throw const SocketException('offline');
      expect(await addGame(), isTrue);
      expect(catalog.videojuegos.map((g) => g.id), [2, 1]);
      expect(repo.gameReads, 1);
      expect(repo.platformReads, 1);
      expect(catalog.errorMessage, isNull);
    },
  );

  test('una lectura atrasada no elimina un juego recién guardado', () async {
    await catalog.cargarMaestros();
    repo.pendingGame = Completer<Videojuego>();
    final saving = addGame();
    await Future<void>.delayed(Duration.zero);
    final oldRead = Completer<List<Videojuego>>();
    repo.readGames = () => oldRead.future;
    final refreshing = catalog.cargarMaestros();
    repo.pendingGame!.complete(_game(2));
    expect(await saving, isTrue);
    oldRead.complete([_game(1)]);
    await refreshing;
    expect(catalog.videojuegos.map((g) => g.id), [2, 1]);
    expect(catalog.state, ViewState.success);
  });

  test(
    'renombrar plataforma actualiza nombres como la RPC sin recargar',
    () async {
      repo.readGames = () async => [
        _game(1, platform: ' pc '),
        _game(2, platform: 'PS5'),
      ];
      await catalog.cargarMaestros();
      catalog.aplicarPlataforma(_platform('Ordenador'));
      expect(catalog.videojuegos.map((g) => g.plataforma), [
        'Ordenador',
        'PS5',
      ]);
      expect(catalog.plataformas.single.nombre, 'Ordenador');
      catalog.quitarPlataforma(3);
      expect(catalog.plataformas, isEmpty);
      expect(repo.gameReads, 1);
      expect(repo.platformReads, 1);
    },
  );

  test(
    'las listas expuestas no permiten modificar la caché desde una vista',
    () async {
      await catalog.cargarMaestros();
      expect(() => catalog.videojuegos.clear(), throwsUnsupportedError);
      expect(() => catalog.plataformas.clear(), throwsUnsupportedError);
    },
  );

  test(
    'cambiar cuenta descarta la colección pendiente de la cuenta anterior',
    () async {
      final oldRead = Completer<List<Videojuego>>();
      repo.readGames = () => oldRead.future;
      final previous = catalog.cargarMaestros();
      catalog.reset();
      repo.readGames = () async => [_game(10)];
      await catalog.cargarMaestros();
      oldRead.complete([_game(1)]);
      await previous;
      expect(catalog.videojuegos.single.id, 10);
    },
  );

  test('paginación conserva los resultados ante errores y reintenta el mismo rango', () async {
    repo.readCatalog = (_) async =>
        CatalogPage(juegos: [_catalogGame(1), _catalogGame(2)], hasMore: true);
    await catalog.cargarCatalogoGlobal();
    repo.readCatalog = (_) async => throw const SocketException('offline');
    expect(await catalog.cargarMasCatalogo(), isFalse);
    expect(catalog.catalogoGlobal, hasLength(2));
    expect(catalog.catalogoGlobalState, ViewState.success);
    expect(catalog.catalogoGlobalErrorMessage, isNotNull);
    repo.readCatalog = (_) async =>
        CatalogPage(juegos: [_catalogGame(3)], hasMore: false);
    expect(await catalog.cargarMasCatalogo(), isTrue);
    expect(repo.offsets, [0, 2, 2]);
    expect(catalog.catalogoGlobal, hasLength(3));
    expect(catalog.hasMoreCatalogo, isFalse);
    expect(catalog.catalogoGlobalErrorMessage, isNull);
    await catalog.cargarMasCatalogo();
    expect(repo.offsets, [0, 2, 2]);
  });

  test(
    'desplazamientos seguidos solicitan una sola página adicional',
    () async {
      repo.readCatalog = (_) async =>
          CatalogPage(juegos: [_catalogGame(1)], hasMore: true);
      await catalog.cargarCatalogoGlobal();
      final page = Completer<CatalogPage>();
      repo.readCatalog = (_) => page.future;
      final first = catalog.cargarMasCatalogo();
      final second = catalog.cargarMasCatalogo();
      expect(repo.offsets, [0, 1]);
      expect(catalog.loadingMoreCatalogo, isTrue);
      page.complete(CatalogPage(juegos: [_catalogGame(2)], hasMore: false));
      await Future.wait([first, second]);
      expect(catalog.catalogoGlobal, hasLength(2));
      expect(catalog.loadingMoreCatalogo, isFalse);
    },
  );

  test('cambiar de juego descarta las sesiones que llegan tarde', () async {
    final slow = Completer<List<SesionJuego>>();
    repo.readSessions = (id) =>
        id == 7 ? slow.future : Future.value([_session(2, 8, minutes: 90)]);
    final previous = sessions.cargarSesiones(videojuegoId: 7);
    await sessions.cargarSesiones(videojuegoId: 8);
    slow.complete([_session(1, 7)]);
    await previous;
    expect(sessions.sesiones.single.videojuegoId, 8);
    expect(sessions.totalMinutos, 90);
  });

  test(
    'reintentar una actualización fallida vuelve a la primera página',
    () async {
      repo.readCatalog = (_) async =>
          CatalogPage(juegos: [_catalogGame(1)], hasMore: false);
      await catalog.cargarCatalogoGlobal();
      repo.readCatalog = (_) async => throw const SocketException('offline');
      expect(await catalog.refrescarCatalogoGlobal(), isFalse);
      expect(catalog.catalogoGlobal.single.titulo, 'Catálogo 1');
      repo.readCatalog = (_) async =>
          CatalogPage(juegos: [_catalogGame(9)], hasMore: false);
      expect(await catalog.reintentarCatalogo(), isTrue);
      expect(repo.offsets, [0, 0, 0]);
      expect(catalog.catalogoGlobal.single.titulo, 'Catálogo 9');
    },
  );

  test('comparte lecturas de sesiones del mismo juego', () async {
    final pending = Completer<List<SesionJuego>>();
    repo.readSessions = (_) => pending.future;
    final first = sessions.cargarSesiones(videojuegoId: 7);
    final second = sessions.cargarSesiones(videojuegoId: 7);
    expect(repo.sessionReads, 1);
    pending.complete([_session(1, 7)]);
    await Future.wait([first, second]);
    expect(sessions.totalMinutos, 60);
  });

  test(
    'una respuesta lenta de Explorar no reemplaza la búsqueda más reciente',
    () async {
      final oldSearch = Completer<CatalogPage>();
      repo.readCatalog = (_) => oldSearch.future;
      final previous = catalog.buscarCatalogo('Hades');
      repo.readCatalog = (_) async =>
          CatalogPage(juegos: [_catalogGame(9)], hasMore: false);
      expect(await catalog.buscarCatalogo('Ori'), isTrue);
      oldSearch.complete(CatalogPage(juegos: [_catalogGame(1)], hasMore: true));
      expect(await previous, isFalse);
      expect(catalog.busquedaCatalogo, 'Ori');
      expect(catalog.catalogoGlobal.single.titulo, 'Catálogo 9');
      expect(catalog.hasMoreCatalogo, isFalse);
    },
  );

  test(
    'crear, editar y eliminar actualizan los totales sin nuevas lecturas',
    () async {
      await sessions.cargarSesiones(videojuegoId: 7);
      expect(await addSession(), isTrue);
      expect(sessions.totalMinutos, 90);
      await sessions.editarSesion(
        id: 1,
        plataformaId: 3,
        minutosJugados: 120,
        notas: 'Tiempo corregido',
      );
      expect(sessions.totalMinutos, 150);
      await sessions.eliminarSesion(2);
      expect(sessions.totalMinutos, 120);
      expect(repo.sessionReads, 1);
      repo.failChanges = true;
      expect(await sessions.eliminarSesion(1), isFalse);
      expect(sessions.totalMinutos, 120);
      expect(sessions.sesiones, hasLength(1));
    },
  );

  test(
    'un guardado pendiente no restaura sesiones después de cerrar cuenta',
    () async {
      await sessions.cargarSesiones(videojuegoId: 7);
      repo.pendingSession = Completer<SesionJuego>();
      final saving = addSession();
      await Future<void>.delayed(Duration.zero);
      sessions.reset();
      repo.pendingSession!.complete(_session(2, 7));
      expect(await saving, isFalse);
      expect(sessions.sesiones, isEmpty);
      expect(sessions.totalMinutos, 0);
      expect(sessions.isSubmitting, isFalse);
    },
  );
}
