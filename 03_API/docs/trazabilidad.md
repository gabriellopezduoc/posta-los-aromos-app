# Matriz de trazabilidad (RF → HU → endpoint → test)

Prototipo API. El DoD del informe exige que cada requisito funcional tenga un endpoint
y una prueba automatizada. Los códigos de HU siguen el refinamiento del informe
`RQY1101_Parcial2_Encargo_Dafne_Ricardo_Gabriel_Maikel_v3.1.docx`.

| RF | HU | Regla / criterio | Endpoint(s) | Test |
|---|---|---|---|---|
| RF-01 | HU-01 | Registro con RUT válido + REG-01 (padrón simulado) | `POST /auth/registro` | `tests/test_auth.py::test_registro_login_y_perfil`, `::test_registro_fuera_del_padron` |
| RF-01 | HU-01 | Login JWT propio (RUT + password) y perfil | `POST /auth/login`, `GET /auth/me` | `tests/test_auth.py::test_registro_login_y_perfil`, `::test_login_contraseña_incorrecta` |
| RF-02 | HU-02 | Alta de representados; REG-04 máx. 5 activos | `POST /representados`, `GET /representados` | `tests/test_reglas.py::test_reg04_maximo_cinco_representados` |
| RF-03 | HU-03 | Consulta de cupos disponibles por profesional/especialidad/fecha | `GET /agenda/cupos` | `tests/test_reportes.py::test_reportes_json_y_csv` (fixture `crear_cupo`) |
| RF-03 | HU-07A | Catálogos, plantillas y generación de cupos | `POST /agenda/especialidades`, `/profesionales`, `/plantillas`, `/cupos/generar`, `/cupos/puntuales` (fechas concretas sin recurrencia) | `tests/test_reportes.py::test_generar_cupos_puntuales_no_crea_recurrencia_ni_duplica` + seed |
| RF-04 | HU-04A | Reserva online con REG-02 (≥12 h) | `POST /citas` | `tests/test_reglas.py::test_reg02_rechaza_menos_de_12_horas` |
| RF-04 | HU-04A | CA-05.4 (12–24 h sin recordatorio; >24 h con recordatorio) | `POST /citas` | `tests/test_reglas.py::test_ca054_12_a_24h_solo_confirmacion` |
| RF-04 | HU-04A | Idempotencia de la reserva | `POST /citas` + `Idempotency-Key` | `tests/test_reglas.py::test_idempotencia_no_duplica_cita` |
| RF-04 | HU-04B | Sync FIFO, reintentos y cupos alternativos | `POST /sync/solicitudes` | `tests/test_sync.py::test_sync_fifo_conflicto_alternativas_e_idempotencia` |
| RF-12 | HU-04C | CA-04.5 / CA-04B.4: aviso modal bloqueante sin red (texto exacto en `docs/sprint3.md`) | `GET /citas/{id}/estado-otp` (estado para la UI; el modal lo renderiza Flutter) | `tests/test_otp.py::test_estado_otp_para_la_app` |
| RF-12 | HU-04C | CA-04.6 / CA-04B.5: la solicitud queda como **propuesta**, nunca "reservada" | `POST /citas`, `POST /sync/solicitudes` | `tests/test_otp.py::test_reserva_queda_pendiente_de_codigo_y_cupo_retenido`, `::test_sync_no_permite_confirmar_sin_codigo` |
| RF-12 | HU-04C | CA-05.5: OTP inmediato con conexión; `CONFIRMADA` solo al ingresarlo | `POST /citas/{id}/confirmar-codigo` | `tests/test_otp.py::test_confirmar_con_codigo_reserva_definitivamente` |
| RF-12 | HU-04C | CA-05.6: sin red, propuesta cifrada → FIFO → OTP; sin código no se confirma | `POST /sync/solicitudes` (operaciones `reservar_hora`, `confirmar_hora_codigo`) | `tests/test_otp.py::test_sync_no_permite_confirmar_sin_codigo` |
| RF-12 | HU-04C | CA-05.7: 6 dígitos, hash, 3 intentos, reenvío limitado y auditoría | `POST /citas/{id}/confirmar-codigo`, `POST /citas/{id}/reenviar-codigo`, worker | `tests/test_otp.py::test_codigo_incorrecto_agota_intentos_y_libera_cupo`, `::test_reenviar_codigo_y_limite`, `::test_expiracion_del_codigo_libera_el_cupo`, `::test_confirmar_codigo_expirado_libera_cupo_inmediatamente` |
| RF-12 | HU-04C | OTP por correo y SMS con destinatario correcto (`OTP_CANAL=AMBOS`) | Gateway de notificaciones (`NOTIFICATION_BACKEND=webhook`) | `tests/test_otp.py::test_otp_ambos_canales_envia_correo_y_sms`, `::test_gateway_webhook_recibe_destinatario` |
| RF-05 | HU-05 | Notificaciones y recordatorio automático 24 h ±15 min | `GET /notificaciones`, worker | `tests/test_reglas.py::test_ca054_12_a_24h_solo_confirmacion` |
| RF-06 | HU-06 | Confirmar / reprogramar / cancelar / atendida | `PATCH /citas/{id}/confirmar`, `/atendida`; `POST /citas/{id}/reprogramar`, `/cancelar` | `tests/test_reglas.py::test_reg03_cancelar_a_menos_de_2h` |
| RF-06 | HU-06 | REG-03: aviso libera cupo y deja `INASISTENCIA_AVISADA` | `POST /citas/{id}/inasistencia` | `tests/test_reglas.py::test_reg03_aviso_libera_cupo_y_deja_estado` |
| RF-07 | HU-07B | RBAC y cambio de rol | `GET /admin/roles`, `PATCH /admin/usuarios/{id}/rol` | `tests/test_reportes.py::test_roles_y_cambio_de_rol` |
| RF-07 | HU-07B | Auditoría inalterable (RNF-05) | `GET /auditoria` | `tests/test_reportes.py::test_auditoria_registra_acciones` |
| RF-08 | HU-08A/B | Derivaciones con máquina de estados (sin API CESFAM) | `POST /derivaciones`, `GET /derivaciones/mias`, `PATCH /derivaciones/{id}/estado` | `tests/test_reportes.py::test_derivacion_transicion_invalida` |
| RF-09 | HU-09 | Controles periódicos | `POST/GET /controles` | Worker cubierto por `procesar_recordatorios` |
| RF-10 | HU-10 | Reporte de asistencia JSON y CSV | `GET /reportes/asistencia`, `/reportes/asistencia.csv` | `tests/test_reportes.py::test_reportes_json_y_csv` |
| RF-11 | HU-11 | Info de posta, rondas y emergencias | `GET /info/posta`, `/info/rondas`, `/info/emergencias` | `tests/test_reportes.py::test_info_publica` |
| RNF-01 | HU-04B | Tolerancia offline y sincronización ≥99.5 % | `POST /sync/solicitudes` | `tests/test_sync.py::test_sync_fifo_conflicto_alternativas_e_idempotencia` |
| RNF-05 | HU-07B | Trazabilidad de acciones | `GET /auditoria` | `tests/test_reportes.py::test_auditoria_registra_acciones` |

## Cobertura

```text
28 tests, 0 fallos  (python -m pytest -q)
```

El detalle del Sprint 3 (objetivo, backlog, tareas y pendientes Flutter) está en
`docs/sprint3.md`. El backlog priorizado del frontend está en
`../04_Aplicacion_Movil/PLAN.md`.

## Frontend Flutter (13/12/2026)

La app vive en `../04_Aplicacion_Movil/` y consume solo esta API.

| RF / HU | Endpoint API | Ítem Flutter | Prueba Flutter |
|---|---|---|---|
| HU-01 | `/auth/login`, `/auth/me` | Login por RUT, perfil y sesión persistente cifrada | `test/session_test.dart`, `test/api_contrato_test.dart` |
| HU-03/04A | `/agenda/cupos`, `/agenda/profesionales`, `/citas` | Agenda y reserva idempotente | `test/api_client_test.dart` |
| HU-04B | `/sync/solicitudes` | Cola FIFO cifrada + worker de sync + backoff | `test/propuestas_test.dart`, `test/propuestas_almacen_test.dart`, `test/sync_service_test.dart` |
| HU-04C | `/citas/{id}/estado-otp`, `/confirmar-codigo`, `/reenviar-codigo` | Modal offline bloqueante, propuesta, pantalla OTP | `test/offline_modal_test.dart` |
| RF-12 | `/sync/solicitudes` (conflicto) | Aviso «La hora ya fue tomada» + alternativas | `test/sync_service_test.dart` |
| HU-06 | `/citas/mias` | «Mis horas» | `test/api_contrato_test.dart` (contrato real) |
| HU-08A/B | `/derivaciones/mias`, `POST /derivaciones`, `PATCH /derivaciones/{id}/estado` | Pestaña Seguimiento: solicitar derivación, ver estado y cambiarlo como personal | `test/seguimiento_info_test.dart`, `test/api_client_test.dart` |
| HU-09 | `/controles` | Controles periódicos en Seguimiento (lista + alta) | `test/seguimiento_info_test.dart` |
| HU-11 | `/info/posta`, `/info/rondas`, `/info/emergencias` | Pestaña Información (posta, rondas, emergencias) | `test/seguimiento_info_test.dart`, `test/api_client_test.dart` |
| HU-10 | `/reportes/asistencia` (JSON/CSV), `/reportes/asistencia.pdf` | **Solo panel web** (`05_Web/index.html`): tabla, CSV y PDF con comparación vs línea base 33 % (fuera del menú de la app móvil) | API `tests/test_reportes.py::test_reporte_pdf`; panel probado en navegador |

Cobertura frontend: `flutter analyze` sin observaciones; **47 pruebas** de app y
**3 pruebas de contrato** (`--dart-define=API_E2E=true`).

El bloque
P2 (alternativas seleccionables, filtros, widget OTP, cancelar/reprogramar) quedó
hecho el 13/12/2026. La persistencia cifrada ya está implementada
con `flutter_secure_storage`; SQLCipher queda como backend móvil opcional.

Entrega móvil: `04_Aplicacion_Movil/build_apk.ps1` genera
`dist/MediaApp-0.1.0-release.apk` (Android 36, `minSdk 24`, firma de depuración).
Firma y manifiesto verificados con `apksigner`/`aapt2`; falta la prueba en un
teléfono físico y la firma de producción.

