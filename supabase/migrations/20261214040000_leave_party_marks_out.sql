-- =============================================================================
-- Arreglo: al salir de una party, primero se marca "dejó de escuchar".
--
-- El tiempo real de Supabase no avisa los DELETE a quien escucha con filtro
-- (party_id = ...). Sin este UPDATE previo, los demás seguían viendo al que
-- salió; y si volvía a entrar, aparecía dos veces (así se "duplicaba" el
-- anfitrión). La versión de 20261209010000 lo había quitado por error.
-- =============================================================================

create or replace function public.leave_party(p_party_id uuid)
returns void
language plpgsql
set search_path = ''
as $$
begin
  -- R12: la estrella pasa a otro antes de irse.
  perform private.hand_over_host(p_party_id);

  -- Llega como UPDATE a los demás: dejan de mostrarlo al instante (R8).
  update public.party_members m
  set last_seen_at = null
  where m.party_id = p_party_id
    and m.user_id = (select auth.uid());

  delete from public.party_members m
  where m.party_id = p_party_id
    and m.user_id = (select auth.uid());
end;
$$;
