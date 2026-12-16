import glob
import os
import subprocess
import tempfile

import numpy as np
import pytest

from app import audio_analysis, image_analysis, ml, provenance, video_analysis
from app.common import risk_level

FIELDS = {"confidence", "isAiGenerated", "verdict", "riskLevel", "layerScores",
          "signalCount", "totalSignals", "analysisVersion"}


def make_media(folder, args, suffix):
    path = os.path.join(folder, "f" + suffix)
    subprocess.run(["ffmpeg", "-v", "error", "-y", *args, path], check=True)
    with open(path, "rb") as f:
        return f.read()


def temp_leftovers():
    return set(glob.glob(os.path.join(tempfile.gettempdir(), "reks_*")))


def test_status_and_docs(client):
    assert client.get("/").json()["status"] == "ok"
    assert client.get("/docs").status_code == 200


def test_cors(client):
    ok = client.get("/", headers={"Origin": "https://reks-ai-web.web.app"})
    assert ok.headers["access-control-allow-origin"] == "https://reks-ai-web.web.app"
    bad = client.get("/", headers={"Origin": "https://evil.example"})
    assert "access-control-allow-origin" not in bad.headers


def test_image(client, jpeg_bytes):
    body = client.post("/analyze/image", files={"file": ("a.jpg", jpeg_bytes)}).json()
    assert FIELDS <= body.keys()
    assert body["totalSignals"] == 15
    assert 0 <= body["confidence"] <= 1
    assert body["layerScores"]["model_b"] == 0.5  # model yo'q - neytral


def test_weights_sum_to_one():
    assert abs(sum(image_analysis.WEIGHTS.values()) - 1) < 1e-9


def test_exif_cap():
    layers = {k: 0.99 for k in image_analysis.WEIGHTS}
    layers["exif"] = 0.08
    assert image_analysis.combine(layers) < 0.55


def test_provenance_sets_floor(client, jpeg_bytes):
    data = jpeg_bytes + b"<x:xmpmeta>trainedAlgorithmicMedia</x:xmpmeta>"
    body = client.post("/analyze/image", files={"file": ("a.jpg", data)}).json()
    assert body["confidence"] >= 0.97 and body["riskLevel"] == "kritik"
    assert provenance.scan_bytes(b"compositeWithTrainedAlgorithmicMedia")["score"] == 0.88


@pytest.mark.parametrize("path", ["image", "video", "audio"])
def test_invalid_file(client, path):
    resp = client.post(f"/analyze/{path}", files={"file": ("a.bin", b"bu media emas")})
    assert resp.status_code == 400


def test_audio(client, tmp_path):
    before = temp_leftovers()
    data = make_media(str(tmp_path), ["-f", "lavfi", "-i", "sine=frequency=300:duration=3"], ".wav")
    body = client.post("/analyze/audio", files={"file": ("a.wav", data)}).json()
    assert FIELDS <= body.keys() and body["totalSignals"] == 2
    assert temp_leftovers() == before


def test_video(client, tmp_path):
    before = temp_leftovers()
    data = make_media(str(tmp_path), ["-f", "lavfi", "-i", "testsrc=size=320x240:rate=15:duration=3",
                                      "-f", "lavfi", "-i", "sine=duration=3", "-shortest"], ".mp4")
    body = client.post("/analyze/video", files={"file": ("a.mp4", data)}).json()
    assert FIELDS <= body.keys()
    assert 8 <= len(body["frameScores"]) <= 20
    assert "audio_track" in body["layerScores"]
    assert temp_leftovers() == before


def test_select_frames_static_video():
    assert len(video_analysis.select_frames([np.zeros((128, 128), np.uint8)] * 100)) >= 8


def test_model_labels():
    assert ml.ai_probability([{"label": "real", "score": 0.8}]) == pytest.approx(0.2)
    assert ml.ai_probability([{"label": "artificial", "score": 0.9}]) == 0.9
    assert ml.ai_probability([{"label": "???", "score": 1}]) == 0.5


def test_audio_entropy_silence():
    assert audio_analysis.spectral_entropy_score(np.zeros(16000, np.float32)) == 0.5


def test_risk_levels():
    assert [risk_level(v) for v in (0.1, 0.4, 0.6, 0.9)] == ["past", "o'rta", "yuqori", "kritik"]
