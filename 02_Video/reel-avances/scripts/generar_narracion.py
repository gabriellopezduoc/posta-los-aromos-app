"""Genera la narracion automatica del Reel Inversionistas (edge-tts).

Uso (desde 02_Video/reel-avances):
    <venv>/python.exe scripts/generar_narracion.py

Produce, por escena:
  - public/audio/inversionistas/escena-N.mp3 / .srt
Y regenera src/inversionistas/timing.ts con los frames por escena y los
subtitulos globales (offsets acumulados) medidos desde los SRT reales.
"""

from __future__ import annotations

import asyncio
import math
import re
import subprocess
import sys
from pathlib import Path

RAIZ = Path(__file__).resolve().parent.parent
SALIDA_AUDIO = RAIZ / "public" / "audio" / "inversionistas"
TIMING_TS = RAIZ / "src" / "inversionistas" / "timing.ts"
VOZ = "es-CL-CatalinaNeural"
RATE = "+5%"
FPS = 30
PAD_S = 0.7  # aire al final de cada escena (transicion de 15 frames = 0.5 s)

ESCENAS: list[tuple[str, list[str]]] = [
    (
        "problema",
        [
            "En la zona rural, pedir una hora médica todavía significa viajar horas, hacer filas… y cruzar los dedos para que haya señal.",
            "La conectividad es intermitente. La atención no puede detenerse.",
        ],
    ),
    (
        "solucion",
        [
            "Presentamos MediApp Los Aromos: la agenda digital de la posta rural, pensada para funcionar incluso sin conexión.",
            "Una sola aplicación para pacientes y cuidadores. Una sola API como única fuente de datos.",
        ],
    ),
    (
        "agenda",
        [
            "Reservar toma segundos: elige tu hora con anticipación, suma hasta cinco representados por cuidador, y recibe recordatorios automáticos.",
            "Reglas claras, sin filas ni llamadas perdidas.",
        ],
    ),
    (
        "offline",
        [
            "¿Se corta internet? Tu solicitud queda guardada cifrada como propuesta, nunca como reserva falsa.",
            "Cuando vuelve la conexión, se sincroniza sola, en orden, sin duplicados… y si el cupo ya no está, te ofrecemos alternativas.",
        ],
    ),
    (
        "otp",
        [
            "Y ojo: nada queda reservado hasta que confirmas con un código SMS de seis dígitos.",
            "Cero reservas fantasma. Cero cupos bloqueados por error.",
        ],
    ),
    (
        "seguimiento",
        [
            "Derivaciones a la red de salud, controles crónicos periódicos, rondas médicas y contactos de emergencia: todo coordinado en un solo lugar.",
        ],
    ),
    (
        "panel",
        [
            "Para el equipo de la posta, un panel web con la agenda diaria, auditoría completa y reportes de asistencia en CSV y PDF.",
            "Resultados medidos contra una línea base del treinta y tres por ciento. Lo que no se mide, no mejora.",
        ],
    ),
    (
        "validacion",
        [
            "Esto no es una maqueta: es un prototipo funcionando, probado hoy en una tablet real, con el flujo offline verificado de principio a fin.",
            "Más de setenta pruebas automatizadas, y cada requisito trazado hasta su prueba.",
        ],
    ),
    (
        "cta",
        [
            "La salud rural no puede depender de la señal.",
            "MediApp Los Aromos está listo para pilotar en una posta real. Conversemos.",
        ],
    ),
]


def parsear_srt(texto: str) -> list[tuple[int, int, str]]:
    """Devuelve [(inicio_ms, fin_ms, texto)] desde un SRT de edge-tts."""
    entradas = []
    for bloque in re.split(r"\n\s*\n", texto.strip()):
        lineas = [l for l in bloque.splitlines() if l.strip()]
        if len(lineas) < 3:
            continue
        m = re.match(r"(\d+):(\d+):(\d+),(\d+) --> (\d+):(\d+):(\d+),(\d+)", lineas[1])
        if not m:
            continue
        h1, m1, s1, ms1, h2, m2, s2, ms2 = (int(g) for g in m.groups())
        inicio = (((h1 * 60 + m1) * 60 + s1) * 1000) + ms1
        fin = (((h2 * 60 + m2) * 60 + s2) * 1000) + ms2
        entradas.append((inicio, fin, " ".join(lineas[2:]).strip()))
    return entradas


def agrupar_en_frases(entradas: list[tuple[int, int, str]]) -> list[tuple[int, int, str]]:
    """Agrupa palabras del SRT en frases (corte en . ? … o por largo)."""
    frases: list[tuple[int, int, str]] = []
    inicio: int | None = None
    fin = 0
    piezas: list[str] = []
    for ini, fn, palabra in entradas:
        if inicio is None:
            inicio = ini
        piezas.append(palabra)
        fin = fn
        texto = " ".join(piezas)
        if palabra.endswith((".", "?", "!", "…")) or len(texto) >= 72:
            frases.append((inicio, fin, texto.strip()))
            inicio = None
            piezas = []
    if piezas and inicio is not None:
        frases.append((inicio, fin, " ".join(piezas).strip()))
    return frases


async def generar_escena(numero: int, nombre: str, frases: list[str]) -> dict:
    texto = " ".join(frases)
    mp3 = SALIDA_AUDIO / f"escena-{numero:02d}-{nombre}.mp3"
    srt = SALIDA_AUDIO / f"escena-{numero:02d}-{nombre}.srt"
    await asyncio.get_event_loop().run_in_executor(
        None,
        lambda: subprocess.run(
            [
                sys.executable, "-m", "edge_tts",
                "--voice", VOZ, "--rate", RATE,
                "--text", texto,
                f"--write-media={mp3}",
                f"--write-subtitles={srt}",
                "--no-progress",
            ],
            check=True,
            capture_output=True,
            text=True,
        ),
    )
    entradas = parsear_srt(srt.read_text(encoding="utf-8"))
    if not entradas:
        raise RuntimeError(f"Sin subtitulos para la escena {nombre}")
    duracion_ms = entradas[-1][1] + int(PAD_S * 1000)
    return {
        "nombre": nombre,
        "archivo": f"audio/inversionistas/{mp3.name}",
        "frames": math.ceil(duracion_ms / 1000 * FPS),
        "frases": agrupar_en_frases(entradas),
        "duracion_ms": duracion_ms,
    }


async def main() -> None:
    SALIDA_AUDIO.mkdir(parents=True, exist_ok=True)
    resultados = []
    for i, (nombre, frases) in enumerate(ESCENAS, start=1):
        datos = await generar_escena(i, nombre, frases)
        resultados.append(datos)
        print(f"escena {i:02d} {nombre}: {datos['duracion_ms'] / 1000:.1f}s")

    # Offsets globales de subtitulos con transiciones solapadas (15 frames).
    transicion_ms = int(15 / FPS * 1000)
    captions: list[dict] = []
    offset_ms = 0
    for idx, escena in enumerate(resultados):
        if idx > 0:
            offset_ms -= transicion_ms
        for ini, fin, texto in escena["frases"]:
            captions.append(
                {
                    "text": texto,
                    "startMs": offset_ms + ini,
                    "endMs": offset_ms + fin,
                }
            )
        offset_ms += escena["duracion_ms"]

    lineas_ts = [
        "// Generado por scripts/generar_narracion.py (edge-tts, voz es-CL-CatalinaNeural).",
        "// No editar a mano: regenerar con el script si cambia el guion.",
        "",
        "export interface EscenaInv {",
        "  readonly id: string;",
        "  readonly audio: string;",
        "  readonly frames: number;",
        "}",
        "",
        "export const ESCENAS_INV: readonly EscenaInv[] = [",
    ]
    for escena in resultados:
        lineas_ts.append(
            f"  {{id: '{escena['nombre']}', audio: '{escena['archivo']}', frames: {escena['frames']}}},"
        )
    lineas_ts += [
        "];",
        "",
        "export const TRANSICION_INV = 15;",
        "",
        "export const TOTAL_FRAMES_INV =",
        "  ESCENAS_INV.reduce((a, e) => a + e.frames, 0) - (ESCENAS_INV.length - 1) * TRANSICION_INV;",
        "",
        "export interface SubtituloInv {",
        "  readonly text: string;",
        "  readonly startMs: number;",
        "  readonly endMs: number;",
        "}",
        "",
        "export const SUBTITULOS_INV: readonly SubtituloInv[] = [",
    ]
    for cap in captions:
        texto_js = cap["text"].replace("\\", "\\\\").replace("'", "\\'")
        lineas_ts.append(
            f"  {{text: '{texto_js}', startMs: {cap['startMs']}, endMs: {cap['endMs']}}},"
        )
    lineas_ts.append("];")
    lineas_ts.append("")

    TIMING_TS.parent.mkdir(parents=True, exist_ok=True)
    TIMING_TS.write_text("\n".join(lineas_ts), encoding="utf-8")
    total_s = sum(e["frames"] for e in resultados) / FPS
    print(f"timing.ts generado: {len(resultados)} escenas, {len(captions)} subtitulos, ~{total_s:.0f}s brutos")


if __name__ == "__main__":
    asyncio.run(main())
