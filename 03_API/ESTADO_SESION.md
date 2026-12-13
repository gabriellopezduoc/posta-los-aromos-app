# Estado de sesión — MediApp Los Aromos

Documento de traspaso para retomar el trabajo en una nueva sesión de OpenCode.
**No contiene secretos**: la credencial de Supabase y la `SECRET_KEY` solo se mencionan por su longitud.

---

## 1. Objetivo general

Construir primero la **API FastAPI** del prototipo MediApp Los Aromos con todos los endpoints
clave funcionando. Flutter se implementa **después** (iOS, Android y panel web de administración),
reutilizando un único codebase y accediendo a los datos **solo vía esta API**, con SQLite cifrado
para offline y sincronización por FIFO/idempotente.

- La API es la única fuente de datos; Flutter no consulta Supabase directamente.
- Documentación y comentarios en **español**; matriz `RF → HU → endpoint → test`.
- Los `.sql` se entregaron para revisión y fueron **aplicados con autorización explícita** del usuario.
  Las validaciones previas y el smoke final se hicieron en transacciones con `ROLLBACK`.

---

## 2. ⚠️ Rutas

| Ruta | Estado |
|---|---|
| `C:\Users\gabol\OneDrive\Documentos\Duoc\Ing. de Requisitos` | **PROYECTO REAL**. Aquí están `app/`, `tests/`, `sql/`, `.venv`, `.env`, `README.md`, `docs/`. Es también el `workdir` actual del entorno. |
| `D:\Universidad\DUOC\Ingeniería de requisitos\MediApp Los Aromos` | **Copia vieja**. Solo tiene un `main.py` antiguo y un `.env` vacío. Ignorar. |

Siempre pasar `workdir` a la ruta C en los comandos.

---

## 3. Entorno

- Python 3.12.10: `C:\Users\gabol\AppData\Local\Programs\Python\Python312\python.exe`
- Entorno limpio: `.venv` (el `venv` original estaba corrupto y se dejó intacto).
- Dependencias fijadas en `requirements.txt` (FastAPI 0.162.0, SQLAlchemy 2.1.6, pydantic 2.14.3,
  pydantic-settings 2.16.3, psycopg2-binary 2.9.13, python-jose 3.4.0, bcrypt 4.0.1,
  APScheduler 3.11.0, pytest 8.3.5, uvicorn 0.54.0, tzdata 2026.6).
- Flutter 3.50.3 en `C:\Users\gabol\flutter`; app en `...\Ing. de Requisitos\04_Aplicacion_Movil`.
- Skills de Supabase instaladas en `.agents/skills/` (`supabase`, `supabase-postgres-best-practices`).
- El proyecto **no es repositorio Git**; todo está local y sin commitear.

---

## 4. Configuración actual (`.env`) — actualizada

- `DATABASE_URL` **activa** apunta al pooler de Supabase:
  `postgresql+psycopg2://postgres.zxywyqujcpthadwoudpe:<OCULTO>@aws-0-us-east-1.pooler.supabase.com:6543/postgres`
  (URL de 113 caracteres; password de 11 caracteres, sin corchetes ni espacios). **No imprimir su valor**.
- `SECRET_KEY`: **11 caracteres**, conservada exactamente como la escribió el usuario. No imprimir.
  Es corta para producción; se recomendó cambiarla por una de 32+ caracteres aleatorios.
- `AUTO_SEED` queda sin activar (`None`). En Supabase la siembra la hacen los SQL con `pgcrypto`,
  **no** el `init_db()` de la API.
- Resto de valores: `ALGORITHM=HS256`, `ACCESS_TOKEN_EXPIRE_MINUTES=60`, `CORS_ORIGINS=*`,
  `NOTIFICATION_BACKEND=log`, `TIMEZONE=America/Santiago`, `REMINDER_HOURS_BEFORE=24`,
  `REMINDER_TOLERANCE_MINUTES=15`, `SCHEDULER_INTERVAL_SECONDS=60`, `REQUIRE_PADRON=true`,
  `MAX_REPRESENTADOS=5`, `ANTELACION_MINIMA_HORAS=12`, `CANCELACION_MINIMA_HORAS=2`.

### ⚠️ Trampa detectada: variable de entorno `DATABASE_URL` vieja

Hay una variable de entorno `DATABASE_URL` con un valor **viejo** (longitud 115) que tiene
prioridad sobre `.env` en `pydantic-settings`. Causaba
`FATAL: password authentication failed for user "postgres"` aunque `.env` estuviera correcto.
La conexión directa con `psycopg2.connect(...)` sí funcionaba, lo que aisló el problema.

**Workaround antes de cualquier comando Python:**
```powershell
Remove-Item Env:DATABASE_URL -ErrorAction SilentlyContinue
```

Comandos útiles:
```powershell
# Arrancar API (python main.py NO levanta servidor; main.py solo reexporta la app)
& ".venv\Scripts\python.exe" -m uvicorn main:app --reload
# URLs: http://127.0.0.1:8000/docs | /redoc | /health | /test-db

# Tests
& ".venv\Scripts\python.exe" -m pytest -q
```

---

## 5. Backend implementado — alineado al schema real

Estructura en `app/`:

| Archivo | Función |
|---|---|
| `main.py` | FastAPI, CORS, lifespan, scheduler, registro de routers (**51 paths** en OpenAPI) |
| `config.py` | pydantic-settings, timezone y umbrales |
| `database.py` | engine/sesiones, `init_db()` con `flush()` antes de generar cupos; seed idempotente |
| `models.py` | **Reescrito contra el schema real**: 19 tablas mapeadas con `mapped_column("columna_real", ...)` |
| `schemas.py` | Pydantic v2 (contratos HTTP intactos) |
| `security.py` | JWT propio, bcrypt, RBAC (`require_roles`) |
| `scheduling.py` | `America/Santiago`, UTC naive, validaciones 12 h / 2 h / 24 h |
| `audit.py` | RNF-05 (ahora escribe en `logs_auditoria`, no en `audit_log`) |
| `notifications.py` | backend `log` / `webhook`, contrato FCM/SMS simulado |
| `services.py` | REG-01..04, CA-05.4, idempotencia, FIFO, alternativas, reportes |
| `routers/` | `auth`, `usuarios`, `admin`, `auditoria`, `agenda`, `citas`, `horas`, `sync`, `notificaciones`, `clinico`, `reportes`, `info` |
| `workers/scheduler.py` | recordatorios periódicos |

### Decisiones de mapeo (clave para no romper el API)

- Se **conservan todos los nombres de atributos Python y los contratos HTTP**; el mapeo se hace
  en `app/models.py` con `mapped_column("columna_real", ...)`.
- Adaptadores: `RolDB` (`id_rol` 1..4), `HoraStr` (`time` ↔ `"HH:MM"`), `UTCNaive` (`timestamptz` ↔ UTC naive).
- Listeners `before_insert` resuelven las FK reales NOT NULL (`pacientes.id_paciente`,
  `profesionales.id_profesional_origen`) sin tocar servicios ni routers.
- **No se crea ENUM nativo**: los estados son `varchar`, así que `INASISTENCIA_AVISADA` (20 chars)
  cabe sin `ALTER TYPE`.
- Alias Python `paciente_fk_id` / `profesional_origen_id` apuntan a columnas físicas ya existentes
  (`id_paciente` / `id_profesional_origen`). **No crear columnas con esos nombres**.
- `AuditLog` está mapeado a `public.logs_auditoria` (`id`→`id_log`, `detalles`→`detalle`,
  `usuario_id`→`id_usuario`).

### Endpoints principales

| Área | Endpoints |
|---|---|
| Auth | `POST /auth/registro`, `POST /auth/login`, `GET /auth/me` (JWT RUT + password) |
| Representados | `POST/GET /representados`, `DELETE /representados/{id}` (máx. 5) |
| Agenda | `GET/POST /agenda/especialidades`, `/profesionales`, `/plantillas`, `POST /agenda/cupos/generar`, `GET /agenda/cupos`, `PATCH /agenda/cupos/{id}/bloquear\|/liberar` |
| Citas (canónico) | `POST /citas`, `GET /citas/mias`, `GET /citas/{id}`, `POST /citas/{id}/reprogramar\|/cancelar\|/inasistencia`, `PATCH /citas/{id}/confirmar\|/atendida` |
| Alias | `/horas...` (compatibilidad, mismo comportamiento que `/citas`) |
| Sync | `POST /sync/solicitudes`, `GET /sync/estado` |
| Notificaciones | `GET /notificaciones` |
| Clínico | `POST/GET /derivaciones`, `PATCH /derivaciones/{id}/estado`, `POST/GET /controles` |
| Reportes | `GET /reportes/asistencia?formato=json\|csv`, `GET /reportes/asistencia.csv` |
| Admin | `GET /admin/roles`, `PATCH /admin/usuarios/{id}/rol`, `GET /auditoria` |
| Info | `GET /info/posta`, `/info/rondas`, `/info/emergencias` |

### Usuarios demo (sembrados por `sql/002_seed.sql`)

| RUT | Password | Rol |
|---|---|---|
| `12345678-5` | `admin123` | ADMIN |
| `11111111-1` | `paciente123` | PACIENTE |
| `22222222-2` | `salud123` | SALUD |
| `33333333-3` | `familiar123` | FAMILIAR |

RUTs válidos del padrón: `12345678-5`, `11111111-1`, `22222222-2`, `33333333-3`,
`87654321-4`, `76543210-3`.

### Reglas de negocio

- **REG-01**: registro solo si RUT está en el padrón simulado y vigente.
- **REG-02**: reserva con ≥12 h de anticipación (hora local de Chile).
- **REG-03**: cancelación con <2 h se rechaza; aviso de inasistencia libera el cupo y deja
  `INASISTENCIA_AVISADA`.
- **REG-04**: máximo 5 representados activos por tutor.
- **CA-05.4**: entre 12 h y 24 h se permite agendar pero **sin recordatorio**, solo confirmación.
- **RNF-01**: cola FIFO con `client_request_id` / `Idempotency-Key`; conflictos devuelven cupos alternativos.
- **RNF-05**: auditoría en `public.logs_auditoria`.
- Todo se guarda en **UTC naive** y se convierte en `app/scheduling.py` (incluye horario de verano).

---

## 6. SQL generados — aplicados y verificados

Los 7 archivos de `sql/` fueron reescritos contra el schema real. Todos son idempotentes
(`ADD COLUMN IF NOT EXISTS`, `CREATE TABLE IF NOT EXISTS`, `DO $$`). Se aplicaron el **2026-11-17**
en una sola transacción atómica con `COMMIT` (script temporal `_apply_sql.py`), previa autorización
del usuario. Orden de ejecución:

1. `001_verificacion.sql` — solo lectura: tablas/columnas/restricciones/tipos/RLS/conteos.
2. `002_seed.sql` — columnas nuevas en 9 tablas, 7 tablas nuevas, roles 1–4, 6 RUTs del padrón,
   4 usuarios demo con `pgcrypto`, especialidad/profesional/plantilla/ronda/info/contactos.
3. `003_idempotencia.sql` — `idempotencia` y `solicitudes_diferidas`.
4. `004_auditoria.sql` — columnas de `logs_auditoria`; **no crear `audit_log`**.
5. `005_indices.sql` — índices sobre RUT, fechas, estados, `usuario_id`, `clave`.
6. `006_rls.sql` — RLS en las 9 tablas nuevas; sin `auth.uid()` ni `SECURITY DEFINER`.
7. `007_estados.sql` — solo lectura: confirma que los estados son `varchar` y que
   `INASISTENCIA_AVISADA` cabe.

Detalle: `002_seed.sql` usa `crypt(clave, gen_salt('bf', 10))` → hashes `$2a$` de 60 chars,
compatibles con `passlib` (verificado, ver sección 7). El `setval` de `roles_id_rol_seq` es
defensivo: si no hay secuencia, emite `NOTICE` en vez de fallar.

**Estado actual en la BD** (conteos reales vía `count(*)`, post-aplicación):
`roles=4`, `usuarios=4`, `pacientes=6`, `profesionales=1`, `representados=0`,
`bloques_horarios=0`, `citas=0`, `derivaciones=0`, `controles_cronicos=0`, `logs_auditoria=0`,
`idempotencia=0`, `solicitudes_diferidas=0`, `notificaciones=0`, `inasistencia_avisos=0`.
El `id_profesional` real del seed es **3** (no 1). Los nombres en `roles` son
`paciente`, `cuidador`, `administrativo`, `medico`; el adaptador `RolDB` los mapea por `id_rol`
a los enum de Python (`PACIENTE`, `SALUD`, `ADMIN`, `FAMILIAR`).

---

## 7. Estado de verificación

- `& ".venv\Scripts\python.exe" -m pytest -q` → **16 passed**, 1 warning no bloqueante
  (`StarletteDeprecationWarning`).
- `compileall` limpio.
- Smoke anterior con uvicorn: `/health`, `/docs`, `/auth/login`, `/auth/me`, `/agenda/cupos`,
  `/info/posta`, `POST /citas` (201), `POST /sync/solicitudes`, `/notificaciones`.
- Smoke de `init_db()` con SQLite temporal: 4 roles, 6 pacientes, 4 usuarios, 16 cupos.
- **Dry-run de los 7 SQL** en transacción con `ROLLBACK`: `TODO_OK`, sin cambios persistentes.
- **Idempotencia** de `002_seed.sql`: ejecutada dos veces en la misma transacción → `OK / OK`.
- **Hashes pgcrypto ↔ passlib**: 4/4 usuarios demo verificados con `verify_password()`
  (prefijo `$2a$`). Rollback ejecutado.
- Conexión a Supabase verificada con la `env var` limpia: `select_1: 1`.
- **Smoke final contra Supabase** (`_smoke_supabase.py`, transacción revertida):
  `GET /health` 200 · `GET /test-db` 200 (`conexion: Exitosa`, 4 roles) · `POST /auth/login` 200
  · `GET /auth/me` 200 (`ADMIN`) · `GET /agenda/cupos` 200 · `POST /citas` **201**
  · `GET /citas/mias` 200 (1 cita temporal). Rollback final: BD queda con `citas=0` y
  `bloques_horarios=0`; seeds intactos.
- `pytest` vuelto a correr contra la config de Supabase: **16 passed**, 1 warning (los tests usan
  SQLite en memoria y no escriben en Supabase).

### Identificador de los scripts temporales de validación

En `C:\Users\gabol\AppData\Local\Temp\opencode\`:
`_check_db.py`, `_dryrun_sql.py`, `_verify_hash.py`, `_diag_url.py`, `_diff_url.py`,
`_inspect_env.py`, `_try_pwd.py`, `_smoke_init.py`, `_apply_sql.py`, `_smoke_supabase.py`.
Solo `_apply_sql.py` hizo cambios persistentes (los 7 SQL, con autorización); el resto valida
con `ROLLBACK` o es solo lectura.

---

## 8. Supabase / MCP

- MCP reconectado y funcionando (read-only):
  `https://mcp.supabase.com/mcp?project_ref=zxywyqujcpthadwoudpe&read_only=true&features=database,docs,debugging`
- Pooler: `aws-0-us-east-1.pooler.supabase.com:6543`, base `postgres`, usuario
  `postgres.zxywyqujcpthadwoudpe`. Credencial solo en `.env`.
- ⚠️ `list_tables` de MCP reportaba `roles=0` por estadística `reltuples` desactualizada.
  **Confiar siempre en `SELECT count(*)` vía `execute_sql`**, no en la columna `rows`.
- Tras aplicar `006_rls.sql` hay **9 políticas** en `pg_policies`: `SELECT` para los 5 catálogos
  públicos (`especialidades`, `plantillas_agenda`, `rondas_medicas`, `info_posta`,
  `contactos_emergencia`) y `USING(false)` / `ALL` para las 4 tablas sensibles (`idempotencia`,
  `solicitudes_diferidas`, `notificaciones`, `inasistencia_avisos`). El backend conecta como
  `postgres`, por lo que RLS no lo bloquea.
- `docs/mapeo_supabase.md` contiene la correspondencia completa tablas/columnas y el orden SQL.

---

## 9. Decisiones tomadas

- `.venv` nuevo; `venv` corrupto intacto.
- Backend en paquete `app/`; root `main.py` como wrapper.
- Columnas `DateTime` UTC naive; conversión con `America/Santiago` en `scheduling.py`.
- SQL idempotentes, validados con rollback y **aplicados con autorización explícita**.
- **Alinear la API al schema real** (el usuario eligió esta opción, no SQLite local ni un schema paralelo).
- Conservar nombres Python y contratos HTTP; mapeo en `models.py`.
- Sin ENUM nativo: estados como `varchar`.
- `AUTO_SEED=false` en Supabase: siembra explícita vía SQL con `pgcrypto`.
- JWT propio con RUT + password; `bcrypt`; RBAC vía `require_roles`.
- Padrón simulado (sin integración real).
- Endpoint canónico de citas: `/citas`; `/horas` como alias.
- Idempotencia en `idempotencia`; cola offline en `solicitudes_diferidas`.
- Notificaciones FCM/SMS "contract ready": backend simulado `log`/`webhook`.
- Reportes CSV + JSON ahora; PDF después.
- Sin API de CESFAM/Hospital: estados derivados internos + webhook simulado.

---

## 10. Pendientes / siguientes pasos

1. ~~Aplicar los SQL~~ **HECHO** (autorización del usuario, orden `001`…`007`, `COMMIT: OK`).
2. ~~Verificar conteos y smoke final~~ **HECHO** (`_check_db.py`, `pytest`, `_smoke_supabase.py`).
3. Si se reinicia la terminal/OpenCode, recordar limpiar la `env var` antes de cualquier comando:
   ```powershell
   Remove-Item Env:DATABASE_URL -ErrorAction SilentlyContinue
   ```
4. Opcional pero recomendado: reemplazar `SECRET_KEY` de 11 caracteres por una de 32+ aleatorios.
5. Restringir `CORS_ORIGINS` antes de producción (ahora `*`).
6. Fase Flutter: base implementada (login, agenda, reserva, modal offline, cola FIFO
   cifrada, sync con backoff, OTP, «Mis horas» y sesión persistente), más APK Android
   instalable en `04_Aplicacion_Movil/dist/`. Pendiente: alternativas seleccionables y
   probar el APK en un teléfono físico. Ver `04_Aplicacion_Movil/PLAN.md`.
7. PDF de reportes queda para después.

---

## 11. Restricciones

- **No modificar** `caso_app_posta_rural.pdf` ni
  `RQY1101_Parcial2_Encargo_Dafne_Ricardo_Gabriel_Maikel_v3.1.docx`.
- Secretos **solo en `.env` local**; nunca en respuestas ni en archivos versionables.
- `main.py` solo reexporta la app: para ver Swagger usar
  `uvicorn main:app --reload` y abrir `http://127.0.0.1:8000/docs`.

---

## 12. Cronología

### Sesión anterior

1. El usuario pidió revisar `.env`; se detectó que la ruta C: es la real y la D: una copia vieja.
2. `.env` se guardó con `SECRET_KEY` (11 caracteres, conservada a petición del usuario) y todas
   las variables, con SQLite activa y Supabase comentada.
3. `pytest`: 16 passed. Se confirmó que `python main.py` no levanta servidor (usar uvicorn).

### Sesión actual (alineación con Supabase)

1. El usuario eligió **"Alinear API al schema real"**.
2. Se reconectó el MCP Supabase (read-only) y se inspeccionaron las 10 tablas reales.
3. Se corrigió la credencial en `.env` (password sin corchetes, 11 caracteres).
4. Se aisló el fallo de autenticación: una `env var DATABASE_URL` vieja sobrescribía `.env`.
   Workaround: `Remove-Item Env:DATABASE_URL`.
5. Se reescribió `app/models.py` contra el schema real (19 tablas, adaptadores y listeners) y se
   corrigió `app/database.py` (`flush()` en `init_db()`). Los 51 paths OpenAPI quedaron intactos.
6. Se creó `docs/mapeo_supabase.md` y se actualizó `README.md`.
7. Se reescribieron los 7 archivos de `sql/` contra el schema real **sin ejecutarlos**.
8. Se validaron los 7 SQL con `ROLLBACK` → `TODO_OK`; se confirmó la doble pasada idempotente de
   `002_seed.sql` y la compatibilidad de los hashes `$2a$` con `passlib` (4/4).
9. El usuario autorizó **"Aplicarlos ahora"**. Se ejecutaron los 7 SQL en una transacción atómica
   con `COMMIT: OK`. Conteos finales: 4 roles, 4 usuarios, 6 pacientes, 1 profesional.
10. `pytest` → 16 passed. Smoke final contra Supabase con transacción revertida: `/health`,
    `/test-db`, `/auth/login`, `/auth/me`, `/agenda/cupos`, `POST /citas` (201), `/citas/mias`
    (200). BD verificada limpia: `citas=0`, `bloques_horarios=0`.
11. Se actualiza este documento con el estado final. **Backend listo para la fase Flutter.**

---

## 13. Sprint 3 / RF-12 (01/12/2026) — estado actual

Sección que **actualiza** los conteos históricos de la Sección 7 (16 tests → 26 tests) tras la
retroalimentación del stakeholder y el inicio del Sprint 3.

- **Cambios en el ERS v4.0** (antes/ahora en `01_Documentos_de_Entrega/`):
  `RF-12`, `CA-04.5/.6`, `CA-04B.4/.5`, `CA-05.5/.6/.7`, `HU-04C (3 SP)`, sprints recalibrados
  (Sprint 3 = 23 SP, HU-10 como candidata a postergación) y planning/daily/review documentados.
  Respaldo del estado previo al sprint: `..._v4.0_antes_sprint3_20261201.docx`.
- **API implementada** (`03_API/`): estados `PENDIENTE_OTP` / `PROPUESTA_VENCIDA`, `confirmada_en`,
  modelo `OtpCita`, cupo `BLOQUEADO` mientras el OTP está vigente, endpoints
  `POST /citas/{id}/confirmar-codigo`, `POST /citas/{id}/reenviar-codigo` y
  `GET /citas/{id}/estado-otp` (también en `/horas`).
- **Sync**: `reservar_hora` crea una propuesta; `confirmar_hora` sin código se rechaza con RF-12;
  la operación `confirmar_hora_codigo` sí confirma. Cupo tomado → `CONFLICTO` con alternativas y
  sin envío de código (CA-05.6).
- **Seguridad**: código SHA-256 con `SECRET_KEY` + id de cita como salt; nunca se escribe en
  `notificaciones` ni en logs; se auditan envío, fallos, expiración y confirmación.
- **SQL nuevo**: `sql/008_otp.sql` (`citas.confirmada_en`, tabla `otp_citas`, índices y RLS).
  **Aplicado a Supabase el 12/12/2026** con dry-run previo y `COMMIT` explícito (10 columnas,
  4 índices, 1 política RLS verificados).
- **Configuración nueva** en `.env.example`: `OTP_LONGITUD=6`, `OTP_VIGENCIA_MINUTOS=10`,
  `OTP_MAX_INTENTOS=3`, `OTP_MAX_REENVIOS=2`, `OTP_REENVIO_MINUTOS=1`, `OTP_CANAL=EMAIL`.
  `OTP_CANAL` acepta `EMAIL`, `SMS` o `AMBOS`; el gateway recibe `destinatario` (correo o teléfono).
- **Verificación**: `& ".venv\Scripts\python.exe" -m pytest -q` → **26 passed**. E2E contra
  Supabase en transacción revertida: `PENDIENTE_OTP → BLOQUEADO → 409 con código erróneo →
  CONFIRMADA/RESERVADO`, sin filtración del código y con la BD limpia al final.
- **Documentación**: `README.md` (§RF-12), `docs/trazabilidad.md`, `docs/mapeo_supabase.md` y
  `docs/sprint3.md` (plan completo del Sprint 3, texto exacto del modal, DoD y riesgos).
- **Frontend Flutter (13/12/2026)**: implementado en `04_Aplicacion_Movil/` con Flutter 3.50.3:
  login por RUT, agenda, reserva idempotente, modal offline bloqueante con el texto exacto de
  `sprint3.md`, cola FIFO **persistida cifrada** (`flutter_secure_storage`), sincronización al
  reconectar con **reintentos/backoff**, aviso automático de conflicto con alternativas, pantalla
  OTP (vigencia/intentos/reenvíos), «Mis horas» y **sesión persistente** validada con
  `GET /auth/me`.
  `flutter analyze` limpio; **33 pruebas** de app + **3 pruebas de contrato** contra la API real;
  build web y carga verificada en Edge headless.
- **APK Android (13/12/2026)**: se instalaron JDK 17 (Temurin) y Android command-line tools en
  `C:\Users\gabol\Android` (fuera de OneDrive), con `platforms;android-36`, `build-tools;36.0.0`
  y `platform-tools`. `flutter doctor` reporta la cadena Android en verde. `04_Aplicacion_Movil/build_apk.ps1`
  compila y copia **`dist/MediaApp-0.1.0-release.apk`** (48.2 MB, firma de depuración,
  `compileSdk/targetSdk 36`, `minSdk 24`, ABI `arm64-v8a`/`armeabi-v7a`/`x86_64`). Firma, manifiesto
  y assets verificados con `apksigner` y `aapt2`; no se pudo instalar en un teléfono físico desde
  esta sesión. El manifiesto declara `INTERNET` y `usesCleartextTraffic` para la API HTTP local.
- **Demo en un comando**: `04_Aplicacion_Movil/run_demo.ps1` levanta un gateway OTP local
  (`03_API/tools/otp_gateway_demo.py`) y la API con `OTP_CANAL=SMS` y
  `NOTIFICATION_BACKEND=webhook`, sin modificar `.env`. El código se lee en
  `%TEMP%\mediapp_otp_demo.log`; nunca se escribe en la BD ni en los logs de la API.
  Con `-Lan` la API escucha en `0.0.0.0` para que un teléfono con el APK la alcance
  (verificado con `GET /health` por la IP 192.168.1.16).
- **Pendiente Flutter**: alternativas de conflicto seleccionables, filtros de agenda, prueba de
  widget de OTP y cancelar/reprogramar. Pendiente APK: probarlo en un teléfono físico,
  firmarlo con clave de producción y servir la API por HTTPS. SQLCipher queda como backend
  móvil opcional; la persistencia cifrada ya funciona en web/móvil con
  `flutter_secure_storage`. Prioridades y criterios en `04_Aplicacion_Movil/PLAN.md`.
