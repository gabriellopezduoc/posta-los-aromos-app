# Sprint 3 — MediApp Los Aromos

**Periodo:** 01/12/2026 – 15/12/2026 (2 semanas)
**Equipo:** Gabriel López (Product Owner), Dafne Pérez (Scrum Master), Ricardo Aguirre y Maikel Rojas (Desarrollo)
**Documento fuente:** ERS v4.0 (`01_Documentos_de_Entrega/RQY1101_Parcial3_Encargo_Dafne_Ricardo_Gabriel_Maikel_v4.0.docx`)

---

## 1. Sprint Goal

> **De la propuesta offline a la hora confirmada:** incorporar la confirmación con código OTP
> (RF-12 / HU-04C) para que ningún paciente crea que tiene una reserva cuando la solicitud quedó
> en modo avión, y completar la coordinación clínica y la inteligencia de datos del producto.

El Sprint 3 nace de la retroalimentación del stakeholder del 01/12/26 (Sprint Review del Sprint 2):
se validó el aviso de sin conexión y se pidió reforzarlo con una ventana bloqueante, además de
condicionar la reserva definitiva a un código enviado por correo o SMS e ingresado en la app.

---

## 2. Recalibración de velocidad y capacity

La referencia inicial era **18–20 SP por Sprint** (Sección 7.1.1 del ERS). El Sprint 3 estaba
comprometido en **20 SP**. La retroalimentación incorporó **HU-04C (3 SP)**, por lo que el
backlog comprometido queda en **23 SP**.

- La API ya dejó **terminada la capa de servidor de HU-04C** (modelo, estados, OTP, endpoints,
  auditoría y 8 pruebas nuevas); el esfuerzo restante de esa historia es la interfaz Flutter.
- Si aparece un impedimento externo (HU-08A depende de la red pública de salud), **HU-10 (5 SP)**
  es la primera candidata a postergarse, volviendo el Sprint a **18 SP** y respetando la capacity.
- La velocidad real se recalculará con las historias que cierren la DoD al final del Sprint.

---

## 3. Sprint Backlog

| HU | Título | SP | Módulo | Estado de la capa API |
|---|---|---:|---|---|
| HU-08A | Registro de derivaciones a la red pública | 5 | Coordinación clínica | Implementado (owner del Sprint 2) |
| HU-08B | Consulta del estado de derivación | 3 | Coordinación clínica | Implementado |
| HU-09 | Programación de controles crónicos | 5 | Inteligencia de datos | Implementado |
| HU-10 | Reportes estadísticos (JSON/CSV) | 5 | Inteligencia de datos | Implementado |
| HU-11 | Información institucional | 2 | Soporte | Implementado |
| **HU-04C** | **Confirmación de reserva con código OTP** | **3** | Agenda | **API completada en este Sprint; UI pendiente** |
| **Total** |  | **23 SP** |  |  |

**HU-04C — Historia:**
> Como Paciente Rural o Familiar/Cuidador, quiero confirmar mi hora con un código recibido por
> correo o SMS para saber con certeza que el cupo es mío y que nadie más lo puede tomar.

**Criterios de aceptación (HU-04C):** CA-05.5 (código inmediato con conexión), CA-05.6
(sin conexión: propuesta cifrada → sincronización FIFO → OTP; si el cupo está tomado se ofrecen
alternativas y **no** se envía código) y CA-05.7 (6 dígitos, un solo uso, hash, 3 intentos,
reenvío limitado y auditoría). Complementan CA-04.5/CA-04.6 y CA-04B.4/CA-04B.5.

---

## 4. Desglose de tareas técnicas

Las tareas T-08A a T-11 corresponden al desglose original del ERS (Sección 7.3). Se listan
junto a las nuevas tareas HU-04C para dejar trazable el compromiso del Sprint.

| HU | Tarea | Descripción | Responsable | SP | Avance |
|---|---|---|---|---:|---|
| HU-08A | T-08A.1 | Diseñar el formulario web de derivaciones (paciente, destino, diagnóstico) | Ricardo Aguirre | 1 | **Hecho en Flutter** (`seguimiento_tab.dart`: centro destino + motivo) |
| HU-08A | T-08A.2 | Construir el endpoint de integración con la red de salud municipal | Maikel Rojas | 2 | Contrato interno listo; integración externa pendiente |
| HU-08A | T-08A.3 | Programar la actualización de estados (Solicitada, Confirmada, Atendida) | Maikel Rojas | 1 | Hecho (máquina de estados en API) |
| HU-08A | T-08A.4 | Pruebas de integración y seguridad de datos de salud | Equipo | 1 | Pendiente |
| HU-08B | T-08B.1 | Pantalla de estado de derivación en la app | Ricardo Aguirre | 1 | **Hecho en Flutter** (`seguimiento_tab.dart`: estado visible al paciente) |
| HU-08B | T-08B.2 | Consulta del estado desde la app | Maikel Rojas | 1 | Hecho en API |
| HU-08B | T-08B.3 | Avisar el cambio de estado y probar el flujo | Equipo | 1 | Pendiente |
| HU-09 | T-09.1 | Modelar programas de control (hipertensión, diabetes, embarazo, niño sano) | Maikel Rojas | 1 | Hecho |
| HU-09 | T-09.2 | Generador de secuencias de citas preventivas | Maikel Rojas | 2 | Hecho en API |
| HU-09 | T-09.3 | Interfaz web de calendarización | Ricardo Aguirre | 1 | **Hecho en Flutter** (lista + alta de controles en `seguimiento_tab.dart`) |
| HU-09 | T-09.4 | Conectar notificaciones y probar | Equipo | 1 | Parcial |
| HU-10 | T-10.1 | Consultas agregadas de asistencia y ausentismo | Maikel Rojas | 2 | Hecho |
| HU-10 | T-10.2 | Exportación en CSV | Maikel Rojas | 1 | Hecho |
| HU-10 | T-10.3 | Exportación en PDF | Ricardo Aguirre | 1 | **Hecho** (`/reportes/asistencia.pdf` y `?formato=pdf` con ReportLab; test E2E `test_reportes.py::test_reporte_pdf`) |
| HU-10 | T-10.4 | Comparar con la línea base del 33 % y probar | Equipo | 1 | **Hecho**: el PDF y la pantalla de Reportes en Flutter muestran la asistencia global sobre/bajo la línea base del 33 %; cubierto por pruebas automatizadas |
| HU-11 | T-11.1 | Vista pública de horarios, rondas, contactos y ubicación | Ricardo Aguirre | 1 | **Hecho en Flutter** (`info_tab.dart`) |
| HU-11 | T-11.2 | Cargar y mantener contenido institucional | Maikel Rojas | 1 | Hecho en SQL seed |
| **HU-04C** | **T-04C.1** | Modelo `OtpCita`, estados `PENDIENTE_OTP`/`PROPUESTA_VENCIDA`, retención temporal del cupo, endpoints y auditoría (RF-12) | Maikel Rojas | 1 | **Hecho en la API** (`sql/008_otp.sql`, 8 tests) |
| **HU-04C** | **T-04C.2** | Modal bloqueante sin red con el texto exacto acordado y botones «Entendido», «Continuar como propuesta», «Intentar de nuevo» (CA-04.5 / CA-04B.4) | Ricardo Aguirre | ½ | **Hecho en Flutter** (13/12/2026, `test/offline_modal_test.dart`) |
| **HU-04C** | **T-04C.3** | Rotular «Propuesta de cita – pendiente de verificación» y construir la pantalla de ingreso del código con reenvío (CA-04.6 / CA-04B.5 / CA-05.5) | Ricardo Aguirre | 1 | **Hecho en Flutter** (`otp_screen.dart`) |
| **HU-04C** | **T-04C.4** | Conectar la cola cifrada con el OTP posterior a la sincronización y pruebas E2E offline → online (CA-05.6/.7) | Maikel Rojas + Equipo | ½ | **Hecho**: cola cifrada persistente, sync con backoff y pruebas offline → `PROCESADA`/`CONFLICTO` (`test/sync_service_test.dart`) |
| **HU-04C** |  | **Total HU-04C** |  | **3** |  |

---

## 5. Texto exacto del aviso bloqueante (CA-04.5)

La app Flutter debe desplegar una ventana modal a pantalla completa cuando el dispositivo esté
sin conexión o en modo avión y el usuario pulse «Reservar hora». El mensaje destacado es:

> **Ojo: esta es una propuesta de cita; aún NO está reservada. Cuando conectes a Internet verificaremos si el cupo está libre**

Solo se podrá cerrar mediante una acción explícita: **«Entendido»**, **«Continuar como propuesta»**
o **«Intentar de nuevo»**. Mientras tanto, la solicitud se rotula
**«Propuesta de cita – pendiente de verificación»** y está prohibido mostrar «Hora reservada»
o «Cita confirmada» antes de CA-05.5.

---

## 6. Estado de la API al inicio del Sprint (evidencia HU-04C)

| Elemento | Implementación |
|---|---|
| Estados | `PENDIENTE_OTP`, `CONFIRMADA`, `PROPUESTA_VENCIDA`; cupo `BLOQUEADO` → `RESERVADO` / `DISPONIBLE` |
| Modelo | `app/models.py`: `OtpCita` + `HoraMedica.confirmada_en`; `sql/008_otp.sql` para Supabase |
| Configuración | `OTP_LONGITUD=6`, `OTP_VIGENCIA_MINUTOS=10`, `OTP_MAX_INTENTOS=3`, `OTP_MAX_REENVIOS=2`, `OTP_CANAL=EMAIL` |
| Endpoints | `POST /citas/{id}/confirmar-codigo`, `POST /citas/{id}/reenviar-codigo`, `GET /citas/{id}/estado-otp` (y alias `/horas`) |
| Sync | `reservar_hora` crea propuesta; `confirmar_hora` sin código se rechaza con RF-12; `confirmar_hora_codigo` confirma |
| Seguridad | Hash `SHA256(SECRET_KEY:id_cita:código)`; el código viaja al gateway, nunca a logs ni a `notificaciones` |
| Auditoría | `ENVIAR_OTP`, `REENVIAR_OTP`, `OTP_FALLIDO`, `OTP_EXPIRADO`, `CONFIRMAR_CON_CODIGO` en `logs_auditoria` |
| Pruebas | 24 tests en total; 8 específicos de OTP en `tests/test_otp.py` |

Ver `README.md` (§RF-12), `docs/trazabilidad.md` y `docs/mapeo_supabase.md`.

---

## 7. Ceremonias y acuerdos

- **Sprint Planning (01/12):** se acepta la retroalimentación del stakeholder, se incorpora HU-04C
  al Sprint y se recalibra la carga a 23 SP con HU-10 como candidata a postergación.
- **Daily Scrum:** 15 min por chat, de lunes a viernes; preguntas «¿qué hice?, ¿qué haré?,
  ¿qué impedimentos tengo?». Se registran los impedimentos en el tablero.
- **Enfoque de entrega:** *Vertical Slice* acordado en la retrospectiva del Sprint 1: cada HU
  debe incluir UI + lógica + datos + servidor en la misma iteración para cerrar la DoD.
- **Sprint Review (15/12):** demostrar el flujo offline → sincronización → OTP → `CONFIRMADA`
  y las vistas de derivaciones, controles, reportes e información.
- **Retrospectiva (15/12):** revisar la precisión de la estimación tras la recalibración y la
  integración con el gateway de correo/SMS.

### Definition of Ready (DoR)

Historia con criterios de aceptación verificables, dependencias identificadas, estimación < 8 SP,
datos y endpoints disponibles y diseño de pantalla definido.

### Definition of Done (DoD) para HU-04C

- [x] Modal bloqueante con el texto exacto y las tres acciones explícitas (Flutter).
- [x] Solicitud offline cifrada y rotulada como propuesta; nunca «reservada» antes del OTP.
      (Cola persistida cifrada con `flutter_secure_storage`.)
- [x] Código recibido por correo/SMS y pantalla de ingreso con reenvío limitado (Flutter).
- [x] `POST /citas/{id}/confirmar-codigo` devuelve `CONFIRMADA` y el cupo queda `RESERVADO`.
- [x] Expiración y 3 intentos fallidos liberan el cupo; auditoría completa en `logs_auditoria`.
- [x] Sin conexión + cupo tomado → alternativas y **sin** envío de código (CA-05.6).
- [x] Pruebas automatizadas (26 API + 33 app + 3 contrato); demostración en la Sprint Review pendiente.
- [x] APK Android instalable: `04_Aplicacion_Movil/dist/MediaApp-0.1.0-release.apk`
      (`build_apk.ps1`, Android 36, `minSdk 24`, firma de depuración). Falta la prueba
      en teléfono físico y la firma de producción.

---

## 8. Riesgos y mitigación

| Riesgo | Mitigación |
|---|---|
| Carga de 23 SP por encima de la referencia 18–20 SP | API de HU-04C ya completada; postergar HU-10 (5 SP) si hay bloqueos externos |
| HU-08A depende de la red pública de salud | Mantener la máquina de estados interna y el webhook simulado como contrato |
| Entrega del OTP con baja cobertura rural | Soportar EMAIL y SMS; reenvío limitado y enfriamiento de 1 min |
| Fuga del código en logs | El código solo viaja al gateway; se persiste como hash y se audita el evento, no el valor |
| Doble reserva mientras el OTP está vigente | Cupo `BLOQUEADO` con expiración automática del código a los 10 min |

---

## 9. Trazabilidad

RF-12 → HU-04C → `POST /citas`, `POST /sync/solicitudes`, `POST /citas/{id}/confirmar-codigo`,
`POST /citas/{id}/reenviar-codigo`, `GET /citas/{id}/estado-otp` → `tests/test_otp.py`.
Criterios: CA-04.5, CA-04.6, CA-04B.4, CA-04B.5, CA-05.5, CA-05.6, CA-05.7.
