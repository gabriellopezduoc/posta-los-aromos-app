# Arquitectura de la app móvil — MediApp Los Aromos

Documento de diseño previo a la implementación Flutter. Complementa
`../03_API/docs/sprint3.md` (RF-12 / HU-04C) y la matriz
`../03_API/docs/trazabilidad.md`.

---

## 1. Alcance y decisiones

| Tema | Decisión |
|---|---|
| Plataforma | Un solo codebase Flutter para Android, iOS y web (panel administrativo). El APK Android se compila con `build_apk.ps1`. |
| Fuente de datos | Solo la API (`03_API`). La app **nunca** consulta Supabase/PostgREST directo. |
| Persistencia local | Cola FIFO cifrada con `flutter_secure_storage` (`AlmacenPropuestasSeguro`). SQLCipher queda como backend móvil opcional tras la interfaz `PropuestaAlmacen`. |
| Offline | Cola FIFO con `client_request_id` estable y header `Idempotency-Key`; la cola sobrevive al cierre de la app. |
| Confirmación | Código OTP de 6 dígitos por correo, SMS o ambos (`OTP_CANAL`). |
| Estados de cita | `PENDIENTE_OTP`, `PROPUESTA_VENCIDA`, `RESERVADA`, `CONFIRMADA`, etc. |

Reglas no negociables:

1. Una solicitud guardada sin conexión es una **propuesta**, nunca una hora reservada.
2. La reserva solo queda confirmada cuando el backend valida el código OTP.
3. Si al reconectar el cupo ya fue tomado, la app avisa y ofrece alternativas; no envía código.

---

## 2. Estructura del proyecto

```text
04_Aplicacion_Movil/
├── lib/
│   ├── main.dart
│   ├── app.dart                     # tema, restauración de sesión y providers raíz
│   ├── core/
│   │   ├── almacen_seguro.dart      # Keychain/Keystore/web cifrado
│   │   ├── api_client.dart          # HTTP, JWT, Idempotency-Key, errores
│   │   ├── conectividad.dart        # connectivity_plus + GET /health
│   │   ├── propuestas.dart          # modelo + cola FIFO + backoff
│   │   ├── propuestas_almacen.dart  # persistencia cifrada de la cola
│   │   ├── session.dart             # login, perfil y restauración
│   │   └── sync_service.dart        # worker de POST /sync/solicitudes
│   └── features/
│       ├── auth/                    # login/registro por RUT
│       ├── agenda/                  # cupos disponibles
│       ├── reserva/                 # modal offline + conflicto
│       ├── otp/                     # ingreso/reenvío de código
│       ├── citas/                   # "mis horas"
│       ├── propuestas/              # bandeja de propuestas locales
│       ├── home/                    # navegación, banner y sync
│       └── admin/                   # panel web (pendiente P3-3)
├── test/
├── android/                         # compileSdk 36, targetSdk 36, minSdk 24
├── dist/                            # APK compilado
├── run_demo.ps1                     # demo: gateway + API + Edge (-Lan para teléfono)
├── build_apk.ps1                    # compila el APK y lo copia a dist/
├── PLAN.md
└── ARQUITECTURA.md
```

La persistencia cifrada (P1-1) ya está conectada a `PropuestaRepository` sin
cambiar la UI. La carpeta `core/db/` no existe: si se migra a SQLCipher, el
backend de almacenamiento se reemplaza detrás de `PropuestaAlmacen`.

Patrón: **feature-first** + repositorios por dominio. La UI no conoce HTTP ni SQLite;
habla con repositorios que deciden online/offline.

---

## 3. Flujo de reserva con conexión

```text
Usuario elige cupo → POST /citas
  → 201 { estado: "PENDIENTE_OTP", ... }
  → la app muestra: "Propuesta de cita - pendiente de verificación"
  → navega a la pantalla OTP
     GET  /citas/{id}/estado-otp      (canal, expira_en, intentos/reenvíos)
     POST /citas/{id}/confirmar-codigo {"codigo":"123456"}
        → 200 CONFIRMADA → "Hora reservada"
        → 409/410/429    → mensaje del backend (intentos, expiración, límite)
     POST /citas/{id}/reenviar-codigo (máx. 2, enfriamiento 1 min)
```

La pantalla OTP muestra siempre:

- canal usado (`EMAIL`, `SMS` o `AMBOS`);
- cuenta regresiva de vigencia (10 min por defecto);
- intentos restantes (3) y reenvíos restantes (2);
- botón **Reenviar código** deshabilitado durante el enfriamiento.

Texto base: *«Propuesta de cita - pendiente de verificación. Ingresa el código recibido
por correo o SMS para reservar la hora.»*

---

## 4. Flujo offline (modal bloqueante)

Se dispara al pulsar **Reservar hora**, no solo al abrir la pantalla. La verificación de
red combina `connectivity_plus` con una llamada real a `GET /health` (evita el falso
positivo de "Wi-Fi sin Internet").

```text
Sin conexión → showGeneralDialog(barrierDismissible:false) + PopScope(canPop:false)
  Texto: "Ojo: esta es una propuesta de cita; aún NO está reservada.
          Cuando conectes a Internet verificaremos si el cupo está libre"
  Botones: [Intentar de nuevo] [Continuar como propuesta] [Entendido]
```

- **Intentar de nuevo**: repite la verificación; si vuelve la red, sigue el flujo online.
- **Continuar como propuesta**: guarda la solicitud cifrada en la cola local y
  la marca `PROPUESTA_LOCAL`. La cola sobrevive al cierre de la app.
- **Entendido**: cierra el modal sin guardar.

Mientras existan propuestas pendientes se muestra un chip persistente:
**«Sin conexión · N propuestas pendientes»**, además del banner superior.

### Estructura persistida de la cola (P1-1 implementado)

La cola completa se serializa a JSON y se guarda cifrada con
`flutter_secure_storage` bajo la clave `mediapp_propuestas_v1`. Cada elemento
conserva los mismos campos del modelo `PropuestaLocal`:

| Campo | Tipo | Nota |
|---|---|---|
| `client_request_id` | TEXT PK | UUID v4 generado una sola vez |
| `cupo_id`, `motivo` | INT/TEXT | Datos de la reserva propuesta |
| `fecha`, `hora_inicio` | TEXT | Para mostrar la referencia |
| `estado` | TEXT | `pendiente`, `enviando`, `procesada`, `conflicto`, `error` |
| `intentos`, `proximo_intento` | INT/TEXT | Backoff exponencial |
| `hora_id`, `mensaje`, `alternativas` | varios | Resultado de la sincronización |
| `aviso_conflicto_mostrado`, `aviso_verificacion_mostrado` | BOOL | Evita avisos repetidos |
| `creada_en` | TEXT | ISO-8601 UTC |

**Objetivo SQLCipher:** en móvil, `PropuestaAlmacen` puede implementarse con
SQLite cifrado sin cambiar `PropuestaRepository` ni la UI. En web SQLCipher no
existe; por eso la implementación cifrada multiplataforma es la actual.

---

## 5. Sincronización al reconectar

```text
connectivity_plus detecta red → worker FIFO (una solicitud a la vez)
  POST /sync/solicitudes
  { "solicitudes": [ { "client_request_id": "...", "operacion": "...", "payload": {...} } ] }
```

Respuestas por solicitud:

| Resultado | Acción en la app |
|---|---|
| `PROCESADA` | La propuesta pasa a `PENDIENTE_OTP`; se abre la pantalla OTP con el `hora_id` devuelto. |
| `CONFLICTO` | Aviso **«La hora ya fue tomada»** + lista de `alternativas` para elegir otra. Sin código. |
| `ERROR` | Reintento con espera creciente (10 s → 300 s) en segundo plano; el estado es visible para el usuario. |
| `idempotente: true` | Reintento de una solicitud ya procesada; se reconcilia sin duplicar. |

Puntos clave:

- El `client_request_id` se genera al guardar la propuesta y **nunca** cambia entre reintentos.
- El servidor aplica FIFO e idempotencia; la app no necesita ordenar por fecha.
- `confirmar_hora` sin código se rechaza (RF-12): la app usa `confirmar_hora_codigo` o el
  usuario ingresa el código en pantalla.
- Al resolver un `CONFLICTO`, la propuesta local se marca como cerrada y se conserva el
  historial para auditoría local.
- La cola se revisa al reconectar, al abrir la pantalla y cada 20 s mientras haya
  conexión y propuestas pendientes; los reintentos respetan el backoff.

---

## 6. Pantallas mínimas

1. **Login** — RUT + contraseña; guarda el JWT en almacenamiento seguro.
2. **Agenda** — filtros por especialidad/fecha; lista de cupos disponibles.
3. **Detalle de cupo / Reservar** — dispara el modal offline si no hay red.
4. **Propuesta de cita** — rótulo «Propuesta de cita – pendiente de verificación»,
   estado de sincronización y opción de cancelar la propuesta local.
5. **Verificación OTP** — ingreso del código, reenvío, cuenta regresiva y errores.
6. **Mis horas** — confirmadas, pendientes de verificación y vencidas.
7. **Conflicto de cupo** — «La hora ya fue tomada» + alternativas.
8. **Panel administrativo web** — reutiliza la misma API con rol `ADMIN`.

---

## 7. Contratos que consume la app

| Uso | Endpoint |
|---|---|
| Login / perfil | `POST /auth/login`, `GET /auth/me` |
| Agenda | `GET /agenda/cupos` |
| Reserva online | `POST /citas` (+ `Idempotency-Key`) |
| Confirmar / reenviar / estado | `POST /citas/{id}/confirmar-codigo`, `/reenviar-codigo`, `GET /estado-otp` |
| Mis horas | `GET /citas/mias` |
| Sync offline | `POST /sync/solicitudes`, `GET /sync/estado` |
| Salud de red | `GET /health` |

Los esquemas exactos están en `../03_API/app/schemas.py` y en Swagger
(`http://127.0.0.1:8000/docs`).

---

## 8. Seguridad

- **Cola y sesión cifradas:** `flutter_secure_storage` guarda la cola de
  propuestas, el JWT y el perfil (Keychain/Keystore en móvil y almacenamiento
  cifrado del navegador en web). En web requiere HTTPS o `localhost`.
- **SQLCipher** queda como backend móvil opcional tras `PropuestaAlmacen`; no se
  usa en la demo web porque el navegador no tiene SQLite cifrado nativo.
- El JWT nunca se escribe en logs ni en texto plano fuera del almacenamiento seguro.
- El código OTP no se persiste en la app más allá del campo de entrada en memoria.
- No se registran tokens, códigos ni datos clínicos en `print`/Crashlytics.
- La app no accede a Supabase directamente; toda escritura pasa por la API.

---

## 9. Pruebas previstas

| Nivel | Caso |
|---|---|
| Unit | Serialización de la cola, generación estable de `client_request_id`. |
| Widget | Modal bloqueante: no se cierra por gesto ni botón Atrás. |
| Integración | Offline → guardar propuesta → reconectar → `PROCESADA` → OTP → `CONFIRMADA`. |
| Integración | Offline → reconectar → `CONFLICTO` → alternativas mostradas. |
| Integración | OTP incorrecto 3 veces → propuesta vencida y cupo liberado. |
| Integración | Reenvío con enfriamiento y límite de 2. |

**Estado:** cola, modal y flujo offline → `PROCESADA`/`CONFLICTO` están cubiertos
con pruebas automatizadas (`test/session_test.dart`, `test/propuestas_almacen_test.dart`,
`test/sync_service_test.dart`). El flujo OTP completo se valida en las pruebas del
backend; falta una prueba de widget dedicada a la pantalla OTP (P2-3).

---

## 10. Configuración de entorno

La app recibe la URL base por `--dart-define`:

```powershell
flutter run --dart-define=API_BASE_URL=http://10.0.2.2:8000
```

- Emulador Android: `10.0.2.2` apunta al host.
- Dispositivo físico: IP de la LAN donde corre la API.
- Producción: URL HTTPS del despliegue.

El canal OTP (`EMAIL`, `SMS`, `AMBOS`) se configura **en el backend** con `OTP_CANAL`;
la app solo muestra lo que informa `GET /citas/{id}/estado-otp`.

> **Demo:** `run_demo.ps1` levanta la API con `OTP_CANAL=SMS` y un gateway local
> (`03_API/tools/otp_gateway_demo.py`) que guarda el código en
> `%TEMP%\mediapp_otp_demo.log`. No se modifica `.env` y el gateway solo escucha
> en `127.0.0.1`.

---

## 11. Estado de implementación (13/12/2026)

| Diseño | Estado real |
|---|---|
| Login RUT + JWT | Implementado; el token y el perfil se restauran desde almacenamiento cifrado (P1-2). |
| Agenda de cupos | Implementado sin filtros de fecha/especialidad (P2-2). |
| Reserva online idempotente | Implementado (`client_request_id` + `Idempotency-Key`). |
| Modal offline bloqueante | Implementado con el texto exacto y `PopScope`. |
| Cola FIFO | Implementada y persistida cifrada; sobrevive al cierre (P1-1). |
| Sync al reconectar | Implementado con backoff y avisos automáticos; FIFO probado (P1-3/P1-4). |
| Pantalla OTP | Implementada: vigencia, intentos, reenvíos y errores. |
| «Mis horas» | Implementado; sin cancelar/reprogramar (P2-4). |
| Alternativas de conflicto | Se muestran; aún no son seleccionables (P2-1). |
| APK Android | Compilado con `build_apk.ps1` (firma de depuración, `compileSdk 36`, `minSdk 24`); sin probar en teléfono físico. |
| Panel administrativo | Pendiente (P3-3). |

Evidencia de la sesión:

- `flutter analyze`: sin observaciones.
- `flutter test`: **33 pruebas aprobadas** (5 API, 5 modal, 8 cola, 5 sesión,
  4 persistencia, 6 sincronización).
- `flutter test test/api_contrato_test.dart --dart-define=API_E2E=true`:
  3 pruebas aprobadas contra la API real.
- `flutter build web --release`: compila y Edge headless carga Flutter.
- `flutter build apk --release`: `dist/MediaApp-0.1.0-release.apk` (48.2 MB);
  firma y manifiesto verificados con `apksigner`/`aapt2`; incluye `arm64-v8a`,
  `armeabi-v7a` y `x86_64`.
- `run_demo.ps1 -Lan -NoFlutter`: `GET /health` responde `200` por la IP de red
  local, además de `127.0.0.1`.
- Gateway OTP de demo: `GET /health` y `POST /webhook` verificados; el código
  queda en el archivo temporal y no aparece en la consola del gateway.

Siguiente paso: P2-1 (alternativas seleccionables) y P2-3 (prueba de widget de OTP).
