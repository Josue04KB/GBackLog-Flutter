# Editar plataformas

[Volver a la guía principal](README.md)

Esta guía corresponde a [platform_edit.sql](platform_edit.sql). Habilita el
botón de lápiz de **Configuración → Plataformas Maestras**.

## Cuándo necesitas el SQL

Úsalo para instalar la función `editar_plataforma` en un proyecto que todavía
no la tiene, o para actualizarla con la versión del repositorio.
Si ya puedes editar plataformas y el nombre se actualiza en los juegos,
no necesitas ejecutarlo de nuevo por cada cambio en Flutter.

## 1. Comprobar los requisitos

El script utiliza estas columnas existentes:

| Tabla | Columnas utilizadas |
| --- | --- |
| `public.plataformas` | `id`, `nombre`, `fabricante`, `formato_default`, `user_id` |
| `public.videojuegos` | `plataforma` (texto), `user_id` |

La tabla `videojuegos` debe tener RLS activo para proteger las operaciones
directas de la app. Puedes revisar sus políticas desde la
[guía principal](README.md#editar-y-eliminar-sesiones).

Para saber si la función ya existe, ejecuta esta consulta de solo lectura en
el SQL Editor:

```sql
select to_regprocedure(
  'public.editar_plataforma(bigint,text,text,text)'
) as funcion;
```

- Si devuelve `NULL`, esa función con esos parámetros no está instalada.
- Si devuelve su nombre, existe. La prueba desde la app confirma si funciona;
  su existencia no garantiza que la definición o los permisos sean correctos.

## 2. Aplicar el archivo

1. Confirma que estás en el mismo proyecto de Supabase que utiliza la app.
2. Abre una consulta nueva en **SQL Editor**.
3. Copia **todo** [platform_edit.sql](platform_edit.sql), incluido `begin;` y `commit;`.
4. Pulsa **Run**. Una ejecución correcta suele mostrar `Success. No rows returned`.
5. Repite la consulta anterior: ahora debe devolver el nombre de la función.

Los pasos comunes y qué hacer si falla una transacción están en
[Cómo ejecutar un script](README.md#cómo-ejecutar-un-script).

## Qué cambia en Supabase

El script activa RLS en `plataformas`, concede SELECT y UPDATE al rol
`authenticated` en plataformas y videojuegos, y crea políticas con prefijo
`gb_platforms_` y `gb_games_*_for_platform`. Conserva las demás políticas y
los permisos existentes de INSERT y DELETE.

La función guarda nombre, fabricante y formato. Cuando se cambia el nombre,
también actualiza la plataforma de los juegos de la misma cuenta. Ambas
operaciones se confirman juntas o se revierten si ocurre un error.

Solo permite editar plataformas cuyo `user_id` coincide con la cuenta conectada.
Las compartidas (`user_id` vacío o `NULL`) se pueden consultar, pero esta función
no permite editarlas. Para personalizar una compartida, crea una plataforma propia.

No cambia los identificadores de las plataformas ni las sesiones guardadas.
La función respeta los permisos del usuario mediante `security invoker`.
[Referencia de funciones de Supabase](https://supabase.com/docs/guides/database/functions).

El script no elimina otras políticas amplias ni activa RLS en `videojuegos`.
Si existen reglas permisivas que dan acceso a más filas, deben revisarse
por separado; instalar esta función no restringe todas las vías de acceso.

## 3. Probar desde la app

1. Inicia sesión y crea una plataforma propia con un nombre que no esté en uso.
2. Asigna esa plataforma a un juego mediante **Editar juego**.
3. En **Configuración**, pulsa el lápiz de la plataforma.
4. Cambia su nombre, fabricante o formato y guarda.
5. Vuelve a abrir Configuración y el juego. Comprueba que los cambios se conservan
   y que el juego muestra el nuevo nombre.
6. Registra una sesión nueva y comprueba que utiliza la plataforma del juego.
7. Con otra cuenta, verifica que no puedes editar la plataforma de la primera.

Haz la prueba desde la app: una llamada directa en el SQL Editor normalmente
no lleva la sesión del usuario que utiliza Flutter.

## Si algo falla

| Mensaje o síntoma | Qué hacer |
| --- | --- |
| Edición todavía no disponible | Comprueba el proyecto, la existencia de la función y que se ejecutó todo el archivo. |
| No tienes permiso | Comprueba que la plataforma sea propia, que hayas iniciado sesión y que no haya políticas restrictivas adicionales. |
| Ya existe un registro con esos datos | Revisa los nombres de las plataformas disponibles. El renombre se bloquea si el nombre nuevo o el anterior resulta ambiguo. |
| Datos incompletos o no válidos | Nombre, fabricante y formato deben tener entre 2 y 80 caracteres después de quitar espacios de los extremos. |
| Falta una tabla o columna | Revisa el esquema indicado arriba; el script no crea esas tablas. |
| Sin conexión | Reintenta cuando vuelva Internet. El formulario conserva los datos escritos. |

Puedes repetir el script completo si sus requisitos siguen cumpliéndose:
reemplaza la función y las políticas que administra.
