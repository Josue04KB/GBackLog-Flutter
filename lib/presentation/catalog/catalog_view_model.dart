import 'package:flutter/foundation.dart';

import '../../core/errors/app_exception.dart';
import '../../core/errors/error_messages.dart';
import '../../domain/models/game_models.dart';
import '../../domain/repositories/game_repository.dart';
import '../widgets/ui_state.dart';

class CatalogViewModel extends ChangeNotifier {
  CatalogViewModel(this._repository);
  static const filtroJugarDespues = 'Jugar después';
  final GameRepository _repository;

  ViewState _state = ViewState.loading;
  ViewState _catalogoGlobalState = ViewState.loading;
  String? _errorMessage;
  String? _catalogoGlobalErrorMessage;
  List<Videojuego> _videojuegos = const [];
  List<Plataforma> _plataformas = const [];
  List<JuegoCatalogo> _catalogoGlobal = const [];
  String _filtroEstado = 'Todos';
  String _busquedaCatalogo = '';
  int _catalogGeneration = 0;
  Future<bool>? _maestrosRequest;
  Future<bool>? _catalogoRequest;
  Future<bool>? _catalogRefreshRequest;
  bool _hasMoreCatalogo = false;
  bool _loadingMore = false;
  bool _retryCatalogFromStart = false;
  bool _savingGame = false;
  int _epoch = 0;
  int _revision = 0;

  ViewState get state => _state;
  ViewState get catalogoGlobalState => _catalogoGlobalState;
  String? get errorMessage => _errorMessage;
  String? get catalogoGlobalErrorMessage => _catalogoGlobalErrorMessage;
  List<Videojuego> get videojuegos => _videojuegos;
  List<Plataforma> get plataformas => _plataformas;
  List<JuegoCatalogo> get catalogoGlobal => _catalogoGlobal;
  String get filtroEstado => _filtroEstado;
  bool get hasMoreCatalogo => _hasMoreCatalogo;
  bool get loadingMoreCatalogo => _loadingMore;
  String get busquedaCatalogo => _busquedaCatalogo;
  bool get guardandoJuego => _savingGame;

  List<Videojuego> get videojuegosFiltrados => switch (_filtroEstado) {
    'Todos' => _videojuegos,
    filtroJugarDespues =>
      _videojuegos
          .where((juego) => juego.estado == 'Pendiente' && juego.jugarDespues)
          .toList(),
    _ => _videojuegos.where((juego) => juego.estado == _filtroEstado).toList(),
  };

  void cambiarFiltro(String nuevoFiltro) {
    if (_filtroEstado == nuevoFiltro) return;
    _filtroEstado = nuevoFiltro;
    notifyListeners();
  }

  // Las vistas comparten una carga cuando la solicitan al mismo tiempo.
  Future<bool> cargarMaestros() {
    if (_maestrosRequest != null) return _maestrosRequest!;
    final request = _cargarMaestros();
    _maestrosRequest = request;
    return request.whenComplete(() {
      if (identical(_maestrosRequest, request)) _maestrosRequest = null;
    });
  }

  Future<bool> _cargarMaestros() async {
    final epoch = _epoch;
    final revision = _revision;
    final keepContent =
        _state == ViewState.success || _state == ViewState.empty;
    if (!keepContent) _state = ViewState.loading;
    _errorMessage = null;
    notifyListeners();
    try {
      final results = await Future.wait<Object>([
        _repository.getVideojuegos(),
        _repository.getPlataformas(),
      ]);
      if (epoch != _epoch || revision != _revision) return false;
      _videojuegos = List.unmodifiable(results[0] as List<Videojuego>);
      _plataformas = List.unmodifiable(results[1] as List<Plataforma>);
      _state = _videojuegos.isEmpty ? ViewState.empty : ViewState.success;
      notifyListeners();
      return true;
    } catch (error) {
      if (epoch != _epoch || revision != _revision) return false;
      _errorMessage = userMessage(
        error,
        fallback: 'No pudimos cargar tu colección. Inténtalo de nuevo.',
      );
      if (!keepContent) _state = ViewState.error;
      notifyListeners();
      return false;
    }
  }

  Future<bool> cargarCatalogoGlobal() => _cargarPaginaCatalogo(reset: true);

  Future<bool> buscarCatalogo(String texto) {
    final busqueda = texto.trim();
    if (busqueda == _busquedaCatalogo) {
      return _catalogoRequest ??
          Future.value(_catalogoGlobalState != ViewState.error);
    }
    _busquedaCatalogo = busqueda;
    _catalogGeneration++;
    _catalogoRequest = null;
    _catalogRefreshRequest = null;
    _catalogoGlobal = const [];
    _catalogoGlobalState = ViewState.loading;
    _hasMoreCatalogo = false;
    _loadingMore = false;
    return cargarCatalogoGlobal();
  }

  Future<bool> refrescarCatalogoGlobal() {
    if (_catalogRefreshRequest != null) return _catalogRefreshRequest!;
    final generation = _catalogGeneration;
    final request = () async {
      // Si se estaba descargando otra página, terminarla antes de volver al inicio.
      await _catalogoRequest;
      if (generation != _catalogGeneration) return false;
      return cargarCatalogoGlobal();
    }();
    _catalogRefreshRequest = request;
    return request.whenComplete(() {
      if (identical(_catalogRefreshRequest, request)) {
        _catalogRefreshRequest = null;
      }
    });
  }

  Future<bool> cargarMasCatalogo() {
    if (_catalogRefreshRequest != null) return _catalogRefreshRequest!;
    if (!_hasMoreCatalogo) return Future.value(false);
    return _cargarPaginaCatalogo(reset: false);
  }

  Future<bool> reintentarCatalogo() =>
      _retryCatalogFromStart ? refrescarCatalogoGlobal() : cargarMasCatalogo();

  Future<bool> _cargarPaginaCatalogo({required bool reset}) {
    if (_catalogoRequest != null) return _catalogoRequest!;
    final request = _obtenerPaginaCatalogo(reset: reset);
    _catalogoRequest = request;
    return request.whenComplete(() {
      if (identical(_catalogoRequest, request)) _catalogoRequest = null;
    });
  }

  Future<bool> _obtenerPaginaCatalogo({required bool reset}) async {
    final generation = _catalogGeneration;
    final keepContent =
        _catalogoGlobalState == ViewState.success ||
        _catalogoGlobalState == ViewState.empty;
    _catalogoGlobalErrorMessage = null;
    _retryCatalogFromStart = false;
    if (reset) {
      if (!keepContent) _catalogoGlobalState = ViewState.loading;
    } else {
      _loadingMore = true;
    }
    notifyListeners();
    try {
      final page = await _repository.getCatalogoGlobal(
        offset: reset ? 0 : _catalogoGlobal.length,
        busqueda: _busquedaCatalogo,
      );
      if (generation != _catalogGeneration) return false;
      _catalogoGlobal = List.unmodifiable([
        if (!reset) ..._catalogoGlobal,
        ...page.juegos,
      ]);
      _hasMoreCatalogo = page.hasMore;
      _catalogoGlobalState = _catalogoGlobal.isEmpty
          ? ViewState.empty
          : ViewState.success;
      return true;
    } catch (error) {
      if (generation != _catalogGeneration) return false;
      _retryCatalogFromStart = reset;
      _catalogoGlobalErrorMessage = userMessage(
        error,
        fallback: 'No pudimos cargar el catálogo. Inténtalo de nuevo.',
      );
      if (reset && !keepContent) _catalogoGlobalState = ViewState.error;
      return false;
    } finally {
      if (generation == _catalogGeneration) {
        _loadingMore = false;
        notifyListeners();
      }
    }
  }

  Future<bool> agregarVideojuego({
    required String titulo,
    required String genero,
    required String estado,
    required String plataforma,
    String? imagenUrl,
  }) => _modificarJuego(() async {
    final creado = await _repository.crearVideojuego(
      titulo: titulo,
      genero: genero,
      estado: estado,
      plataforma: plataforma,
      imagenUrl: imagenUrl,
    );
    return [creado, ..._videojuegos.where((juego) => juego.id != creado.id)];
  }, 'No pudimos guardar el juego. Inténtalo de nuevo.');

  Future<bool> actualizarVideojuego({
    required int id,
    required String nuevoTitulo,
    required String nuevoEstado,
    required String nuevaPlataforma,
    required String nuevaImagenUrl,
  }) => _modificarJuego(() async {
    await _repository.actualizarVideojuego(
      id: id,
      titulo: nuevoTitulo,
      estado: nuevoEstado,
      plataforma: nuevaPlataforma,
      imagenUrl: nuevaImagenUrl,
    );
    return _videojuegos
        .map(
          (juego) => juego.id != id
              ? juego
              : Videojuego(
                  id: id,
                  titulo: nuevoTitulo.trim(),
                  genero: juego.genero,
                  estado: nuevoEstado,
                  plataforma: nuevaPlataforma.trim(),
                  imagenUrl: nuevaImagenUrl.trim().isEmpty
                      ? null
                      : nuevaImagenUrl.trim(),
                  jugarDespues:
                      nuevoEstado == 'Pendiente' && juego.jugarDespues,
                ),
        )
        .toList();
  }, 'No pudimos actualizar el juego. Inténtalo de nuevo.');

  Future<bool> marcarJugarDespues(int id, bool marcado) =>
      _modificarJuego(() async {
        final juego = _videojuegos.where((juego) => juego.id == id).firstOrNull;
        if (juego == null || juego.estado != 'Pendiente') {
          throw const AppException('Solo puedes marcar juegos pendientes.');
        }
        final guardado = await _repository.marcarJugarDespues(id, marcado);
        return _videojuegos
            .map(
              (juego) =>
                  juego.id == id ? juego.conMarcaJugarDespues(guardado) : juego,
            )
            .toList();
      }, 'No pudimos actualizar tu lista Jugar después. Inténtalo de nuevo.');

  Future<bool> borrarVideojuego(int id) => _modificarJuego(
    () async {
      await _repository.eliminarVideojuego(id);
      return _videojuegos.where((juego) => juego.id != id).toList();
    },
    'No pudimos eliminar el juego. Inténtalo de nuevo.',
    operation: ErrorOperation.deleteGame,
  );

  Future<bool> _modificarJuego(
    Future<List<Videojuego>> Function() change,
    String fallback, {
    ErrorOperation operation = ErrorOperation.general,
  }) async {
    if (_savingGame) return false;
    final epoch = _epoch;
    _savingGame = true;
    _errorMessage = null;
    notifyListeners();
    try {
      await _maestrosRequest;
      if (epoch != _epoch) return false;
      final juegos = await change();
      if (epoch != _epoch) return false;
      _revision++;
      _videojuegos = List.unmodifiable(juegos);
      _state = juegos.isEmpty ? ViewState.empty : ViewState.success;
      return true;
    } catch (error) {
      if (epoch != _epoch) return false;
      _errorMessage = userMessage(
        error,
        fallback: fallback,
        operation: operation,
      );
      return false;
    } finally {
      if (epoch == _epoch) {
        _savingGame = false;
        notifyListeners();
      }
    }
  }

  void aplicarPlataforma(Plataforma plataforma) {
    final anteriores = _plataformas.where((p) => p.id == plataforma.id);
    final nombreAnterior = anteriores.isEmpty ? null : anteriores.first.nombre;
    _plataformas = List.unmodifiable(
      [..._plataformas.where((p) => p.id != plataforma.id), plataforma]
        ..sort((a, b) => a.id.compareTo(b.id)),
    );
    if (nombreAnterior != null && nombreAnterior != plataforma.nombre) {
      _videojuegos = List.unmodifiable(
        _videojuegos.map(
          (juego) =>
              juego.plataforma.trim().toLowerCase() !=
                  nombreAnterior.trim().toLowerCase()
              ? juego
              : Videojuego(
                  id: juego.id,
                  titulo: juego.titulo,
                  genero: juego.genero,
                  estado: juego.estado,
                  plataforma: plataforma.nombre,
                  imagenUrl: juego.imagenUrl,
                  jugarDespues: juego.jugarDespues,
                ),
        ),
      );
    }
    _revision++;
    _state = _videojuegos.isEmpty ? ViewState.empty : ViewState.success;
    notifyListeners();
  }

  void quitarPlataforma(int id) {
    _plataformas = List.unmodifiable(_plataformas.where((p) => p.id != id));
    _revision++;
    _state = _videojuegos.isEmpty ? ViewState.empty : ViewState.success;
    notifyListeners();
  }

  Future<String?> subirPortada(String rutaLocal) async {
    final epoch = _epoch;
    _errorMessage = null;
    try {
      final url = await _repository.subirImagen(
        rutaLocal: rutaLocal,
        prefijo: 'cover',
      );
      return epoch == _epoch ? url : null;
    } catch (error) {
      if (epoch != _epoch) return null;
      _errorMessage = userMessage(
        error,
        fallback: 'No pudimos subir la imagen. Inténtalo de nuevo.',
      );
      notifyListeners();
      return null;
    }
  }

  void reset() {
    _catalogGeneration++;
    _busquedaCatalogo = '';
    _retryCatalogFromStart = false;
    _epoch++;
    _revision++;
    _maestrosRequest = null;
    _catalogoRequest = null;
    _catalogRefreshRequest = null;
    _videojuegos = const [];
    _plataformas = const [];
    _catalogoGlobal = const [];
    _state = ViewState.loading;
    _catalogoGlobalState = ViewState.loading;
    _errorMessage = null;
    _catalogoGlobalErrorMessage = null;
    _hasMoreCatalogo = false;
    _loadingMore = false;
    _savingGame = false;
    _filtroEstado = 'Todos';
    notifyListeners();
  }

  @override
  void dispose() {
    _epoch++;
    _catalogGeneration++;
    super.dispose();
  }
}
