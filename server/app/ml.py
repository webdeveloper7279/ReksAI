"""Neyron modellar: server ishga tushganda yuklanadi. Xato bo'lsa signal 0,50 (neytral)."""
import logging
import os
import threading

log = logging.getLogger("reksai.ml")

NEUTRAL = 0.5
MODEL_IDS = {
    "sdxl_detector": ("image-classification", "Organika/sdxl-detector"),
    "ai_or_not": ("image-classification", "umm-maybe/AI-image-detector"),
    "wav2vec2_deepfake": ("audio-classification", "garystafford/wav2vec2-deepfake-voice-detector"),
}
REAL_LABELS = ("human", "real", "bonafide", "bona-fide", "genuine")
AI_LABELS = ("artificial", "fake", "spoof", "ai", "deepfake", "synthetic")

_pipelines: dict = {}
_lock = threading.Lock()  # PyTorch chaqiruvlari navbat bilan


def load_models() -> None:
    if os.getenv("REKS_LOAD_MODELS", "1") != "1":
        return
    for name, (task, model_id) in MODEL_IDS.items():
        try:
            from transformers import pipeline
            _pipelines[name] = pipeline(task, model=model_id)
            log.info("Model yuklandi: %s", model_id)
        except Exception:
            log.exception("Model yuklanmadi: %s", model_id)


def loaded_models() -> list[str]:
    return [n for n in MODEL_IDS if n in _pipelines]


def ai_probability(predictions: list[dict]) -> float:
    """Model javobidan 'AI' ehtimolini chiqaradi ('haqiqiy' bo'lsa 1 dan ayiradi)."""
    scores = {str(p["label"]).lower(): float(p["score"]) for p in predictions}
    for label in REAL_LABELS:
        if label in scores:
            return 1.0 - scores[label]
    for label in AI_LABELS:
        if label in scores:
            return scores[label]
    return NEUTRAL


def predict_image(name: str, image) -> float:
    pipe = _pipelines.get(name)
    if pipe is None:
        return NEUTRAL
    try:
        with _lock:
            return ai_probability(pipe(image, top_k=None))
    except Exception:
        log.exception("Model xatosi: %s", name)
        return NEUTRAL


def predict_audio(samples, rate: int) -> float:
    pipe = _pipelines.get("wav2vec2_deepfake")
    if pipe is None:
        return NEUTRAL
    try:
        with _lock:
            return ai_probability(pipe({"raw": samples, "sampling_rate": rate}, top_k=None))
    except Exception:
        log.exception("Ovoz modeli xatosi")
        return NEUTRAL
