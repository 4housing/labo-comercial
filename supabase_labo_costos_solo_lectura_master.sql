-- ============================================================================
-- LABO · Costos en SOLO LECTURA desde la app (dic-2026)
-- ============================================================================
-- Decisión de Pablo (06/12/2026): el editor de costos de LABO queda en solo lectura.
-- Los costos se mantienen en el Master de costos (app de Compras, compras_mc_*):
-- Compras carga precios, Comercial aprueba la versión y se publica al cotizador con
-- public.compras_mc_publicar_labo(version_id) — SECURITY DEFINER, corre como dueño
-- de la tabla, así que sigue pudiendo insertar aunque acá se cierre la escritura.
--
-- Qué cambia:
--   · labocomercial_costos_versiones: se quitan las políticas de INSERT y UPDATE
--     (autoguardado) y se revoca la escritura a authenticated/anon. SELECT queda igual
--     (solo quien tiene «Edita costos»).
-- Qué NO cambia:
--   · labocomercial_lista_precios (lista del vendedor externo): la sigue publicando la
--     app cuando un editor de LABO abre el cotizador y la lista cambió.
--
-- Para volver atrás: correr de nuevo las políticas de supabase_costos_versiones.sql /
-- supabase_labo_autoguardado_costos.sql / supabase_labo_costos_solo_edita_costos.sql
-- y los GRANT de escritura.
-- ============================================================================

drop policy if exists costos_versiones_insert on public.labocomercial_costos_versiones;
drop policy if exists costos_versiones_update_autoguardado on public.labocomercial_costos_versiones;

revoke insert, update, delete, truncate on public.labocomercial_costos_versiones from authenticated, anon;

-- Verificación: debe quedar solo la política de SELECT
-- select policyname, cmd from pg_policies where tablename = 'labocomercial_costos_versiones';
