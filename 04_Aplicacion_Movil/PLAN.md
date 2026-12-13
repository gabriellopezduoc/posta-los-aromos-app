# Plan priorizado — MediApp Flutter (13/12/2026)

Documento de trabajo para ordenar el cierre del Sprint 3 y la entrega del
frontend. Complementa [`ARQUITECTURA.md`](ARQUITECTURA.md),
[`README.md`](README.md) y `../03_API/docs/sprint3.md`.

## 1. Criterio de prioridad

| Nivel | Significado | Regla |
|---|---|---|
| **P0** | Bloquea la demostración | Sin esto no se puede mostrar el flujo completo de reserva + OTP + offline. |
| **P1** | Requisito funcional no demostrable todavía | Afecta CA del ERS (persistencia cifrada, sesión, reintentos). |
| **P2** | Calidad y completitud de la experiencia | Mejoras visibles, pruebas adicionales, acciones secundarias. |
| **P3** | Entrega del artefacto | APK, empaquetado, documentación de instalación. |
| **P4** | Producción | Proveedores reales, seguridad de despliegue. |

## 2. Backlog priorizado

### P0 — Demo funcional (en ejecución)

| ID | Entregable | Estado | Criterio de aceptación |
|---|---|---|---|
| P0-1 | Documentación veraz del frontend (README, ARQUITECTURA, PLAN, trazabilidad, ESTADO_SESION) | Hecho | Los documentos describen lo implementado y lo pendiente sin contradicciones. |
| P0-2 | Gateway OTP local de demo (`03_API/tools/otp_gateway_demo.py`) | Hecho | Recibe `POST /webhook`, guarda `destinatario`, `canal`, `hora_id` y `codigo` en un archivo temporal; no escribe el código en la BD ni en los logs de la API. |
| P0-3 | Script `run_demo.ps1` que levanta gateway + API + app en Edge | Hecho | Un solo comando deja la demo operativa y limpia los procesos al salir. |
| P0-4 | Verificación del flujo de demo | Hecho | Gateway probado con un POST real; pruebas de contrato contra la API real; build web cargado en Edge headless. |
| P0-5 | Instrucciones de demo y lectura del código OTP | Hecho | README explica dónde se lee el código y qué configuración usa la demo. |

**Decisión P0:** la demo usa `OTP_CANAL=SMS` y `NOTIFICATION_BACKEND=webhook`
contra un gateway local. No se modifica `.env`: las variables se pasan solo al
proceso de la API que inicia `run_demo.ps1`. Los usuarios demo tienen teléfono,
pero no correo; por eso SMS.

### P1 — Confiabilidad offline

| ID | Entregable | Estado | Criterio de aceptación |
|---|---|---|---|
| P1-1 | Persistencia cifrada de la cola de propuestas | **Hecho** (13/12/2026) | La cola se guarda cifrada en `flutter_secure_storage` y sobrevive al cierre de la app. Ver decisión P1-1. |
| P1-2 | Sesión persistente y segura | **Hecho** (13/12/2026) | El JWT y el perfil se guardan cifrados; al arrancar se validan con `GET /auth/me`. Token rechazado → se borra; sin red → se conserva el perfil cacheado. |
| P1-3 | Reintentos con backoff y reconciliación | **Hecho** (13/12/2026) | Error transitorio (sin red/timeout/5xx) incrementa `intentos` y programa el próximo intento (10 s, 20 s, 40 s… hasta 5 min); la propuesta no se pierde ni se duplica. |
| P1-4 | E2E offline → online automatizado | **Hecho** (13/12/2026) | `test/sync_service_test.dart`: offline no envía, reconexión → `PROCESADA`/`CONFLICTO`, FIFO, 401 y 5xx. La confirmación OTP se cubre con las pruebas de contrato de la API. |

**Decisión P1-1:** SQLCipher no existe en Flutter Web y el equipo no tiene SDK
Android para validar una implementación nativa. Para que la cola sobreviva al
cierre **en todos los objetivos de la demo**, se usa `flutter_secure_storage`
(Keychain/Keystore en móvil y almacenamiento cifrado del navegador en web) con
JSON de la cola. La interfaz `PropuestaAlmacen` permite sustituir el backend por
SQLCipher en móvil cuando exista SDK, sin tocar la UI ni el repositorio.

**Cifrado:** el contenido de la cola, el JWT y el perfil nunca se escriben en
texto plano ni en logs. En web, `flutter_secure_storage` solo opera sobre HTTPS
o `localhost`; la demo cumple esa condición.

### P2 — Completitud funcional y UX

| ID | Entregable | Estado | Criterio de aceptación |
|---|---|---|---|
| P2-1 | Alternativas de conflicto seleccionables | **Hecho** (13/12/2026) | Al tocar una alternativa se inicia una nueva reserva con su `cupo_id`, desde el diálogo de conflicto, la agenda y la bandeja de propuestas (`reservarAlternativa` en `reserva_flujo.dart`). |
| P2-2 | Filtros de agenda por fecha y especialidad | **Hecho** (13/12/2026) | Barra de filtros en la agenda; la consulta usa `GET /agenda/cupos?fecha=&especialidad_id=` omitiendo los parámetros sin filtro. |
| P2-3 | Pruebas de widget de OTP y de sincronización | **Hecho** (13/12/2026) | `test/otp_screen_test.dart` (widget OTP: rótulo/vigencia/intentos/reenvíos, código corto, confirmación y reenvío) más `test/sync_service_test.dart` (FIFO, backoff, `PROCESADA`/`CONFLICTO`). |
| P2-4 | Detalle y cancelación de una cita | **Hecho** (13/12/2026) | Tocar una cita en «Mis horas» abre el detalle; cancelar/reprogramar vía `POST /citas/{id}/cancelar\|reprogramar` (REG-03 se muestra desde la API) y refresca la lista. |

### P3 — Entrega móvil

| ID | Entregable | Estado | Criterio de aceptación |
|---|---|---|---|
| P3-1 | Android SDK y APK instalable | **Hecho** (13/12/2026) | APK firmado generado en `dist/MediaApp-0.1.0-release.apk`; firma, manifiesto y ABIs verificados. Falta la instalación en un teléfono físico. |
| P3-2 | iOS | Bloqueado | Requiere macOS/Xcode; no disponible en este equipo. |
| P3-3 | Panel administrativo web | **Hecho mínimo** (13/12/2026) | Panel estático en `../05_Web/index.html` (login ADMIN, reportes HU-10 con CSV/PDF — fuera del menú móvil —, auditoría y agenda). |

**Detalle P3-1:** se instalaron JDK 17 (Temurin) y Android command-line tools en
`C:\Users\gabol\Android` (fuera de OneDrive), con `compileSdk 36`, `targetSdk 36`,
`minSdk 24`. `build_apk.ps1` compila el APK y lo copia a `dist/`. Firma de
depuración (válida para instalar; no sirve para publicar). La virtualización del
equipo está deshabilitada, así que el emulador sigue sin ser viable: la app se
instala en un teléfono físico o se demuestra en Edge.

### P4 — Producción

| ID | Entregable | Estado | Criterio de aceptación |
|---|---|---|---|
| P4-1 | Proveedor real de correo/SMS y correos demo (`009`) | Bloqueado | Requiere credenciales y autorización explícita para aplicar `sql/009_emails_demo.sql`. |
| P4-2 | Endurecimiento de despliegue | Pendiente | `CORS_ORIGINS` restringido, HTTPS, rotación de `SECRET_KEY`, sin `debug`. |

## 3. Riesgos y mitigaciones

| Riesgo | Impacto | Mitigación |
|---|---|---|
| No hay proveedor real de OTP | La demo no puede mostrar el código | Gateway local P0-2/P0-3, solo en `127.0.0.1`. |
| SQLCipher no existe en web | No se puede usar SQLite cifrado en navegador | P1-1: `flutter_secure_storage` cifrado en todas las plataformas; SQLCipher queda como backend móvil opcional. |
| Sin SDK Android | No había APK | **Resuelto**: JDK 17 + command-line tools en `C:\Users\gabol\Android`; `build_apk.ps1` genera `dist/MediaApp-0.1.0-release.apk`. |
| Usuarios demo sin correo | `OTP_CANAL=EMAIL` no tendría destinatario | Demo con `OTP_CANAL=SMS`. |
| Almacenamiento seguro no disponible | La sesión/cola no persiste | La app degrada a memoria sin romperse; se avisa en la documentación. |

## 4. Decisiones de implementación

1. La API sigue siendo la única fuente de datos; la app no consulta Supabase.
2. La cola FIFO se persiste cifrada en `flutter_secure_storage` a través de
   `AlmacenPropuestasSeguro`. La interfaz `PropuestaAlmacen` permite cambiar a
   SQLCipher en móvil sin tocar la UI.
3. El `client_request_id` se genera una sola vez (UUID v4) y se reutiliza en
   `POST /citas` y `POST /sync/solicitudes`.
4. El modal offline usa `showGeneralDialog(barrierDismissible: false)` +
   `PopScope(canPop: false)`; sus únicas salidas son sus tres botones.
5. El rótulo visible es siempre «Propuesta de cita – pendiente de verificación»
   (texto exacto de `docs/sprint3.md`).
6. Los conflictos de sincronización se avisan automáticamente una vez por
   propuesta (`avisoConflictoMostrado`), con sus alternativas.
7. Los reintentos usan espera exponencial (10 s → 300 s) y se revisan cada 20 s
   mientras haya conexión y propuestas pendientes.
8. Al arrancar, la sesión se restaura desde almacenamiento cifrado y se valida
   con `GET /auth/me`; sin red se conserva el perfil cacheado.
9. No se imprimen tokens, códigos ni credenciales en la app ni en la API. El
   gateway local es la excepción controlada: representa al proveedor y guarda el
   código en un archivo temporal fuera del repositorio.

## 5. Orden de ejecución

1. ~~P0-1 → P0-2 → P0-3 → P0-4 → P0-5~~ (hecho).
2. ~~P1-1 (cola cifrada), P1-2 (sesión persistente), P1-3 (backoff) y P1-4
   (E2E offline → online)~~ (hecho el 13/12/2026).
3. ~~P3-1 (Android SDK y APK)~~ (hecho el 13/12/2026).
4. ~~P2-1 (alternativas seleccionables), P2-2 (filtros), P2-3 (pruebas de OTP) y P2-4 (detalle/cancelar/reprogramar)~~ (hecho el 13/12/2026; `flutter analyze` limpio y 41 pruebas en verde + 3 de contrato omitidas por defecto).
5. P4-1 cuando existan correos reales y autorización para `009`.
