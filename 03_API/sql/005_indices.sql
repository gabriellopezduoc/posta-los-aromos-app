-- 005_indices.sql
-- Propósito: índices de apoyo para las búsquedas frecuentes de la API, usando
-- siempre los nombres REALES de tablas y columnas de Supabase.
-- Idempotente: CREATE INDEX IF NOT EXISTS.
-- Ejecutar DESPUÉS de 002, 003 y 004 (algunas columnas son nuevas).
-- Revisar con EXPLAIN antes de aplicar en producción si las tablas crecen.

-- Usuarios y padrón: Rut ya tiene UNIQUE, pero estos índices cubren además
-- los filtros por vigencia/activo que hace la API.
CREATE INDEX IF NOT EXISTS ix_usuarios_rut_activo
  ON public.usuarios (rut, activo);
CREATE INDEX IF NOT EXISTS ix_usuarios_rol_activo
  ON public.usuarios (id_rol, activo);
CREATE INDEX IF NOT EXISTS ix_pacientes_rut_vigente
  ON public.pacientes (rut, inscripcion_activa);
CREATE INDEX IF NOT EXISTS ix_representados_rut
  ON public.representados (rut);
CREATE INDEX IF NOT EXISTS ix_representados_cuidador_activo
  ON public.representados (id_cuidador, activo);

-- Agenda: búsqueda por profesional/fecha/estado y por rango de fechas.
CREATE INDEX IF NOT EXISTS ix_bloques_profesional_fecha
  ON public.bloques_horarios (id_profesional, fecha);
CREATE INDEX IF NOT EXISTS ix_bloques_fecha_estado
  ON public.bloques_horarios (fecha, estado);
CREATE INDEX IF NOT EXISTS ix_plantillas_profesional_activo
  ON public.plantillas_agenda (profesional_id, activo);

-- Citas: por paciente (solicitante), paciente del padrón, profesional,
-- estado, cupo y fecha de agendamiento.
CREATE INDEX IF NOT EXISTS ix_citas_solicitante_estado
  ON public.citas (id_solicitante, estado);
CREATE INDEX IF NOT EXISTS ix_citas_paciente_estado
  ON public.citas (id_paciente, estado);
CREATE INDEX IF NOT EXISTS ix_citas_profesional_fecha
  ON public.citas (profesional_id, fecha_agendamiento DESC);
CREATE INDEX IF NOT EXISTS ix_citas_bloque
  ON public.citas (id_bloque);
CREATE INDEX IF NOT EXISTS ix_citas_estado_fecha
  ON public.citas (estado, fecha_agendamiento DESC);
CREATE INDEX IF NOT EXISTS ix_citas_familiar
  ON public.citas (familiar_id);

-- Avisos de inasistencia y notificaciones.
CREATE INDEX IF NOT EXISTS ix_inasistencia_cita
  ON public.inasistencia_avisos (hora_id);
CREATE INDEX IF NOT EXISTS ix_inasistencia_usuario
  ON public.inasistencia_avisos (usuario_id);
CREATE INDEX IF NOT EXISTS ix_notificaciones_usuario_fecha
  ON public.notificaciones (usuario_id, enviada_en DESC);
CREATE INDEX IF NOT EXISTS ix_notificaciones_cita
  ON public.notificaciones (hora_id);

-- Seguimiento clínico.
CREATE INDEX IF NOT EXISTS ix_derivaciones_paciente_fecha
  ON public.derivaciones (id_paciente, fecha_solicitud DESC);
CREATE INDEX IF NOT EXISTS ix_derivaciones_usuario
  ON public.derivaciones (usuario_id, fecha_solicitud DESC);
CREATE INDEX IF NOT EXISTS ix_derivaciones_estado
  ON public.derivaciones (estado);
CREATE INDEX IF NOT EXISTS ix_derivaciones_profesional_origen
  ON public.derivaciones (id_profesional_origen);
CREATE INDEX IF NOT EXISTS ix_controles_proxima
  ON public.controles_cronicos (activo, proxima_fecha)
  WHERE activo = true;
CREATE INDEX IF NOT EXISTS ix_controles_usuario
  ON public.controles_cronicos (usuario_id);

-- Idempotencia y cola diferida (la clave ya tiene UNIQUE; se indexa además
-- por operación para auditoría del reintento).
CREATE INDEX IF NOT EXISTS ix_idempotencia_clave
  ON public.idempotencia (clave);
CREATE INDEX IF NOT EXISTS ix_idempotencia_operacion
  ON public.idempotencia (operacion, creada_en DESC);
CREATE INDEX IF NOT EXISTS ix_solicitudes_operacion
  ON public.solicitudes_diferidas (operacion, estado);

-- Información pública (HU-11).
CREATE INDEX IF NOT EXISTS ix_rondas_activas
  ON public.rondas_medicas (activo, dia_semana)
  WHERE activo = true;
CREATE INDEX IF NOT EXISTS ix_contactos_orden
  ON public.contactos_emergencia (activo, orden);
