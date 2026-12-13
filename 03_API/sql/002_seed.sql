-- 002_seed.sql
-- Propósito: agregar las columnas nuevas que la API necesita, crear las tablas
-- nuevas y sembrar catálogos mínimos sobre el esquema REAL de Supabase.
-- Idempotente: ADD COLUMN IF NOT EXISTS / CREATE TABLE IF NOT EXISTS / DO $$.
-- Ejecutar DESPUÉS de 001_verificacion.sql y ANTES de 003..007.
-- Referencia: docs/mapeo_supabase.md y app/models.py.
--
-- NOTA SOBRE LOS "ALIAS": en app/models.py, paciente_fk_id y
-- profesional_origen_id son NOMBRES PYTHON mapeados a columnas reales ya
-- existentes (id_paciente e id_profesional_origen). NO se crean columnas
-- físicas con esos nombres; los listeners before_insert resuelven los IDs.

-- ===========================================================================
-- PARTE 1. Columnas nuevas en tablas existentes
-- ===========================================================================

-- usuarios: el ORM usa nombres/apellidos/email/inscripcion_vigente/activo.
ALTER TABLE public.usuarios
  ADD COLUMN IF NOT EXISTS nombres varchar(120) NOT NULL DEFAULT '';
ALTER TABLE public.usuarios
  ADD COLUMN IF NOT EXISTS apellidos varchar(120) NOT NULL DEFAULT '';
ALTER TABLE public.usuarios
  ADD COLUMN IF NOT EXISTS email varchar(150) UNIQUE;
ALTER TABLE public.usuarios
  ADD COLUMN IF NOT EXISTS inscripcion_vigente boolean NOT NULL DEFAULT true;
ALTER TABLE public.usuarios
  ADD COLUMN IF NOT EXISTS activo boolean NOT NULL DEFAULT true;

-- pacientes: created_at del ORM se guarda como creado_en.
ALTER TABLE public.pacientes
  ADD COLUMN IF NOT EXISTS creado_en timestamptz NOT NULL DEFAULT now();

-- representados: datos del familiar; NO se crea paciente_fk_id (alias Python
-- de la columna real id_paciente, que ya existe y es NOT NULL).
ALTER TABLE public.representados
  ADD COLUMN IF NOT EXISTS rut varchar(12) NOT NULL DEFAULT '';
ALTER TABLE public.representados
  ADD COLUMN IF NOT EXISTS nombres varchar(120) NOT NULL DEFAULT '';
ALTER TABLE public.representados
  ADD COLUMN IF NOT EXISTS apellidos varchar(120) NOT NULL DEFAULT '';
ALTER TABLE public.representados
  ADD COLUMN IF NOT EXISTS fecha_nacimiento date;
ALTER TABLE public.representados
  ADD COLUMN IF NOT EXISTS activo boolean NOT NULL DEFAULT true;
ALTER TABLE public.representados
  ADD COLUMN IF NOT EXISTS creado_en timestamptz NOT NULL DEFAULT now();

-- profesionales: apellido y especialidad YA EXISTEN y son NOT NULL; solo se
-- agregan tipo, especialidad_id y activo. La FK a especialidades se añade más
-- abajo, después de crear esa tabla.
ALTER TABLE public.profesionales
  ADD COLUMN IF NOT EXISTS tipo varchar(20) NOT NULL DEFAULT 'MEDICO';
ALTER TABLE public.profesionales
  ADD COLUMN IF NOT EXISTS especialidad_id integer;
ALTER TABLE public.profesionales
  ADD COLUMN IF NOT EXISTS activo boolean NOT NULL DEFAULT true;

-- bloques_horarios: SIN columnas nuevas; solo la unicidad que declara el ORM
-- (UniqueConstraint uq_cupo sobre id_profesional, fecha, hora_inicio).
DO $$
BEGIN
  IF NOT EXISTS (
    SELECT 1 FROM pg_constraint
    WHERE conrelid = 'public.bloques_horarios'::regclass
      AND conname = 'uq_cupo'
  ) THEN
    ALTER TABLE public.bloques_horarios
      ADD CONSTRAINT uq_cupo UNIQUE (id_profesional, fecha, hora_inicio);
  END IF;
END $$;

-- Unicidad declarada en Familiar (id_cuidador, rut) sobre representados.
DO $$
BEGIN
  IF NOT EXISTS (
    SELECT 1 FROM pg_constraint
    WHERE conrelid = 'public.representados'::regclass
      AND conname = 'uq_familiar_tutor_rut'
  ) THEN
    ALTER TABLE public.representados
      ADD CONSTRAINT uq_familiar_tutor_rut UNIQUE (id_cuidador, rut);
  END IF;
END $$;

-- citas: id_bloque, id_paciente, id_solicitante, motivo_consulta, estado,
-- origen_agendamiento y fecha_agendamiento YA EXISTEN. familiar_id y
-- profesional_id son columnas nuevas con FK a tablas existentes.
ALTER TABLE public.citas
  ADD COLUMN IF NOT EXISTS familiar_id integer
    REFERENCES public.representados(id_representado);
ALTER TABLE public.citas
  ADD COLUMN IF NOT EXISTS profesional_id integer
    REFERENCES public.profesionales(id_profesional);
ALTER TABLE public.citas
  ADD COLUMN IF NOT EXISTS notas text;
ALTER TABLE public.citas
  ADD COLUMN IF NOT EXISTS reprogramada_en timestamptz;
ALTER TABLE public.citas
  ADD COLUMN IF NOT EXISTS cancelada_en timestamptz;
ALTER TABLE public.citas
  ADD COLUMN IF NOT EXISTS atendida_en timestamptz;
ALTER TABLE public.citas
  ADD COLUMN IF NOT EXISTS recordatorio_en timestamptz;
ALTER TABLE public.citas
  ADD COLUMN IF NOT EXISTS aviso_inasistencia boolean NOT NULL DEFAULT false;

-- derivaciones: establecimiento_destino, especialidad_requerida, diagnostico,
-- estado y fecha_solicitud YA EXISTEN. id_paciente e id_profesional_origen
-- también existen y son los alias Python (no se crean de nuevo).
ALTER TABLE public.derivaciones
  ADD COLUMN IF NOT EXISTS hora_id integer REFERENCES public.citas(id_cita);
ALTER TABLE public.derivaciones
  ADD COLUMN IF NOT EXISTS usuario_id integer
    REFERENCES public.usuarios(id_usuario);
ALTER TABLE public.derivaciones
  ADD COLUMN IF NOT EXISTS familiar_id integer
    REFERENCES public.representados(id_representado);
ALTER TABLE public.derivaciones
  ADD COLUMN IF NOT EXISTS observaciones text;
ALTER TABLE public.derivaciones
  ADD COLUMN IF NOT EXISTS confirmada_en timestamptz;
ALTER TABLE public.derivaciones
  ADD COLUMN IF NOT EXISTS atendida_en timestamptz;

-- controles_cronicos: programa, frecuencia_dias, proxima_fecha e id_paciente
-- YA EXISTEN (tipo/periodicidad_dias son alias Python de programa/frecuencia).
ALTER TABLE public.controles_cronicos
  ADD COLUMN IF NOT EXISTS usuario_id integer
    REFERENCES public.usuarios(id_usuario);
ALTER TABLE public.controles_cronicos
  ADD COLUMN IF NOT EXISTS familiar_id integer
    REFERENCES public.representados(id_representado);
ALTER TABLE public.controles_cronicos
  ADD COLUMN IF NOT EXISTS profesional_id integer
    REFERENCES public.profesionales(id_profesional);
ALTER TABLE public.controles_cronicos
  ADD COLUMN IF NOT EXISTS activo boolean NOT NULL DEFAULT true;
ALTER TABLE public.controles_cronicos
  ADD COLUMN IF NOT EXISTS notificado_en timestamptz;
ALTER TABLE public.controles_cronicos
  ADD COLUMN IF NOT EXISTS creado_en timestamptz NOT NULL DEFAULT now();

-- logs_auditoria: sus cuatro columnas nuevas (usuario_rut, entidad,
-- entidad_id, ip) se agregan en 004_auditoria.sql, ÚNICO lugar donde se
-- mantienen juntas las sentencias de auditoría. NO se crea audit_log:
-- AuditLog ya está mapeado a logs_auditoria en app/models.py.

-- ===========================================================================
-- PARTE 2. Tablas nuevas (creadas aquí, en un solo lugar)
-- ===========================================================================

CREATE TABLE IF NOT EXISTS public.especialidades (
  id          integer GENERATED BY DEFAULT AS IDENTITY PRIMARY KEY,
  nombre      varchar(120) NOT NULL UNIQUE,
  descripcion text
);

CREATE TABLE IF NOT EXISTS public.plantillas_agenda (
  id                integer GENERATED BY DEFAULT AS IDENTITY PRIMARY KEY,
  profesional_id    integer NOT NULL
    REFERENCES public.profesionales(id_profesional),
  dia_semana        integer NOT NULL CHECK (dia_semana BETWEEN 0 AND 6),
  hora_inicio       varchar(5) NOT NULL
    CHECK (hora_inicio ~ '^([01][0-9]|2[0-3]):[0-5][0-9]$'),
  hora_fin          varchar(5) NOT NULL
    CHECK (hora_fin ~ '^([01][0-9]|2[0-3]):[0-5][0-9]$'),
  duracion_minutos  integer NOT NULL DEFAULT 30,
  activo            boolean NOT NULL DEFAULT true
);

CREATE TABLE IF NOT EXISTS public.inasistencia_avisos (
  id          integer GENERATED BY DEFAULT AS IDENTITY PRIMARY KEY,
  hora_id     integer NOT NULL REFERENCES public.citas(id_cita),
  usuario_id  integer NOT NULL REFERENCES public.usuarios(id_usuario),
  motivo      text,
  avisada_en  timestamptz NOT NULL DEFAULT now()
);

CREATE TABLE IF NOT EXISTS public.notificaciones (
  id          integer GENERATED BY DEFAULT AS IDENTITY PRIMARY KEY,
  usuario_id  integer REFERENCES public.usuarios(id_usuario),
  hora_id     integer REFERENCES public.citas(id_cita),
  canal       varchar(20) NOT NULL DEFAULT 'PUSH',
  tipo        varchar(40) NOT NULL,
  mensaje     text NOT NULL,
  estado      varchar(20) NOT NULL DEFAULT 'ENVIADA',
  enviada_en  timestamptz NOT NULL DEFAULT now()
);

CREATE TABLE IF NOT EXISTS public.info_posta (
  id          integer GENERATED BY DEFAULT AS IDENTITY PRIMARY KEY,
  nombre      varchar(150) NOT NULL,
  direccion   varchar(200),
  telefono    varchar(40),
  email       varchar(150),
  horario     varchar(150),
  descripcion text,
  latitud     double precision,
  longitud    double precision,
  activo      boolean NOT NULL DEFAULT true
);

CREATE TABLE IF NOT EXISTS public.rondas_medicas (
  id              integer GENERATED BY DEFAULT AS IDENTITY PRIMARY KEY,
  nombre          varchar(150) NOT NULL,
  profesional_id  integer REFERENCES public.profesionales(id_profesional),
  dia_semana      integer CHECK (dia_semana BETWEEN 0 AND 6),
  hora_inicio     varchar(5)
    CHECK (hora_inicio ~ '^([01][0-9]|2[0-3]):[0-5][0-9]$'),
  hora_fin        varchar(5)
    CHECK (hora_fin ~ '^([01][0-9]|2[0-3]):[0-5][0-9]$'),
  comuna          varchar(120),
  sector          varchar(120),
  activo          boolean NOT NULL DEFAULT true
);

CREATE TABLE IF NOT EXISTS public.contactos_emergencia (
  id          integer GENERATED BY DEFAULT AS IDENTITY PRIMARY KEY,
  nombre      varchar(120) NOT NULL,
  telefono    varchar(40) NOT NULL,
  descripcion text,
  orden       integer NOT NULL DEFAULT 0,
  activo      boolean NOT NULL DEFAULT true
);

-- FK diferida: profesionales.especialidad_id -> especialidades.id. Se añade
-- aquí porque la columna se creó en la Parte 1 y la tabla en la Parte 2.
DO $$
BEGIN
  IF NOT EXISTS (
    SELECT 1 FROM pg_constraint
    WHERE conrelid = 'public.profesionales'::regclass
      AND conname = 'fk_profesionales_especialidad'
  ) THEN
    ALTER TABLE public.profesionales
      ADD CONSTRAINT fk_profesionales_especialidad
      FOREIGN KEY (especialidad_id) REFERENCES public.especialidades(id);
  END IF;
END $$;

-- ===========================================================================
-- PARTE 3. Seed idempotente
-- ===========================================================================

-- Roles con IDs FIJOS: RolDB en app/models.py traduce
-- PACIENTE=1, FAMILIAR=2, SALUD=3, ADMIN=4. El esquema está vacío; si ya
-- existiera un nombre con otro ID, revisarlo manualmente antes de continuar.
DO $$
BEGIN
  IF NOT EXISTS (SELECT 1 FROM public.roles WHERE id_rol = 1)
     AND NOT EXISTS (SELECT 1 FROM public.roles WHERE nombre = 'PACIENTE') THEN
    INSERT INTO public.roles (id_rol, nombre) VALUES (1, 'PACIENTE');
  END IF;
  IF NOT EXISTS (SELECT 1 FROM public.roles WHERE id_rol = 2)
     AND NOT EXISTS (SELECT 1 FROM public.roles WHERE nombre = 'FAMILIAR') THEN
    INSERT INTO public.roles (id_rol, nombre) VALUES (2, 'FAMILIAR');
  END IF;
  IF NOT EXISTS (SELECT 1 FROM public.roles WHERE id_rol = 3)
     AND NOT EXISTS (SELECT 1 FROM public.roles WHERE nombre = 'SALUD') THEN
    INSERT INTO public.roles (id_rol, nombre) VALUES (3, 'SALUD');
  END IF;
  IF NOT EXISTS (SELECT 1 FROM public.roles WHERE id_rol = 4)
     AND NOT EXISTS (SELECT 1 FROM public.roles WHERE nombre = 'ADMIN') THEN
    INSERT INTO public.roles (id_rol, nombre) VALUES (4, 'ADMIN');
  END IF;
END $$;

-- Alinear la secuencia de roles con los cuatro IDs fijos, para que un futuro
-- INSERT sin id_rol no colisione con 1..4. Se prefiere el nombre clásico
-- roles_id_rol_seq; si no existe, se detecta la secuencia real (serial o
-- identity) mediante pg_get_serial_sequence. Si id_rol no tiene secuencia,
-- solo se avisa: no hay nada que ajustar.
DO $$
DECLARE
  v_secuencia text;
BEGIN
  IF to_regclass('public.roles_id_rol_seq') IS NOT NULL THEN
    v_secuencia := 'public.roles_id_rol_seq';
  ELSE
    v_secuencia := pg_get_serial_sequence('public.roles', 'id_rol');
  END IF;

  IF v_secuencia IS NULL THEN
    RAISE NOTICE 'roles.id_rol no tiene secuencia asociada; no se aplica setval.';
  ELSE
    EXECUTE format(
      'SELECT setval(%L, GREATEST((SELECT max(id_rol) FROM public.roles), 4), true)',
      v_secuencia
    );
    RAISE NOTICE 'Secuencia % alineada con el máximo de roles (mínimo 4).', v_secuencia;
  END IF;
END $$;

-- REG-01: padrón simulado = tabla real public.pacientes (ANTES 'padron').
-- Los mismos seis RUTs de app/database.py::RUTS_PADRON.
INSERT INTO public.pacientes
  (rut, nombre, apellido, fecha_nacimiento, direccion, inscripcion_activa)
VALUES
  ('12345678-5', 'Admin',    'Los Aromos', DATE '1980-01-01', 'Sector Central, Los Aromos', true),
  ('11111111-1', 'Ana',      'Pérez',      DATE '1990-05-10', 'Sector Central, Los Aromos', true),
  ('22222222-2', 'Carlos',   'Ruiz',       DATE '1985-03-22', 'Sector El Almendro, Los Aromos', true),
  ('33333333-3', 'Familiar', 'Demo',       DATE '1975-07-15', 'Sector Central, Los Aromos', true),
  ('87654321-4', 'María',    'González',   DATE '1992-11-08', 'Sector La Ladera, Los Aromos', true),
  ('76543210-3', 'José',     'Muñoz',      DATE '1988-09-30', 'Sector El Almendro, Los Aromos', true)
ON CONFLICT (rut) DO NOTHING;

-- ---------------------------------------------------------------------------
-- Usuarios demo (necesarios aunque AUTO_SEED=false)
-- ---------------------------------------------------------------------------
-- Con AUTO_SEED=false, app/database.py NO siembra usuarios en Supabase, así
-- que se crean aquí. pgcrypto (extensión disponible en Supabase) genera el
-- hash bcrypt en SQL con crypt(clave, gen_salt('bf', 10)), cuyo prefijo es
-- $2a$. passlib/bcrypt valida ese formato sin cambios: verify_password() de
-- app/security.py acepta hashes $2a$, $2b$ y $2y$ para claves ASCII, que es
-- el caso de estas claves de demostración. No se guarda la clave en texto
-- plano, solo el hash (60 caracteres) en password_hash.
--
-- Se calcula el hash solo si el RUT no existe, para no sobrescribir una clave
-- ya configurada por el usuario. Los seis RUTs del padrón (incluidos estos
-- cuatro) ya se insertaron arriba en public.pacientes, que es lo que esperan
-- los listeners before_insert de app/models.py.
CREATE EXTENSION IF NOT EXISTS pgcrypto;

DO $$
DECLARE
  v_esquema_pgcrypto text;
  v_hash text;
BEGIN
  -- En Supabase pgcrypto suele estar en el schema 'extensions'; resolverlo
  -- dinámicamente evita depender de que esté en el search_path.
  SELECT n.nspname
    INTO v_esquema_pgcrypto
  FROM pg_extension e
  JOIN pg_namespace n ON n.oid = e.extnamespace
  WHERE e.extname = 'pgcrypto';

  IF v_esquema_pgcrypto IS NULL THEN
    RAISE EXCEPTION 'pgcrypto no está disponible: no se pueden sembrar los usuarios demo.';
  END IF;

  -- 12345678-5 -> ADMIN (id_rol = 4)
  IF NOT EXISTS (SELECT 1 FROM public.usuarios WHERE rut = '12345678-5') THEN
    EXECUTE format(
      'SELECT %I.crypt(%L, %I.gen_salt(%L, 10))',
      v_esquema_pgcrypto, 'admin123', v_esquema_pgcrypto, 'bf'
    ) INTO v_hash;
    INSERT INTO public.usuarios
      (rut, telefono, password_hash, id_rol, nombres, apellidos, inscripcion_vigente, activo)
    VALUES ('12345678-5', '+56911111111', v_hash, 4, 'Admin', 'Los Aromos', true, true);
  END IF;

  -- 11111111-1 -> PACIENTE (id_rol = 1)
  IF NOT EXISTS (SELECT 1 FROM public.usuarios WHERE rut = '11111111-1') THEN
    EXECUTE format(
      'SELECT %I.crypt(%L, %I.gen_salt(%L, 10))',
      v_esquema_pgcrypto, 'paciente123', v_esquema_pgcrypto, 'bf'
    ) INTO v_hash;
    INSERT INTO public.usuarios
      (rut, telefono, password_hash, id_rol, nombres, apellidos, inscripcion_vigente, activo)
    VALUES ('11111111-1', '+56922222222', v_hash, 1, 'Ana', 'Pérez', true, true);
  END IF;

  -- 22222222-2 -> SALUD (id_rol = 3)
  IF NOT EXISTS (SELECT 1 FROM public.usuarios WHERE rut = '22222222-2') THEN
    EXECUTE format(
      'SELECT %I.crypt(%L, %I.gen_salt(%L, 10))',
      v_esquema_pgcrypto, 'salud123', v_esquema_pgcrypto, 'bf'
    ) INTO v_hash;
    INSERT INTO public.usuarios
      (rut, telefono, password_hash, id_rol, nombres, apellidos, inscripcion_vigente, activo)
    VALUES ('22222222-2', '+56933333333', v_hash, 3, 'Carlos', 'Ruiz', true, true);
  END IF;

  -- 33333333-3 -> FAMILIAR (id_rol = 2)
  IF NOT EXISTS (SELECT 1 FROM public.usuarios WHERE rut = '33333333-3') THEN
    EXECUTE format(
      'SELECT %I.crypt(%L, %I.gen_salt(%L, 10))',
      v_esquema_pgcrypto, 'familiar123', v_esquema_pgcrypto, 'bf'
    ) INTO v_hash;
    INSERT INTO public.usuarios
      (rut, telefono, password_hash, id_rol, nombres, apellidos, inscripcion_vigente, activo)
    VALUES ('33333333-3', '+56944444444', v_hash, 2, 'Familiar', 'Demo', true, true);
  END IF;
END $$;

-- Agenda base: especialidad, profesional, plantilla y ronda. apellido y
-- especialidad de profesionales son NOT NULL en el schema real: se rellenan.
INSERT INTO public.especialidades (nombre, descripcion)
VALUES ('Medicina general', 'Atención primaria en la posta rural')
ON CONFLICT (nombre) DO NOTHING;

INSERT INTO public.profesionales
  (nombre, apellido, especialidad, tipo, especialidad_id, activo)
SELECT
  'Dra. Elisa Muñoz', 'Muñoz', 'Medicina general', 'MEDICO', e.id, true
FROM public.especialidades e
WHERE e.nombre = 'Medicina general'
  AND NOT EXISTS (
    SELECT 1 FROM public.profesionales p
    WHERE p.nombre = 'Dra. Elisa Muñoz'
  );

INSERT INTO public.plantillas_agenda
  (profesional_id, dia_semana, hora_inicio, hora_fin, duracion_minutos, activo)
SELECT p.id_profesional, 0, '08:00', '12:00', 30, true
FROM public.profesionales p
WHERE p.nombre = 'Dra. Elisa Muñoz'
  AND NOT EXISTS (
    SELECT 1 FROM public.plantillas_agenda t
    WHERE t.profesional_id = p.id_profesional
      AND t.dia_semana = 0
      AND t.hora_inicio = '08:00'
  );

INSERT INTO public.rondas_medicas
  (nombre, profesional_id, dia_semana, hora_inicio, hora_fin, comuna, sector, activo)
SELECT
  'Ronda sector El Almendro', p.id_profesional, 2, '09:00', '13:00',
  'Los Aromos', 'El Almendro', true
FROM public.profesionales p
WHERE p.nombre = 'Dra. Elisa Muñoz'
  AND NOT EXISTS (
    SELECT 1 FROM public.rondas_medicas r
    WHERE r.nombre = 'Ronda sector El Almendro'
  );

-- HU-11: información pública y contactos de emergencia.
INSERT INTO public.info_posta
  (nombre, direccion, telefono, email, horario, descripcion, latitud, longitud, activo)
SELECT
  'Posta Rural Los Aromos', 'Sector Central, Los Aromos', '+56 2 1234 5678',
  'posta@losaromos.cl', 'Lunes a viernes, 08:00 a 17:00',
  'Atención primaria de salud para la comuna rural de Los Aromos.',
  -33.4489, -70.6693, true
WHERE NOT EXISTS (
  SELECT 1 FROM public.info_posta WHERE nombre = 'Posta Rural Los Aromos'
);

INSERT INTO public.contactos_emergencia (nombre, telefono, descripcion, orden)
SELECT 'SAMU', '131', 'Emergencias médicas', 1
WHERE NOT EXISTS (SELECT 1 FROM public.contactos_emergencia WHERE telefono = '131');

INSERT INTO public.contactos_emergencia (nombre, telefono, descripcion, orden)
SELECT 'Bomberos', '132', 'Incendios y rescate', 2
WHERE NOT EXISTS (SELECT 1 FROM public.contactos_emergencia WHERE telefono = '132');

INSERT INTO public.contactos_emergencia (nombre, telefono, descripcion, orden)
SELECT 'Carabineros', '133', 'Seguridad pública', 3
WHERE NOT EXISTS (SELECT 1 FROM public.contactos_emergencia WHERE telefono = '133');

-- Verificación rápida del seed (solo lectura).
SELECT 'roles' AS tabla, count(*) AS filas FROM public.roles
UNION ALL SELECT 'pacientes', count(*) FROM public.pacientes
UNION ALL SELECT 'usuarios', count(*) FROM public.usuarios
UNION ALL SELECT 'especialidades', count(*) FROM public.especialidades
UNION ALL SELECT 'profesionales', count(*) FROM public.profesionales
UNION ALL SELECT 'plantillas_agenda', count(*) FROM public.plantillas_agenda
UNION ALL SELECT 'info_posta', count(*) FROM public.info_posta
UNION ALL SELECT 'contactos_emergencia', count(*) FROM public.contactos_emergencia
ORDER BY tabla;
