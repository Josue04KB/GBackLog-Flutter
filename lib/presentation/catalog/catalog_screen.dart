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

class CatalogScreen extends StatefulWidget {
  const CatalogScreen({super.key});

  @override
  State<CatalogScreen> createState() => _CatalogScreenState();
}

class _CatalogScreenState extends State<CatalogScreen> {
  final _searchController = TextEditingController();
  bool _searchOpen = false;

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
                ],
              ),
            ),

            // --- Subtítulo ---
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 20),
              child: Text(
                '$totalJuegos juegos en tu colección',
                style: TextStyle(color: subtextColor, fontSize: 15),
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

            // --- Filtros horizontales ---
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

        return LayoutBuilder(
          builder: (context, constraints) {
            final crossAxisCount = constraints.maxWidth > 700 ? 4 : 2;
            return CustomScrollView(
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
                        _buildGameCard(lista[index], isDark),
                  ),
                ),
              ],
            );
          },
        );
    }
  }

  Widget _buildGameCard(Videojuego juego, bool isDark) {
    final imageUrl = (juego.imagenUrl != null && juego.imagenUrl!.isNotEmpty)
        ? juego.imagenUrl!
        : _portadaPorDefecto(juego.titulo);
    final statusColor = _colorPorEstado(juego.estado);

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
                        style: const TextStyle(
                          color: Colors.white,
                          fontSize: 11,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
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
