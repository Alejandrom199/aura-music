-- =============================================================================
-- Limpieza de datos de prueba del modo party.
-- Se pega en el editor SQL de Supabase. NO es una migración: no se puede
-- deshacer, borra TODAS las parties de todos los usuarios.
--
-- Al borrar las parties se borran en cascada sus miembros, cola,
-- estado de reproducción y votos.
-- =============================================================================

begin;

delete from public.parties;

-- Comprobación: todo debe quedar en 0.
select
  (select count(*) from public.parties)        as parties,
  (select count(*) from public.party_members)  as miembros,
  (select count(*) from public.queue_items)    as canciones_en_cola,
  (select count(*) from public.playback_state) as reproduccion,
  (select count(*) from public.skip_votes)     as votos;

commit;

-- -----------------------------------------------------------------------------
-- OPCIONAL: borrar también los usuarios anónimos.
-- Ojo: los teléfonos que tengan la app abierta conservan su sesión vieja y no
-- podrán crear ni unirse a parties hasta que esa sesión caduque (hasta 1 hora)
-- o se borren los datos de la app. El nombre guardado en la app no se pierde.
-- Para usarlo, quita los "--" de la línea de abajo.
-- -----------------------------------------------------------------------------
-- delete from auth.users where is_anonymous;
