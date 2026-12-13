-- 007_estados.sql
-- Propósito: verificar los estados de la API sobre el schema REAL.
-- SOLO LECTURA + COMENTARIOS: NO crear ENUM nativo, NO ALTER TYPE,
-- NO INSERT en catálogos de tipos. Los estados son varchar en Supabase.
--
-- Los estados se guardan como texto porque app/models.py usa
-- SAEnum(..., native_enum=False, validate_strings=False). Eso evita tener que
-- hacer ALTER TYPE cuando REG-03 incorporó INASISTENCIA_AVISADA (20 caracteres).
-- Por lo tanto "insert de valores de estado si aplica" NO APLICA aquí: no
-- existe catálogo de valores que insertar.

-- ---------------------------------------------------------------------------
-- 1. Tipos reales de las columnas de estado (se espera character varying).
--    typtype = 'e' significaría ENUM nativo; 'b' es tipo base (varchar/text).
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
    OR (c.relname = 'notificaciones' AND a.attname = 'estado')
    OR (c.relname = 'solicitudes_diferidas' AND a.attname = 'estado')
  )
ORDER BY tabla, columna;

-- ---------------------------------------------------------------------------
-- 2. Comprobación de capacidad: 'INASISTENCIA_AVISADA' mide 20 caracteres.
--    Si longitud_max es NULL, la columna no tiene límite y también cabe.
-- ---------------------------------------------------------------------------
SELECT
  table_name,
  column_name,
  data_type,
  character_maximum_length AS longitud_max,
  length('INASISTENCIA_AVISADA') AS longitud_requerida,
  CASE
    WHEN character_maximum_length IS NULL THEN 'CABE (sin límite)'
    WHEN character_maximum_length >= length('INASISTENCIA_AVISADA')
      THEN 'CABE'
    ELSE 'NO CABE: revisar columna'
  END AS resultado
FROM information_schema.columns
WHERE table_schema = 'public'
  AND (
    (table_name = 'bloques_horarios' AND column_name = 'estado')
    OR (table_name = 'citas' AND column_name = 'estado')
    OR (table_name = 'derivaciones' AND column_name = 'estado')
  )
ORDER BY table_name;

-- ---------------------------------------------------------------------------
-- 3. Estados actualmente almacenados (las tablas están vacías: 0 filas).
--    Consultas de solo lectura; no se inserta ni se corrige nada.
-- ---------------------------------------------------------------------------
SELECT DISTINCT estado FROM public.bloques_horarios ORDER BY estado;
SELECT DISTINCT estado FROM public.citas ORDER BY estado;
SELECT DISTINCT estado FROM public.derivaciones ORDER BY estado;

-- ---------------------------------------------------------------------------
-- 4. Valores que la API puede escribir (documentación ejecutable).
--    Los tres primeros grupos afectan a columnas reales de estado; los dos
--    últimos corresponden a tablas nuevas (estados de texto, sin ENUM).
-- ---------------------------------------------------------------------------
SELECT 'bloques_horarios.estado' AS columna, valor, length(valor) AS largo
FROM (VALUES
  ('DISPONIBLE'), ('BLOQUEADO'), ('RESERVADO')
) AS v(valor)
UNION ALL
SELECT 'citas.estado', valor, length(valor)
FROM (VALUES
  ('RESERVADA'), ('CONFIRMADA'), ('CANCELADA'), ('REPROGRAMADA'),
  ('INASISTENCIA'), ('INASISTENCIA_AVISADA'), ('ATENDIDA')
) AS v(valor)
UNION ALL
SELECT 'derivaciones.estado', valor, length(valor)
FROM (VALUES
  ('SOLICITADA'), ('CONFIRMADA'), ('ATENDIDA'), ('RECHAZADA')
) AS v(valor)
UNION ALL
SELECT 'solicitudes_diferidas.estado', valor, length(valor)
FROM (VALUES
  ('PENDIENTE'), ('PROCESADA'), ('CONFLICTO'), ('ERROR')
) AS v(valor)
ORDER BY columna, largo, valor;

-- ---------------------------------------------------------------------------
-- 5. Aviso automático (solo RAISE, sin cambios): alerta si apareciera un ENUM
--    nativo o una varchar demasiado corta para INASISTENCIA_AVISADA.
-- ---------------------------------------------------------------------------
DO $$
DECLARE
  v_registro record;
BEGIN
  FOR v_registro IN
    SELECT
      c.relname AS tabla,
      a.attname AS columna,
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
  LOOP
    IF v_registro.tipo_base = 'e' THEN
      RAISE WARNING '%.% es ENUM nativo; NO se aplica ALTER TYPE (la API usa texto)',
        v_registro.tabla, v_registro.columna;
    ELSIF v_registro.longitud_max IS NOT NULL
          AND v_registro.longitud_max < 20 THEN
      RAISE WARNING '%.% es varchar(%): INASISTENCIA_AVISADA (20) NO cabe; revisar antes de desplegar',
        v_registro.tabla, v_registro.columna, v_registro.longitud_max;
    ELSE
      RAISE NOTICE '%.% admite estados en texto (longitud_max=%)',
        v_registro.tabla, v_registro.columna,
        coalesce(v_registro.longitud_max::text, 'sin límite');
    END IF;
  END LOOP;
END $$;

-- Fin del archivo. No hay DDL: los estados se gestionan como cadenas.
