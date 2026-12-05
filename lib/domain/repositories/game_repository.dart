import '../models/game_models.dart';

abstract class GameRepository {
  bool get hasValidSession;
  String? get currentUserId;
  String? get currentUserEmail;
  String? get currentUsername;
  String? get currentUserAvatarUrl;
  Future<void> signIn({required String email, required String password});
  Future<void> signUp({
    required String email,
    required String password,
    required String username,
  });
  Future<void> signOut();
  Future<void> refrescarPerfil();

  Future<List<Plataforma>> getPlataformas();

  Future<List<Videojuego>> getVideojuegos();
  Future<CatalogPage> getCatalogoGlobal({
    int offset = 0,
    int limit = 40,
    String busqueda = '',
  });
  Future<Videojuego> crearVideojuego({
    required String titulo,
    required String genero,
    required String estado,
    required String plataforma,
    String? imagenUrl,
  });
  Future<void> actualizarVideojuego({
    required int id,
    required String titulo,
    required String estado,
    required String plataforma,
    required String imagenUrl,
  });
  Future<void> eliminarVideojuego(int id);
  Future<bool> marcarJugarDespues(int id, bool marcado);

  Future<List<SesionJuego>> getSesiones({int? videojuegoId});
  Future<List<ActividadJuego>> getActividad();
  Future<SesionJuego> registrarSesion({
    required int videojuegoId,
    required int plataformaId,
    required int minutosJugados,
    required String notas,
  });
  Future<SesionJuego> actualizarSesion({
    required int id,
    required int plataformaId,
    required int minutosJugados,
    required String notas,
  });
  Future<void> eliminarSesion(int id);

  Future<Plataforma> crearPlataforma({
    required String nombre,
    required String fabricante,
    required String formato,
  });
  Future<void> eliminarPlataforma(int id);
  Future<Plataforma> actualizarPlataforma({
    required int id,
    required String nombre,
    required String fabricante,
    required String formato,
  });
  Future<void> actualizarContrasena(String nuevaContrasena);
  Future<String> subirImagen({
    required String rutaLocal,
    required String prefijo,
  });
  Future<void> actualizarAvatarUrl(String avatarUrl);
  Future<void> eliminarCuentaUsuario(String password);
}
