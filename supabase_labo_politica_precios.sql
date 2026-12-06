-- ============================================================================
-- LABO · Política de precios (rentabilidad) — dic-2026
-- ============================================================================
-- Decisión de Pablo (06/12/2026): LABO cotiza con la rentabilidad establecida
-- (margen módulo 35%, opcionales 15%, prorrateables 8% infraestructura + 4%
-- logística & consumibles + 1% seguridad e higiene, factor gastos 0,957) y SOLO
-- Pablo puede cambiarla, cuando quiera, desde el cotizador (pestaña Análisis).
--
--   · labocomercial_politica_precios: append-only (cada cambio es una fila nueva,
--     con usuario, fecha y nota → registro para el SIG). El cotizador usa la última.
--   · labocomercial_politica_editores: quién puede fijarla (hoy solo Pablo). No se
--     edita desde la app; se agrega/quita a mano por SQL.
--   · Leen la política los que reciben costos de LABO (labocomercial_edita_costos()).
--     El vendedor externo nunca: cotiza con la lista de precios ya calculada.
-- ============================================================================

create table if not exists public.labocomercial_politica_editores (
  perfil_id uuid primary key references public.perfiles(id) on delete cascade,
  creado_en timestamptz not null default now()
);
alter table public.labocomercial_politica_editores enable row level security;
revoke all on public.labocomercial_politica_editores from anon, authenticated;

create or replace function public.labocomercial_fija_rentabilidad()
returns boolean language sql stable security definer set search_path = public as $$
  select exists(select 1 from public.labocomercial_politica_editores where perfil_id = auth.uid());
$$;
revoke all on function public.labocomercial_fija_rentabilidad() from public, anon;
grant execute on function public.labocomercial_fija_rentabilidad() to authenticated;

create table if not exists public.labocomercial_politica_precios (
  id bigint generated always as identity primary key,
  created_at timestamptz not null default now(),
  usuario text not null default coalesce(auth.jwt() ->> 'email', ''),
  margen_modulo numeric not null check (margen_modulo >= 0 and margen_modulo < 3),
  margen_opcional numeric not null check (margen_opcional >= 0 and margen_opcional < 3),
  prorrateables jsonb not null,          -- {"infraestructura":0.08,"consumibles":0.04,"seg_higiene":0.01}
  gastos numeric not null check (gastos > 0.5 and gastos <= 1),
  nota text
);
alter table public.labocomercial_politica_precios enable row level security;
revoke all on public.labocomercial_politica_precios from anon, authenticated;
grant select, insert on public.labocomercial_politica_precios to authenticated;

drop policy if exists politica_select on public.labocomercial_politica_precios;
create policy politica_select on public.labocomercial_politica_precios
  for select to authenticated using (public.labocomercial_edita_costos() or public.labocomercial_fija_rentabilidad());
drop policy if exists politica_insert on public.labocomercial_politica_precios;
create policy politica_insert on public.labocomercial_politica_precios
  for insert to authenticated
  with check (public.labocomercial_fija_rentabilidad()
              and usuario = coalesce(auth.jwt() ->> 'email', ''));

-- Política inicial = la vigente en la versión de costos (VER01).
insert into public.labocomercial_politica_precios(usuario, margen_modulo, margen_opcional, prorrateables, gastos, nota)
select 'migracion',
       coalesce((data->'params'->>'margen_modulo')::numeric, 0.35),
       coalesce((data->'params'->>'margen_opcional')::numeric, 0.15),
       coalesce(data->'params'->'prorrateables', '{"infraestructura":0.08,"consumibles":0.04,"seg_higiene":0.01}'),
       coalesce((data->'params'->>'gastos')::numeric, 0.957),
       'Política inicial (tomada de la versión de costos vigente)'
  from public.labocomercial_costos_versiones
 where not exists (select 1 from public.labocomercial_politica_precios)
 order by created_at desc limit 1;

-- Editor: Pablo (perfil de dirección). Se identifica por su perfil, no por email en el repo.
insert into public.labocomercial_politica_editores(perfil_id)
values ('e865ed6c-dad7-4f7e-8a60-78724cd1b421') on conflict do nothing;
