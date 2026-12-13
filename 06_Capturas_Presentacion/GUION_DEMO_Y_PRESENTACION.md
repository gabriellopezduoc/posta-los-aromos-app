# Guion de presentación y demo — MediApp Los Aromos

Presentación tipo **pitch/demo de prototipo** (no producto final): se centra
en el problema, las **decisiones** y la **metodología de trabajo** (Scrum),
con el programa como evidencia. ERS v4.0 · Sprint 3 (01–15/12/2026).

---

## 1. Estructura sugerida (~15 min, 10 láminas)

| # | Lámina | Mensaje en 1 frase |
|---|---|---|
| 1 | Portada + problema | “La salud rural no puede depender de la señal”: viajar horas, filas y cobertura intermitente. |
| 2 | Nuestra respuesta | MediApp Los Aromos: agenda digital offline-first para la posta rural. |
| 3 | Metodología | Scrum en 3 sprints con *vertical slice* (UI+API+datos en cada HU), roles PO/SM/Dev, daily 15 min, review/retro por sprint. |
| 4 | La decisión que cambió el plan | Feedback del stakeholder en Sprint 2 → nace **HU-04C (OTP)**: +3 SP, recalibración a 23 SP, HU-10 candidata a postergación. |
| 5 | Arquitectura decidida | API única fuente de datos; app sin acceso directo a la BD; UTC naive + `America/Santiago` en servidor. |
| 6 | Decisiones con trade-off | Ver tabla §3 (schema real vs paralelo, `flutter_secure_storage` vs SQLCipher, OTP 10 min/3 intentos, reportes fuera de la app). |
| 7 | **Demo en vivo** (tablet + panel) | Guion §2 (~5 min). Si algo falla: capturas numeradas / reel. |
| 8 | Evidencia y calidad | Matriz RF→HU→endpoint→test; 27 pruebas API + 47 Flutter; bug real detectado y corregido al probar en tablet (`HoraStr`). |
| 9 | Riesgos y mitigaciones | Cobertura rural (offline+OTP), fuga de código (hash+auditoría), capacidad 23 SP (HU-10 postergable), dependencia red pública (máquina de estados interna). |
| 10 | Cierre / siguiente paso | Piloto en una posta real: iOS, proveedor SMS real, HTTPS/firma producción e integración CESFAM formal. “Conversemos.” |

**Reparto sugerido:** PO abre problema/decisiones de negocio; SM cuenta
metodología y recalibración; Devs hacen la demo y la parte técnica.

## 2. Guion de demo en vivo (~5 min, en este orden)

Preparación previa (mañana de la presentación): servicios arriba
(`run_demo.ps1 -NoFlutter` + panel en `:8080`), cupos generados para la
fecha vía API ADMIN, tablet por USB con `adb reverse tcp:8000 tcp:8000`,
terminal abierta con `Get-Content "$env:TEMP\mediapp_otp_demo.log" -Tail 1`.

1. **Login paciente demo** (`11111111-1`) → Agenda con cupos reales. *(30 s)*
2. **Reserva online** de un cupo → pantalla OTP. Explicar RF-12 al mostrarla. *(1 min)*
   - Código: leerlo del log del gateway SMS local (visible en la terminal del PC).
3. **Offline**: activar **modo avión y quitar el reverse**
   (`adb reverse --remove tcp:8000`) → Reservar otro cupo → modal bloqueante
   → “Continuar como propuesta”. *(1 min)* — *El diferenciador: mostrar el badge “1 propuesta”.*
4. **Reconexión**: apagar modo avión y restaurar `adb reverse tcp:8000` →
   sync automática → “Ingresar código” → OTP → **Confirmada** en Mis horas. *(1,5 min)*
5. **Panel web (PC)**: login ADMIN → Registro de asistencia: **Marcar atendida**
   la cita recién confirmada → el badge cambia a **ATENDIDO** y el reporte se
   actualiza (sube el %) → descargar **PDF**. *(1 min)*
6. Cierre: “27 + 47 pruebas automatizadas respaldan cada requisito de la matriz”.

**Plan B si algo falla:** mostrar las capturas numeradas de esta carpeta en
el mismo orden (login → agenda → motivo → mis horas → seguimiento → info →
panel reporte/registro/auditoría) y/o los primeros 30 s del reel
`../02_Video/reel-avances/out/reel-inversionistas.mp4`.

## 3. Decisiones clave para defender (alternativa descartada → motivo)

| Decisión | Alternativa descartada | Por qué |
|---|---|---|
| Alinear la API al **schema real de Supabase** (ORM con `mapped_column`) | Crear schema paralelo en SQLite | Una sola fuente de verdad; los contratos HTTP no cambian. Costo: adaptadores (`HoraStr`, `UTCNaive`, `RolDB`) — y un bug real que solo apareció contra Postgres. |
| **Offline-first**: cola FIFO cifrada + idempotencia (`client_request_id`) | Reservar solo online y reintentar a mano | La conectividad rural es intermitente; la propuesta nunca se vende como reserva. |
| **OTP SMS/correo** (6 dígitos, 10 min, 3 intentos, hash, auditoría) | Confirmar al instante online | Elimina “reservas fantasma” cuando el paciente cree que reservó sin señal (feedback del stakeholder → HU-04C). |
| Persistencia con **`flutter_secure_storage`** | SQLCipher nativo | No existe en Flutter Web y no había SDK Android para validarlo; interfaz `PropuestaAlmacen` permite cambiar el backend sin tocar la UI. |
| **Reportes solo en el panel web** | Reportes dentro de la app paciente | Audiencia distinta (personal vs paciente); la app queda en 5 funciones. |
| Estados como **`varchar`, sin ENUM nativo** | ENUM Postgres | `INASISTENCIA_AVISADA` (20 chars) no cabía; evitar `ALTER TYPE` en la demo. |
| Recalibrar Sprint 3 a **23 SP** aceptando HU-04C | Mantener 20 SP y postergar la mejora | El feedback del stakeholder era sobre el flujo crítico; HU-10 quedó como candidata a postergación si aparecía un impedimento externo. |

## 4. Preguntas probables y respuestas cortas (honestas)

- **¿Cómo protegen los datos de salud?** JWT propio + RBAC por rol, bcrypt, OTP con hash `SHA256(SECRET_KEY:id:código)` (nunca en texto plano ni en logs), auditoría RNF-05 en `logs_auditoria`, RLS en Supabase y secretos solo en `.env`. *Pendiente producción: rotar `SECRET_KEY`, HTTPS, CORS restringido.*
- **¿Funciona sin internet de verdad?** Sí: probado hoy en tablet real con modo avión — propuesta cifrada offline → sync FIFO idempotente → OTP → confirmada. La cola es persistente y sobrevive al cierre de la app.
- **¿Por qué no consultan Supabase directo desde la app?** Decisión de arquitectura: la API es la única fuente de datos; permite validar reglas (REG-01..04), auditar y cambiar la BD sin tocar la app.
- **¿Está en producción?** No: es un **prototipo funcional** (propósito de esta etapa). Faltan proveedor SMS real, firma de publicación, HTTPS e iOS; están identificados en el backlog P4.
- **¿Qué costos recurrentes tiene?** Stack open-source (FastAPI/Flutter/Postgres); el único costo recurrente relevante sería el gateway SMS por volumen.
- **¿Y si el cupo se ocupa mientras estoy offline?** Al sincronizar, la API devuelve **CONFLICTO con alternativas** y no envía código (CA-05.6).
- **¿Cómo saben que la asistencia mejora?** El reporte compara contra la **línea base 33 %** definida con el stakeholder; hoy la demo marca 40 % (2 de 5).
- **¿Quiénes son los usuarios?** Paciente, familiar/cuidador (hasta 5 representados), personal de salud (SALUD) y ADMIN, con RN verificables en la matriz RF→HU→CA→endpoint→test.

## 5. Checklist mañana de la presentación

- [ ] PC: `run_demo.ps1 -NoFlutter` (API+gateway) y panel (`python -m http.server 8080` en `05_Web/`), Edge abierto en `http://127.0.0.1:8080`.
- [ ] Tablet cargada, USB conectado, `adb reverse tcp:8000 tcp:8000` aplicado, app con sesión paciente demo iniciada y en Agenda.
- [ ] Cupos generados para la fecha (API ADMIN `POST /agenda/cupos/generar`).
- [ ] Terminal visible con el tail del log OTP (`mediapp_otp_demo.log`) para leer códigos en la demo.
- [ ] Carpeta `06_Capturas_Presentacion/` abierta como respaldo + reel local a mano.
- [ ] Repo GitHub a mano (`gabriellopezduoc/posta-los-aromos-app`) por si preguntan por el código.
