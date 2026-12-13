-- 008_otp.sql
-- RF-12 / HU-04C: confirmación de la reserva con código OTP.
-- IMPORTANTE: este archivo NO se ejecuta automáticamente. Revisar y aplicar
-- manualmente desde el Dashboard de Supabase, después de 001..007.
-- Idempotente: CREATE TABLE IF NOT EXISTS + ADD COLUMN IF NOT EXISTS
--              + CREATE INDEX IF NOT EXISTS + DROP/CREATE POLICY.

-- La cita queda PENDIENTE_OTP hasta que el usuario ingresa el código.
-- `confirmada_en` guarda el instante de la confirmación definitiva.
ALTER TABLE public.citas
  ADD COLUMN IF NOT EXISTS confirmada_en timestamptz;

-- Códigos de un solo uso. NUNCA se guarda el código en texto plano:
-- codigo_hash = SHA256(SECRET_KEY:id_cita:código), con SECRET_KEY del backend.
CREATE TABLE IF NOT EXISTS public.otp_citas (
  id_otp       bigserial PRIMARY KEY,
  id_cita      integer NOT NULL REFERENCES public.citas(id_cita) ON DELETE CASCADE,
  id_usuario   integer NOT NULL REFERENCES public.usuarios(id_usuario),
  codigo_hash  varchar(128) NOT NULL,
  canal        varchar(10) NOT NULL DEFAULT 'EMAIL',
  intentos     integer NOT NULL DEFAULT 0,
  reenvios     integer NOT NULL DEFAULT 0,
  usado        boolean NOT NULL DEFAULT false,
  creada_en    timestamptz NOT NULL DEFAULT now(),
  expira_en    timestamptz NOT NULL
);

CREATE INDEX IF NOT EXISTS ix_otp_citas_vigente
  ON public.otp_citas (id_cita, usado, expira_en);
CREATE INDEX IF NOT EXISTS ix_otp_citas_usuario
  ON public.otp_citas (id_usuario);
CREATE INDEX IF NOT EXISTS ix_otp_citas_expira
  ON public.otp_citas (expira_en);

-- Los estados son varchar (sin ENUM nativo), por lo que no hay ALTER TYPE.
-- valores nuevos usados por la API: PENDIENTE_OTP, PROPUESTA_VENCIDA.

-- Defensa en profundidad: el backend conecta con rol postgres y no se ve
-- afectado; la app Flutter NUNCA debe leer/escribir esta tabla directo.
ALTER TABLE public.otp_citas ENABLE ROW LEVEL SECURITY;

DO $$
BEGIN
  DROP POLICY IF EXISTS sin_acceso_directo_otp_citas ON public.otp_citas;
  CREATE POLICY sin_acceso_directo_otp_citas ON public.otp_citas
    FOR ALL TO authenticated USING (false) WITH CHECK (false);
END $$;

-- Verificación rápida (solo lectura):
-- SELECT column_name FROM information_schema.columns
--  WHERE table_schema='public' AND table_name='citas' AND column_name='confirmada_en';
-- SELECT count(*) FROM public.otp_citas;
