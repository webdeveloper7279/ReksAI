import io
import os
import sys

import numpy as np
import pytest
from PIL import Image

os.environ["REKS_LOAD_MODELS"] = "0"  # testlar tashqi xizmatsiz ishlaydi
sys.path.insert(0, os.path.dirname(os.path.dirname(os.path.abspath(__file__))))


@pytest.fixture
def client(monkeypatch):
    from fastapi.testclient import TestClient

    from app import main
    from app.ratelimit import RateLimiter
    monkeypatch.setattr(main, "limiter", RateLimiter())
    return TestClient(main.app)


@pytest.fixture
def jpeg_bytes():
    rng = np.random.default_rng(1)
    img = Image.fromarray(rng.integers(0, 255, (300, 400, 3), dtype=np.uint8))
    buf = io.BytesIO()
    img.save(buf, "JPEG")
    return buf.getvalue()
