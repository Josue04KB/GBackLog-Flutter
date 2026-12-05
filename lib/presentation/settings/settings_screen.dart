import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:provider/provider.dart';

import '../../core/errors/app_exception.dart';
import '../../domain/models/game_models.dart';
import '../auth/auth_view_model.dart';
import '../catalog/catalog_view_model.dart';
import '../widgets/app_network_image.dart';
import '../widgets/app_refresh.dart';
import '../widgets/ui_state.dart';
import 'platform_form_sheet.dart';
import 'settings_view_model.dart';

class SettingsScreen extends StatefulWidget {
  const SettingsScreen({super.key});

  @override
  State<SettingsScreen> createState() => _SettingsScreenState();
}

class _SettingsScreenState extends State<SettingsScreen> {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      final catalogo = context.read<CatalogViewModel>();
      if (catalogo.state == ViewState.loading ||
          catalogo.state == ViewState.error) {
        catalogo.cargarMaestros();
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    final settings = context.watch<SettingsViewModel>();
    final catalogo = context.watch<CatalogViewModel>();
    final dark = settings.isDarkMode;
    final brightness = dark ? Brightness.dark : Brightness.light;
    final theme = ThemeData(
      colorScheme: ColorScheme.fromSeed(
        seedColor: const Color(0xFF7C5CFF),
        brightness: brightness,
      ),
      brightness: brightness,
      useMaterial3: true,
    );
    final colors = theme.colorScheme;
    final plataformas = catalogo.plataformas;

    void agregar() => _mostrarFormularioPlataforma(context, dark);

    return Theme(
      data: theme,
      child: Scaffold(
        backgroundColor: dark
            ? const Color(0xFF0D0C14)
            : const Color(0xFFF5F3FA),
        appBar: AppBar(
          automaticallyImplyLeading: false,
          backgroundColor: dark ? const Color(0xFF171622) : Colors.white,
          title: Text(
            'Configuración',
            style: theme.textTheme.titleLarge?.copyWith(
              fontWeight: FontWeight.w800,
            ),
          ),
        ),
        body: AppRefresh(
          onRefresh: () async {
            if (settings.isLoading) return;
            try {
              final results = await Future.wait<Object?>([
                catalogo.cargarMaestros(),
                settings.refrescarPerfil(),
              ]);
              if (results.first == false && catalogo.errorMessage != null) {
                throw AppException(catalogo.errorMessage!);
              }
            } finally {
              if (mounted) {
                this.context.read<AuthViewModel>().notifyProfileChanged();
              }
            }
          },
          child: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 600),
              child: ListView(
                physics: AppRefresh.physics,
                padding: const EdgeInsets.fromLTRB(16, 15, 16, 24),
                children: [
                  const _SectionTitle('Perfil de Usuario'),
                  _ProfileCard(
                    username: settings.username ?? 'Usuario activo',
                    email: settings.userEmail,
                    avatar: settings.userAvatarUrl,
                    onTap: () => context.push('/perfil'),
                  ),
                  const SizedBox(height: 20),
                  const _SectionTitle('Apariencia'),
                  _SettingsPanel(
                    child: SwitchListTile(
                      contentPadding: const EdgeInsets.symmetric(
                        horizontal: 14,
                        vertical: 4,
                      ),
                      secondary: _SettingsIcon(
                        icon: dark
                            ? Icons.dark_mode_outlined
                            : Icons.light_mode_outlined,
                      ),
                      title: const Text(
                        'Tema de la aplicación',
                        style: TextStyle(fontWeight: FontWeight.w700),
                      ),
                      subtitle: Text(
                        dark ? 'Tema oscuro activado' : 'Tema claro activado',
                      ),
                      value: dark,
                      onChanged: settings.toggleTheme,
                    ),
                  ),
                  const SizedBox(height: 17),
                  Row(
                    children: [
                      const Expanded(
                        child: _SectionTitle('Plataformas', bottom: 0),
                      ),
                      const SizedBox(width: 8),
                      FilledButton.tonalIcon(
                        onPressed: settings.isLoading ? null : agregar,
                        icon: const Icon(Icons.add_rounded, size: 20),
                        label: const Text('Agregar'),
                      ),
                    ],
                  ),
                  const SizedBox(height: 8),
                  _SettingsPanel(
                    child: switch ((plataformas.isEmpty, catalogo.state)) {
                      (true, ViewState.loading) => const Padding(
                        padding: EdgeInsets.all(24),
                        child: Center(child: CircularProgressIndicator()),
                      ),
                      (true, ViewState.error) => Padding(
                        padding: const EdgeInsets.all(16),
                        child: Column(
                          children: [
                            Text(
                              'No pudimos cargar las plataformas.',
                              style: TextStyle(color: colors.onSurfaceVariant),
                            ),
                            TextButton(
                              onPressed: catalogo.cargarMaestros,
                              child: const Text('Reintentar'),
                            ),
                          ],
                        ),
                      ),
                      (true, _) => Padding(
                        padding: const EdgeInsets.all(20),
                        child: Column(
                          children: [
                            const _SettingsIcon(icon: Icons.devices_outlined),
                            const SizedBox(height: 8),
                            Text(
                              'Todavía no hay plataformas.',
                              style: TextStyle(color: colors.onSurfaceVariant),
                            ),
                          ],
                        ),
                      ),
                      _ => Column(
                        children: [
                          for (final (index, platform)
                              in plataformas.indexed) ...[
                            if (index > 0)
                              const Divider(
                                height: 1,
                                indent: 14,
                                endIndent: 14,
                              ),
                            _PlatformRow(
                              key: ValueKey(platform.id),
                              platform: platform,
                              onEdit: settings.isLoading
                                  ? null
                                  : () => _mostrarFormularioPlataforma(
                                      context,
                                      dark,
                                      plataforma: platform,
                                    ),
                              onDelete: settings.isLoading
                                  ? null
                                  : () =>
                                        _mostrarDialogoConfirmarBorrarPlataforma(
                                          context,
                                          platform.id,
                                          platform.nombre,
                                          dark,
                                        ),
                            ),
                          ],
                        ],
                      ),
                    },
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  // --- DIÁLOGO DE ADVERTENCIA PARA ELIMINAR PLATAFORMA ---
  Future<void> _mostrarDialogoConfirmarBorrarPlataforma(
    BuildContext context,
    int plataformaId,
    String nombrePlataforma,
    bool isDark,
  ) async {
    final settingsVm = context.read<SettingsViewModel>();
    final catalogVm = context.read<CatalogViewModel>();

    final shouldDelete = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: isDark ? const Color(0xFF1A1826) : Colors.white,
        title: Row(
          children: [
            const Icon(
              Icons.warning_amber_rounded,
              color: Colors.redAccent,
              size: 28,
            ),
            const SizedBox(width: 10),
            Expanded(
              child: Text(
                '¿Eliminar plataforma?',
                style: TextStyle(
                  color: isDark ? Colors.white : Colors.black87,
                  fontSize: 18,
                  fontWeight: FontWeight.bold,
                ),
              ),
            ),
          ],
        ),
        content: Text(
          '¿Estás seguro de que deseas eliminar la plataforma "$nombrePlataforma"? Esta acción no se puede deshacer.',
          style: TextStyle(color: isDark ? Colors.white70 : Colors.black54),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('Cancelar'),
          ),
          ElevatedButton(
            style: ElevatedButton.styleFrom(
              backgroundColor: Colors.red.shade800,
              foregroundColor: Colors.white,
            ),
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Sí, eliminar'),
          ),
        ],
      ),
    );

    if (shouldDelete != true || !mounted) return;
    await Future<void>.delayed(kThemeAnimationDuration);
    if (!mounted) return;

    final eliminada = await settingsVm.borrarPlataforma(plataformaId);
    if (!mounted) return;

    if (eliminada) {
      catalogVm.quitarPlataforma(plataformaId);
      ScaffoldMessenger.of(this.context).showSnackBar(
        SnackBar(content: Text('Plataforma "$nombrePlataforma" eliminada')),
      );
    } else {
      ScaffoldMessenger.of(this.context).showSnackBar(
        SnackBar(
          content: Text(
            settingsVm.errorMessage ??
                'No se pudo eliminar la plataforma. Reintenta.',
          ),
        ),
      );
    }
  }

  Future<void> _mostrarFormularioPlataforma(
    BuildContext context,
    bool isDark, {
    Plataforma? plataforma,
  }) async {
    final settingsVm = context.read<SettingsViewModel>();
    final catalogVm = context.read<CatalogViewModel>();
    final saved = await showModalBottomSheet<bool>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      isDismissible: false,
      enableDrag: false,
      backgroundColor: Colors.transparent,
      constraints: const BoxConstraints(maxWidth: 560),
      builder: (_) => Theme(
        data: ThemeData(
          brightness: isDark ? Brightness.dark : Brightness.light,
          colorScheme: ColorScheme.fromSeed(
            seedColor: const Color(0xFF7C5CFF),
            brightness: isDark ? Brightness.dark : Brightness.light,
          ),
          useMaterial3: true,
        ),
        child: PlatformFormSheet(
          initial: plataforma,
          onSave: (draft) async {
            final ok = plataforma == null
                ? await settingsVm.agregarPlataforma(
                    nombre: draft.nombre,
                    fabricante: draft.fabricante,
                    formato: draft.formato,
                  )
                : await settingsVm.editarPlataforma(
                    id: plataforma.id,
                    nombre: draft.nombre,
                    fabricante: draft.fabricante,
                    formato: draft.formato,
                  );
            if (ok && mounted && settingsVm.savedPlatform != null) {
              catalogVm.aplicarPlataforma(settingsVm.savedPlatform!);
            }
            return ok
                ? null
                : settingsVm.errorMessage ??
                      'No pudimos guardar la plataforma. Inténtalo de nuevo.';
          },
        ),
      ),
    );
    if (saved != true || !mounted) return;
    ScaffoldMessenger.of(this.context).showSnackBar(
      SnackBar(
        content: Text(
          plataforma == null ? 'Plataforma creada' : 'Plataforma actualizada',
        ),
      ),
    );
  }
}

class _SectionTitle extends StatelessWidget {
  const _SectionTitle(this.title, {this.bottom = 8});

  final String title;
  final double bottom;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Padding(
      padding: EdgeInsets.only(left: 3, bottom: bottom),
      child: Semantics(
        header: true,
        child: Text(
          title,
          style: theme.textTheme.titleSmall?.copyWith(
            color: theme.colorScheme.onSurfaceVariant,
            fontWeight: FontWeight.w800,
          ),
        ),
      ),
    );
  }
}

Color _panelColor(ThemeData theme) => theme.brightness == Brightness.dark
    ? const Color(0xFF181624)
    : Colors.white;

class _SettingsPanel extends StatelessWidget {
  const _SettingsPanel({required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Material(
      color: _panelColor(theme),
      clipBehavior: Clip.antiAlias,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(18),
        side: BorderSide(color: theme.colorScheme.outlineVariant),
      ),
      child: child,
    );
  }
}

class _ProfileCard extends StatelessWidget {
  const _ProfileCard({
    required this.username,
    required this.email,
    required this.avatar,
    required this.onTap,
  });

  final String username;
  final String? email;
  final String? avatar;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final url = avatar;
    final address = email;
    final image = url != null && url.isNotEmpty
        ? resizedNetworkImage(context, url, 56)
        : null;

    return _SettingsPanel(
      child: Ink(
        decoration: BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: [
              Color.alphaBlend(
                colors.primary.withValues(alpha: 0.18),
                _panelColor(theme),
              ),
              _panelColor(theme),
            ],
          ),
        ),
        child: InkWell(
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 15, vertical: 13),
            child: Row(
              children: [
                Container(
                  padding: const EdgeInsets.all(3),
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    border: Border.all(
                      color: colors.primary.withValues(alpha: 0.55),
                    ),
                  ),
                  child: CircleAvatar(
                    radius: 25,
                    backgroundColor: colors.primaryContainer,
                    foregroundColor: colors.onPrimaryContainer,
                    foregroundImage: image,
                    onForegroundImageError: image == null ? null : (_, _) {},
                    child: const Icon(Icons.person_rounded, size: 28),
                  ),
                ),
                const SizedBox(width: 13),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        username,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: theme.textTheme.titleMedium?.copyWith(
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                      if (address != null && address.isNotEmpty) ...[
                        const SizedBox(height: 3),
                        Text(
                          address,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: theme.textTheme.bodySmall?.copyWith(
                            color: colors.onSurfaceVariant,
                          ),
                        ),
                      ],
                    ],
                  ),
                ),
                const SizedBox(width: 6),
                Icon(Icons.chevron_right_rounded, color: colors.primary),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _SettingsIcon extends StatelessWidget {
  const _SettingsIcon({required this.icon});

  final IconData icon;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    return DecoratedBox(
      decoration: BoxDecoration(
        color: colors.primaryContainer,
        borderRadius: BorderRadius.circular(12),
      ),
      child: Padding(
        padding: const EdgeInsets.all(10),
        child: Icon(icon, color: colors.onPrimaryContainer, size: 21),
      ),
    );
  }
}

class _PlatformRow extends StatelessWidget {
  const _PlatformRow({
    super.key,
    required this.platform,
    required this.onEdit,
    required this.onDelete,
  });

  final Plataforma platform;
  final VoidCallback? onEdit;
  final VoidCallback? onDelete;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    return Padding(
      padding: const EdgeInsets.fromLTRB(14, 10, 6, 10),
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  platform.nombre,
                  style: theme.textTheme.titleSmall?.copyWith(
                    fontWeight: FontWeight.w800,
                  ),
                ),
                Text(
                  'Fabricante: ${platform.fabricante}',
                  style: theme.textTheme.bodySmall?.copyWith(
                    color: colors.onSurfaceVariant,
                  ),
                ),
                if (platform.formatoDefault.isNotEmpty) ...[
                  const SizedBox(height: 5),
                  DecoratedBox(
                    decoration: BoxDecoration(
                      color: colors.surfaceContainerHighest.withValues(
                        alpha: 0.65,
                      ),
                      borderRadius: BorderRadius.circular(6),
                    ),
                    child: Padding(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 7,
                        vertical: 2,
                      ),
                      child: Text(
                        platform.formatoDefault,
                        style: theme.textTheme.labelSmall?.copyWith(
                          color: colors.onSurfaceVariant,
                        ),
                      ),
                    ),
                  ),
                ],
              ],
            ),
          ),
          const SizedBox(width: 8),
          IconButton.filledTonal(
            onPressed: onEdit,
            tooltip: 'Editar ${platform.nombre}',
            style: IconButton.styleFrom(
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(12),
              ),
            ),
            icon: const Icon(Icons.edit_outlined, size: 20),
          ),
          IconButton(
            onPressed: onDelete,
            tooltip: 'Eliminar ${platform.nombre}',
            color: colors.error,
            icon: const Icon(Icons.delete_outline, size: 21),
          ),
        ],
      ),
    );
  }
}
