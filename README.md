# GameBacklog

GameBacklog es una aplicación Android desarrollada con Flutter para organizar
una colección de videojuegos y llevar un registro del tiempo jugado. Utiliza
Supabase para la autenticación, los datos y el almacenamiento de imágenes.

## Funcionalidades

- Registro con nombre de usuario, correo y contraseña.
- Biblioteca personal en cuadrícula de portadas o lista compacta, con búsqueda,
  filtros por estado y orden por nombre o actividad.
- Lista «Jugar después» para guardar juegos pendientes.
- Acceso directo para registrar una sesión en los juegos en progreso con actividad reciente.
- Estadísticas por semana, mes y todo el historial, con gráfico semanal y tiempo por juego y por día.
- Búsqueda por título en el catálogo, con acceso directo a los juegos que ya están en tu colección.
- Edición de juegos, plataformas y pósteres.
- Registro, edición y eliminación de sesiones con minutos jugados y notas.
- Consulta del tiempo acumulado y del número de sesiones de cada juego.
- Perfil de usuario con foto, cambio de contraseña y eliminación de cuenta con confirmación de contraseña.
- Tema claro y oscuro.
- Actualización al deslizar hacia abajo en biblioteca, estadísticas, catálogo,
  sesiones, configuración y perfil, conservando el contenido si falla la conexión.

La navegación principal se divide en **Backlog**, **Estadísticas**, **Explorar**
y **Configuración**. La aplicación requiere conexión a Internet para consultar
y guardar datos en la nube.

## Tecnologías

- **Flutter y Dart:** interfaz y lógica de la aplicación.
- **Supabase:** autenticación, base de datos PostgreSQL y Storage.
- **Provider:** gestión de estado.
- **GoRouter:** navegación.
- **Image Picker:** selección de imágenes desde la galería.
- **Intl:** formato de fechas.

Las dependencias y sus versiones se encuentran en [pubspec.yaml](pubspec.yaml).

## Requisitos

- Flutter con una versión de Dart compatible con `^3.13.7`.
- Android SDK y un dispositivo Android o emulador.
- Un proyecto de Supabase con el esquema y los permisos de la aplicación configurados.

## Configuración de Supabase

En [supabase_config.dart](lib/core/config/supabase_config.dart), configura
`SupabaseConfig.url` y `SupabaseConfig.anonKey` con la URL y la clave pública
de tu proyecto.

La aplicación utiliza:

- Autenticación mediante correo y contraseña.
- Las tablas `videojuegos`, `plataformas`, `sesiones_juego` y `catalogo_global`.
- La tabla `profiles` y el trigger de registro para crear perfiles de usuario.
- El bucket público `avatars` para fotos de perfil y pósteres.
- Las funciones `editar_plataforma` y `delete_user` para editar plataformas
  y eliminar cuentas, respectivamente.

Las políticas RLS deben permitir a cada usuario gestionar sus propios datos.
Consulta las guías de configuración de cada módulo:

- [Registro y perfiles de usuario](supabase/registration.md).
- [Permisos para editar y eliminar sesiones](supabase/README.md).
- [Edición de plataformas](supabase/platform_edit.md).
- [Activación de Jugar después](supabase/README.md#activar-jugar-después).
- [Confirmación para eliminar cuentas](supabase/README.md#confirmar-la-eliminación-de-cuenta).

Los scripts de la carpeta `supabase/` se aplican manualmente y trabajan sobre
tablas existentes; no incluyen el esquema completo para crear una base de datos
desde cero.

## Instalación y ejecución

Desde la raíz del proyecto, instala las dependencias:

```bash
flutter pub get
```

Conecta un dispositivo o inicia un emulador y ejecuta la app:

```bash
flutter run
```

Para evaluar el rendimiento en un teléfono físico:

```bash
flutter run --profile
```

## Pruebas

Ejecuta el análisis estático y las pruebas automatizadas:

```bash
flutter analyze
flutter test
```

Las pruebas utilizan datos y servicios simulados; no necesitan conectarse al
proyecto de Supabase ni modifican sus registros.

## Compilación para Android

Para generar un APK en modo release:

```bash
flutter build apk --release
```

El archivo se genera en `build/app/outputs/flutter-apk/app-release.apk`.

La configuración actual utiliza la firma de depuración también en release.
Para publicar la app, configura una firma de distribución en
[android/app/build.gradle.kts](android/app/build.gradle.kts).

## Estructura del proyecto

```text
lib/
├── core/           # Configuración, navegación y mensajes de error
├── data/           # Servicios de Supabase y repositorios
├── domain/         # Modelos, contratos y casos de uso
└── presentation/   # Pantallas, widgets y gestión de estado
test/               # Pruebas automatizadas
supabase/           # Scripts SQL y guías de configuración
assets/branding/    # Recursos gráficos de la aplicación
```
