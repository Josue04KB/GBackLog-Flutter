import 'dart:async';
import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/rendering.dart';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:gamebacklog_cloud/domain/models/game_models.dart';
import 'package:gamebacklog_cloud/domain/repositories/game_repository.dart';
import 'package:gamebacklog_cloud/domain/use_cases/registrar_sesion_use_case.dart';
import 'package:gamebacklog_cloud/presentation/actividad/actividad_view_model.dart';
import 'package:gamebacklog_cloud/presentation/auth/auth_view_model.dart';
import 'package:gamebacklog_cloud/presentation/catalog/catalog_view_model.dart';
import 'package:gamebacklog_cloud/presentation/catalog/catalog_screen.dart';
import 'package:gamebacklog_cloud/presentation/catalog/add_game_catalog_screen.dart';
import 'package:gamebacklog_cloud/presentation/sessions/session_view_model.dart';
import 'package:gamebacklog_cloud/presentation/sessions/sessions_screen.dart';
import 'package:gamebacklog_cloud/presentation/settings/settings_view_model.dart';
import 'package:gamebacklog_cloud/presentation/settings/settings_screen.dart';
import 'package:gamebacklog_cloud/presentation/settings/user_profile_screen.dart';
import 'package:gamebacklog_cloud/presentation/widgets/app_refresh.dart';

import 'support/test_fonts.dart';

final _previewKey = GlobalKey();
Future<void> _capture(WidgetTester tester, String name) async {
  final output = Platform.environment['SESSION_PREVIEW_DIR'];
  if (output == null) return;
  await tester.runAsync(() async {
    final boundary =
        _previewKey.currentContext!.findRenderObject()!
            as RenderRepaintBoundary;
    final image = await boundary.toImage(pixelRatio: 2);
    final bytes = await image.toByteData(format: ui.ImageByteFormat.png);
    await Directory(output).create(recursive: true);
    await File('$output/refresh-$name.png')
        .writeAsBytes(bytes!.buffer.asUint8List());
    image.dispose();
  });
}

class _Repository implements GameRepository {
  int gamesReads = 0, platformReads = 0, sessionReads = 0, profileReads = 0;
  final offsets = <int>[];
  bool fail = false, empty = false;
  String title = 'Título original';
  String name = 'Usuario original';
  Completer<void>? pending;
  @override
  bool get hasValidSession => true;
  @override
  String? get currentUserId => 'user-1';
  @override
  String? get currentUsername => name;
  @override
  String? get currentUserEmail => 'usuario@example.com';
  @override
  String? get currentUserAvatarUrl => null;

  Future<void> wait() async {
    await pending?.future;
    if (fail) throw const SocketException('offline');
  }

  @override
  Future<void> refrescarPerfil() async {
    profileReads++;
    await wait();
    name = 'Usuario actualizado';
  }

  @override
  Future<List<Videojuego>> getVideojuegos() async {
    gamesReads++;
    await wait();
    return empty
        ? []
        : [
            Videojuego(
              id: 7,
              titulo: title,
              genero: 'RPG',
              estado: 'Pendiente',
              plataforma: 'PC',
              imagenUrl: 'https://example.invalid/cover.png',
            ),
          ];
  }

  @override
  Future<List<Plataforma>> getPlataformas() async {
    platformReads++;
    await wait();
    return [
      Plataforma(
        id: 3,
        nombre: 'PC',
        fabricante: title,
        formatoDefault: 'Digital',
      ),
    ];
  }

  @override
  Future<List<SesionJuego>> getSesiones({int? videojuegoId}) async {
    sessionReads++;
    await wait();
    return empty
        ? []
        : [
            SesionJuego(
              id: 1,
              videojuegoId: videojuegoId!,
              plataformaId: 3,
              minutosJugados: 30,
              notas: title,
              fecha: DateTime(2026, 12, 4),
            ),
          ];
  }

  @override
  Future<CatalogPage> getCatalogoGlobal({
    int offset = 0,
    int limit = 40,
    String busqueda = '',
  }) async {
    offsets.add(offset);
    await wait();
    return CatalogPage(
      juegos: empty
          ? []
          : [
              JuegoCatalogo(
                titulo: '$title $offset',
                genero: 'RPG',
                desarrollador: 'Estudio',
                lanzamiento: '2026',
                imagenUrl: '',
                descripcion: 'Descripción',
              ),
            ],
      hasMore: !empty && offset == 0,
    );
  }

  @override
  Future<List<ActividadJuego>> getActividad() async => [];

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

Future<CatalogViewModel> _start(
  WidgetTester tester,
  _Repository repo,
  Widget screen, {
  bool dark = true,
}) async {
  tester.view.physicalSize = const Size(430, 932);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.resetPhysicalSize);
  addTearDown(tester.view.resetDevicePixelRatio);
  final catalog = CatalogViewModel(repo);
  final sessions = SessionViewModel(repo, RegistrarSesionUseCase(repo));
  final actividad = ActividadViewModel(repo);
  final settings = SettingsViewModel(repo)..toggleTheme(dark);
  final auth = AuthViewModel(repo);
  await catalog.cargarMaestros();
  addTearDown(catalog.dispose);
  addTearDown(sessions.dispose);
  addTearDown(settings.dispose);
  addTearDown(auth.dispose);
  addTearDown(actividad.dispose);
  await tester.pumpWidget(
    MultiProvider(
      providers: [
        ChangeNotifierProvider.value(value: catalog),
        ChangeNotifierProvider.value(value: sessions),
        ChangeNotifierProvider.value(value: settings),
        ChangeNotifierProvider.value(value: auth),
        ChangeNotifierProvider.value(value: actividad),
      ],
      child: MaterialApp(
        theme: ThemeData(brightness: dark ? Brightness.dark : Brightness.light),
        home: RepaintBoundary(key: _previewKey, child: screen),
      ),
    ),
  );
  await tester.pumpAndSettle();
  return catalog;
}

Future<void> _pull(WidgetTester tester) async {
  final scroll = find
      .descendant(
        of: find.byType(AppRefresh),
        matching: find.byType(Scrollable),
      )
      .first;
  await tester.drag(scroll, const Offset(0, 400));
  await tester.pump();
  await tester.pump(const Duration(milliseconds: 300));
}

void main() {
  setUpAll(loadTestFonts);
  final screens = <String, Widget>{
    'Biblioteca': const CatalogScreen(),
    'Explorar': const AddGameCatalogScreen(),
    'Sesiones': const SessionsScreen(
      filtroVideojuegoId: 7,
      videojuegoTitulo: 'Juego',
    ),
    'Configuración': const SettingsScreen(),
    'Perfil': const UserProfileScreen(),
  };
  for (final entry in screens.entries) {
    testWidgets(
      '${entry.key}: arrastrar consulta el servidor y mantiene el indicador hasta terminar',
      (tester) async {
        final repo = _Repository();
        await _start(tester, repo, entry.value);
        final before =
            repo.gamesReads +
            repo.platformReads +
            repo.sessionReads +
            repo.profileReads +
            repo.offsets.length;
        repo.pending = Completer<void>();
        repo.title = 'Título actualizado';
        await _pull(tester);
        expect(
          repo.gamesReads +
              repo.platformReads +
              repo.sessionReads +
              repo.profileReads +
              repo.offsets.length,
          greaterThan(before),
        );
        expect(
          tester
              .widget<RefreshProgressIndicator>(
                find.byType(RefreshProgressIndicator),
              )
              .value,
          isNull,
        );
        await _capture(tester, entry.key);
        repo.pending!.complete();
        await tester.pumpAndSettle();
        if (entry.key == 'Perfil') {
          expect(find.text('Usuario actualizado'), findsOneWidget);
        } else if (entry.key == 'Configuración') {
          expect(find.text('Usuario actualizado'), findsOneWidget);
          expect(
            find.textContaining('Fabricante: Título actualizado'),
            findsOneWidget,
          );
        } else {
          expect(find.textContaining('Título actualizado'), findsWidgets);
        }
        expect(tester.takeException(), isNull);
      },
    );
  }

  for (final entry in screens.entries.take(3)) {
    testWidgets('${entry.key}: se puede actualizar una lista vacía', (
      tester,
    ) async {
      final repo = _Repository()..empty = true;
      await _start(tester, repo, entry.value);
      repo.empty = false;
      repo.title = 'Registro nuevo';
      await _pull(tester);
      await tester.pumpAndSettle();
      expect(find.textContaining('Registro nuevo'), findsWidgets);
      expect(tester.takeException(), isNull);
    });
  }

  testWidgets(
    'sin internet conserva colección, búsqueda y filtro; muestra error y permite reintentar',
    (tester) async {
      final repo = _Repository();
      final catalog = await _start(
        tester,
        repo,
        const CatalogScreen(),
        dark: false,
      );
      await tester.tap(find.byTooltip('Buscar en mi colección'));
      await tester.pumpAndSettle();
      await tester.enterText(
        find.byKey(const ValueKey('collection-search')),
        'original',
      );
      catalog.cambiarFiltro('Pendiente');
      await tester.pumpAndSettle();
      repo.fail = true;
      await _pull(tester);
      await tester.pumpAndSettle();
      expect(find.text('Título original'), findsOneWidget);
      expect(find.byType(SnackBar), findsOneWidget);
      expect(catalog.filtroEstado, 'Pendiente');
      expect(
        tester
            .widget<TextField>(find.byKey(const ValueKey('collection-search')))
            .controller!
            .text,
        'original',
      );
      repo.fail = false;
      repo.title = 'Título original actualizado';
      await _pull(tester);
      await tester.pumpAndSettle();
      expect(find.text('Título original actualizado'), findsOneWidget);
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets(
    'Explorar reinicia la paginación al actualizar sin duplicar juegos',
    (tester) async {
      final repo = _Repository();
      final catalog = await _start(tester, repo, const AddGameCatalogScreen());
      await catalog.cargarMasCatalogo();
      await tester.pumpAndSettle();
      expect(catalog.catalogoGlobal, hasLength(2));
      repo.title = 'Catálogo actualizado';
      await _pull(tester);
      await tester.pumpAndSettle();
      expect(repo.offsets, [0, 1, 0]);
      expect(catalog.catalogoGlobal.single.titulo, 'Catálogo actualizado 0');
      expect(catalog.hasMoreCatalogo, isTrue);
      expect(tester.takeException(), isNull);
    },
  );
}
