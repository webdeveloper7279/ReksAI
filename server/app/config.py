"""Server sozlamalari. Maxfiy kalitlar faqat muhit o'zgaruvchilaridan olinadi."""
import os

VERSION = "1.0.0"

MAX_IMAGE_BYTES = 20 * 1024 * 1024
MAX_AUDIO_BYTES = 30 * 1024 * 1024
MAX_VIDEO_BYTES = 100 * 1024 * 1024
MAX_SCREENSHOT_BYTES = 8 * 1024 * 1024
MAX_TEXT_CHARS = 5000
MAX_IMAGE_PIXELS = 40_000_000

ALLOWED_ORIGINS = [
    o.strip()
    for o in os.getenv(
        "REKS_ALLOWED_ORIGINS",
        "https://reks-ai-web.web.app,https://reks-ai-web.firebaseapp.com",
    ).split(",")
    if o.strip()
]
# Mahalliy sinov uchun localhost portlariga ruxsat (productionda REKS_DEV=0).
DEV_MODE = os.getenv("REKS_DEV", "1") == "1"

FACTCHECK_MODEL = os.getenv("FACTCHECK_MODEL", "claude-opus-5-5")


def factcheck_enabled() -> bool:
    return os.getenv("REKS_FACTCHECK") == "1" and bool(os.getenv("ANTHROPIC_API_KEY"))


def limit(name: str, default: int) -> int:
    return int(os.getenv(name, default))
