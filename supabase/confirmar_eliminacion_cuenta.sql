-- Requiere la función de borrado existente public.delete_user().
-- Ejecuta este script en el SQL Editor usando la cuenta administradora.
begin;

create or replace function public.delete_user_confirmed(p_user_id uuid)
returns void
language plpgsql
security definer
set search_path = pg_catalog, public, extensions, pg_temp
as $$
declare
  instante numeric := extract(epoch from statement_timestamp());
begin
  if auth.uid() is null or auth.uid() is distinct from p_user_id then
    raise exception using errcode = '42501', message = 'account_mismatch';
  end if;

  -- La prueba de contraseña es una información firmada por Supabase Auth.
  -- Un token renovado conserva la fecha de su autenticación con contraseña.
  if not exists (
    select 1
    from pg_catalog.jsonb_array_elements(
      coalesce(auth.jwt() -> 'amr', '[]'::jsonb)
    ) as amr(entry)
    where entry ->> 'method' = 'password'
      and (entry ->> 'timestamp')::numeric between instante - 120 and instante + 5
  ) then
    raise exception using errcode = '42501', message = 'recent_password_required';
  end if;

  perform public.delete_user();
end;
$$;

-- La app debe pasar por la verificación antes de invocar el borrado anterior.
revoke execute on function public.delete_user() from public, anon, authenticated;
revoke execute on function public.delete_user_confirmed(uuid) from public, anon, authenticated;
grant execute on function public.delete_user_confirmed(uuid) to authenticated;

commit;
