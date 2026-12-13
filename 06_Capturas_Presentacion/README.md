# Capturas para la presentación — MediApp Los Aromos

Imágenes reales de los programas funcionando, tomadas el 13/12/2026:
app en **tablet Samsung Tab S6 Lite (SM-P615)** vía `adb` y panel web en
Edge headless contra la misma API.

## App móvil (tablet, 2000×1128)

| Archivo | Qué muestra |
|---|---|
| `movil-01-login.png` | Login RUT + contraseña, usuario demo visible |
| `movil-02-agenda.png` | Agenda con cupos reales 14/12, Dra. Elisa Muñoz, filtros |
| `movil-03-reserva-motivo.png` | Diálogo “Motivo de la consulta” al reservar |
| `movil-04-mis-horas.png` | Mis horas con estados reales: Atendida / Cancelada / INASISTENCIA_AVISADA |
| `movil-05-seguimiento.png` | Derivación creada en el momento (CESFAM de la comuna · Estado: Solicitada) |
| `movil-06-informacion.png` | Ficha de la posta, ronda El Almendro, SAMU 131 / Bomberos 132 |

## Panel web (Edge, 1280px)

| Archivo | Qué muestra |
|---|---|
| `panel-01-login.png` | Login del panel (staff) |
| `panel-02-reportes-y-registro.png` | Reporte HU-10: 40 % sobre la línea base 33 % + registro de asistencia con badges ATENDIDO/CANCELADO/INASISTENCIA |
| `panel-03-auditoria-y-agenda.png` | Log de auditoría real (LOGIN, RESERVAR_HORA, SINCRONIZAR, CONFIRMAR_CON_CODIGO, MARCAR_ATENDIDA, CREAR_DERIVACION…) |

## Para la demostración en vivo

- **PC**: `run_demo.ps1 -NoFlutter` (API+gateway) y el servidor del panel en
  `05_Web` (`python -m http.server 8080`). Abrir `http://127.0.0.1:8080`.
- **Tablet**: APK `127.0.0.1` + `adb reverse tcp:8000 tcp:8000` por USB
  (el router tiene aislamiento de clientes Wi-Fi entre dispositivos).
- Reel para inversionistas: `../02_Video/reel-avances/out/reel-inversionistas.mp4`.
