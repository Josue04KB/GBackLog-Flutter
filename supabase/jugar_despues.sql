-- Ejecutar una vez en el SQL Editor del proyecto de GameBacklog.
-- Requiere public.videojuegos con sus permisos y políticas RLS existentes.
begin;

alter table public.videojuegos
  add column if not exists jugar_despues boolean not null default false;

-- Un juego sale de la lista cuando deja de estar pendiente.
create or replace function public.gb_limpiar_jugar_despues()
returns trigger
language plpgsql
set search_path = ''
as $$
begin
  if new.jugar_despues and new.estado is distinct from 'Pendiente' then
    new.jugar_despues := false;
  end if;
  return new;
end;
$$;

drop trigger if exists gb_limpiar_jugar_despues on public.videojuegos;
create trigger gb_limpiar_jugar_despues
  before insert or update of estado, jugar_despues on public.videojuegos
  for each row execute function public.gb_limpiar_jugar_despues();

commit;
