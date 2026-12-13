# Reel de avances — MediApp Los Aromos

Video vertical de **3:00 exactos** (1080×1920, 30 fps, 5400 frames) generado con Remotion.

**Resolución:** para un video 9:16, el equivalente a 1080p es **1080×1920** (1080 px en el lado corto, 1920 px en el largo). Es justo la resolución de la composición, así que no hay que escalar ni recortar.

## Verlo

```powershell
cd "C:\Users\gabol\OneDrive\Documentos\Duoc\Ing. de Requisitos\reel-avances"
npm run dev
```

Studio: <http://localhost:3000> → composición `ReelAvances`.

## Exportar MP4 (cuando lo pidas)

```powershell
npm run render:gpu
```

Ese script usa la **RTX 3050 6GB**:

- `--gl=angle`: composición/aceleración gráfica con ANGLE (D3D11 en Windows).
- `--hardware-acceleration=if-possible`: codificación **NVENC** por GPU (verificado: `h264_nvenc, hardware accelerated: true`).
- `--video-bitrate=12M`: control de calidad (~270 MB para 3 min); con NVENC no se puede usar `--crf`.
- `--concurrency=4`: 4 pestañas en paralelo, suficiente para 6 GB de VRAM sin saturarla.
- Salida H.264 + AAC, `yuv420p`, compatible con Instagram/YouTube/Reels.

Si prefieres el render sin GPU (más lento):

```powershell
npx remotion render ReelAvances out/reel-avances.mp4 --crf=18
```

## Guion y tiempos

| # | Escena | Inicio | Duración | Fuente |
|---|--------|--------|----------|--------|
| 1 | Portada MediApp | 0:00 | 12 s | `src/scenes/Intro.tsx` |
| 2 | Problema / contexto | 0:12 | 18 s | `src/scenes/Contexto.tsx` |
| 3 | Sprint 1 · Base de datos | 0:30 | 28 s | `src/scenes/BaseDatos.tsx` |
| 4 | Sprint 1 · Reglas de negocio | 0:58 | 17 s | `src/scenes/Reglas.tsx` |
| 5 | Sprint 2 · API funcional | 1:15 | 23 s | `src/scenes/Api.tsx` |
| 6 | Sprint 2 · Flujo de reserva | 1:38 | 20 s | `src/scenes/Flujo.tsx` |
| 7 | Sprint 2 · Calidad / tests | 1:58 | 14 s | `src/scenes/Calidad.tsx` |
| 8 | Futuro · App desde Figma | 2:12 | 26 s | `src/scenes/Futuro.tsx` |
| 9 | Cierre / roadmap | 2:38 | 26 s | `src/scenes/Cierre.tsx` |

Las transiciones duran 15 frames y se restan del total: la suma de escenas es 5520 frames y el resultado final es 5400 frames = 180 s.

## Editar

- Textos y colores: `src/scenes/*.tsx` y `src/theme.ts`.
- Duraciones: `src/timing.ts` (si cambias una escena, el total se recalcula solo).
- Orden y transiciones: `src/Video.tsx`.

## Figma

El MCP oficial de Figma ya está configurado en `../opencode.json` y autenticado.

La escena 8 ya usa el **prototipo real de Figma Make** (`Medisync Medical App`, file key `c8YG0A77qJcjcN0EJjJsDX`):

- Se obtuvo el código fuente y los tokens de tema desde `get_design_context`.
- `src/scenes/Futuro.tsx` reproduce las pantallas **Inicio** y **Pedir hora** con los textos, colores y componentes del Make.
- Los assets reales (logo e ícono) están en `public/figma/imports/` y se cargan con `staticFile()`.
- La escena hace un crossfade de Inicio → Pedir hora.

Si el prototipo cambia, pide en el chat que actualice el contexto desde el link de Figma Make.

## Audio y subtítulos

- **Música:** cama ambiental original generada con `scripts/generate_music.py`, en `public/music/ambient.wav`. Volumen bajo (0.18) para no tapar la voz.
- **Narración:** tus tres WAV (`public/music/audio1.wav`, `audio2.wav` y `audio3.wav`) se limpiaron, se normalizaron y se unieron en `public/audio/narracion.wav` (180 s exactos). Se recortaron los silencios largos y se dejaron pausas limpias entre bloques: 0 s, 58 s y 101 s.
- **Subtítulos:** guion formal en español sincronizado con la narración real, renderizados por `src/components/Captions.tsx` con el tipo `Caption` de `@remotion/captions`. El arreglo editable está al final de `src/Video.tsx`. Los tiempos se obtuvieron con alineamiento por palabra sobre la narración procesada, por lo que el bloque de la API y el resto quedan anclados a tu voz, no al guion estimado. Se incluye también el cierre adicional que se escucha al final.
- **Guion de referencia:** `GUION_NARRACION.md`.

El proyecto está listo para exportar. No se generó el MP4 final; usa `npm run render:gpu` cuando quieras producirlo.
