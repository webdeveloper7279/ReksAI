"""FFmpeg / FFprobe yordamchilari va vaqtinchalik fayllar."""
import contextlib
import json
import os
import subprocess
import tempfile

import numpy as np

# Foydalanuvchi fayli tarmoqqa murojaat qila olmasin (playlist orqali SSRF).
SAFE = ["-protocol_whitelist", "file,pipe"]
RATE = 16000


@contextlib.contextmanager
def temp_file(data: bytes, suffix: str = ""):
    fd, path = tempfile.mkstemp(suffix=suffix, prefix="reks_")
    try:
        with os.fdopen(fd, "wb") as f:
            f.write(data)
        yield path
    finally:
        with contextlib.suppress(FileNotFoundError):
            os.remove(path)


def probe(path: str) -> dict:
    out = subprocess.run(
        ["ffprobe", "-v", "error", *SAFE, "-print_format", "json",
         "-show_format", "-show_streams", path],
        capture_output=True, timeout=30,
    )
    return json.loads(out.stdout or b"{}") if out.returncode == 0 else {}


def all_tags(info: dict) -> dict:
    tags = dict(info.get("format", {}).get("tags", {}))
    for stream in info.get("streams", []):
        tags.update(stream.get("tags", {}))
    return tags


def decode_audio(path: str, seconds: int = 10) -> np.ndarray:
    """Mono, 16 kHz, float32. Ovoz bo'lmasa bo'sh massiv."""
    out = subprocess.run(
        ["ffmpeg", "-v", "error", "-nostdin", *SAFE, "-i", path, "-vn",
         "-t", str(seconds), "-ac", "1", "-ar", str(RATE), "-f", "f32le", "pipe:1"],
        capture_output=True, timeout=90,
    )
    if out.returncode != 0:
        return np.zeros(0, np.float32)
    return np.frombuffer(out.stdout, np.float32).copy()
