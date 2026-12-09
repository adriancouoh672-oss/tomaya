-- =====================================================================
-- TomaYa · Actualización 2: tipos de medicamento (jarabe, gotas, etc.)
-- Ejecutar en: Supabase > SQL Editor > New query > Run
-- Se puede ejecutar más de una vez. No borra datos.
-- =====================================================================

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
