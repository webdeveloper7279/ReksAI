"""Barcha tahlil turlari uchun umumiy funksiyalar."""
import math


def clamp(value: float, low: float = 0.0, high: float = 1.0) -> float:
    if value != value:  # NaN
        return 0.5
    return max(low, min(high, float(value)))


def scale(value: float, low: float, high: float) -> float:
    """value ni [low, high] oralig'idan [0, 1] ga o'tkazadi."""
    return clamp((value - low) / (high - low))


def sigmoid(x: float, center: float, k: float = 8.0) -> float:
    x = clamp(x, 0.01, 0.99)
    return 1.0 / (1.0 + math.exp(-k * (x - center)))


def risk_level(confidence: float) -> str:
    if confidence >= 0.80:
        return "kritik"
    if confidence >= 0.55:
        return "yuqori"
    if confidence >= 0.35:
        return "o'rta"
    return "past"


VERDICTS = {
    "past": "AI belgilari kam: kontent haqiqiyga o'xshaydi",
    "o'rta": "Shubhali belgilar bor: qo'shimcha tekshiring",
    "yuqori": "Kontent AI bilan yaratilgan bo'lishi ehtimoli yuqori",
    "kritik": "Kuchli AI belgilari: ehtimol sun'iy yaratilgan",
}


def build_response(confidence: float, threshold: float, layers: dict,
                   provenance: dict | None = None) -> dict:
    confidence = round(clamp(confidence), 4)
    level = risk_level(confidence)
    scores = {k: round(clamp(v), 4) for k, v in layers.items()}
    result = {
        "confidence": confidence,
        "isAiGenerated": confidence >= threshold,
        "verdict": VERDICTS[level],
        "riskLevel": level,
        "layerScores": scores,
        "signalCount": sum(1 for v in scores.values() if v >= 0.60),
        "totalSignals": len(scores),
        "analysisVersion": "1.0.0",
    }
    if provenance:
        result["provenance"] = provenance
    return result
