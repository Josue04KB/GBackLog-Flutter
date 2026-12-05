import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gamebacklog_cloud/core/router/app_router.dart';
import 'package:gamebacklog_cloud/domain/models/game_models.dart';
import 'package:gamebacklog_cloud/domain/repositories/game_repository.dart';
import 'package:gamebacklog_cloud/domain/use_cases/registrar_sesion_use_case.dart';
import 'package:gamebacklog_cloud/domain/models/catalog_titles.dart';
import 'package:gamebacklog_cloud/presentation/actividad/actividad_view_model.dart';
import 'package:gamebacklog_cloud/presentation/auth/auth_view_model.dart';
import 'package:gamebacklog_cloud/presentation/catalog/catalog_view_model.dart';
import 'package:gamebacklog_cloud/presentation/catalog/collection_game_tile.dart';
import 'package:gamebacklog_cloud/presentation/sessions/session_view_model.dart';
import 'package:gamebacklog_cloud/presentation/sessions/sessions_screen.dart';
import 'package:gamebacklog_cloud/presentation/settings/settings_view_model.dart';
import 'package:go_router/go_router.dart';
import 'package:provider/provider.dart';

import 'support/test_fonts.dart';

class _Repository implements GameRepository {
  bool loggedIn = true;
  int collectionLoads = 0;
  int inserts = 0;
  List<JuegoCatalogo>? pagedCatalog;
  int catalogPageSize = 1;
  bool failNextPage = false;
  final catalogOffsets = <int>[];
  final catalogSearches = <String>[];
  final actividad = <ActividadJuego>[];
  final games = [
    Videojuego(
      id: 1,
      titulo: 'Hades II',
      genero: 'Acción',
      estado: 'En progreso',
      plataforma: 'PC',
      imagenUrl: 'https://example.invalid/hades.png',
    ),
    Videojuego(
      id: 2,
      titulo: 'Pokémon Émeraude',
      genero: 'RPG',
      estado: 'Pendiente',
      plataforma: 'PC',
      imagenUrl: 'https://example.invalid/pokemon.png',
    ),
    Videojuego(
      id: 3,
      titulo: 'Cyberpunk 2077',
      genero: 'RPG',
      estado: 'Completado',
      plataforma: 'PC',
      imagenUrl: 'https://example.invalid/cyberpunk.png',
    ),
  ];

  @override
  bool get hasValidSession => loggedIn;
  @override
  String? get currentUserEmail => 'jugador@example.com';
  @override
  String? get currentUsername => 'jugador';
  @override
  String? get currentUserAvatarUrl => null;
  @override
  Future<void> signOut() async => loggedIn = false;
  @override
  Future<List<Videojuego>> getVideojuegos() async {
    collectionLoads++;
    return List.of(games);
  }

  @override
  Future<bool> marcarJugarDespues(int id, bool marcado) async {
    final index = games.indexWhere((juego) => juego.id == id);
    games[index] = games[index].conMarcaJugarDespues(marcado);
    return marcado;
  }

  @override
  Future<List<Plataforma>> getPlataformas() async => [
    Plataforma(
      id: 1,
      nombre: 'PC',
      fabricante: 'PC',
      formatoDefault: 'Digital',
    ),
  ];
  @override
  Future<List<SesionJuego>> getSesiones({int? videojuegoId}) async => [];

  @override
  Future<List<ActividadJuego>> getActividad() async =>
      List.of(actividad)..sort((a, b) => b.fecha.compareTo(a.fecha));

  @override
  Future<SesionJuego> registrarSesion({
    required int videojuegoId,
    required int plataformaId,
    required int minutosJugados,
    required String notas,
  }) async {
    final now = DateTime.now();
    actividad.add(
      ActividadJuego(
        videojuegoId: videojuegoId,
        minutosJugados: minutosJugados,
        fecha: now,
      ),
    );
    return SesionJuego(
      id: 123,
      videojuegoId: videojuegoId,
      plataformaId: plataformaId,
      minutosJugados: minutosJugados,
      notas: notas,
      fecha: now,
    );
  }

  @override
  Future<CatalogPage> getCatalogoGlobal({
    int offset = 0,
    int limit = 40,
    String busqueda = '',
  }) async {
    catalogOffsets.add(offset);
    catalogSearches.add(busqueda);
    if (failNextPage && offset > 0) throw const SocketException('offline');
    if (pagedCatalog != null) {
      final results = pagedCatalog!
          .where(
            (juego) =>
                normalizarTitulo(juego.titulo)
                    .contains(normalizarTitulo(busqueda)),
          )
          .toList();
      final end = (offset + catalogPageSize).clamp(0, results.length);
      return CatalogPage(
        juegos: results.sublist(offset, end),
        hasMore: end < results.length,
      );
    }
    return CatalogPage(
      hasMore: false,
      juegos: [
        const JuegoCatalogo(
          titulo: 'Ori',
          genero: 'Aventura',
          desarrollador: 'Moon Studios',
          lanzamiento: '2020',
          imagenUrl: 'https://example.invalid/ori.png',
          descripcion: 'Una aventura de plataformas.',
        ),
      ],
    );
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
    games.add(
      Videojuego(
        id: 4,
        titulo: titulo,
        genero: genero,
        estado: estado,
        plataforma: plataforma,
        imagenUrl: imagenUrl,
      ),
    );
    return games.last;
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

final _previewKey = GlobalKey();

Future<void> _preview(WidgetTester tester, String name) async {
  final output = Platform.environment['SESSION_PREVIEW_DIR'];
  if (output == null) return;
  await tester.runAsync(() async {
    final boundary =
        _previewKey.currentContext!.findRenderObject()!
            as RenderRepaintBoundary;
    final image = await boundary.toImage(pixelRatio: 2);
    final data = await image.toByteData(format: ui.ImageByteFormat.png);
    await Directory(output).create(recursive: true);
    await File('$output/$name.png').writeAsBytes(data!.buffer.asUint8List());
    image.dispose();
  });
}

Future<({GoRouter router, AuthViewModel auth})> _start(
  WidgetTester tester,
  _Repository repo, {
  Brightness brightness = Brightness.dark,
  Size size = const Size(390, 844),
}) async {
  tester.view.physicalSize = size;
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.resetPhysicalSize);
  addTearDown(tester.view.resetDevicePixelRatio);
  final auth = AuthViewModel(repo);
  final catalog = CatalogViewModel(repo);
  final settings = SettingsViewModel(repo);
  final actividad = ActividadViewModel(repo);
  final sessions = SessionViewModel(
    repo,
    RegistrarSesionUseCase(repo),
    onSessionChanged: actividad.recargarTrasCambio,
  );
  settings.toggleTheme(brightness == Brightness.dark);
  final router = AppRouter.createRouter(auth);
  addTearDown(() {
    router.dispose();
    auth.dispose();
    catalog.dispose();
    settings.dispose();
    sessions.dispose();
    actividad.dispose();
  });
  await tester.pumpWidget(
    MultiProvider(
      providers: [
        ChangeNotifierProvider.value(value: auth),
        ChangeNotifierProvider.value(value: catalog),
        ChangeNotifierProvider.value(value: settings),
        ChangeNotifierProvider.value(value: sessions),
        ChangeNotifierProvider.value(value: actividad),
      ],
      child: RepaintBoundary(
        key: _previewKey,
        child: MaterialApp.router(
          debugShowCheckedModeBanner: false,
          theme: ThemeData(
            brightness: brightness,
            useMaterial3: true,
            fontFamily: 'Roboto',
          ),
          routerConfig: router,
        ),
      ),
    ),
  );
  await tester.pumpAndSettle();
  return (router: router, auth: auth);
}

Finder _tab(int index) => find.byKey(ValueKey('nav-$index'));
Finder get _search => find.byKey(const ValueKey('collection-search'));

void main() {
  setUpAll(loadTestFonts);

  testWidgets(
    'busca por nombre sin distinguir mayúsculas ni acentos y combina el filtro',
    (tester) async {
      await _start(tester, _Repository());
      expect(find.byType(FloatingActionButton), findsNothing);
      expect(find.byTooltip('Configuración'), findsNothing);
      await tester.tap(find.byTooltip('Buscar en mi colección'));
      await tester.pumpAndSettle();
      await tester.enterText(_search, '  POKEMON emeraude  ');
      await tester.pumpAndSettle();
      expect(find.text('Pokémon Émeraude'), findsOneWidget);
      expect(find.text('Hades II'), findsNothing);
      await tester.tap(find.text('En progreso'));
      await tester.pumpAndSettle();
      expect(
        find.text('No hay juegos que coincidan con tu búsqueda y filtro.'),
        findsOneWidget,
      );
      await tester.tap(find.byTooltip('Limpiar búsqueda'));
      await tester.pumpAndSettle();
      expect(find.text('Hades II'), findsOneWidget);
      await tester.tap(find.byTooltip('Cerrar búsqueda'));
      await tester.pumpAndSettle();
      expect(_search, findsNothing);
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets(
    'las pestañas conservan búsqueda y filtro; atrás vuelve al Backlog',
    (tester) async {
      final repo = _Repository();
      final app = await _start(tester, repo);
      await tester.tap(find.byTooltip('Buscar en mi colección'));
      await tester.pumpAndSettle();
      await tester.enterText(_search, 'Hades');
      await tester.tap(find.text('En progreso').first);
      await tester.tap(_tab(2));
      await tester.pumpAndSettle();
      expect(
        app.router.routeInformationProvider.value.uri.path,
        '/agregar_catalogo',
      );
      expect(find.text('Explorar Catálogo'), findsOneWidget);
      expect(find.text('Ori'), findsOneWidget);
      await tester.tap(_tab(3));
      await tester.pumpAndSettle();
      expect(find.text('Perfil de Usuario'), findsOneWidget);
      await tester.binding.handlePopRoute();
      await tester.pumpAndSettle();
      expect(app.router.routeInformationProvider.value.uri.path, '/catalogo');
      expect(tester.widget<TextField>(_search).controller!.text, 'Hades');
      expect(find.text('Hades II'), findsOneWidget);
      expect(find.text('Pokémon Émeraude'), findsNothing);
      expect(repo.collectionLoads, 1);
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets(
    'Jugar después guarda solo pendientes y permite quitarlos de la lista',
    (tester) async {
      final repo = _Repository();
      await _start(tester, repo);
      final marcador = find.byKey(const ValueKey('jugar-despues-2'));
      expect(find.byKey(const ValueKey('jugar-despues-1')), findsNothing);
      await tester.tap(marcador);
      await tester.pumpAndSettle();
      expect(repo.games[1].jugarDespues, isTrue);

      final lista = find.byTooltip('Jugar después');
      expect(find.text('Jugar después'), findsNothing);
      await tester.tap(lista);
      await tester.pumpAndSettle();
      expect(find.text('Pokémon Émeraude'), findsOneWidget);
      expect(find.text('Hades II'), findsNothing);
      expect(find.text('Cyberpunk 2077'), findsNothing);
      await _preview(tester, 'jugar-despues');

      await tester.drag(find.byType(CustomScrollView), const Offset(0, 400));
      await tester.pumpAndSettle();
      expect(repo.collectionLoads, 2);
      expect(tester.widget<IconButton>(marcador).isSelected, isTrue);
      await tester.tap(marcador);
      await tester.pumpAndSettle();
      expect(repo.games[1].jugarDespues, isFalse);
      expect(find.text('Tu lista está vacía'), findsOneWidget);
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets(
    'la vista compacta conserva la búsqueda y abre el juego seleccionado',
    (tester) async {
      final app = await _start(
        tester,
        _Repository(),
        size: const Size(360, 800),
      );
      final pokemon = find.byKey(const ValueKey('coleccion-2'));
      final portada = find.descendant(
        of: pokemon,
        matching: find.byType(ClipRRect),
      );
      final size = tester.getSize(portada);
      expect(size.height / size.width, closeTo(1.5, 0.03));
      expect(tester.widget<Text>(find.text('Pokémon Émeraude')).maxLines, 2);

      await tester.tap(find.byTooltip('Buscar en mi colección'));
      await tester.pumpAndSettle();
      await tester.enterText(_search, 'pokemon');
      await tester.pumpAndSettle();
      await tester.tap(find.byTooltip('Mostrar vista compacta'));
      await tester.pumpAndSettle();
      expect(tester.widget<CollectionGameTile>(pokemon).compact, isTrue);
      expect(tester.widget<TextField>(_search).controller!.text, 'pokemon');
      expect(find.text('Hades II'), findsNothing);
      await _preview(tester, 'coleccion-compacta');

      await tester.tap(find.text('Pokémon Émeraude'));
      await tester.pumpAndSettle();
      expect(
        tester
            .widget<SessionsScreen>(find.byType(SessionsScreen))
            .filtroVideojuegoId,
        2,
      );
      app.router.pop();
      await tester.pumpAndSettle();
      expect(tester.widget<CollectionGameTile>(pokemon).compact, isTrue);
      await tester.tap(find.byTooltip('Mostrar cuadrícula'));
      await tester.pumpAndSettle();
      expect(tester.widget<CollectionGameTile>(pokemon).compact, isFalse);
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets('el orden de la colección se combina con búsqueda y estado', (
    tester,
  ) async {
    final repo = _Repository();
    for (final (id, title, status) in [
      (4, 'Hades Alpha', 'En progreso'),
      (5, 'Hades Beta', 'En progreso'),
      (6, 'Hades Clásico', 'Completado'),
      (7, 'Hollow Knight', 'En progreso'),
    ]) {
      repo.games.add(
        Videojuego(
          id: id,
          titulo: title,
          genero: 'Acción',
          estado: status,
          plataforma: 'PC',
        ),
      );
    }
    repo.actividad.addAll([
      ActividadJuego(
        videojuegoId: 4,
        minutosJugados: 80,
        fecha: DateTime(2026, 12, 2),
      ),
      ActividadJuego(
        videojuegoId: 1,
        minutosJugados: 45,
        fecha: DateTime(2026, 12, 1),
      ),
      ActividadJuego(
        videojuegoId: 1,
        minutosJugados: 45,
        fecha: DateTime(2026, 11, 30),
      ),
    ]);
    await _start(tester, repo);
    final buscar = find.byTooltip('Buscar en mi colección');
    final ordenar = find.byTooltip('Ordenar colección');
    expect(tester.getCenter(ordenar).dy, tester.getCenter(buscar).dy);
    expect(
      tester.getCenter(ordenar).dx,
      greaterThan(tester.getCenter(buscar).dx),
    );
    expect(find.text('Ordenar'), findsNothing);
    await tester.tap(buscar);
    await tester.pumpAndSettle();
    await tester.enterText(_search, 'hades');
    await tester.tap(find.text('En progreso').first);
    await tester.pumpAndSettle();

    Future<void> verificar(String opcion, List<String> titulos) async {
      await tester.tap(find.byTooltip('Ordenar colección'));
      await tester.pumpAndSettle();
      await tester.tap(
        find.ancestor(
          of: find.text(opcion),
          matching: find.byWidgetPredicate(
            (widget) => widget is CheckedPopupMenuItem,
          ),
        ),
      );
      await tester.pumpAndSettle();
      final primero = tester.getTopLeft(find.text(titulos[0]));
      final segundo = tester.getTopLeft(find.text(titulos[1]));
      final tercero = tester.getTopLeft(find.text(titulos[2]));
      expect(primero.dy, segundo.dy);
      expect(primero.dx, lessThan(segundo.dx));
      expect(tercero.dy, greaterThan(segundo.dy));
    }

    await verificar('Última sesión', ['Hades Alpha', 'Hades II', 'Hades Beta']);
    await verificar('Más jugados', ['Hades II', 'Hades Alpha', 'Hades Beta']);
    await verificar('Nombre (A–Z)', ['Hades Alpha', 'Hades Beta', 'Hades II']);
    expect(tester.widget<TextField>(_search).controller!.text, 'hades');
    expect(find.text('Hades Clásico'), findsNothing);
    expect(find.text('Hollow Knight'), findsNothing);
    expect(tester.takeException(), isNull);
  });

  testWidgets(
    'Explorar conserva sus juegos al fallar otra página y permite reintentar',
    (tester) async {
      final repo = _Repository();
      repo.pagedCatalog = [
        for (var i = 0; i < 2; i++)
          JuegoCatalogo(
            titulo: 'Catálogo $i',
            genero: 'RPG',
            desarrollador: 'Estudio',
            lanzamiento: '2026',
            imagenUrl: '',
            descripcion: 'Aventura',
          ),
      ];
      await _start(tester, repo);
      await tester.tap(_tab(2));
      await tester.pumpAndSettle();
      expect(find.text('Catálogo 0'), findsOneWidget);
      repo.failNextPage = true;
      await tester.tap(find.text('Cargar más juegos'));
      await tester.pumpAndSettle();
      expect(find.text('Catálogo 0'), findsOneWidget);
      expect(find.text('Reintentar'), findsOneWidget);
      repo.failNextPage = false;
      await tester.tap(find.text('Reintentar'));
      await tester.pumpAndSettle();
      expect(find.text('Catálogo 0'), findsOneWidget);
      expect(find.text('Catálogo 1'), findsOneWidget);
      expect(find.text('Cargar más juegos'), findsNothing);
      expect(repo.catalogOffsets, [0, 1, 1]);
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets('Explorar carga otro bloque al desplazarse cerca del final', (
    tester,
  ) async {
    final repo = _Repository()..catalogPageSize = 8;
    repo.pagedCatalog = [
      for (var i = 0; i < 12; i++)
        JuegoCatalogo(
          titulo: 'Catálogo $i',
          genero: 'RPG',
          desarrollador: 'Estudio',
          lanzamiento: '2026',
          imagenUrl: '',
          descripcion: 'Aventura',
        ),
    ];
    await _start(tester, repo);
    await tester.tap(_tab(2));
    await tester.pumpAndSettle();
    await tester.drag(find.byType(CustomScrollView), const Offset(0, -900));
    await tester.pumpAndSettle();
    expect(repo.catalogOffsets, [0, 8]);
    expect(tester.takeException(), isNull);
  });

  testWidgets('Explorar permite agregar un juego y regresa a la biblioteca', (
    tester,
  ) async {
    final repo = _Repository();
    final app = await _start(tester, repo);
    await tester.tap(_tab(2));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Ori'));
    await tester.pumpAndSettle();
    await tester.ensureVisible(find.text('Agregar al Backlog'));
    await tester.tap(find.text('Agregar al Backlog'));
    await tester.pumpAndSettle();
    expect(repo.inserts, 1);
    expect(repo.collectionLoads, 1);
    expect(app.router.routeInformationProvider.value.uri.path, '/catalogo');
    expect(find.text('Ori'), findsOneWidget);
    expect(find.text('4 juegos en tu colección'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets(
    'Continuar jugando abre el formulario y el guardado actualiza Estadísticas',
    (tester) async {
      final now = DateTime.now();
      final repo = _Repository()
        ..actividad.addAll([
          ActividadJuego(videojuegoId: 1, minutosJugados: 40, fecha: now),
          ActividadJuego(
            videojuegoId: 3,
            minutosJugados: 180,
            fecha: DateTime(now.year, now.month - 2),
          ),
        ]);
      final app = await _start(tester, repo);
      expect(find.text('Continuar jugando'), findsOneWidget);
      expect(find.byKey(const ValueKey('registrar-reciente-3')), findsNothing);
      await _preview(tester, 'continuar-jugando');
      await tester.tap(find.byKey(const ValueKey('registrar-reciente-1')));
      await tester.pumpAndSettle();
      expect(find.text('Nueva sesión'), findsOneWidget);
      await tester.enterText(
        find.widgetWithText(TextFormField, 'Minutos jugados'),
        '45',
      );
      await tester.enterText(
        find.byType(TextFormField).last,
        'Avancé en la historia',
      );
      await tester.ensureVisible(find.text('Guardar sesión'));
      await tester.tap(find.text('Guardar sesión'));
      await tester.pumpAndSettle();
      expect(find.text('Sesión registrada'), findsOneWidget);
      app.router.pop();
      await tester.pumpAndSettle();
      await tester.tap(_tab(1));
      await tester.pumpAndSettle();
      expect(find.text('1 h 25 min'), findsWidgets);
      expect(find.text('1 de 3'), findsOneWidget);
      expect(find.text('Cyberpunk 2077'), findsNothing);
      await tester.tap(find.text('Todo'));
      await tester.pumpAndSettle();
      expect(find.text('4 h 25 min'), findsOneWidget);
      expect(find.text('Cyberpunk 2077'), findsOneWidget);
      await _preview(tester, 'estadisticas');
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets(
    'el gráfico semanal muestra los juegos y el tiempo del día seleccionado',
    (tester) async {
      final now = DateTime.now();
      final monday = DateTime(
        now.year,
        now.month,
        now.day - now.weekday + 1,
        10,
      );
      final repo = _Repository()
        ..actividad.addAll([
          ActividadJuego(videojuegoId: 1, minutosJugados: 35, fecha: monday),
          ActividadJuego(videojuegoId: 1, minutosJugados: 15, fecha: monday),
          ActividadJuego(videojuegoId: 2, minutosJugados: 20, fecha: monday),
          ActividadJuego(
            videojuegoId: 3,
            minutosJugados: 200,
            fecha: DateTime(monday.year, monday.month, monday.day - 1),
          ),
        ]);
      await _start(tester, repo, size: const Size(360, 800));
      await tester.tap(_tab(1));
      await tester.pumpAndSettle();
      final chart = find.byKey(const ValueKey('actividad-semanal'));
      Finder inside(String text) =>
          find.descendant(of: chart, matching: find.text(text));
      expect(
        find.descendant(
          of: chart,
          matching: find.byWidgetPredicate(
            (widget) =>
                widget is InkWell &&
                widget.key.toString().contains('actividad-dia-'),
          ),
        ),
        findsNWidgets(7),
      );
      await tester.tap(find.byKey(const ValueKey('actividad-dia-0')));
      await tester.pumpAndSettle();
      expect(inside('1 h 10 min'), findsOneWidget);
      expect(inside('Hades II'), findsOneWidget);
      expect(inside('50 min'), findsOneWidget);
      expect(inside('Pokémon Émeraude'), findsOneWidget);
      expect(inside('Cyberpunk 2077'), findsNothing);
      await _preview(tester, 'grafico-semanal');
      await tester.tap(find.byKey(const ValueKey('actividad-dia-1')));
      await tester.pumpAndSettle();
      expect(inside('Sin sesiones registradas este día.'), findsOneWidget);
      expect(inside('Hades II'), findsNothing);
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets(
    'Explorar busca más allá de la primera página y abre un juego propio',
    (tester) async {
      final repo = _Repository()
        ..pagedCatalog = [
          for (final title in ['Ori', 'Pokémon Émeraude'])
            JuegoCatalogo(
              titulo: title,
              genero: 'RPG',
              desarrollador: 'Estudio',
              lanzamiento: '',
              imagenUrl: '',
              descripcion: '',
            ),
        ];
      final app = await _start(tester, repo);
      await tester.tap(_tab(2));
      await tester.pumpAndSettle();
      expect(find.text('Pokémon Émeraude'), findsNothing);
      await tester.tap(find.byTooltip('Buscar en el catálogo'));
      await tester.pumpAndSettle();
      await tester.enterText(
        find.byKey(const ValueKey('explore-search')),
        'pokemon',
      );
      await tester.pump(const Duration(milliseconds: 320));
      await tester.pumpAndSettle();
      expect(repo.catalogSearches, ['', 'pokemon']);
      expect(repo.catalogOffsets, [0, 0]);
      expect(find.text('En tu colección'), findsOneWidget);
      await _preview(tester, 'explorar-busqueda');
      await tester.tap(find.text('Pokémon Émeraude'));
      await tester.pumpAndSettle();
      expect(
        tester
            .widget<SessionsScreen>(find.byType(SessionsScreen))
            .filtroVideojuegoId,
        2,
      );
      expect(app.router.canPop(), isTrue);
      expect(find.text('Agregar al Backlog'), findsNothing);
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets(
    'abrir un juego desde la búsqueda y volver conserva el resultado',
    (tester) async {
      final app = await _start(tester, _Repository());
      await tester.tap(find.byTooltip('Buscar en mi colección'));
      await tester.pumpAndSettle();
      await tester.enterText(_search, 'Hades');
      await tester.pumpAndSettle();
      await tester.tap(find.text('Hades II'));
      await tester.pumpAndSettle();
      expect(app.router.canPop(), isTrue);
      expect(find.text('Registrar primera sesión'), findsOneWidget);
      await tester.pageBack();
      await tester.pumpAndSettle();
      expect(tester.widget<TextField>(_search).controller!.text, 'Hades');
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets('cerrar sesión quita la navegación y protege las cuatro rutas', (
    tester,
  ) async {
    final app = await _start(tester, _Repository());
    await tester.tap(_tab(3));
    await tester.pumpAndSettle();
    await app.auth.signOut();
    await tester.pumpAndSettle();
    expect(app.router.routeInformationProvider.value.uri.path, '/login');
    expect(_tab(0), findsNothing);
    for (final route in [
      '/catalogo',
      '/config',
      '/agregar_catalogo',
      '/estadisticas',
    ]) {
      app.router.go(route);
      await tester.pumpAndSettle();
      expect(app.router.routeInformationProvider.value.uri.path, '/login');
    }
    expect(tester.takeException(), isNull);
  });

  for (final brightness in Brightness.values) {
    testWidgets(
      'barra inferior y búsqueda se adaptan a pantalla pequeña ${brightness.name}',
      (tester) async {
        await _start(
          tester,
          _Repository(),
          brightness: brightness,
          size: const Size(360, 800),
        );
        await _preview(tester, 'backlog-${brightness.name}');
        expect(_tab(0).hitTestable(), findsOneWidget);
        expect(_tab(1).hitTestable(), findsOneWidget);
        expect(_tab(2).hitTestable(), findsOneWidget);
        expect(_tab(3).hitTestable(), findsOneWidget);
        await tester.tap(find.byTooltip('Buscar en mi colección'));
        await tester.pumpAndSettle();
        await tester.enterText(_search, 'Hades');
        tester.view.viewInsets = const FakeViewPadding(bottom: 280);
        addTearDown(tester.view.resetViewInsets);
        await tester.pumpAndSettle();
        expect(_search.hitTestable(), findsOneWidget);
        expect(tester.takeException(), isNull);
      },
    );
  }
}
