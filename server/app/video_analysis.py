"""Video tahlili: harakatli kadrlar, ikki model, vaqt izchilligi va ovoz yo'li."""
import cv2
import numpy as np
from PIL import Image

from . import media, ml, provenance
from .audio_analysis import audio_score
from .common import build_response, clamp, scale, sigmoid
from .image_analysis import check_color_coherence, check_dct_blocks

THRESHOLD = 0.50
MAX_SCAN = 300  # harakatni o'lchash uchun ko'riladigan kadrlar


def read_frames(path: str) -> list[np.ndarray]:
    """8-20 ta harakatli kadr; yetmasa teng oraliqda."""
    cap = cv2.VideoCapture(path)
    if not cap.isOpened():
        raise ValueError("Videoni o'qib bo'lmadi")
    total = int(cap.get(cv2.CAP_PROP_FRAME_COUNT))
    step = max(1, total // MAX_SCAN) if total > 0 else 1
    frames, grays, index = [], [], 0
    while len(frames) < MAX_SCAN:
        if not cap.grab():
            break
        if index % step == 0:
            ok, frame = cap.retrieve()
            if ok:
                h, w = frame.shape[:2]
                k = min(1.0, 384 / max(h, w))
                if k < 1:
                    frame = cv2.resize(frame, (max(1, int(w * k)), max(1, int(h * k))))
                frames.append(cv2.cvtColor(frame, cv2.COLOR_BGR2RGB))
                grays.append(cv2.resize(cv2.cvtColor(frame, cv2.COLOR_BGR2GRAY), (128, 128)))
        index += 1
    cap.release()
    if not frames:
        raise ValueError("Videoda kadr topilmadi")
    return [frames[i] for i in select_frames(grays)]


def select_frames(grays: list[np.ndarray]) -> list[int]:
    n = len(grays)
    target = min(20, max(8, n // 10))
    motion = [0.0] + [float(cv2.absdiff(grays[i], grays[i - 1]).mean()) for i in range(1, n)]
    chosen: list[int] = []
    gap = max(1, n // (target * 2))
    for i in sorted(range(n), key=lambda i: -motion[i]):
        if motion[i] < 2.0 or len(chosen) >= target:
            break
        if all(abs(i - j) >= gap for j in chosen):
            chosen.append(i)
    if len(chosen) < 8:
        extra = np.linspace(0, n - 1, min(n, target)).astype(int).tolist()
        chosen = sorted(set(chosen) | set(extra))[:20]
    return sorted(chosen)


def temporal_score(grays: list[np.ndarray]) -> float:
    if len(grays) < 2:
        return 0.5
    points = np.linspace(0, len(grays) - 2, min(6, len(grays) - 1)).astype(int)
    diffs = [abs(float(grays[i].mean()) - float(grays[i + 1].mean())) for i in points]
    return scale(float(np.std(diffs)), 0.5, 8.0)  # yorug'lik sakrashi = shubhali


def combine(model_a: float, model_b: float, temporal: float, dct: float,
            texture: float, color: float, audio: float | None) -> float:
    x = (0.45 * model_a + 0.50 * model_b + 0.02 * temporal
         + 0.01 * dct + 0.01 * texture + 0.01 * color)
    if model_a >= 0.65 and model_b >= 0.65:
        x += 0.06
    elif model_a < 0.65 and model_b < 0.65 and texture < 0.60 and color < 0.60:
        x -= 0.05
    if audio is not None and abs(audio - 0.5) > 1e-6:
        w = 0.25 if audio >= 0.75 else 0.10
        x = (1 - w) * x + w * audio
    return sigmoid(x, 0.50)


def analyze_video(data: bytes) -> dict:
    with media.temp_file(data, ".bin") as path:
        info = media.probe(path)
        frames = read_frames(path)
        samples = media.decode_audio(path)

    images = [Image.fromarray(f).resize((224, 224)) for f in frames]
    model_a = float(np.mean([ml.predict_image("sdxl_detector", i) for i in images]))
    frame_scores = [ml.predict_image("ai_or_not", i) for i in images]
    model_b = float(np.mean(frame_scores))
    grays = [cv2.resize(cv2.cvtColor(f, cv2.COLOR_RGB2GRAY), (256, 256)) for f in frames]
    sample = list(range(0, len(frames), max(1, len(frames) // 6)))
    laplacian = float(np.median([cv2.Laplacian(grays[i], cv2.CV_64F).var() for i in sample]))
    layers = {
        "model_a": model_a,
        "model_b": model_b,
        "temporal": temporal_score(grays),
        "dct_blocks": float(np.mean([check_dct_blocks(grays[i]) for i in sample])),
        "texture": clamp(1.0 - scale(laplacian, 20, 400)),
        "color_coherence": float(np.mean([check_color_coherence(frames[i]) for i in sample])),
    }
    audio = None
    if len(samples) >= media.RATE // 2:
        audio, _ = audio_score(samples)
        layers["audio_track"] = audio

    score = combine(model_a, model_b, layers["temporal"], layers["dct_blocks"],
                    layers["texture"], layers["color_coherence"], audio)
    found = provenance.scan_tags(media.all_tags(info)) or provenance.scan_bytes(data)
    if found:
        score = max(score, found["score"])
    result = build_response(score, THRESHOLD, layers, found)
    result["frameScores"] = [round(s, 3) for s in frame_scores]
    return result
