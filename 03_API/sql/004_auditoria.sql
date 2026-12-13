-- 004_auditoria.sql
-- Propósito: completar la tabla REAL de auditoría (RNF-05).
-- IMPORTANTE: NO crear audit_log. En app/models.py, AuditLog ya está mapeado a
-- public.logs_auditoria (id -> id_log, detalles -> detalle,
-- usuario_id -> id_usuario). Tampoco se crean aquí notificaciones ni
-- inasistencia_avisos: ambas se crean una sola vez en 002_seed.sql.
-- Idempotente: ADD COLUMN IF NOT EXISTS + CREATE INDEX IF NOT EXISTS.

-- Columnas nuevas que la API necesita y el schema real no tiene.
ALTER TABLE public.logs_auditoria
  ADD COLUMN IF NOT EXISTS usuario_rut varchar(12);
ALTER TABLE public.logs_auditoria
  ADD COLUMN IF NOT EXISTS entidad varchar(60);
ALTER TABLE public.logs_auditoria
  ADD COLUMN IF NOT EXISTS entidad_id varchar(60);
ALTER TABLE public.logs_auditoria
  ADD COLUMN IF NOT EXISTS ip varchar(64);

-- Índices de apoyo para las consultas de auditoría por fecha, usuario y
-- entidad. La escritura la hace el backend con su propio JWT; los clientes
-- nunca escriben en esta tabla.
CREATE INDEX IF NOT EXISTS ix_logs_auditoria_fecha
  ON public.logs_auditoria (fecha_hora DESC);
CREATE INDEX IF NOT EXISTS ix_logs_auditoria_usuario
  ON public.logs_auditoria (id_usuario);
CREATE INDEX IF NOT EXISTS ix_logs_auditoria_accion
  ON public.logs_auditoria (accion);
CREATE INDEX IF NOT EXISTS ix_logs_auditoria_entidad
  ON public.logs_auditoria (entidad, entidad_id);
CREATE INDEX IF NOT EXISTS ix_logs_auditoria_rut
  ON public.logs_auditoria (usuario_rut);

-- No se agrega REVOKE ni trigger de inmutabilidad: el backend se conecta con
-- el rol postgres y necesita INSERT (y a veces UPDATE) sobre esta tabla.
-- Si se desea traza inalterable, revisar primero los servicios de la API.
