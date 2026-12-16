"""Audio tahlili: 0,95 x Wav2Vec2 (10 s) + 0,05 x spektral entropiya (5 s)."""
import numpy as np

from . import media, ml, provenance
from .common import build_response, scale, sigmoid

THRESHOLD = 0.55


def spectral_entropy_score(samples: np.ndarray) -> float:
    frame = 1024
    part = samples[: media.RATE * 5]
    if len(part) < frame:
        return 0.5
    frames = part[: len(part) // frame * frame].reshape(-1, frame) * np.hanning(frame)
    power = np.abs(np.fft.rfft(frames, axis=1)) ** 2
    total = power.sum(axis=1)
    power = power[total > 1e-6] / total[total > 1e-6, None]
    if not len(power):
        return 0.5
    entropy = -(power * np.log2(power + 1e-12)).sum(axis=1) / np.log2(power.shape[1])
    return 1.0 - scale(float(entropy.std()), 0.03, 0.15)  # o'zgarmas spektr = shubhali


def audio_score(samples: np.ndarray) -> tuple[float, dict]:
    layers = {
        "wav2vec2": ml.predict_audio(samples[: media.RATE * 10], media.RATE),
        "spectral_entropy": spectral_entropy_score(samples),
    }
    x = 0.95 * layers["wav2vec2"] + 0.05 * layers["spectral_entropy"]
    return sigmoid(x, 0.50), layers


def analyze_audio(data: bytes) -> dict:
    with media.temp_file(data) as path:
        info = media.probe(path)
        samples = media.decode_audio(path)
    if len(samples) < media.RATE // 2:
        raise ValueError("Audioni o'qib bo'lmadi yoki u juda qisqa")
    score, layers = audio_score(samples)
    found = provenance.scan_tags(media.all_tags(info)) or provenance.scan_bytes(data)
    if found:
        score = max(score, found["score"])
    return build_response(score, THRESHOLD, layers, found)
