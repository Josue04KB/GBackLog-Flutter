# Registro con nombre de usuario

[Volver a la guía principal](README.md)

Esta guía explica cómo comprobar el registro de cuentas y los perfiles.
**No hay un instalador SQL de perfiles en esta carpeta.** Los archivos
`session_permissions.sql` y `platform_edit.sql` no configuran el registro.

## Cómo funciona

1. La persona introduce usuario, correo y contraseña en la app.
2. Flutter envía el nombre como metadata de Auth: `data: {'username': username}`.
3. El trigger `on_auth_user_created` ejecuta `public.handle_new_user()` al crear
   la cuenta en `auth.users`.
4. Esa función debe crear el perfil en `public.profiles`, usando el mismo
   identificador de la cuenta y copiando su correo y nombre de usuario.

El nombre admite entre 3 y 30 caracteres: letras sin tildes, números, puntos y
guiones bajos. Por ejemplo, `Doran12` o `josue_gamer`. El inicio de sesión
se realiza con **correo y contraseña**, no con el nombre de usuario.

Si Supabase exige confirmar el correo, la app indica ese paso y vuelve al
inicio de sesión. Si devuelve una sesión válida al registrarse, abre la biblioteca.

## 1. Comprobar la configuración existente

En Supabase, revisa:

- Que el registro con correo y contraseña esté habilitado en Authentication.
- Que exista `public.profiles` con `id`, `username`, `email`, `avatar_url` y
  `updated_at`.
- Que `id` sea la clave primaria y esté relacionado con `auth.users.id`.
- Que `username` tenga una restricción UNIQUE para evitar nombres duplicados.
- Que exista el trigger y que la función copie `raw_user_meta_data->>'username'`.

Ejecuta **cada consulta por separado** en el SQL Editor. Son de solo lectura.

Para comprobar si existe la tabla:

```sql
select to_regclass('public.profiles') as tabla_perfiles;
```

`NULL` significa que la tabla no existe.

Para revisar los triggers del registro:

```sql
select
  t.tgname as trigger,
  t.tgenabled as estado,
  n.nspname as esquema_funcion,
  p.proname as funcion,
  pg_get_triggerdef(t.oid) as definicion
from pg_trigger t
join pg_proc p on p.oid = t.tgfoid
join pg_namespace n on n.oid = p.pronamespace
where t.tgrelid = 'auth.users'::regclass
  and not t.tgisinternal
order by t.tgname;
```

Busca `on_auth_user_created`, asociado a `public.handle_new_user` y al evento
`AFTER INSERT`. Un estado `D` significa que el trigger está deshabilitado.

Si la tabla o el trigger faltan, hay que configurar el módulo de perfiles antes
de probarlo. No uses los otros dos SQL para intentar crearlos. La
[guía oficial de perfiles y triggers](https://supabase.com/docs/guides/auth/managing-user-data)
explica la estructura; la función debe adaptarse a las columnas de esta app.

## 2. Verificar un registro completo

1. Crea una cuenta de prueba desde GameBacklog con un usuario y correo nuevos.
2. Confirma el correo si la app lo solicita e inicia sesión.
3. Comprueba que **Configuración** y **Perfil** muestran el nombre elegido.
4. En Supabase, localiza la cuenta en **Authentication → Users**.
5. En **Table Editor → profiles**, comprueba que existe una fila con el mismo
   `id`, el correo y el `username` de esa cuenta.

Ver el nombre en la app no confirma por sí solo que exista el perfil: la app
lee el nombre desde los metadatos de Auth. La comprobación de la tabla completa
la prueba del trigger.

## Cuentas anteriores y cambios manuales

Para cuentas sin `username` en Auth, la app muestra como respaldo la parte del
correo anterior a `@`. Un trigger de creación solo actúa sobre cuentas nuevas;
no completa por sí mismo los perfiles de cuentas anteriores.

Editar únicamente `profiles.username` desde el panel no cambia el nombre
mostrado en la app. Actualmente no hay sincronización automática de esos
cambios hacia los metadatos de Auth.

## Si algo falla

| Síntoma | Qué revisar |
| --- | --- |
| El usuario no pasa la validación | Usa entre 3 y 30 caracteres permitidos, sin espacios internos. |
| Se solicita confirmar el correo | Completa la confirmación y después inicia sesión. |
| No se pudo crear la cuenta; se sugiere otro usuario | Prueba un nombre distinto. Si persiste, revisa los registros de Auth y Postgres para identificar el error del trigger. |
| `Database error saving new user` en los registros del servidor | Puede deberse a un nombre duplicado o a otro error de la función; el mensaje por sí solo no identifica la causa. |
| La cuenta existe pero falta el perfil | Comprueba si se creó antes de instalar el trigger y revisa el trigger y su función. |
| El perfil tiene otro nombre que la app | Compara `profiles.username` con `username` en los metadatos de Auth. |
| Sin conexión | Recupera Internet antes de volver a registrar la cuenta. |

## Acceso a los perfiles

Revisa las políticas de `profiles` según la privacidad que necesite el proyecto.
Una política SELECT con `using (true)` para `authenticated` permite leer todos
los perfiles, incluidos sus correos, si el rol tiene permiso SELECT.
Para perfiles privados, la condición debe limitar el acceso al `id` de la cuenta
conectada. La app no necesita consultar perfiles ajenos para registrar usuarios.

Las pruebas locales usan servicios simulados y no verifican el trigger instalado
en tu proyecto. Esta guía de comprobación no ejecuta cambios en Supabase.
