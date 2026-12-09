-- =====================================================================
-- TomaYa · Esquema de base de datos para Supabase
-- Ejecutar completo en: Supabase > SQL Editor > New query > Run
-- Se puede ejecutar más de una vez (usa IF NOT EXISTS / DROP ... IF EXISTS).
-- Si ya lo ejecutaste antes, ejecútalo otra vez: actualiza sin borrar datos.
-- =====================================================================

-- ---------------------------------------------------------------------
-- 1. Funciones de validación
-- ---------------------------------------------------------------------
create or replace function public.horas_validas(arr text[])
returns boolean
language sql
immutable
as $$
  select coalesce(array_length(arr, 1), 0) between 1 and 6
     and coalesce(bool_and(h ~ '^([01][0-9]|2[0-3]):[0-5][0-9]$'), false)
  from unnest(arr) as h;
$$;

-- ---------------------------------------------------------------------
-- 2. Tablas
-- ---------------------------------------------------------------------
create table if not exists public.medicamentos (
  id                uuid primary key default gen_random_uuid(),
  user_id           uuid not null default auth.uid()
                    references auth.users (id) on delete cascade,
  nombre            text not null check (char_length(trim(nombre)) between 1 and 80),
  dosis             text not null check (char_length(trim(dosis)) between 1 and 40),
  unidades_por_toma int  not null default 1 check (unidades_por_toma between 1 and 20),
  horas             text[] not null check (public.horas_validas(horas)),
  existencias       int  not null default 0 check (existencias between 0 and 9999),
  fecha_inicio      date not null default current_date,
  fecha_fin         date check (fecha_fin is null or fecha_fin >= fecha_inicio),
  foto_path         text,
  notas             text check (notas is null or char_length(notas) <= 200),
  activo            boolean not null default true,
  created_at        timestamptz not null default now()
);

create index if not exists medicamentos_user_idx on public.medicamentos (user_id);

create table if not exists public.tomas (
  id               uuid primary key default gen_random_uuid(),
  user_id          uuid not null default auth.uid()
                   references auth.users (id) on delete cascade,
  medicamento_id   uuid not null references public.medicamentos (id) on delete cascade,
  fecha            date not null,
  hora_programada  text not null check (hora_programada ~ '^([01][0-9]|2[0-3]):[0-5][0-9]$'),
  registrada_en    timestamptz not null default now(),
  -- Una sola toma por medicamento, día y hora: evita duplicados.
  unique (medicamento_id, fecha, hora_programada)
);

create index if not exists tomas_user_fecha_idx on public.tomas (user_id, fecha);

-- ---------------------------------------------------------------------
-- 3. Seguridad a nivel de fila (RLS)
-- Cada usuario solo puede ver y modificar SUS registros.
-- Ocultar botones en Flutter no basta: estas reglas se aplican en el servidor.
-- ---------------------------------------------------------------------
alter table public.medicamentos enable row level security;
alter table public.tomas        enable row level security;

drop policy if exists "medicamentos_select_propios" on public.medicamentos;
drop policy if exists "medicamentos_insert_propios" on public.medicamentos;
drop policy if exists "medicamentos_update_propios" on public.medicamentos;
drop policy if exists "medicamentos_delete_propios" on public.medicamentos;

create policy "medicamentos_select_propios" on public.medicamentos
  for select to authenticated using (user_id = auth.uid());

create policy "medicamentos_insert_propios" on public.medicamentos
  for insert to authenticated with check (user_id = auth.uid());

create policy "medicamentos_update_propios" on public.medicamentos
  for update to authenticated
  using (user_id = auth.uid())
  with check (user_id = auth.uid());

create policy "medicamentos_delete_propios" on public.medicamentos
  for delete to authenticated using (user_id = auth.uid());

drop policy if exists "tomas_select_propias" on public.tomas;
drop policy if exists "tomas_insert_propias" on public.tomas;
drop policy if exists "tomas_update_propias" on public.tomas;
drop policy if exists "tomas_delete_propias" on public.tomas;

create policy "tomas_select_propias" on public.tomas
  for select to authenticated using (user_id = auth.uid());

-- Al insertar se comprueba además que el medicamento sea del mismo usuario.
create policy "tomas_insert_propias" on public.tomas
  for insert to authenticated with check (
    user_id = auth.uid()
    and exists (
      select 1 from public.medicamentos m
      where m.id = medicamento_id and m.user_id = auth.uid()
    )
  );

create policy "tomas_update_propias" on public.tomas
  for update to authenticated
  using (user_id = auth.uid())
  with check (user_id = auth.uid());

create policy "tomas_delete_propias" on public.tomas
  for delete to authenticated using (user_id = auth.uid());

-- Usuarios anónimos (sin sesión) no tienen acceso a nada.
revoke all on public.medicamentos from anon;
revoke all on public.tomas        from anon;

-- ---------------------------------------------------------------------
-- 4. Almacenamiento de fotos (bucket PRIVADO, máx. 2 MB, solo imágenes)
-- Ruta de cada archivo: <user_id>/<archivo>.jpg
-- ---------------------------------------------------------------------
insert into storage.buckets (id, name, public, file_size_limit, allowed_mime_types)
values ('fotos-medicamentos', 'fotos-medicamentos', false, 2097152,
        array['image/jpeg', 'image/png'])
on conflict (id) do update
  set public = false,
      file_size_limit = 2097152,
      allowed_mime_types = array['image/jpeg', 'image/png'];

drop policy if exists "fotos_select_propias" on storage.objects;
drop policy if exists "fotos_insert_propias" on storage.objects;
drop policy if exists "fotos_update_propias" on storage.objects;
drop policy if exists "fotos_delete_propias" on storage.objects;

create policy "fotos_select_propias" on storage.objects
  for select to authenticated using (
    bucket_id = 'fotos-medicamentos'
    and (storage.foldername(name))[1] = auth.uid()::text
  );

create policy "fotos_insert_propias" on storage.objects
  for insert to authenticated with check (
    bucket_id = 'fotos-medicamentos'
    and (storage.foldername(name))[1] = auth.uid()::text
  );

create policy "fotos_update_propias" on storage.objects
  for update to authenticated using (
    bucket_id = 'fotos-medicamentos'
    and (storage.foldername(name))[1] = auth.uid()::text
  );

create policy "fotos_delete_propias" on storage.objects
  for delete to authenticated using (
    bucket_id = 'fotos-medicamentos'
    and (storage.foldername(name))[1] = auth.uid()::text
  );

-- ---------------------------------------------------------------------
-- 4b. Tipos de medicamento (actualización 2)
-- ---------------------------------------------------------------------

-- Tipo de medicamento
alter table public.medicamentos
  add column if not exists tipo text not null default 'pastilla';
alter table public.medicamentos drop constraint if exists medicamentos_tipo_check;
alter table public.medicamentos add constraint medicamentos_tipo_check
  check (tipo in ('pastilla','capsula','jarabe','gotas','inyeccion',
                  'crema','inhalador','sobre','otro'));

-- Unidad de la cantidad (pza, ml, gotas, aplicación...)
alter table public.medicamentos
  add column if not exists unidad text not null default 'pza';
alter table public.medicamentos drop constraint if exists medicamentos_unidad_check;
alter table public.medicamentos add constraint medicamentos_unidad_check
  check (char_length(trim(unidad)) between 1 and 20);

-- Cantidad por toma con decimales (5 ml, 0.5 pastilla)
alter table public.medicamentos drop constraint if exists medicamentos_unidades_por_toma_check;
alter table public.medicamentos
  alter column unidades_por_toma type numeric(8,2);
alter table public.medicamentos add constraint medicamentos_unidades_por_toma_check
  check (unidades_por_toma > 0 and unidades_por_toma <= 1000);

-- Existencias opcionales y con decimales (null = sin control)
alter table public.medicamentos drop constraint if exists medicamentos_existencias_check;
alter table public.medicamentos alter column existencias drop default;
alter table public.medicamentos alter column existencias drop not null;
alter table public.medicamentos
  alter column existencias type numeric(10,2);
alter table public.medicamentos add constraint medicamentos_existencias_check
  check (existencias is null or (existencias >= 0 and existencias <= 99999));

-- Concentración opcional ("500 mg", "250 mg/5 ml")
alter table public.medicamentos drop constraint if exists medicamentos_dosis_check;
alter table public.medicamentos alter column dosis drop not null;
alter table public.medicamentos add constraint medicamentos_dosis_check
  check (dosis is null or char_length(dosis) <= 40);

-- Que la API de Supabase vea las columnas nuevas de inmediato
notify pgrst, 'reload schema';

-- ---------------------------------------------------------------------
-- 4c. Frecuencias (actualización 3)
-- ---------------------------------------------------------------------

-- Hasta 24 horas por día (cada hora) y 0 horas para "según necesidad".
create or replace function public.horas_validas(arr text[])
returns boolean
language sql
immutable
as $$
  select coalesce(array_length(arr, 1), 0) between 0 and 24
     and coalesce(bool_and(h ~ '^([01][0-9]|2[0-3]):[0-5][0-9]$'), true)
  from unnest(arr) as h;
$$;

create or replace function public.dias_validos(arr int[])
returns boolean
language sql
immutable
as $$
  select coalesce(bool_and(d between 1 and 7), true) from unnest(arr) as d;
$$;

alter table public.medicamentos
  add column if not exists frecuencia text not null default 'diaria';
alter table public.medicamentos
  add column if not exists intervalo_horas int;
alter table public.medicamentos
  add column if not exists dias_semana int[];
alter table public.medicamentos
  add column if not exists cada_n_dias int;

alter table public.medicamentos drop constraint if exists medicamentos_frecuencia_check;
alter table public.medicamentos add constraint medicamentos_frecuencia_check
  check (frecuencia in ('diaria','intervalo','dias_semana','cada_n_dias','necesidad'));

alter table public.medicamentos drop constraint if exists medicamentos_intervalo_check;
alter table public.medicamentos add constraint medicamentos_intervalo_check
  check (intervalo_horas is null or intervalo_horas in (1,2,3,4,6,8,12,24));

alter table public.medicamentos drop constraint if exists medicamentos_dias_check;
alter table public.medicamentos add constraint medicamentos_dias_check
  check (dias_semana is null or public.dias_validos(dias_semana));

alter table public.medicamentos drop constraint if exists medicamentos_cada_n_dias_check;
alter table public.medicamentos add constraint medicamentos_cada_n_dias_check
  check (cada_n_dias is null or cada_n_dias between 2 and 30);

-- Reglas que unen los campos según la frecuencia elegida.
alter table public.medicamentos drop constraint if exists medicamentos_frecuencia_coherente;
alter table public.medicamentos add constraint medicamentos_frecuencia_coherente
  check (
    (frecuencia = 'necesidad')
    or (coalesce(array_length(horas, 1), 0) >= 1 and (
         frecuencia = 'diaria'
      or (frecuencia = 'intervalo'   and intervalo_horas is not null)
      or (frecuencia = 'dias_semana' and coalesce(array_length(dias_semana, 1), 0) >= 1)
      or (frecuencia = 'cada_n_dias' and cada_n_dias is not null)))
  );

notify pgrst, 'reload schema';

-- =====================================================================
-- 5. Prueba de seguridad (opcional, ver docs/04_pruebas.md)
-- Con dos cuentas A y B: B NO debe ver los medicamentos de A.
-- En el SQL Editor puedes simularlo así (reemplaza el UUID por el de B):
--
--   set local role authenticated;
--   set local request.jwt.claims = '{"sub":"UUID-DEL-USUARIO-B"}';
--   select count(*) from public.medicamentos;  -- solo cuenta los de B
-- =====================================================================
