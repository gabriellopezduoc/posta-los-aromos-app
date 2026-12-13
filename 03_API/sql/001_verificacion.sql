-- 001_verificacion.sql
-- Propósito: inspeccionar el esquema REAL de Supabase ANTES de aplicar cambios.
-- SOLO LECTURA: no crea, altera ni borra objetos; RAISE NOTICE/RAISE WARNING
-- solo emiten mensajes en el panel de resultados del SQL Editor.
-- Referencia: docs/mapeo_supabase.md (schema verificado el 2026-11-17).
--
-- Tablas existentes (10, todas con RLS y vacías):
--   roles, usuarios, pacientes, representados, profesionales, bloques_horarios,
--   citas, derivaciones, controles_cronicos, logs_auditoria
-- Tablas nuevas (9, creadas por 002 y 003):
--   especialidades, plantillas_agenda, inasistencia_avisos, notificaciones,
--   info_posta, rondas_medicas, contactos_emergencia, idempotencia,
--   solicitudes_diferidas

-- ---------------------------------------------------------------------------
-- 1. Tablas esperadas: distingue las reales de las que deben crearse.
-- ---------------------------------------------------------------------------
SELECT
  table_name,
  CASE
    WHEN table_name IN (
      'roles', 'usuarios', 'pacientes', 'representados', 'profesionales',
      'bloques_horarios', 'citas', 'derivaciones', 'controles_cronicos',
      'logs_auditoria'
    ) THEN 'EXISTENTE (verificado)'
    ELSE 'NUEVA (la crean 002/003)'
  END AS origen
FROM information_schema.tables
WHERE table_schema = 'public'
  AND table_name IN (
    'roles', 'usuarios', 'pacientes', 'representados', 'profesionales',
    'bloques_horarios', 'citas', 'derivaciones', 'controles_cronicos',
    'logs_auditoria',
    'especialidades', 'plantillas_agenda', 'inasistencia_avisos',
    'notificaciones', 'info_posta', 'rondas_medicas', 'contactos_emergencia',
    'idempotencia', 'solicitudes_diferidas'
  )
ORDER BY origen, table_name;

-- ---------------------------------------------------------------------------
-- 2. Columnas actuales de TODAS las tablas esperadas (tipo, nulabilidad,
--    default y longitud máxima). Aquí se ve qué columnas nuevas faltan.
-- ---------------------------------------------------------------------------
SELECT
  table_name,
  ordinal_position,
  column_name,
  data_type,
  character_maximum_length AS longitud_max,
  is_nullable,
  column_default
FROM information_schema.columns
WHERE table_schema = 'public'
  AND table_name IN (
    'roles', 'usuarios', 'pacientes', 'representados', 'profesionales',
    'bloques_horarios', 'citas', 'derivaciones', 'controles_cronicos',
    'logs_auditoria',
    'especialidades', 'plantillas_agenda', 'inasistencia_avisos',
    'notificaciones', 'info_posta', 'rondas_medicas', 'contactos_emergencia',
    'idempotencia', 'solicitudes_diferidas'
  )
ORDER BY table_name, ordinal_position;

-- ---------------------------------------------------------------------------
-- 3. Restricciones (PK / FK / UNIQUE) de las tablas existentes.
--    Confirma, entre otras, la FK id_bloque -> citas y el UNIQUE de id_bloque.
-- ---------------------------------------------------------------------------
SELECT
  c.relname AS tabla,
  con.conname AS restriccion,
  CASE con.contype
    WHEN 'p' THEN 'PRIMARY KEY'
    WHEN 'f' THEN 'FOREIGN KEY'
    WHEN 'u' THEN 'UNIQUE'
    WHEN 'c' THEN 'CHECK'
    ELSE con.contype::text
  END AS tipo_restriccion,
  pg_get_constraintdef(con.oid) AS definicion
FROM pg_constraint con
JOIN pg_class c ON c.oid = con.conrelid
JOIN pg_namespace n ON n.oid = c.relnamespace
WHERE n.nspname = 'public'
  AND c.relname IN (
    'roles', 'usuarios', 'pacientes', 'representados', 'profesionales',
    'bloques_horarios', 'citas', 'derivaciones', 'controles_cronicos',
    'logs_auditoria'
  )
ORDER BY tabla, tipo_restriccion, restriccion;

-- ---------------------------------------------------------------------------
-- 4. Columnas de estado: comprobar que NO son ENUM nativo de Postgres.
--    typtype = 'e' indicaría ENUM; 'b' (base) indica varchar/text.
--    Ver 007_estados.sql: la API guarda cadenas, sin ALTER TYPE.
-- ---------------------------------------------------------------------------
SELECT
  c.relname AS tabla,
  a.attname AS columna,
  format_type(a.atttypid, a.atttypmod) AS tipo,
  t.typtype AS tipo_base,
  col.character_maximum_length AS longitud_max
FROM pg_attribute a
JOIN pg_class c ON c.oid = a.attrelid
JOIN pg_namespace n ON n.oid = c.relnamespace
LEFT JOIN pg_type t ON t.oid = a.atttypid
LEFT JOIN information_schema.columns col
  ON col.table_schema = 'public'
 AND col.table_name = c.relname
 AND col.column_name = a.attname
WHERE n.nspname = 'public'
  AND a.attnum > 0
  AND NOT a.attisdropped
  AND (
    (c.relname = 'bloques_horarios' AND a.attname = 'estado')
    OR (c.relname = 'citas' AND a.attname = 'estado')
    OR (c.relname = 'derivaciones' AND a.attname = 'estado')
  )
ORDER BY tabla, columna;

-- ---------------------------------------------------------------------------
-- 5. ENUM nativos definidos en public (se espera 0 filas).
-- ---------------------------------------------------------------------------
SELECT
  t.typname AS tipo_enum,
  e.enumlabel AS valor,
  e.enumsortorder AS orden
FROM pg_type t
JOIN pg_enum e ON e.enumtypid = t.oid
JOIN pg_namespace n ON n.oid = t.typnamespace
WHERE n.nspname = 'public'
ORDER BY t.typname, e.enumsortorder;

-- ---------------------------------------------------------------------------
-- 6. Estado de RLS de las tablas existentes (se espera relrowsecurity = true).
-- ---------------------------------------------------------------------------
SELECT
  c.relname AS tabla,
  c.relrowsecurity AS rls_habilitado,
  c.relforcerowsecurity AS rls_forzado
FROM pg_class c
JOIN pg_namespace n ON n.oid = c.relnamespace
WHERE n.nspname = 'public'
  AND c.relkind = 'r'
  AND c.relname IN (
    'roles', 'usuarios', 'pacientes', 'representados', 'profesionales',
    'bloques_horarios', 'citas', 'derivaciones', 'controles_cronicos',
    'logs_auditoria'
  )
ORDER BY c.relname;

-- ---------------------------------------------------------------------------
-- 7. Conteo de filas por tabla (solo SELECT dinámico). Sirve para confirmar
--    que el padrón/seed de 002 no se ha aplicado todavía.
-- ---------------------------------------------------------------------------
DO $$
DECLARE
  v_tabla text;
  v_total bigint;
BEGIN
  FOREACH v_tabla IN ARRAY ARRAY[
    'roles', 'usuarios', 'pacientes', 'representados', 'profesionales',
    'bloques_horarios', 'citas', 'derivaciones', 'controles_cronicos',
    'logs_auditoria',
    'especialidades', 'plantillas_agenda', 'inasistencia_avisos',
    'notificaciones', 'info_posta', 'rondas_medicas', 'contactos_emergencia',
    'idempotencia', 'solicitudes_diferidas'
  ]
  LOOP
    IF EXISTS (
      SELECT 1 FROM information_schema.tables
      WHERE table_schema = 'public' AND table_name = v_tabla
    ) THEN
      EXECUTE format('SELECT count(*) FROM public.%I', v_tabla) INTO v_total;
      RAISE NOTICE 'public.%  ->  % fila(s)', v_tabla, v_total;
    ELSE
      RAISE NOTICE 'public.%  ->  TABLA AÚN NO EXISTE', v_tabla;
    END IF;
  END LOOP;
END $$;

-- ---------------------------------------------------------------------------
-- 8. Extensiones instaladas (información general del proyecto).
-- ---------------------------------------------------------------------------
SELECT extname, extversion
FROM pg_extension
ORDER BY extname;
