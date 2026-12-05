import 'package:flutter/material.dart';

import '../widgets/app_refresh.dart';
import '../../core/errors/app_exception.dart';

import '../widgets/app_network_image.dart';

import 'package:go_router/go_router.dart';
import 'package:provider/provider.dart';

import '../../domain/models/game_models.dart';
import '../../domain/models/catalog_titles.dart';
import '../actividad/actividad_view_model.dart';
import '../actividad/continuar_jugando.dart';
import '../auth/auth_view_model.dart';
import '../sessions/session_navigation.dart';
import '../widgets/ui_state.dart';
import 'catalog_view_model.dart';

enum _OrdenColeccion {
  recientes('Añadidos recientemente'),
  ultimaSesion('Última sesión'),
  masJugados('Más jugados'),
  nombre('Nombre (A–Z)');

  const _OrdenColeccion(this.label);

  final String label;

  bool get usaActividad => this == ultimaSesion || this == masJugados;
}

class CatalogScreen extends StatefulWidget {
  const CatalogScreen({super.key});

  @override
  State<CatalogScreen> createState() => _CatalogScreenState();
}

class _CatalogScreenState extends State<CatalogScreen> {
  final _searchController = TextEditingController();
  final _scrollController = ScrollController();
  bool _searchOpen = false;
  _OrdenColeccion _orden = _OrdenColeccion.recientes;

  Future<void> _cambiarMarca(Videojuego juego) async {
    final catalogo = context.read<CatalogViewModel>();
    final ok = await catalogo.marcarJugarDespues(juego.id, !juego.jugarDespues);
    if (!mounted || ok || catalogo.errorMessage == null) return;
    ScaffoldMessenger.of(context)
        .showSnackBar(SnackBar(content: Text(catalogo.errorMessage!)));
  }

  Future<void> _cambiarOrden(_OrdenColeccion orden) async {
    if (_scrollController.hasClients) _scrollController.jumpTo(0);
    setState(() => _orden = orden);
    if (!orden.usaActividad) return;

    final actividad = context.read<ActividadViewModel>();
    if (actividad.sesiones != null) return;
    final ok = await actividad.cargar();
    if (!mounted || ok || _orden != orden || actividad.error == null) return;
    ScaffoldMessenger.of(context)
        .showSnackBar(SnackBar(content: Text(actividad.error!)));
  }

  void _ordenar(List<Videojuego> juegos) {
    if (_orden == _OrdenColeccion.recientes) return;

    final valores = <int, int>{};
    if (_orden.usaActividad) {
      final sesiones = context
          .select<ActividadViewModel, List<ActividadJuego>?>(
            (vm) => vm.sesiones,
          );
      for (final sesion in sesiones ?? const <ActividadJuego>[]) {
        final id = sesion.videojuegoId;
        if (_orden == _OrdenColeccion.masJugados) {
          valores[id] = (valores[id] ?? 0) + sesion.minutosJugados;
        } else {
          final fecha = sesion.fecha.microsecondsSinceEpoch;
          final previa = valores[id];
          if (previa == null || fecha > previa) valores[id] = fecha;
        }
      }
    }

    // Coloca la ñ después de las palabras con n y antes de la o.
    final nombres = {
      for (final juego in juegos)
        juego.id: normalizarTitulo(juego.titulo).replaceAll('ñ', 'n\uFFFF'),
    };
    juegos.sort((a, b) {
      final valorA = valores[a.id];
      final valorB = valores[b.id];
      if (valorA != null && valorB != null) {
        final porActividad = valorB.compareTo(valorA);
        if (porActividad != 0) return porActividad;
      } else if (valorA != null || valorB != null) {
        return valorA == null ? 1 : -1;
      }
      final porNombre = nombres[a.id]!.compareTo(nombres[b.id]!);
      return porNombre != 0 ? porNombre : a.id.compareTo(b.id);
    });
  }

  void _toggleSearch() {
    setState(() {
      _searchOpen = !_searchOpen;
      if (!_searchOpen) {
        _searchController.clear();
        FocusScope.of(context).unfocus();
      }
    });
  }

  @override
  void dispose() {
    _searchController.dispose();
    _scrollController.dispose();
    super.dispose();
  }

  static const List<String> _filtros = [
    'Todos',
    'En progreso',
    'Pendiente',
    'Completado',
  ];

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      context.read<CatalogViewModel>().cargarMaestros();
      context.read<ActividadViewModel>().cargar();
    });
  }

  Color _colorPorEstado(String estado) {
    switch (estado) {
      case 'Pendiente':
        return const Color(0xFFFFA726);
      case 'Completado':
        return const Color(0xFF7986CB);
      case 'En progreso':
      case 'Jugando':
        return const Color(0xFF26A69A);
      default:
        return Colors.grey;
    }
  }

  String _portadaPorDefecto(String titulo) {
    final lower = titulo.toLowerCase();
    if (lower.contains('elden')) {
      return 'https://image.api.playstation.com/vulcan/ap/rnd/202110/2000/phvVT0qZfcRms5qDAk0SI3CM.png';
    } else if (lower.contains('cyberpunk')) {
      return 'https://cdn.cloudflare.steamstatic.com/steam/apps/1091500/library_600x900_2x.jpg';
    } else if (lower.contains('zelda')) {
      return 'https://assets.nintendo.com/image/upload/c_fill,w_1200/q_auto:best/f_auto/dpr_2.0/ncom/software/switch/70010000063714/276a412988e07c4d55a2996c6d38abb408b464413b2dfeb44d2aa460b9f622e1';
    } else if (lower.contains('pokémon') || lower.contains('pokemon')) {
      return 'https://assets.nintendo.com/image/upload/c_fill,w_1200/q_auto:best/f_auto/dpr_2.0/ncom/software/switch/70010000039955/f7abdc63003702446f4f2ef917a1f732d63c20b706d86e51c6c656c3b6593334';
    }
    return 'https://images.unsplash.com/photo-1550745165-9bc0b252726f?w=600&q=80';
  }

  @override
  Widget build(BuildContext context) {
    final catalogVm = context.watch<CatalogViewModel>();
    final authVm = context.watch<AuthViewModel>();
    final avatarUrl = authVm.userAvatarUrl;
    final isDark = Theme.of(context).brightness == Brightness.dark;

    final bgColor = isDark ? const Color(0xFF0D0C14) : Colors.grey.shade100;
    final textColor = isDark ? Colors.white : Colors.black87;
    final subtextColor = isDark
        ? const Color(0xFF9E9EAB)
        : Colors.grey.shade600;
    final totalJuegos = catalogVm.videojuegos.length;
    final viendoJugarDespues =
        catalogVm.filtroEstado == CatalogViewModel.filtroJugarDespues;

    return Scaffold(
      backgroundColor: bgColor,
      body: SafeArea(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // --- Encabezado: Avatar + Mi Colección + búsqueda ---
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 16, 12, 4),
              child: Row(
                children: [
                  GestureDetector(
                    onTap: () async {
                      await context.push('/perfil');
                      if (context.mounted) authVm.notifyProfileChanged();
                    },
                    child: CircleAvatar(
                      radius: 18,
                      backgroundColor: const Color(0xFF7C5CFF),
                      backgroundImage:
                          (avatarUrl != null && avatarUrl.isNotEmpty)
                          ? resizedNetworkImage(context, avatarUrl, 40)
                          : null,
                      child: (avatarUrl == null || avatarUrl.isEmpty)
                          ? const Icon(
                              Icons.person,
                              size: 20,
                              color: Colors.white,
                            )
                          : null,
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Text(
                      'Mi Colección',
                      style: TextStyle(
                        color: textColor,
                        fontSize: 24,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                  ),
                  IconButton(
                    tooltip: _searchOpen
                        ? 'Cerrar búsqueda'
                        : 'Buscar en mi colección',
                    icon: Icon(
                      _searchOpen ? Icons.close_rounded : Icons.search_rounded,
                      color: textColor,
                      size: 26,
                    ),
                    onPressed: _toggleSearch,
                  ),
                  PopupMenuButton<_OrdenColeccion>(
                    tooltip: 'Ordenar colección',
                    initialValue: _orden,
                    onSelected: _cambiarOrden,
                    icon: Icon(
                      Icons.sort_rounded,
                      size: 26,
                      color: _orden == _OrdenColeccion.recientes
                          ? textColor
                          : Theme.of(context).colorScheme.primary,
                    ),
                    itemBuilder: (context) => [
                      for (final orden in _OrdenColeccion.values)
                        CheckedPopupMenuItem(
                          value: orden,
                          checked: orden == _orden,
                          child: Text(orden.label),
                        ),
                    ],
                  ),
                ],
              ),
            ),

            // --- Subtítulo ---
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 20),
              child: Row(
                children: [
                  Expanded(
                    child: Text(
                      '$totalJuegos juegos en tu colección',
                      style: TextStyle(color: subtextColor, fontSize: 15),
                    ),
                  ),
                  const SizedBox(width: 8),
                  IconButton(
                    tooltip: CatalogViewModel.filtroJugarDespues,
                    isSelected: viendoJugarDespues,
                    icon: Icon(Icons.bookmark_border_rounded, color: textColor),
                    selectedIcon: Icon(
                      Icons.bookmark_rounded,
                      color: Theme.of(context).colorScheme.primary,
                    ),
                    onPressed: () {
                      if (_scrollController.hasClients) {
                        _scrollController.jumpTo(0);
                      }
                      catalogVm.cambiarFiltro(
                        viendoJugarDespues
                            ? 'Todos'
                            : CatalogViewModel.filtroJugarDespues,
                      );
                    },
                  ),
                ],
              ),
            ),
            const SizedBox(height: 16),

            if (_searchOpen)
              Padding(
                padding: const EdgeInsets.fromLTRB(20, 0, 20, 16),
                child: TextField(
                  key: const ValueKey('collection-search'),
                  controller: _searchController,
                  autofocus: true,
                  onChanged: (_) => setState(() {}),
                  textInputAction: TextInputAction.search,
                  onSubmitted: (_) => FocusScope.of(context).unfocus(),
                  style: TextStyle(color: textColor),
                  decoration: InputDecoration(
                    hintText: 'Buscar en mi colección',
                    prefixIcon: const Icon(
                      Icons.search_rounded,
                      color: Color(0xFF9B83FF),
                    ),
                    suffixIcon: _searchController.text.isEmpty
                        ? null
                        : IconButton(
                            tooltip: 'Limpiar búsqueda',
                            icon: const Icon(Icons.clear_rounded),
                            onPressed: () => setState(_searchController.clear),
                          ),
                    filled: true,
                    fillColor: isDark ? const Color(0xFF1A1826) : Colors.white,
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(16),
                    ),
                    enabledBorder: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(16),
                      borderSide: BorderSide(
                        color: isDark
                            ? const Color(0xFF343246)
                            : const Color(0xFFE0DAEF),
                      ),
                    ),
                    focusedBorder: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(16),
                      borderSide: const BorderSide(
                        color: Color(0xFF7C5CFF),
                        width: 2,
                      ),
                    ),
                  ),
                ),
              ),

            // --- Filtros ---
            SizedBox(
              height: 40,
              child: ListView.separated(
                padding: const EdgeInsets.symmetric(horizontal: 20),
                scrollDirection: Axis.horizontal,
                itemCount: _filtros.length,
                separatorBuilder: (_, _) => const SizedBox(width: 10),
                itemBuilder: (context, index) {
                  final filtro = _filtros[index];
                  final seleccionado = catalogVm.filtroEstado == filtro;
                  return GestureDetector(
                    onTap: () => catalogVm.cambiarFiltro(filtro),
                    child: Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 20,
                        vertical: 8,
                      ),
                      decoration: BoxDecoration(
                        color: seleccionado
                            ? const Color(0xFF7C5CFF)
                            : (isDark ? const Color(0xFF171622) : Colors.white),
                        borderRadius: BorderRadius.circular(24),
                        border: Border.all(
                          color: seleccionado
                              ? const Color(0xFF7C5CFF)
                              : (isDark
                                    ? const Color(0xFF343246)
                                    : Colors.grey.shade300),
                        ),
                      ),
                      alignment: Alignment.center,
                      child: Text(
                        filtro,
                        style: TextStyle(
                          color: seleccionado
                              ? Colors.white
                              : (isDark
                                    ? const Color(0xFFB0B0C0)
                                    : Colors.black54),
                          fontWeight: seleccionado
                              ? FontWeight.bold
                              : FontWeight.w500,
                          fontSize: 14,
                        ),
                      ),
                    ),
                  );
                },
              ),
            ),
            const SizedBox(height: 16),

            // --- Grid de juegos ---
            Expanded(
              child: AppRefresh(
                onRefresh: () async {
                  final actividad = context.read<ActividadViewModel>();
                  final results = await Future.wait([
                    catalogVm.cargarMaestros(),
                    actividad.cargar(actualizar: true),
                  ]);
                  final error = !results.first
                      ? catalogVm.errorMessage
                      : !results.last
                      ? actividad.error
                      : null;
                  if (error != null) throw AppException(error);
                },
                child: _buildBody(catalogVm, isDark, textColor),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildBody(CatalogViewModel vm, bool isDark, Color textColor) {
    final viendoJugarDespues =
        vm.filtroEstado == CatalogViewModel.filtroJugarDespues;
    switch (vm.state) {
      case ViewState.loading:
        return RefreshPlaceholder(
          child: const Center(
            child: CircularProgressIndicator(color: Color(0xFF7C5CFF)),
          ),
        );

      case ViewState.error:
        return RefreshPlaceholder(
          child: Center(
            child: Padding(
              padding: const EdgeInsets.all(24),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  const Icon(Icons.wifi_off, size: 64, color: Colors.redAccent),
                  const SizedBox(height: 16),
                  Text(
                    'No pudimos cargar tu colección',
                    style: TextStyle(
                      color: textColor,
                      fontSize: 18,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                  const SizedBox(height: 8),
                  Text(
                    vm.errorMessage ?? 'Verifica tu conexión a internet.',
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      color: isDark ? Colors.white60 : Colors.black54,
                    ),
                  ),
                  const SizedBox(height: 20),
                  ElevatedButton.icon(
                    style: ElevatedButton.styleFrom(
                      backgroundColor: const Color(0xFF7C5CFF),
                      foregroundColor: Colors.white,
                    ),
                    onPressed: () => vm.cargarMaestros(),
                    icon: const Icon(Icons.refresh),
                    label: const Text('Reintentar'),
                  ),
                ],
              ),
            ),
          ),
        );

      case ViewState.empty:
        if (viendoJugarDespues) return _listaJugarDespuesVacia();
        return RefreshPlaceholder(
          child: Center(
            child: Text(
              'No hay juegos en tu colección.',
              style: TextStyle(
                color: isDark ? Colors.white60 : Colors.black54,
                fontSize: 16,
              ),
            ),
          ),
        );

      case ViewState.success:
        final query = normalizarTitulo(_searchController.text);
        final lista = vm.videojuegosFiltrados
            .where((juego) => normalizarTitulo(juego.titulo).contains(query))
            .toList();
        if (lista.isEmpty) {
          if (viendoJugarDespues && query.isEmpty) {
            return _listaJugarDespuesVacia();
          }
          return RefreshPlaceholder(
            child: Center(
              child: Text(
                query.isEmpty
                    ? 'No hay juegos en este estado.'
                    : 'No hay juegos que coincidan con tu búsqueda y filtro.',
                textAlign: TextAlign.center,
                style: TextStyle(
                  color: isDark ? Colors.white54 : Colors.black54,
                  fontSize: 15,
                ),
              ),
            ),
          );
        }

        _ordenar(lista);
        return LayoutBuilder(
          builder: (context, constraints) {
            final crossAxisCount = constraints.maxWidth > 700 ? 4 : 2;
            return CustomScrollView(
              controller: _scrollController,
              physics: AppRefresh.physics,
              slivers: [
                if (!_searchOpen && vm.filtroEstado == 'Todos')
                  SliverToBoxAdapter(
                    child: ContinuarJugando(juegos: vm.videojuegos),
                  ),
                SliverPadding(
                  padding: const EdgeInsets.fromLTRB(16, 4, 16, 20),
                  sliver: SliverGrid.builder(
                    gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
                      crossAxisCount: crossAxisCount,
                      crossAxisSpacing: 14,
                      mainAxisSpacing: 14,
                      childAspectRatio: 0.78,
                    ),
                    itemCount: lista.length,
                    itemBuilder: (_, index) =>
                        _buildGameCard(lista[index], isDark, vm.guardandoJuego),
                  ),
                ),
              ],
            );
          },
        );
    }
  }

  Widget _listaJugarDespuesVacia() {
    final theme = Theme.of(context);
    return RefreshPlaceholder(
      child: Center(
        child: Padding(
          padding: const EdgeInsets.all(20),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(
                Icons.bookmark_border_rounded,
                size: 36,
                color: theme.colorScheme.primary,
              ),
              const SizedBox(height: 10),
              Text('Tu lista está vacía', style: theme.textTheme.titleMedium),
              const SizedBox(height: 6),
              const Text(
                'Marca un juego pendiente con el ícono de marcador para verlo aquí.',
                textAlign: TextAlign.center,
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildGameCard(Videojuego juego, bool isDark, bool guardandoJuego) {
    final imageUrl = (juego.imagenUrl != null && juego.imagenUrl!.isNotEmpty)
        ? juego.imagenUrl!
        : _portadaPorDefecto(juego.titulo);
    final statusColor = _colorPorEstado(juego.estado);
    final pendiente = juego.estado == 'Pendiente';

    return GestureDetector(
      onTap: () => abrirSesiones(context, juego),
      child: Container(
        decoration: BoxDecoration(
          color: isDark ? const Color(0xFF181624) : Colors.white,
          borderRadius: BorderRadius.circular(18),
          boxShadow: isDark
              ? []
              : [
                  const BoxShadow(
                    color: Colors.black12,
                    blurRadius: 4,
                    offset: Offset(0, 2),
                  ),
                ],
        ),
        padding: const EdgeInsets.all(10),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Expanded(
              child: Stack(
                fit: StackFit.expand,
                children: [
                  ClipRRect(
                    borderRadius: BorderRadius.circular(12),
                    child: AppNetworkImage(
                      imageUrl,
                      fit: BoxFit.cover,
                      errorBuilder: (_, _, _) => Container(
                        color: isDark
                            ? const Color(0xFF282538)
                            : Colors.grey.shade200,
                        child: Icon(
                          Icons.videogame_asset,
                          color: isDark ? Colors.white38 : Colors.grey.shade500,
                          size: 42,
                        ),
                      ),
                    ),
                  ),
                  Positioned(
                    top: 8,
                    right: 8,
                    left: pendiente ? 54 : 8,
                    child: Align(
                      alignment: Alignment.topRight,
                      child: Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 10,
                          vertical: 4,
                        ),
                        decoration: BoxDecoration(
                          color: Colors.black.withValues(alpha: 0.75),
                          borderRadius: BorderRadius.circular(8),
                        ),
                        child: Text(
                          juego.plataforma,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            color: Colors.white,
                            fontSize: 11,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                      ),
                    ),
                  ),
                  if (pendiente)
                    Positioned(
                      top: 2,
                      left: 2,
                      child: IconButton.filled(
                        key: ValueKey('jugar-despues-${juego.id}'),
                        tooltip: juego.jugarDespues
                            ? 'Quitar de Jugar después'
                            : 'Marcar para jugar después',
                        style: IconButton.styleFrom(
                          backgroundColor: Colors.black.withValues(alpha: 0.78),
                          foregroundColor: juego.jugarDespues
                              ? const Color(0xFFD2C5FF)
                              : Colors.white,
                        ),
                        iconSize: 21,
                        isSelected: juego.jugarDespues,
                        icon: const Icon(Icons.bookmark_border_rounded),
                        selectedIcon: const Icon(Icons.bookmark_rounded),
                        onPressed: guardandoJuego
                            ? null
                            : () => _cambiarMarca(juego),
                      ),
                    ),
                ],
              ),
            ),
            const SizedBox(height: 10),
            Text(
              juego.titulo,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                color: isDark ? Colors.white : Colors.black87,
                fontSize: 15,
                fontWeight: FontWeight.bold,
              ),
            ),
            const SizedBox(height: 6),
            // Fila inferior solo con el estado (sin botón de papelera)
            Row(
              children: [
                Container(
                  width: 9,
                  height: 9,
                  decoration: BoxDecoration(
                    color: statusColor,
                    shape: BoxShape.circle,
                  ),
                ),
                const SizedBox(width: 6),
                Expanded(
                  child: Text(
                    juego.estado,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      color: statusColor,
                      fontSize: 13,
                      fontWeight: FontWeight.w500,
                    ),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}
