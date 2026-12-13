# Panel Web administrativo — MediApp Los Aromos

Panel web del personal de salud (SALUD/ADMIN). Es de **un solo archivo**
(`index.html`, sin dependencias) y consume la API de `../03_API/`; no toca
Supabase directamente.

**Los reportes (HU-10) viven solo aquí**: se quitaron del menú de la app
móvil (Flutter) y este panel concentra las funciones administrativas:
reporte de asistencia con CSV/PDF y comparación contra la línea base del
33 %, **registro de asistencia** (agenda por profesional con acciones
confirmar / marcar atendida / cancelar / avisar inasistencia que alimentan
los contadores reservadas–atendidas–canceladas–inasistencias), agenda de
cupos y log de auditoría.

## Cómo ejecutarlo

```powershell
# Terminal 1: API (o .\run_demo.ps1 -NoFlutter desde 04_Aplicacion_Movil)
cd "C:\Users\gabol\OneDrive\Documentos\Duoc\Ing. de Requisitos\03_API"
& ".venv\Scripts\python.exe" -m uvicorn main:app --reload

# Terminal 2: servir el panel
cd "C:\Users\gabol\OneDrive\Documentos\Duoc\Ing. de Requisitos\05_Web"
& "..\03_API\.venv\Scripts\python.exe" -m http.server 8080

# Abrir http://127.0.0.1:8080
```

Ingreso demo: RUT `12345678-5` / `admin123` (rol ADMIN). La URL de la API es
configurable en el propio formulario (por defecto `http://127.0.0.1:8000`).

Notas:
- El token se guarda en `sessionStorage` (no en el repositorio).
- La descarga de CSV/PDF usa los endpoints `/reportes/asistencia.csv` y
  `/reportes/asistencia.pdf` con el JWT del personal.
