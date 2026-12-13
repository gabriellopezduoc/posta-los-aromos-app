"""Wrapper raíz para ``uvicorn main:app --reload``.

La implementación vive en ``app/main.py``; este archivo solo reexporta la app
para mantener el comando de arranque original del proyecto.
"""

from app.main import app

__all__ = ["app"]
