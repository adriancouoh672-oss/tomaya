-- =====================================================================
-- TomaYa · Actualización 3: frecuencias reales
-- (diario, cada X horas, días de la semana, cada N días, según necesidad)
-- Se puede ejecutar más de una vez. No borra datos.
-- =====================================================================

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
