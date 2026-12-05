import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../core/errors/app_exception.dart';
import '../../domain/models/game_models.dart';
import '../catalog/catalog_view_model.dart';
import '../sessions/session_navigation.dart';
import '../widgets/app_refresh.dart';
import '../widgets/ui_state.dart';
import 'actividad_view_model.dart';

enum _Periodo {
  semana('Esta semana'),
  mes('Este mes'),
  historial('Todo');

  const _Periodo(this.label);
  final String label;

  DateTime? inicio(DateTime hoy) => switch (this) {
    semana => DateTime(hoy.year, hoy.month, hoy.day - hoy.weekday + 1),
    mes => DateTime(hoy.year, hoy.month),
    historial => null,
  };
}

class EstadisticasScreen extends StatefulWidget {
  const EstadisticasScreen({super.key});

  @override
  State<EstadisticasScreen> createState() => _EstadisticasScreenState();
}

class _EstadisticasScreenState extends State<EstadisticasScreen> {
  _Periodo _periodo = _Periodo.semana;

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
      context.read<ActividadViewModel>().cargar();
    });
  }

  Future<void> _actualizar() async {
    final catalogo = context.read<CatalogViewModel>();
    final actividad = context.read<ActividadViewModel>();
    final results = await Future.wait([
      catalogo.cargarMaestros(),
      actividad.cargar(actualizar: true),
    ]);
    final error = !results.first
        ? catalogo.errorMessage
        : !results.last
        ? actividad.error
        : null;
    if (error != null) throw AppException(error);
  }

  @override
  Widget build(BuildContext context) {
    final catalogo = context.watch<CatalogViewModel>();
    final actividad = context.watch<ActividadViewModel>();
    final colors = Theme.of(context).colorScheme;
    final dark = Theme.of(context).brightness == Brightness.dark;

    return Scaffold(
      backgroundColor: dark ? const Color(0xFF0D0C14) : Colors.grey.shade100,
      appBar: AppBar(
        automaticallyImplyLeading: false,
        backgroundColor: dark ? const Color(0xFF171622) : Colors.white,
        title: const Text('Estadísticas'),
      ),
      body: AppRefresh(
        onRefresh: _actualizar,
        child: _contenido(catalogo, actividad, colors),
      ),
    );
  }

  Widget _contenido(
    CatalogViewModel catalogo,
    ActividadViewModel actividad,
    ColorScheme colors,
  ) {
    final historial = actividad.sesiones;
    if (catalogo.state == ViewState.error ||
        historial == null && actividad.error != null) {
      return RefreshPlaceholder(
        child: Center(
          child: Padding(
            padding: const EdgeInsets.all(24),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(Icons.cloud_off_outlined, size: 40, color: colors.primary),
                const SizedBox(height: 12),
                Text(
                  catalogo.errorMessage ?? actividad.error!,
                  textAlign: TextAlign.center,
                ),
                const SizedBox(height: 12),
                FilledButton.tonalIcon(
                  onPressed: () {
                    catalogo.cargarMaestros();
                    actividad.cargar(actualizar: true);
                  },
                  icon: const Icon(Icons.refresh),
                  label: const Text('Reintentar'),
                ),
              ],
            ),
          ),
        ),
      );
    }
    if (historial == null || catalogo.state == ViewState.loading) {
      return const RefreshPlaceholder(
        child: Center(child: CircularProgressIndicator()),
      );
    }

    final juegos = {for (final juego in catalogo.videojuegos) juego.id: juego};
    final hoy = DateTime.now();
    final inicio = _periodo.inicio(hoy);
    final semana = _periodo == _Periodo.semana;
    final finSemana = semana
        ? DateTime(inicio!.year, inicio.month, inicio.day + 7)
        : null;
    final dias = semana ? List.generate(7, (_) => <int, int>{}) : null;
    final minutosPorJuego = <int, int>{};
    var total = 0;
    var sesiones = 0;
    for (final sesion in historial) {
      final fecha = sesion.fecha.toLocal();
      if ((inicio != null && fecha.isBefore(inicio)) ||
          (finSemana != null && !fecha.isBefore(finSemana))) {
        continue;
      }
      if (!juegos.containsKey(sesion.videojuegoId)) continue;
      minutosPorJuego.update(
        sesion.videojuegoId,
        (minutos) => minutos + sesion.minutosJugados,
        ifAbsent: () => sesion.minutosJugados,
      );
      if (dias != null) {
        final dia = dias[fecha.weekday - 1];
        dia.update(
          sesion.videojuegoId,
          (minutos) => minutos + sesion.minutosJugados,
          ifAbsent: () => sesion.minutosJugados,
        );
      }
      total += sesion.minutosJugados;
      sesiones++;
    }
    final ranking = minutosPorJuego.entries.toList()
      ..sort((a, b) {
        final byTime = b.value.compareTo(a.value);
        return byTime == 0 ? a.key.compareTo(b.key) : byTime;
      });
    final completados = juegos.values
        .where((juego) => juego.estado == 'Completado')
        .length;

    return ListView(
      physics: AppRefresh.physics,
      padding: const EdgeInsets.fromLTRB(16, 18, 16, 20),
      children: [
        Wrap(
          spacing: 8,
          runSpacing: 2,
          children: [
            for (final periodo in _Periodo.values)
              ChoiceChip(
                label: Text(periodo.label),
                selected: _periodo == periodo,
                showCheckmark: false,
                onSelected: (_) => setState(() => _periodo = periodo),
              ),
          ],
        ),
        const SizedBox(height: 12),
        _Panel(
          child: Row(
            children: [
              Expanded(
                flex: 3,
                child: _Dato(
                  icon: Icons.timer_outlined,
                  label: 'Tiempo jugado',
                  value: _duracion(total),
                ),
              ),
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 12),
                child: SizedBox(
                  height: 56,
                  child: VerticalDivider(color: colors.outlineVariant),
                ),
              ),
              Expanded(
                flex: 2,
                child: _Dato(
                  icon: Icons.event_note_outlined,
                  label: 'Sesiones',
                  value: '$sesiones',
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 12),
        _Panel(
          child: Row(
            children: [
              Icon(Icons.emoji_events_outlined, color: colors.primary),
              const SizedBox(width: 10),
              const Expanded(child: Text('Completados en tu colección')),
              const SizedBox(width: 8),
              Text(
                '$completados de ${juegos.length}',
                style: const TextStyle(fontWeight: FontWeight.bold),
              ),
            ],
          ),
        ),
        const SizedBox(height: 20),
        if (dias != null) ...[
          _Panel(
            child: _ActividadSemanal(
              key: const ValueKey('actividad-semanal'),
              inicio: inicio!,
              hoy: hoy,
              dias: dias,
              juegos: juegos,
            ),
          ),
          const SizedBox(height: 20),
        ],
        Padding(
          padding: const EdgeInsets.only(left: 4, bottom: 10),
          child: Text(
            'Más jugados',
            style: Theme.of(context).textTheme.titleMedium
                ?.copyWith(fontWeight: FontWeight.w800),
          ),
        ),
        _Panel(
          child: ranking.isEmpty
              ? Text(
                  _periodo == _Periodo.historial
                      ? 'Aquí aparecerán tus juegos cuando registres una sesión.'
                      : 'Todavía no hay sesiones en este período.',
                  style: TextStyle(color: colors.onSurfaceVariant),
                )
              : Column(
                  children: [
                    for (final (index, item) in ranking.take(3).indexed) ...[
                      if (index > 0) const Divider(height: 18),
                      _RankingRow(
                        juego: juegos[item.key]!,
                        position: index + 1,
                        minutos: item.value,
                        progress: ranking.first.value > 0
                            ? item.value / ranking.first.value
                            : 0,
                      ),
                    ],
                  ],
                ),
        ),
      ],
    );
  }
}

String _duracion(int minutos) {
  if (minutos < 60) return '$minutos min';
  final resto = minutos % 60;
  return resto == 0 ? '${minutos ~/ 60} h' : '${minutos ~/ 60} h $resto min';
}

class _ActividadSemanal extends StatefulWidget {
  const _ActividadSemanal({
    super.key,
    required this.inicio,
    required this.hoy,
    required this.dias,
    required this.juegos,
  });

  final DateTime inicio;
  final DateTime hoy;
  final List<Map<int, int>> dias;
  final Map<int, Videojuego> juegos;

  @override
  State<_ActividadSemanal> createState() => _ActividadSemanalState();
}

class _ActividadSemanalState extends State<_ActividadSemanal> {
  static const _cortos = ['Lun', 'Mar', 'Mié', 'Jue', 'Vie', 'Sáb', 'Dom'];
  static const _nombres = [
    'Lunes',
    'Martes',
    'Miércoles',
    'Jueves',
    'Viernes',
    'Sábado',
    'Domingo',
  ];
  int? _seleccionado;

  @override
  void didUpdateWidget(covariant _ActividadSemanal oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (!DateUtils.isSameDay(oldWidget.inicio, widget.inicio)) {
      _seleccionado = null;
    }
  }

  DateTime _fecha(int index) {
    final inicio = widget.inicio;
    return DateTime(inicio.year, inicio.month, inicio.day + index);
  }

  String _fechaCorta(DateTime fecha) => '${fecha.day}/${fecha.month}';

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final seleccionado = _seleccionado ?? widget.hoy.weekday - 1;
    final totales = [
      for (final dia in widget.dias)
        dia.values.fold<int>(0, (total, minutos) => total + minutos),
    ];
    final maximo = totales.fold<int>(
      1,
      (mayor, minutos) => minutos > mayor ? minutos : mayor,
    );
    final jugados = widget.dias[seleccionado].entries.toList()
      ..sort((a, b) {
        final porTiempo = b.value.compareTo(a.value);
        return porTiempo == 0 ? a.key.compareTo(b.key) : porTiempo;
      });

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Semantics(
          header: true,
          child: Text(
            'Actividad semanal',
            style: theme.textTheme.titleMedium?.copyWith(
              fontWeight: FontWeight.w800,
            ),
          ),
        ),
        Text(
          '${_fechaCorta(widget.inicio)} – ${_fechaCorta(_fecha(6))}',
          style: theme.textTheme.bodySmall?.copyWith(
            color: colors.onSurfaceVariant,
          ),
        ),
        const SizedBox(height: 14),
        Row(
          children: [
            for (var i = 0; i < 7; i++)
              Expanded(
                child: Semantics(
                  button: true,
                  selected: i == seleccionado,
                  label:
                      '${_nombres[i]}, ${_fechaCorta(_fecha(i))}, ${_duracion(totales[i])}',
                  onTap: () => setState(() => _seleccionado = i),
                  excludeSemantics: true,
                  child: InkWell(
                    key: ValueKey('actividad-dia-$i'),
                    borderRadius: BorderRadius.circular(8),
                    onTap: () => setState(() => _seleccionado = i),
                    child: Padding(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 3,
                        vertical: 3,
                      ),
                      child: Column(
                        children: [
                          SizedBox(
                            height: 84,
                            child: Align(
                              alignment: Alignment.bottomCenter,
                              child: AnimatedContainer(
                                duration: const Duration(milliseconds: 160),
                                width: 22,
                                height: totales[i] == 0
                                    ? 2
                                    : (84 * totales[i] / maximo).clamp(
                                        4.0,
                                        84.0,
                                      ),
                                decoration: BoxDecoration(
                                  color: i == seleccionado
                                      ? colors.primary
                                      : colors.primaryContainer,
                                  borderRadius: BorderRadius.circular(6),
                                ),
                              ),
                            ),
                          ),
                          const SizedBox(height: 7),
                          FittedBox(
                            fit: BoxFit.scaleDown,
                            child: Text(
                              _cortos[i],
                              style: theme.textTheme.labelMedium?.copyWith(
                                color: i == seleccionado
                                    ? colors.primary
                                    : colors.onSurfaceVariant,
                                fontWeight: i == seleccionado
                                    ? FontWeight.w800
                                    : FontWeight.w500,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
          ],
        ),
        const Divider(height: 21),
        Row(
          key: const ValueKey('resumen-dia'),
          children: [
            Expanded(
              child: Text(
                '${_nombres[seleccionado]} ${_fechaCorta(_fecha(seleccionado))}',
                style: theme.textTheme.titleSmall,
              ),
            ),
            const SizedBox(width: 6),
            Text(
              _duracion(totales[seleccionado]),
              style: theme.textTheme.labelLarge?.copyWith(
                color: colors.primary,
                fontWeight: FontWeight.w800,
              ),
            ),
          ],
        ),
        if (jugados.isEmpty)
          Padding(
            padding: const EdgeInsets.only(top: 6),
            child: Text(
              'Sin sesiones registradas este día.',
              style: theme.textTheme.bodySmall?.copyWith(
                color: colors.onSurfaceVariant,
              ),
            ),
          )
        else
          for (final juego in jugados)
            InkWell(
              borderRadius: BorderRadius.circular(8),
              onTap: () => abrirSesiones(context, widget.juegos[juego.key]!),
              child: Padding(
                padding: const EdgeInsets.symmetric(vertical: 8),
                child: Row(
                  children: [
                    Expanded(child: Text(widget.juegos[juego.key]!.titulo)),
                    const SizedBox(width: 8),
                    Text(
                      _duracion(juego.value),
                      style: TextStyle(color: colors.onSurfaceVariant),
                    ),
                    const SizedBox(width: 4),
                    Icon(
                      Icons.chevron_right_rounded,
                      color: colors.onSurfaceVariant,
                      size: 17,
                    ),
                  ],
                ),
              ),
            ),
      ],
    );
  }
}

class _Panel extends StatelessWidget {
  const _Panel({required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Material(
      color: theme.brightness == Brightness.dark
          ? const Color(0xFF181624)
          : Colors.white,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(18),
        side: BorderSide(color: theme.colorScheme.outlineVariant),
      ),
      child: Padding(padding: const EdgeInsets.all(16), child: child),
    );
  }
}

class _Dato extends StatelessWidget {
  const _Dato({required this.icon, required this.label, required this.value});

  final IconData icon;
  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Icon(icon, color: theme.colorScheme.primary),
        const SizedBox(height: 8),
        Text(
          value,
          style: theme.textTheme.headlineSmall?.copyWith(
            fontWeight: FontWeight.w800,
          ),
        ),
        Text(label, style: theme.textTheme.bodySmall),
      ],
    );
  }
}

class _RankingRow extends StatelessWidget {
  const _RankingRow({
    required this.juego,
    required this.position,
    required this.minutos,
    required this.progress,
  });

  final Videojuego juego;
  final int position;
  final int minutos;
  final double progress;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    return InkWell(
      borderRadius: BorderRadius.circular(10),
      onTap: () => abrirSesiones(context, juego),
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 8),
        child: Row(
          children: [
            CircleAvatar(
              radius: 15,
              backgroundColor: colors.primaryContainer,
              foregroundColor: colors.onPrimaryContainer,
              child: Text('$position'),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    juego.titulo,
                    style: const TextStyle(fontWeight: FontWeight.bold),
                  ),
                  const SizedBox(height: 6),
                  ExcludeSemantics(
                    child: LinearProgressIndicator(
                      value: progress.clamp(0, 1).toDouble(),
                      minHeight: 4,
                      borderRadius: BorderRadius.circular(8),
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(width: 10),
            Text(
              _duracion(minutos),
              style: TextStyle(color: colors.onSurfaceVariant),
            ),
          ],
        ),
      ),
    );
  }
}
