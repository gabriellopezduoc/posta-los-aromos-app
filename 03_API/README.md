# MediApp Los Aromos — API (prototipo)

API FastAPI para la posta rural. Es la **única fuente de datos** de la app Flutter
(iOS, Android y panel web), que mantiene operaciones offline en una cola local y las
envía a esta API cuando vuelve la conexión.

**Estado:** prototipo funcional con todos los endpoints clave. La API del Sprint 3 incluye
RF-12/HU-04C (aviso de propuesta + confirmación con código OTP). La app Flutter está
implementada en `04_Aplicacion_Movil/` (login, agenda, reserva, modal offline, sync, OTP y
«Mis horas»); su backlog priorizado está en `04_Aplicacion_Movil/PLAN.md`.

---

## 1. Requisitos e instalación

- Python 3.12 (ya instalado en `C:\Users\gabol\AppData\Local\Programs\Python\Python312`)
- El entorno limpio del proyecto es `.venv` (el `venv` original se dejó intacto)

```powershell
cd "C:\Users\gabol\OneDrive\Documentos\Duoc\Ing. de Requisitos\03_API"

# Si hay que recrear el entorno:
& "C:\Users\gabol\AppData\Local\Programs\Python\Python312\python.exe" -m venv .venv
& ".venv\Scripts\python.exe" -m pip install -r requirements.txt

# Configuración local (la contraseña de Supabase va SOLO aquí):
Copy-Item .env.example .env
```

Modo local por defecto: `DATABASE_URL=sqlite:///./mediapp.db`. `init_db()` crea las tablas
y siembra catálogos, padrón simulado y usuarios demo automáticamente.

Para Supabase, reemplazar `DATABASE_URL` en `.env` por el string de conexión del **pooler**
y ejecutar los `.sql` de `sql/` en el Dashboard (ver §5). La API ya NO crea su propio
esquema paralelo: `app/models.py` mapea los nombres Python a las tablas reales
(`usuarios.id_usuario`, `bloques_horarios`, `citas`, `representados`, `logs_auditoria`...).
El detalle está en `docs/mapeo_supabase.md`. Dejar `AUTO_SEED=false` en Supabase: los
datos demo los inserta el SQL con `pgcrypto`.

---

## 2. Arranque

```powershell
& ".venv\Scripts\python.exe" -m uvicorn main:app --reload
```

- Swagger UI: <http://127.0.0.1:8000/docs>
- ReDoc: <http://127.0.0.1:8000/redoc>
- Health: <http://127.0.0.1:8000/health>
- Smoke test BD: <http://127.0.0.1:8000/test-db>

### Usuarios demo

| RUT | Password | Rol |
|---|---|---|
| `12345678-5` | `admin123` | ADMIN |
| `11111111-1` | `paciente123` | PACIENTE |
| `22222222-2` | `salud123` | SALUD |
| `33333333-3` | `familiar123` | FAMILIAR |

El login es **JWT propio con RUT + password**. El token se envía como
`Authorization: Bearer <token>`.

---

## 3. Endpoints principales

| Área | Endpoints |
|---|---|
| Autenticación | `POST /auth/registro`, `POST /auth/login`, `GET /auth/me` |
| Representados | `POST/GET /representados`, `DELETE /representados/{id}` (máx. 5 activos) |
| Agenda | `GET/POST /agenda/especialidades`, `/profesionales`, `/plantillas`, `POST /agenda/cupos/generar` (desde plantillas semanales), `POST /agenda/cupos/puntuales` (solo fechas indicadas, sin recurrencia), `GET /agenda/cupos`, `PATCH /agenda/cupos/{id}/bloquear\|/liberar` |
| Citas | `POST /citas`, `GET /citas/mias`, `GET /citas/{id}`, `POST /citas/{id}/reprogramar\|/cancelar\|/inasistencia`, `PATCH /citas/{id}/confirmar\|/atendida` |
| Confirmación OTP (RF-12) | `POST /citas/{id}/confirmar-codigo`, `POST /citas/{id}/reenviar-codigo`, `GET /citas/{id}/estado-otp` (idénticos en `/horas`) |
| Alias | `POST/GET /horas...` (mismo comportamiento que `/citas`, para compatibilidad) |
| Sync offline | `POST /sync/solicitudes`, `GET /sync/estado` |
| Notificaciones | `GET /notificaciones` |
| Clínico | `POST/GET /derivaciones`, `PATCH /derivaciones/{id}/estado`, `POST/GET /controles` |
| Reportes | `GET /reportes/asistencia?formato=json\|csv\|pdf`, `GET /reportes/asistencia.csv`, `GET /reportes/asistencia.pdf` (con comparación vs línea base 33 %, T-10.4) |
| Admin | `GET /admin/roles`, `PATCH /admin/usuarios/{id}/rol`, `GET /auditoria` |
| Info pública | `GET /info/posta`, `/info/rondas`, `/info/emergencias` |

El contrato OpenAPI completo está en `/docs`.

---

## 4. Reglas de negocio implementadas

| Regla | Comportamiento |
|---|---|
| REG-01 | Registro solo si el RUT está en el padrón simulado (`pacientes.inscripcion_activa`) y vigente |
| REG-02 | Reserva con al menos **12 h** de anticipación (hora local de Chile) |
| REG-03 | Cancelación con menos de 2 h se rechaza; el aviso de inasistencia libera el cupo y deja estado `INASISTENCIA_AVISADA` |
| REG-04 | Máximo **5 representados activos** por tutor |
| CA-05.4 | Entre 12 h y 24 h se permite agendar pero **no se programa recordatorio**, solo confirmación |
| RF-12 | Toda hora nueva nace `PENDIENTE_OTP`. El cupo queda `BLOQUEADO` temporalmente y solo el código correcto la vuelve `CONFIRMADA` (cupo `RESERVADO`) |
| RF-12 | Código de 6 dígitos, vigente 10 min, máx. 3 intentos y hasta 2 reenvíos; al expirar o agotar intentos se libera el cupo y la hora pasa a `PROPUESTA_VENCIDA` |
| RNF-01 | Cola FIFO con `client_request_id` / `Idempotency-Key`; conflictos devuelven cupos alternativos. `/sync` **no** permite confirmar una hora `PENDIENTE_OTP` sin código |
| RNF-05 | Auditoría de acciones sensibles en `logs_auditoria` |

### Zona horaria

Todo se guarda en **UTC naive** y se convierte desde/hacia `America/Santiago` en `app/scheduling.py`
(incluye horario de verano). Las validaciones de 12 h / 2 h / 24 h se hacen siempre en hora
local chilena.

### Idempotencia

```http
POST /citas
Authorization: Bearer <token>
Idempotency-Key: dispositivo-0001-hora-07
Content-Type: application/json

{"motivo": "Control general", "cupo_id": 12}
```

Si se repite la misma clave, se devuelve la respuesta original (HTTP 200) sin crear otra
hora. En el lote offline se usa `client_request_id` con el mismo efecto.

### Sync offline

```http
POST /sync/solicitudes
{
  "solicitudes": [
    {"client_request_id": "req-001", "operacion": "reservar_hora",
     "payload": {"motivo": "Control", "cupo_id": 12}}
  ]
}
```

Cada resultado indica `PROCESADA`, `CONFLICTO` (con `alternativas`) o `ERROR`, más
`idempotente: true` si era un reintento.

### RF-12: propuesta de cita y confirmación con código (HU-04C)

**Texto exacto del modal bloqueante que debe mostrar la app sin conexión (CA-04.5 / CA-04B.4):**

> Ojo: esta es una propuesta de cita; aún NO está reservada. Cuando conectes a Internet verificaremos si el cupo está libre

El modal ocupa toda la pantalla y solo se cierra con «Entendido», «Continuar como propuesta»
o «Intentar de nuevo». Mientras no se confirme, la solicitud se rotula
**«Propuesta de cita – pendiente de verificación»** (CA-04.6 / CA-04B.5).

Flujo en la API:

```text
POST /citas  (o /sync/solicitudes con operación reservar_hora)
  → HoraMedica.estado = PENDIENTE_OTP
  → Cupo.estado = BLOQUEADO (retención temporal, nadie más puede tomarlo)
  → OTP por EMAIL, SMS o AMBOS, vigente 10 min (configurable)

GET /citas/{id}/estado-otp → estado, canal, expira_en, intentos/reenvíos restantes
POST /citas/{id}/confirmar-codigo {"codigo":"123456"}
  → CONFIRMADA + confirmada_en; Cupo.estado = RESERVADO
  → si el cupo ya fue tomado, /sync devuelve CONFLICTO con alternativas y NO envía código
```

Errores: 409 (código inválido / sin código vigente / reenvío antes del enfriamiento),
410 (código expirado: propuesta liberada), 429 (límite de reenvíos). Después de 3 intentos
fallidos o de la expiración, `PROPUESTA_VENCIDA` libera el cupo. El worker
`procesar_recordatorios` también expira códigos vencidos en cada ciclo.

Seguridad: el código se guarda como `SHA256(SECRET_KEY:id_cita:código)`, nunca en texto
plano, y viaja al gateway en el payload del webhook junto con el `destinatario` (correo o
teléfono); no se escribe en `notificaciones` ni en logs. Con `OTP_CANAL=AMBOS` el mismo
código se envía por correo y por SMS. En el backend `log` local el código no se muestra
(por diseño): para probar el flujo completo usar `NOTIFICATION_BACKEND=webhook` con un
gateway de prueba. Cada envío, fallo, expiración y confirmación queda en `logs_auditoria`.

### Notificaciones y derivaciones

- Backend de notificaciones `log` por defecto; cambiar a `webhook` con
  `NOTIFICATION_WEBHOOK_URL`. Contrato listo para FCM/SMS: no se necesita
  `google-services.json` en el prototipo.
- En `04_Aplicacion_Movil/run_demo.ps1`, el OTP es fijo (`123456`) para facilitar
  las demostraciones; solo se activa junto a `NOTIFICATION_BACKEND=webhook` en
  ese proceso local. En configuración normal/producción no establecer
  `OTP_DEMO_CODE`: se generan códigos aleatorios.
- No hay API del CESFAM: `derivaciones` usa estados internos
  `SOLICITADA → CONFIRMADA → ATENDIDA / RECHAZADA` y deja constancia del webhook simulado.

---

## 5. Archivos SQL (revisar antes de ejecutar)

Los scripts `001`–`008` fueron revisados y aplicados en Supabase (12/12/2026) con
validación previa y `COMMIT` explícito; siguen siendo idempotentes para reejecutarlos.
Antes de aplicar cualquier cambio nuevo, revisar el archivo y ejecutarlo manualmente.

1. `sql/001_verificacion.sql` — inspección de tablas/columnas reales (solo lectura)
2. `sql/002_seed.sql` — columnas nuevas, tablas nuevas y datos demo (roles con IDs fijos, padrón, usuarios con bcrypt vía `pgcrypto`)
3. `sql/003_idempotencia.sql` — `idempotencia` y cola diferida con FKs reales
4. `sql/004_auditoria.sql` — columnas de `logs_auditoria`, notificaciones e inasistencias
5. `sql/005_indices.sql` — índices de apoyo
6. `sql/006_rls.sql` — RLS defensivo en tablas nuevas
7. `sql/007_estados.sql` — verificación de estados (los estados son `varchar`, sin ENUM nativo)
8. `sql/008_otp.sql` — RF-12: columna `citas.confirmada_en`, tabla `otp_citas`, índices y RLS
9. `sql/009_emails_demo.sql` — **opcional**: correos de ejemplo para probar `OTP_CANAL=EMAIL`

Todos son idempotentes (`IF NOT EXISTS`, bloques `DO`). Ver `docs/mapeo_supabase.md`.

---

## 6. Tests

```powershell
& ".venv\Scripts\python.exe" -m pytest -q
```

30 pruebas cubren REG-01 a REG-04, CA-05.4, RF-12/CA-05.5-.7 (OTP por correo y SMS),
idempotencia, FIFO con alternativas, auditoría, reportes, derivaciones e info pública. La
matriz `RF → HU → endpoint → test` está en `docs/trazabilidad.md` y el plan del Sprint 3 en
`docs/sprint3.md`.

---

## 7. Fase Flutter (en curso)

Proyecto en `C:\Users\gabol\flutter`; app en
`C:\Users\gabol\OneDrive\Documentos\Duoc\Ing. de Requisitos\04_Aplicacion_Movil`.

- Un solo codebase Flutter para iOS, Android y Web (panel admin).
- Base implementada: login por RUT, sesión persistente cifrada, agenda, reserva idempotente,
  modal offline bloqueante, cola FIFO cifrada, sincronización con backoff, OTP y «Mis horas».
- Demo en un comando: `04_Aplicacion_Movil/run_demo.ps1` (gateway OTP local + API + Edge;
  `-Lan` publica la API para que la use el APK en un teléfono).
- APK Android: `04_Aplicacion_Movil/dist/MediaApp-0.1.0-release.apk`, generado con
  `04_Aplicacion_Movil/build_apk.ps1` (JDK 17 + Android SDK 36). Firma de depuración.
- Pendiente: alternativas seleccionables y probar el APK en un teléfono físico. SQLCipher
  queda como backend móvil opcional. Ver `04_Aplicacion_Movil/PLAN.md`.
- Reutiliza `client_request_id` y el header `Idempotency-Key` ya soportados.
- Toda lectura/escritura pasa por esta API; nunca PostgREST directo.

---

## 8. Estructura

```
app/
  main.py            FastAPI, CORS, lifespan, scheduler
  config.py          pydantic-settings + timezone + umbrales
  database.py        engine, sesiones y seed idempotente
  models.py          ORM mapeado al esquema real de Supabase + adaptadores de tipo
  schemas.py         Pydantic v2
  security.py        JWT propio, bcrypt, RBAC
  scheduling.py      America/Santiago y reglas temporales
  audit.py           RNF-05
  notifications.py   log/webhook (contrato FCM/SMS; OTP nunca se loguea)
  services.py        REG-01..04, CA-05.4, RF-12/OTP, FIFO, reportes
  routers/           12 routers (citas y horas exponen los 3 endpoints OTP)
  workers/           scheduler APScheduler (expira OTP + recordatorios + FIFO)
sql/                 8 archivos revisables
tests/               30 pruebas pytest
docs/sprint3.md      planificación del Sprint 3 (HU-04C + cierre visual)
main.py              wrapper para uvicorn
```
