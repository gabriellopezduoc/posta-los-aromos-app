"""Gateway OTP local para la DEMO de MediApp Los Aromos.

IMPORTANTE: este proceso NO es parte de la API ni se usa en produccion.
Simula a la pasarela real de correo/SMS: recibe el JSON que la API envia a
NOTIFICATION_WEBHOOK_URL y deja el codigo en un archivo temporal para que el
equipo pueda leerlo durante la demostracion.

- Escucha solo en 127.0.0.1.
- El codigo NO se escribe en la base de datos ni en los logs de la API.
- El archivo generado queda fuera del repositorio (%TEMP%).

Uso:
    python tools/otp_gateway_demo.py --port 8090
    python tools/otp_gateway_demo.py --port 8090 --log C:\\ruta\\otp.log
"""

from __future__ import annotations

import argparse
import json
import os
import tempfile
from datetime import datetime, timezone
from http.server import BaseHTTPRequestHandler, ThreadingHTTPServer
from pathlib import Path

RUTA_POR_DEFECTO = Path(tempfile.gettempdir()) / "mediapp_otp_demo.log"


class Handler(BaseHTTPRequestHandler):
    """Atiende /health y /webhook."""

    log_path: Path = RUTA_POR_DEFECTO

    def _responder(self, codigo: int, cuerpo: dict) -> None:
        datos = json.dumps(cuerpo, ensure_ascii=False).encode("utf-8")
        self.send_response(codigo)
        self.send_header("Content-Type", "application/json; charset=utf-8")
        self.send_header("Content-Length", str(len(datos)))
        self.end_headers()
        self.wfile.write(datos)

    def do_GET(self) -> None:  # noqa: N802 - API de BaseHTTPRequestHandler
        if self.path.split("?")[0] == "/health":
            self._responder(200, {"estado": "OK", "servicio": "otp-gateway-demo"})
        else:
            self._responder(404, {"detail": "Ruta no encontrada"})

    def do_POST(self) -> None:  # noqa: N802
        if self.path.split("?")[0] != "/webhook":
            self._responder(404, {"detail": "Ruta no encontrada"})
            return

        largo = int(self.headers.get("Content-Length") or 0)
        crudo = self.rfile.read(largo) if largo else b"{}"
        try:
            payload = json.loads(crudo)
        except json.JSONDecodeError:
            self._responder(400, {"detail": "JSON invalido"})
            return
        if not isinstance(payload, dict):
            self._responder(400, {"detail": "Se esperaba un objeto JSON"})
            return

        registro = {
            "recibido_en": datetime.now(timezone.utc).isoformat(),
            "tipo": payload.get("tipo"),
            "canal": payload.get("canal"),
            "destinatario": payload.get("destinatario"),
            "usuario_id": payload.get("usuario_id"),
            "hora_id": payload.get("hora_id"),
            "codigo": payload.get("codigo"),
            "mensaje": payload.get("mensaje"),
        }
        self.log_path.parent.mkdir(parents=True, exist_ok=True)
        with self.log_path.open("a", encoding="utf-8") as archivo:
            archivo.write(json.dumps(registro, ensure_ascii=False) + "\n")

        # La consola no muestra el codigo: solo deja la ruta del archivo.
        print(
            "[OTP DEMO] canal={canal} destinatario={destinatario} hora_id={hora} "
            "-> {ruta}".format(
                canal=registro["canal"],
                destinatario=registro["destinatario"],
                hora=registro["hora_id"],
                ruta=self.log_path,
            ),
            flush=True,
        )
        self._responder(200, {"recibido": True, "archivo": str(self.log_path)})

    def log_message(self, format: str, *args: object) -> None:  # noqa: A002
        """Silencia el log HTTP por defecto (evita ruido y datos sensibles)."""


def main() -> None:
    parser = argparse.ArgumentParser(description="Gateway OTP local para la demo")
    parser.add_argument("--host", default="127.0.0.1", help="Interfaz (solo local)")
    parser.add_argument("--port", type=int, default=8090)
    parser.add_argument(
        "--log",
        default=os.environ.get("OTP_DEMO_LOG", str(RUTA_POR_DEFECTO)),
        help="Archivo donde se guardan los codigos recibidos",
    )
    args = parser.parse_args()

    if args.host not in {"127.0.0.1", "localhost"}:
        raise SystemExit("Por seguridad, el gateway de demo solo escucha en 127.0.0.1")

    Handler.log_path = Path(args.log)
    servidor = ThreadingHTTPServer((args.host, args.port), Handler)
    print(
        "Gateway OTP de demo en http://{host}:{port}/webhook".format(
            host=args.host, port=args.port
        ),
        flush=True,
    )
    print("Codigos en: {ruta}".format(ruta=Handler.log_path), flush=True)
    try:
        servidor.serve_forever()
    except KeyboardInterrupt:
        pass
    finally:
        servidor.server_close()


if __name__ == "__main__":
    main()
