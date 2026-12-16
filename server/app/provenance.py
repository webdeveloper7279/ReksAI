"""Metama'lumotdagi AI belgilarini izlash (C2PA, XMP/IPTC, AIGC, SD/ComfyUI).

Imzo kriptografik tekshirilmaydi - faqat belgi mavjudligi qidiriladi.
"""
import re

CREATED = (0.97, "AI yaratgan")
EDITED = (0.88, "AI bilan tahrirlangan")
PLATFORM = (0.80, "Platforma AI deb belgilagan")

GENERATORS = (b"stable diffusion", b"comfyui", b"midjourney", b"dall-e", b"dall\xc2\xb7e",
              b"firefly", b"openai", b"sora", b"runway", b"elevenlabs", b"imagen", b"gpt-image")


def _found(kind: tuple, source: str, detail: str) -> dict:
    return {"score": kind[0], "type": kind[1], "source": source, "detail": detail}


def _has_word(blob: bytes, word: bytes) -> bool:
    return re.search(rb"(?<![a-z])" + re.escape(word) + rb"(?![a-z])", blob) is not None


def scan_bytes(data: bytes) -> dict | None:
    """Fayl boshidagi va oxiridagi metama'lumot qismini tekshiradi."""
    blob = (data if len(data) <= 4_000_000 else data[:2_000_000] + data[-2_000_000:]).lower()
    hits: list[dict] = []
    if b"compositewithtrainedalgorithmicmedia" in blob:
        hits.append(_found(EDITED, "XMP/IPTC", "compositeWithTrainedAlgorithmicMedia"))
    if re.search(rb"(?<!compositewith)trainedalgorithmicmedia", blob):
        hits.append(_found(CREATED, "XMP/IPTC", "trainedAlgorithmicMedia"))
    if b"c2pa" in blob and b"jumb" in blob:
        for gen in GENERATORS:
            if _has_word(blob, gen):
                hits.append(_found(CREATED, "C2PA", gen.decode("utf-8", "ignore")))
                break
    if re.search(rb"parameters\x00[\s\S]{0,4000}steps: \d+[\s\S]{0,400}sampler", blob):
        hits.append(_found(CREATED, "PNG matni", "Stable Diffusion sozlamalari"))
    if re.search(rb"(prompt|workflow)\x00[\s\S]{0,4000}\"class_type\"", blob):
        hits.append(_found(CREATED, "PNG matni", "ComfyUI sozlamalari"))
    if re.search(rb"<tc260:aigc|aigc\x00?\s*[:=]\s*[\"{]|\"aigc\"\s*:", blob):
        hits.append(_found(PLATFORM, "AIGC", "AIGC yorlig'i"))
    return max(hits, key=lambda h: h["score"]) if hits else None


def scan_tags(tags: dict) -> dict | None:
    """FFprobe teglarini tekshiradi."""
    for key, value in tags.items():
        text = f"{key}={value}".lower().encode()
        for gen in GENERATORS:
            if _has_word(text, gen):
                return _found(CREATED, "FFprobe", f"{key}: {value}"[:120])
        if "aigc" in str(key).lower():
            return _found(PLATFORM, "FFprobe", "AIGC yorlig'i")
    return None
