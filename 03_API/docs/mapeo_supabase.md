# Mapeo API ↔ schema real de Supabase

Documento de trazabilidad para el traspaso a Supabase. La API mantiene **sin cambios**
sus nombres de atributos Python y sus contratos HTTP; `app/models.py` los mapea a las
tablas/columnas que realmente existen en el proyecto.

Schema observado vía MCP (read-only) el 2026-11-17:
`roles`, `usuarios`, `pacientes`, `representados`, `profesionales`, `bloques_horarios`,
`citas`, `derivaciones`, `controles_cronicos`, `logs_auditoria` (todas con RLS y vacías).

## 1. Correspondencia de tablas

| Clase ORM (Python) | Tabla real | Correspondencia principal |
|---|---|---|
| `RolCatalogo` | `roles` | `id` → `id_rol` |
| `Padron` | `pacientes` | `id` → `id_paciente`, `nombres` → `nombre`, `apellidos` → `apellido`, `vigente` → `inscripcion_activa` |
| `Usuario` | `usuarios` | `id` → `id_usuario`, `celular` → `telefono`, `rol` → `id_rol`, `created_at` → `fecha_creacion` |
| `Familiar` | `representados` | `id` → `id_representado`, `tutor_id` → `id_cuidador` |
| `Especialidad` | `especialidades` | tabla nueva (no existe en Supabase) |
| `Profesional` | `profesionales` | `id` → `id_profesional` |
| `PlantillaAgenda` | `plantillas_agenda` | tabla nueva; `profesional_id` → `id_profesional` |
| `Cupo` | `bloques_horarios` | `id` → `id_bloque`, `profesional_id` → `id_profesional` |
| `HoraMedica` | `citas` | `id` → `id_cita`, `cupo_id` → `id_bloque`, `paciente_id` → `id_solicitante`, `motivo` → `motivo_consulta`, `creada_en` → `fecha_agendamiento` |
| `InasistenciaAviso` | `inasistencia_avisos` | tabla nueva; `hora_id` → `id_cita` |
| `Derivacion` | `derivaciones` | `id` → `id_derivacion`, `centro_destino` → `establecimiento_destino`, `motivo` → `diagnostico`, `solicitada_en` → `fecha_solicitud` |
| `ControlPeriodico` | `controles_cronicos` | `id` → `id_control`, `tipo` → `programa`, `periodicidad_dias` → `frecuencia_dias` |
| `Notificacion` | `notificaciones` | tabla nueva; `hora_id` → `id_cita`. El código OTP **no** se guarda aquí |
| `OtpCita` | `otp_citas` | tabla nueva (RF-12); `id` → `id_otp`, `hora_id` → `id_cita`, `usuario_id` → `id_usuario`, `codigo_hash` = SHA-256 con `SECRET_KEY` |
| `Idempotencia` | `idempotencia` | tabla nueva; `usuario_id` → `id_usuario` |
| `SolicitudDiferida` | `solicitudes_diferidas` | tabla nueva; `usuario_id` → `id_usuario` |
| `AuditLog` | `logs_auditoria` | `id` → `id_log`, `detalles` → `detalle`, `usuario_id` → `id_usuario` |
| `InfoPosta` | `info_posta` | tabla nueva |
| `RondaMedica` | `rondas_medicas` | tabla nueva; `profesional_id` → `id_profesional` |
| `ContactoEmergencia` | `contactos_emergencia` | tabla nueva |

## 2. Columnas nuevas requeridas (SQL complementario)

Solo se agregan columnas que la API necesita y el schema real no tiene. Ninguna
modify el significado de las columnas existentes.

- `usuarios`: `nombres`, `apellidos`, `email`, `inscripcion_vigente`, `activo`.
- `pacientes`: `creado_en`.
- `representados`: `rut`, `nombres`, `apellidos`, `fecha_nacimiento`, `activo`, `creado_en`,
  más `paciente_fk_id` (alias de `id_paciente` expuesto al ORM).
- `profesionales`: `tipo`, `especialidad_id`, `activo`.
- `bloques_horarios`: índice único `(id_profesional, fecha, hora_inicio)`.
- `citas`: `familiar_id`, `profesional_id`, `notas`, `reprogramada_en`, `cancelada_en`,
  `atendida_en`, `recordatorio_en`, `aviso_inasistencia`, más `paciente_fk_id`
  (alias de `id_paciente` expuesto al ORM) y `confirmada_en` (RF-12, `008_otp.sql`).
- `otp_citas`: tabla nueva de RF-12 (`008_otp.sql`), con `id_cita`, `id_usuario`,
  `codigo_hash`, `canal`, `intentos`, `reenvios`, `usado`, `creada_en`, `expira_en`.
  Estados nuevos de `citas` (varchar): `PENDIENTE_OTP`, `PROPUESTA_VENCIDA`.
- `derivaciones`: `hora_id`, `usuario_id`, `familiar_id`, `observaciones`, `confirmada_en`,
  `atendida_en`, más `paciente_fk_id` y `profesional_origen_id` (alias de columnas reales).
- `controles_cronicos`: `usuario_id`, `familiar_id`, `profesional_id`, `activo`,
  `notificado_en`, `creado_en`, más `paciente_fk_id`.
- `logs_auditoria`: `usuario_rut`, `entidad`, `entidad_id`, `ip`.

## 3. Reglas especiales

- `Usuario.rol` se guarda en `usuarios.id_rol` mediante un `TypeDecorator`:
  `PACIENTE=1, FAMILIAR=2, SALUD=3, ADMIN=4`. El SQL de seed inserta `roles` con esos IDs.
- `Cupo.hora_inicio` / `hora_fin` se guardan en columnas `time` y se exponen como
  strings `"HH:MM"` mediante un `TypeDecorator`.
- Las columnas `timestamptz` se exponen como `datetime` naive UTC (convierte el driver
  a con conciencia de zona y el ORM la quita) para no cambiar `app/scheduling.py`.
- Los estados siguen siendo cadenas (`varchar`), no ENUM nativo de Postgres, para
  permitir `INASISTENCIA_AVISADA` sin `ALTER TYPE`.
- Las FK `id_paciente` / `id_profesional_origen` NOT NULL se resuelven con listeners
  `before_insert` que buscan (o crean) el `pacientes` correspondiente por RUT. Así
  los servicios no necesitan cambios.

## 4. Orden de ejecución en el Dashboard

1. `001_verificacion.sql` (solo lectura, actualizado a las tablas reales)
2. `002_seed.sql` (columnas nuevas en tablas existentes + tablas nuevas + datos demo)
3. `003_idempotencia.sql` (idempotencia y cola diferida con FKs reales)
4. `004_auditoria.sql` (columnas en `logs_auditoria` + notificaciones + inasistencias)
5. `005_indices.sql` (índices de apoyo)
6. `006_rls.sql` (RLS defensivo en tablas nuevas)
7. `007_estados.sql` (verificación de estados; sin ENUM nativo)
8. `008_otp.sql` (`citas.confirmada_en`, tabla `otp_citas`, índices y RLS sin acceso directo)

Los SQL son idempotentes. El agente **no los ejecuta**: se entregan para revisión
y ejecución manual del usuario.
