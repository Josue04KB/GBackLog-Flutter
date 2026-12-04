import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:provider/provider.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import 'core/config/supabase_config.dart';
import 'core/router/app_router.dart';
import 'data/repositories/game_repository_impl.dart';
import 'data/services/supabase_remote_service.dart';
import 'domain/repositories/game_repository.dart';
import 'domain/use_cases/registrar_sesion_use_case.dart';
import 'presentation/actividad/actividad_view_model.dart';
import 'presentation/auth/auth_view_model.dart';
import 'presentation/catalog/catalog_view_model.dart';
import 'presentation/sessions/session_view_model.dart';
import 'presentation/settings/settings_view_model.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();

  // Inicializa Supabase (Maneja y restaura el token JWT de forma segura)
  await Supabase.initialize(
    url: SupabaseConfig.url,
    publishableKey: SupabaseConfig.anonKey,
  );

  runApp(const MyApp());
}

class MyApp extends StatelessWidget {
  const MyApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MultiProvider(
      providers: [
        // 1. Capa de Datos: Servicio Remoto y Repositorio (Contrato -> Impl)
        Provider<SupabaseRemoteService>(create: (_) => SupabaseRemoteService()),
        ProxyProvider<SupabaseRemoteService, GameRepository>(
          update: (_, service, _) => GameRepositoryImpl(service),
        ),

        // 2. Capa de Dominio: Caso de Uso
        ProxyProvider<GameRepository, RegistrarSesionUseCase>(
          update: (_, repo, _) => RegistrarSesionUseCase(repo),
        ),

        // 3. Capa de Presentación: ViewModels con ChangeNotifier
        ChangeNotifierProvider<AuthViewModel>(
          create: (ctx) => AuthViewModel(ctx.read<GameRepository>()),
        ),
        ChangeNotifierProvider<CatalogViewModel>(
          create: (ctx) => CatalogViewModel(ctx.read<GameRepository>()),
        ),
        ChangeNotifierProvider<SettingsViewModel>(
          create: (ctx) => SettingsViewModel(ctx.read<GameRepository>()),
        ),
        ChangeNotifierProvider<ActividadViewModel>(
          create: (ctx) => ActividadViewModel(ctx.read<GameRepository>()),
        ),
        ChangeNotifierProvider<SessionViewModel>(
          create: (ctx) => SessionViewModel(
            ctx.read<GameRepository>(),
            ctx.read<RegistrarSesionUseCase>(),
            onSessionChanged: ctx.read<ActividadViewModel>().recargarTrasCambio,
          ),
        ),
      ],
      child: const _AppRootView(),
    );
  }
}

class _AppRootView extends StatefulWidget {
  const _AppRootView();

  @override
  State<_AppRootView> createState() => _AppRootViewState();
}

class _AppRootViewState extends State<_AppRootView> {
  late final GoRouter _router;
  late final AuthViewModel _authVm;
  late final CatalogViewModel _catalogVm;
  late final SessionViewModel _sessionVm;
  late final ActividadViewModel _actividadVm;
  String? _userId;
  final _lightTheme = ThemeData(
    colorScheme: ColorScheme.fromSeed(seedColor: Colors.deepPurple),
    useMaterial3: true,
    brightness: Brightness.light,
  );
  final _darkTheme = ThemeData(
    colorScheme: ColorScheme.fromSeed(
      seedColor: const Color(0xFF7C5CFF),
      brightness: Brightness.dark,
    ),
    useMaterial3: true,
    brightness: Brightness.dark,
  );

  @override
  void initState() {
    super.initState();
    // Instanciamos el router UNA SOLA VEZ para que no se pierda la pila de navegación al cambiar el tema
    _authVm = context.read<AuthViewModel>();
    _catalogVm = context.read<CatalogViewModel>();
    _sessionVm = context.read<SessionViewModel>();
    _actividadVm = context.read<ActividadViewModel>();
    _userId = _authVm.userId;
    _authVm.addListener(_onAuthChanged);
    _router = AppRouter.createRouter(_authVm);
  }

  void _onAuthChanged() {
    final userId = _authVm.userId;
    if (_userId == userId) return;
    _userId = userId;
    _catalogVm.reset();
    _sessionVm.reset();
    _actividadVm.reset();
  }

  @override
  void dispose() {
    _authVm.removeListener(_onAuthChanged);
    _router.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final isDarkMode = context.select<SettingsViewModel, bool>(
      (vm) => vm.isDarkMode,
    );

    return MaterialApp.router(
      title: 'GameBacklog',
      debugShowCheckedModeBanner: false,
      themeMode: isDarkMode ? ThemeMode.dark : ThemeMode.light,
      theme: _lightTheme,
      darkTheme: _darkTheme,
      routerConfig: _router,
    );
  }
}
