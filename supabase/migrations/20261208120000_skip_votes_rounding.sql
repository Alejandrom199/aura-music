-- =============================================================================
-- R7 (cambio): el 70 % se redondea al número MÁS CERCANO (antes hacia arriba),
-- mínimo 1 voto. Escuchando → votos necesarios:
--   1→1, 2→1, 3→2, 4→3, 5→4, 10→7.
-- Decidido por el usuario el 2026-12-08 ("si hay 3, que 2 voten saltar").
-- =============================================================================

create or replace function private.skip_votes_needed(p_listeners integer)
returns integer
language sql
immutable
set search_path = ''
as $$
  -- numeric: round(3.5) = 4 (mitad hacia arriba), sin errores de coma flotante.
  select greatest(1, round(p_listeners * 0.7)::integer);
$$;
