# Reel Inversionistas — MediApp Los Aromos

Pieza publicitaria vertical (1080×1920, ~114 s) para atraer **inversionistas
y clientes** (postas rurales / municipios): problema → solución → funciones
principales → validación → llamado a la acción, con **narración automática
en español** y subtítulos sincronizados.

- Composición Remotion: `ReelInversionistas`
  (`src/inversionistas/VideoInversionistas.tsx` + `EscenasInv.tsx`).
- Render final: `out/reel-inversionistas.mp4` (no versionado; ver abajo).
- Narración: voz `es-CL-CatalinaNeural` (edge-tts, +5 % de ritmo),
  un MP3 y un SRT por escena en `public/audio/inversionistas/`.
- Música: `public/music/ambient.wav` en loop bajo (volumen 0.14).
- El reel académico anterior (`ReelAvances`, 3 min) se mantiene intacto.

## Guion (9 escenas)

1. **Problema** — viajar horas, filas y señal intermitente.
2. **Solución** — MediApp Los Aromos, agenda digital rural offline-first.
3. **Agenda y reserva** — anticipación 12 h, recordatorios, hasta 5 representados.
4. **Modo offline** — propuesta cifrada FIFO → sync sin duplicados (diferenciador).
5. **Confirmación OTP** — código SMS de 6 dígitos, cero reservas fantasma.
6. **Seguimiento e información** — derivaciones, controles, rondas, emergencias.
7. **Panel web** — agenda, auditoría y reportes CSV/PDF vs línea base 33 %.
8. **Validación** — prototipo probado en tablet real; 27 pruebas API + 47 app.
9. **CTA** — “La salud rural no puede depender de la señal. Conversemos.”

## Regenerar la narración (si cambia el guion)

Editar `ESCENAS` en `scripts/generar_narracion.py` y ejecutar con el Python
del venv de la API (edge-tts instalado ahí, **no** parte de `requirements.txt`
de la API):

```powershell
cd "C:\Users\gabol\OneDrive\Documentos\Duoc\Ing. de Requisitos\02_Video\reel-avances"
& "..\..\03_API\.venv\Scripts\python.exe" -m pip install edge-tts mutagen
& "..\..\03_API\.venv\Scripts\python.exe" scripts\generar_narracion.py
```

Eso regenera los MP3/SRT y `src/inversionistas/timing.ts` (frames por escena
y offsets de subtítulos medidos desde los SRT reales).

## Renderizar

```powershell
npm run render:inversionistas
# debug: npm run dev  (Remotion Studio, composicion ReelInversionistas)
```

Salida: `out/reel-inversionistas.mp4` (H.264, 1080×1920, ~114 s, ~37 MB).
