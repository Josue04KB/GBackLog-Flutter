# Configuración de Supabase

Empieza aquí para saber qué archivo necesitas. Esta carpeta contiene **4 scripts
SQL y 3 guías** de GameBacklog.

**Si las funciones ya están configuradas y funcionan, no necesitas ejecutar
los scripts otra vez.** Flutter no los ejecuta al iniciar la app ni al generar
un APK.

## Qué archivo usar

| Quiero… | Archivo que debo consultar |
| --- | --- |
| Entender la carpeta o habilitar la edición y eliminación de sesiones | Esta guía |
| Aplicar los permisos de sesiones | [session_permissions.sql](session_permissions.sql) |
| Revisar el registro con nombre de usuario | [registration.md](registration.md) |
| Habilitar la edición de plataformas | [platform_edit.md](platform_edit.md) |
| Instalar la función de edición de plataformas | [platform_edit.sql](platform_edit.sql) |
| Guardar la lista «Jugar después» | [jugar_despues.sql](jugar_despues.sql) |
| Pedir la contraseña antes de eliminar una cuenta | [confirmar_eliminacion_cuenta.sql](confirmar_eliminacion_cuenta.sql) |

Los archivos `.md` se leen como instrucciones. Los `.sql` se copian al SQL
Editor cuando la guía indica que hacen falta.

Esta carpeta **no crea una base de datos completa desde cero**. Los scripts
trabajan sobre tablas existentes. Tampoco incluye la creación del bucket
`avatars`, de los perfiles ni de la función `delete_user`.

## Cómo ejecutar un script

1. Abre el proyecto de Supabase cuya URL aparece en
   [supabase_config.dart](../lib/core/config/supabase_config.dart).
2. Comprueba los requisitos de la guía correspondiente.
3. Abre **SQL Editor** y crea una consulta nueva.
4. Copia el contenido completo del archivo `.sql`, desde los comentarios iniciales
   hasta `commit;`. No copies los delimitadores de un bloque Markdown.
5. Ejecuta todo el contenido con **Run**.
6. Una ejecución correcta suele mostrar `Success. No rows returned`. Significa
   que terminó sin devolver una tabla, no que haya fallado.
7. Realiza la comprobación indicada en la guía, tanto en Supabase como en la app.

Si aparece un error, conserva su texto y revisa la sección de problemas. Si el
editor informa que la transacción está abortada, ejecuta `rollback;` antes de
reintentar el script completo. No continúes ejecutando solo las líneas restantes.

## Activar Jugar después

Ejecuta una vez [jugar_despues.sql](jugar_despues.sql) en el **SQL Editor**.
El script agrega una columna a `public.videojuegos` para guardar la marca de
cada juego. Usa los mismos permisos de lectura y edición de la biblioteca.

En la app, marca un juego pendiente, abre **Jugar después** y vuelve a cargar
la colección para comprobar que se conserva. El juego sale de la lista cuando
lo desmarcas o cuando cambias su estado a **En progreso** o **Completado**.

## Confirmar la eliminación de cuenta

Ejecuta [confirmar_eliminacion_cuenta.sql](confirmar_eliminacion_cuenta.sql) en
**SQL Editor** y usa el APK actualizado. El script requiere la función existente
`public.delete_user()`. Conserva su lógica de borrado, retira su acceso directo
desde la app y habilita `delete_user_confirmed` con verificación de un inicio de
sesión reciente por contraseña. Las versiones anteriores de la app necesitan
actualizarse para poder eliminar cuentas.

Comprueba primero que una contraseña incorrecta mantenga la cuenta intacta.
Para probar un borrado exitoso, usa una cuenta de prueba que puedas perder.

## Editar y eliminar sesiones

Este apartado corresponde a [session_permissions.sql](session_permissions.sql).
Permite que una cuenta edite o elimine sus propias sesiones y limita una política
de actualización de videojuegos a su propietario.

### 1. Revisar antes de aplicar

El script espera esta configuración:

- Tablas `public.sesiones_juego` y `public.videojuegos` con columna `user_id`
  vinculada al propietario autenticado.
- RLS activo en ambas tablas. RLS son las reglas que determinan qué filas puede
  consultar o modificar cada cuenta.
- Permisos de tabla para `authenticated`, el rol de las personas que iniciaron sesión.
- Políticas de lectura y registro de sesiones propias que funcionen
  independientemente de las políticas antiguas llamadas `gb_sessions_*`.
- Una política de UPDATE en `videojuegos` llamada exactamente
  `Permitir actualizar videojuegos`.

**Ejecuta cada bloque siguiente por separado**, para ver el resultado de cada uno.

Primero, revisa RLS y los permisos de tabla:

```sql
select
  tablename as tabla,
  rowsecurity as rls_activo,
  has_table_privilege('authenticated', format('%I.%I', schemaname, tablename), 'SELECT') as puede_leer,
  has_table_privilege('authenticated', format('%I.%I', schemaname, tablename), 'INSERT') as puede_crear,
  has_table_privilege('authenticated', format('%I.%I', schemaname, tablename), 'UPDATE') as puede_editar,
  has_table_privilege('authenticated', format('%I.%I', schemaname, tablename), 'DELETE') as puede_eliminar
from pg_tables
where schemaname = 'public'
  and tablename in ('sesiones_juego', 'videojuegos')
order by tablename;
```

Luego, revisa las políticas:

```sql
select tablename, policyname, roles, cmd, qual, with_check
from pg_policies
where schemaname = 'public'
  and tablename in ('sesiones_juego', 'videojuegos')
order by tablename, policyname;
```

Cómo interpretar los resultados:

- Deben aparecer las dos tablas con `rls_activo = true`.
- Tener `puede_editar = true` o `puede_eliminar = true` **no basta**:
  también deben existir políticas que permitan esas operaciones sobre filas propias.
- `SELECT` significa leer; `INSERT`, crear; `UPDATE`, editar; `DELETE`, eliminar.
- `qual` es la condición para acceder a la fila; `with_check` valida los datos
  nuevos en INSERT o UPDATE. Que una columna no aplicable muestre `NULL` es normal.
- Si las operaciones necesarias ya están permitidas solo para el propietario,
  puedes pasar directamente a la prueba desde la app.

### 2. Aplicar cuando falten las políticas

Si los requisitos anteriores se cumplen y faltan las políticas de edición o
eliminación, ejecuta [session_permissions.sql](session_permissions.sql) siguiendo
los pasos de «Cómo ejecutar un script».

El script:

- Reemplaza las políticas `gb_sessions_update_own_game` y
  `gb_sessions_delete_own_game` con la condición `auth.uid() = user_id`.
- Elimina las políticas antiguas `gb_sessions_select_own_game` y
  `gb_sessions_insert_own_game`. Por eso deben existir otras políticas adecuadas
  de SELECT e INSERT antes de aplicarlo.
- Ajusta `Permitir actualizar videojuegos` para que solo permita editar juegos propios.
- No crea tablas, no activa RLS ni concede permisos de tabla; estos son requisitos previos.
- No borra sesiones ni videojuegos. Puede volver a ejecutarse si se mantienen sus requisitos.

Otras políticas permisivas pueden ampliar el acceso aunque estas sean correctas.
Revisa el conjunto de reglas, especialmente si alguna utiliza `true` sin limitar
el propietario. [Cómo funcionan las políticas RLS](https://supabase.com/docs/guides/database/postgres/row-level-security).

### 3. Comprobar el resultado

1. Ejecuta otra vez la consulta de políticas. Deben existir las dos políticas
   `gb_sessions_update_own_game` y `gb_sessions_delete_own_game`, además de las
   reglas de lectura y creación. El número total de políticas puede variar.
2. En la app, registra una sesión en un juego de tu cuenta.
3. Mantén presionada su tarjeta, elige **Editar**, cambia minutos y notas y guarda.
4. Sal y vuelve a abrir el juego para comprobar que el cambio se conserva.
5. Elimina esa sesión de prueba y verifica que se actualizan el contador y el tiempo total.
6. Con una segunda cuenta, comprueba que no aparecen ni se pueden modificar los datos de la primera.

La edición de sesiones conserva el juego, la plataforma y la fecha original.
Para elegir otra plataforma para las próximas sesiones, usa **Editar juego**.

### Si algo falla

| Resultado | Qué revisar |
| --- | --- |
| No aparece una tabla o falta `user_id` | El esquema no coincide con el que necesita el script. Configura las tablas antes de aplicarlo. |
| No existe `Permitir actualizar videojuegos` | Revisa el nombre y la definición de tu política de UPDATE. El script debe adaptarse a esa configuración; no ejecutes solo una parte. |
| Un permiso de tabla muestra `false` | Falta ese permiso para `authenticated`; este script no lo concede. |
| Los permisos son `true`, pero la app rechaza el cambio | Revisa las políticas RLS y que `user_id` corresponda a la cuenta conectada. |
| Desaparecen las sesiones de la lista tras aplicar el script | Comprueba que siguen existiendo políticas SELECT propias independientes de las antiguas `gb_sessions_select_own_game`. |
| Mensaje de conexión | Recupera la conexión y reintenta antes de cambiar permisos. |

Las pruebas locales de Flutter usan servicios simulados. La comprobación desde
la app es necesaria para verificar los permisos de tu proyecto real.
