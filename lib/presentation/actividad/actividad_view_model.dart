import 'dart:async';

import 'package:flutter/foundation.dart';

import '../../core/errors/error_messages.dart';
import '../../domain/models/game_models.dart';
import '../../domain/repositories/game_repository.dart';

class ActividadViewModel extends ChangeNotifier {
  ActividadViewModel(this._repository);

  final GameRepository _repository;
  Future<bool>? _request;
  int _generation = 0;
  List<ActividadJuego>? _sesiones;
  String? _error;

  List<ActividadJuego>? get sesiones => _sesiones;
  String? get error => _error;

  Future<bool> cargar({bool actualizar = false}) {
    if (_request != null) return _request!;
    if (_sesiones != null && !actualizar) return Future.value(true);
    final generation = _generation;
    return _request = _cargar(generation).whenComplete(() {
      if (_generation == generation) _request = null;
    });
  }

  Future<bool> _cargar(int generation) async {
    _error = null;
    notifyListeners();
    try {
      final sesiones = await _repository.getActividad();
      if (generation != _generation) return false;
      _sesiones = List.unmodifiable(sesiones);
      return true;
    } catch (error) {
      if (generation != _generation) return false;
      _error = userMessage(error, fallback: 'No pudimos cargar tu actividad.');
      return false;
    } finally {
      if (generation == _generation) notifyListeners();
    }
  }

  void recargarTrasCambio() {
    _generation++;
    _request = null;
    unawaited(cargar(actualizar: true));
  }

  void reset() {
    _generation++;
    _request = null;
    _sesiones = null;
    _error = null;
    notifyListeners();
  }

  @override
  void dispose() {
    _generation++;
    super.dispose();
  }
}
