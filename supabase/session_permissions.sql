-- OBJETIVO: permitir editar y eliminar sesiones propias y limitar la edición de juegos.
-- GUÍA: README.md, apartado "Editar y eliminar sesiones".
-- REQUISITOS: ambas tablas existen con user_id, RLS activo y permisos de tabla
-- para authenticated. Deben existir políticas SELECT/INSERT de sesiones propias
-- independientes de gb_sessions_select_own_game y gb_sessions_insert_own_game.
-- Debe existir la política UPDATE "Permitir actualizar videojuegos".
-- USO: copiar TODO el archivo en Supabase > SQL Editor > nueva consulta > Run.
-- Flutter no lo ejecuta automáticamente. No hace falta repetirlo al compilar.
-- RESULTADO: ejecutar las consultas de comprobación de README.md y probar la app.
begin;

-- 1. Reemplazar las políticas administradas por este script.
-- Las dos políticas SELECT/INSERT antiguas se eliminan y NO se recrean aquí.
-- Se conservan las políticas del proyecto que tengan otros nombres.
drop policy if exists gb_sessions_select_own_game on public.sesiones_juego;
drop policy if exists gb_sessions_insert_own_game on public.sesiones_juego;
drop policy if exists gb_sessions_update_own_game on public.sesiones_juego;
drop policy if exists gb_sessions_delete_own_game on public.sesiones_juego;

create policy gb_sessions_update_own_game
on public.sesiones_juego for update to authenticated
using ((select auth.uid()) = user_id)
with check ((select auth.uid()) = user_id);

create policy gb_sessions_delete_own_game
on public.sesiones_juego for delete to authenticated
using ((select auth.uid()) = user_id);

-- 2. Restringir esta política existente a los videojuegos del usuario conectado.
-- Si el nombre no existe, la transacción falla: revisar la guía antes de adaptar el SQL.
alter policy "Permitir actualizar videojuegos"
on public.videojuegos
to authenticated
using ((select auth.uid()) = user_id)
with check ((select auth.uid()) = user_id);

commit;
