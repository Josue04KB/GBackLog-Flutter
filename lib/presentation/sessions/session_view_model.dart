import 'package:flutter/foundation.dart';

import '../../core/errors/error_messages.dart';
import '../../domain/models/game_models.dart';
import '../../domain/repositories/game_repository.dart';
import '../../domain/use_cases/registrar_sesion_use_case.dart';
import '../../domain/use_cases/actualizar_sesion_use_case.dart';
import '../widgets/ui_state.dart';

class SessionViewModel extends ChangeNotifier {
  final GameRepository _repository;
  final RegistrarSesionUseCase _registrarSesionUseCase;
  SessionViewModel(
    this._repository,
    this._registrarSesionUseCase, {
    this.onSessionChanged,
  });

  final VoidCallback? onSessionChanged;

  ViewState _state = ViewState.loading;
  String? _errorMessage;
  bool _isSubmitting = false;
  List<SesionJuego> _sesiones = const [];
  int _totalMinutos = 0;
  int? _activeGameId;
  int _epoch = 0;
  int _viewGeneration = 0;
  int _loadGeneration = 0;
  Future<void>? _loadRequest;

  ViewState get state => _state;
  String? get errorMessage => _errorMessage;
  bool get isSubmitting => _isSubmitting;
  List<SesionJuego> get sesiones => _sesiones;
  int get totalMinutos => _totalMinutos;

  void _setSesiones(List<SesionJuego> sesiones) {
    final ordenadas = [...sesiones]
      ..sort((a, b) {
        final fecha = b.fecha.compareTo(a.fecha);
        return fecha != 0 ? fecha : b.id.compareTo(a.id);
      });
    _sesiones = List.unmodifiable(ordenadas);
    _totalMinutos = sesiones.fold(
      0,
      (total, sesion) => total + sesion.minutosJugados,
    );
    _state = sesiones.isEmpty ? ViewState.empty : ViewState.success;
  }

  Future<void> cargarSesiones({int? videojuegoId}) {
    if (_loadRequest != null && videojuegoId == _activeGameId) {
      return _loadRequest!;
    }
    if (videojuegoId != _activeGameId) {
      _viewGeneration++;
      _setSesiones([]);
      _state = ViewState.loading;
    }
    _activeGameId = videojuegoId;
    final request = _cargarSesiones(videojuegoId);
    _loadRequest = request;
    return request.whenComplete(() {
      if (identical(_loadRequest, request)) _loadRequest = null;
    });
  }

  Future<void> _cargarSesiones(int? videojuegoId) async {
    final epoch = _epoch;
    final generation = ++_loadGeneration;
    final keepContent =
        _state == ViewState.success || _state == ViewState.empty;
    if (!keepContent) _state = ViewState.loading;
    _errorMessage = null;
    notifyListeners();
    try {
      final sesiones = await _repository.getSesiones(
        videojuegoId: videojuegoId,
      );
      if (epoch != _epoch || generation != _loadGeneration) return;
      _setSesiones(sesiones);
    } catch (error) {
      if (epoch != _epoch || generation != _loadGeneration) return;
      _errorMessage = userMessage(
        error,
        fallback: 'No pudimos cargar las sesiones. Inténtalo de nuevo.',
      );
      if (!keepContent) _state = ViewState.error;
    }
    notifyListeners();
  }

  Future<bool> registrarNuevaSesion({
    required int? videojuegoId,
    required int? plataformaId,
    required int minutosJugados,
    required String notas,
    int? filtroVideojuegoIdActual,
  }) => _modificarSesion(() async {
    final creada = await _registrarSesionUseCase.execute(
      videojuegoId: videojuegoId,
      plataformaId: plataformaId,
      minutosJugados: minutosJugados,
      notas: notas,
    );
    if (_activeGameId != null && creada.videojuegoId != _activeGameId) {
      return _sesiones;
    }
    return [creada, ..._sesiones.where((s) => s.id != creada.id)];
  }, fallback: 'No pudimos guardar la sesión. Inténtalo de nuevo.');

  Future<bool> editarSesion({
    required int id,
    required int? plataformaId,
    required int minutosJugados,
    required String notas,
  }) => _modificarSesion(() async {
    final updated = await ActualizarSesionUseCase(_repository).execute(
      id: id,
      plataformaId: plataformaId,
      minutosJugados: minutosJugados,
      notas: notas,
    );
    return _sesiones.map((s) => s.id == id ? updated : s).toList();
  });

  Future<bool> eliminarSesion(int id) => _modificarSesion(() async {
    await _repository.eliminarSesion(id);
    return _sesiones.where((s) => s.id != id).toList();
  });

  Future<bool> _modificarSesion(
    Future<List<SesionJuego>> Function() operation, {
    String fallback =
        'No pudimos guardar los cambios de la sesión. Inténtalo de nuevo.',
  }) async {
    if (_isSubmitting) return false;
    final epoch = _epoch;
    final view = _viewGeneration;
    _isSubmitting = true;
    _errorMessage = null;
    notifyListeners();
    try {
      await _loadRequest;
      if (epoch != _epoch || view != _viewGeneration) return false;
      final sesiones = await operation();
      if (epoch != _epoch) return false;
      if (view == _viewGeneration) {
        // Una respuesta de lectura anterior no puede deshacer este cambio.
        _loadGeneration++;
        _setSesiones(sesiones);
      }
      onSessionChanged?.call();
      return true;
    } catch (error) {
      if (epoch == _epoch && view == _viewGeneration) {
        _errorMessage = userMessage(error, fallback: fallback);
      }
      return false;
    } finally {
      if (epoch == _epoch) {
        _isSubmitting = false;
        notifyListeners();
      }
    }
  }

  void reset() {
    _epoch++;
    _viewGeneration++;
    _loadGeneration++;
    _loadRequest = null;
    _activeGameId = null;
    _setSesiones([]);
    _state = ViewState.loading;
    _errorMessage = null;
    _isSubmitting = false;
    notifyListeners();
  }

  @override
  void dispose() {
    _epoch++;
    super.dispose();
  }
}
