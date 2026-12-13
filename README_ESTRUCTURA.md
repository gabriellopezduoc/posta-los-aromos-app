# Estructura del proyecto MediApp Los Aromos

La carpeta se organizó por tipo de entregable. No se borró ningún archivo; solo se movieron.

| Carpeta | Contenido |
|---|---|
| `01_Documentos_de_Entrega/` | Informes ERS v3.1 y v4.0 y el PDF del caso. |
| `02_Video/reel-avances/` | Proyecto Remotion del reel. Video final: `02_Video/reel-avances/out/VIdeo1Avances.mp4`. |
| `03_API/` | Backend FastAPI, modelos, routers, SQL, tests, documentación y entornos Python. |
| `04_Aplicacion_Movil/` | Carpeta habilitada para la futura app Flutter (iOS/Android). |
| `05_Web/` | Carpeta habilitada para el panel web administrativo. |

## Notas

- Los archivos de configuración de herramientas (`.agents/`, `.vscode/`, `opencode.json`, `skills-lock.json`) permanecen en la raíz.
- Los entornos virtuales `.venv/` y `venv/` se movieron a `03_API/`. El README de la API ya usa la nueva ruta.
- Para trabajar con la API:

```powershell
cd "C:\Users\gabol\OneDrive\Documentos\Duoc\Ing. de Requisitos\03_API"
& ".venv\Scripts\python.exe" -m pytest -q
```

- Para renderizar el video:

```powershell
cd "C:\Users\gabol\OneDrive\Documentos\Duoc\Ing. de Requisitos\02_Video\reel-avances"
npm run render:gpu
```
