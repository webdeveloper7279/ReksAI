"""Rasm tahlili: 13 ta texnik signal + 2 ta model. Har bir signal 0..1 (1 = AI'ga o'xshash).

Texnik signallar taxminiy (evristik); chegaralar haqiqiy/AI fayllarda sinab moslanishi kerak.
"""
import io
from concurrent.futures import ThreadPoolExecutor

import cv2
import numpy as np
from PIL import ExifTags, Image
from scipy.fft import dctn

from . import ml, provenance
from .common import build_response, clamp, scale, sigmoid
from .config import MAX_IMAGE_PIXELS

try:
    from pillow_heif import register_heif_opener
    register_heif_opener()
except ImportError:  # HEIC qo'llab-quvvatlanmaydi
    pass

WEIGHTS = {
    "model_b": 0.30, "exif": 0.15, "edge_sharpness": 0.08, "pixel_noise": 0.05,
    "dct_blocks": 0.05, "ela": 0.05, "color_shift": 0.05, "tone_distribution": 0.04,
    "texture": 0.04, "fine_detail": 0.04, "color_coherence": 0.04, "symmetry": 0.04,
    "model_a": 0.03, "frequency_1f": 0.02, "jpeg_structure": 0.02,
}
THRESHOLD = 0.55


def open_image(data: bytes) -> Image.Image:
    """Faylni ochadi; rasm bo'lmasa ValueError."""
    try:
        img = Image.open(io.BytesIO(data))
        if img.format not in ("JPEG", "PNG", "WEBP", "HEIF", "MPO"):
            raise ValueError("Faqat JPG, PNG, WebP yoki HEIC rasm qabul qilinadi")
        if img.width * img.height > MAX_IMAGE_PIXELS:
            raise ValueError("Rasm o'lchami juda katta")
        img.load()
        return img
    except ValueError:
        raise
    except Exception as exc:
        raise ValueError("Rasm faylini o'qib bo'lmadi") from exc


def _blocks(arr: np.ndarray, size: int) -> np.ndarray:
    h, w = (arr.shape[0] // size) * size, (arr.shape[1] // size) * size
    a = arr[:h, :w]
    return a.reshape(h // size, size, w // size, size).swapaxes(1, 2).reshape(-1, size, size)


def check_exif(img: Image.Image) -> float:
    exif = img.getexif()
    tags = {ExifTags.TAGS.get(k, k) for k in exif}
    tags |= {ExifTags.TAGS.get(k, k) for k in exif.get_ifd(ExifTags.IFD.Exif)}
    camera = bool(tags & {"Make", "Model"})
    date = bool(tags & {"DateTime", "DateTimeOriginal"})
    lens = bool(tags & {"LensModel", "FocalLength", "FNumber", "ExposureTime", "ISOSpeedRatings"})
    return {0: 0.70, 1: 0.45, 2: 0.25, 3: 0.08}[camera + date + lens]


def check_edge_sharpness(gray: np.ndarray) -> float:
    g = gray.astype(np.float32)
    mag = cv2.magnitude(cv2.Sobel(g, cv2.CV_32F, 1, 0), cv2.Sobel(g, cv2.CV_32F, 0, 1))
    means = _blocks(mag, 64).mean(axis=(1, 2))
    variation = means.std() / (means.mean() + 1e-6)  # kamerada fokus notekis bo'ladi
    return 1.0 - scale(variation, 0.25, 0.95)


def check_pixel_noise(gray: np.ndarray) -> float:
    stds = _blocks(gray.astype(np.float32), 8).std(axis=(1, 2))
    return 1.0 - scale(float(np.percentile(stds, 20)), 0.4, 4.0)  # juda silliq = shubhali


def check_dct_blocks(gray: np.ndarray) -> float:
    coef = np.abs(dctn(_blocks(gray.astype(np.float32), 8), axes=(1, 2), norm="ortho"))
    ratio = coef[:, 4:, 4:].sum() / (coef.sum() - coef[:, 0, 0].sum() + 1e-6)
    return 1.0 - scale(float(ratio), 0.03, 0.16)


def check_ela(rgb: Image.Image) -> float:
    buf = io.BytesIO()
    rgb.save(buf, "JPEG", quality=75)
    diff = np.abs(np.asarray(rgb, np.float32) - np.asarray(Image.open(buf), np.float32))
    means = _blocks(diff.mean(axis=2), 32).mean(axis=(1, 2))
    uniformity = means.std() / (means.mean() + 1e-6)
    return 1.0 - scale(float(uniformity), 0.2, 0.8)


def check_color_shift(arr: np.ndarray, gray: np.ndarray) -> float:
    edges = cv2.Canny(gray, 80, 160) > 0
    if edges.sum() < 200:
        return 0.5
    r = cv2.Sobel(arr[:, :, 0], cv2.CV_32F, 1, 1)[edges]
    b = cv2.Sobel(arr[:, :, 2], cv2.CV_32F, 1, 1)[edges]
    shift = np.mean(np.abs(r - b)) / (np.mean(np.abs(r) + np.abs(b)) + 1e-6)
    return 1.0 - scale(float(shift), 0.08, 0.40)  # linza aberratsiyasi yo'q = shubhali


def check_tone_distribution(gray: np.ndarray) -> float:
    extremes = float((gray < 40).mean()) + float((gray > 215).mean())
    return 1.0 - scale(extremes, 0.02, 0.30)


def check_texture(rgb: np.ndarray) -> float:
    hue = cv2.cvtColor(rgb, cv2.COLOR_RGB2HSV)[:, :, 0].astype(np.float32)
    diversity = float(np.median(_blocks(hue, 32).std(axis=(1, 2))))
    return 1.0 - scale(diversity, 2.0, 18.0)


def check_fine_detail(gray: np.ndarray) -> float:
    g = gray.astype(np.float32)
    ys = np.linspace(0, g.shape[0] - 2, 48).astype(int)
    xs = np.linspace(0, g.shape[1] - 2, 48).astype(int)
    grid = g[np.ix_(ys, xs)]
    diff = (np.abs(g[np.ix_(ys, xs + 1)] - grid) + np.abs(g[np.ix_(ys + 1, xs)] - grid)) / 2
    return 1.0 - scale(float(diff.mean()), 1.0, 8.0)


def check_color_coherence(arr: np.ndarray) -> float:
    flat = arr.reshape(-1, 3).astype(np.float32)
    if flat.std(axis=0).min() < 1:
        return 0.5
    c = np.corrcoef(flat, rowvar=False)
    return scale(float((c[0, 1] + c[0, 2] + c[1, 2]) / 3), 0.70, 0.99)


def check_symmetry(gray: np.ndarray) -> float:
    g = cv2.resize(gray, (128, 128)).astype(np.float32)
    diff = np.abs(g[:, :64] - g[:, 64:][:, ::-1]).mean()
    return 1.0 - scale(float(diff), 8.0, 55.0)


def check_frequency_1f(gray: np.ndarray) -> float:
    amp = np.abs(np.fft.fftshift(np.fft.fft2(gray.astype(np.float32))))
    h, w = gray.shape
    y, x = np.indices((h, w))
    r = np.hypot(y - h // 2, x - w // 2).astype(int)
    radial = np.bincount(r.ravel(), amp.ravel()) / np.maximum(np.bincount(r.ravel()), 1)
    f = np.arange(4, min(h, w) // 2)
    slope = np.polyfit(np.log(f), np.log(radial[f] + 1e-6), 1)[0]
    return scale(abs(float(slope) + 1.2), 0.1, 1.0)  # tabiiy suratlarda nishab ~ -1.2


def check_jpeg_structure(img: Image.Image, data: bytes) -> float:
    if img.format not in ("JPEG", "MPO"):
        return 0.5
    tables = getattr(img, "quantization", {})
    score = 0.3
    if b"Exif\x00" not in data[:65536]:
        score += 0.3
    if tables and np.mean(list(tables[0])) < 3:
        score += 0.2
    return clamp(score)


def combine(layers: dict) -> float:
    """Vaznli yig'indi va birlashtirish qoidalari."""
    x = sum(layers[k] * w for k, w in WEIGHTS.items())
    if layers["exif"] <= 0.15:
        x = min(x, 0.35)
    b_high, e_high = layers["model_b"] >= 0.65, layers["edge_sharpness"] >= 0.65
    strong = sum(1 for v in layers.values() if v >= 0.60)
    if b_high and e_high:
        x += 0.08
    elif (b_high or e_high) and strong <= 2:
        x -= 0.03
    elif not b_high and not e_high and strong <= 1:
        x -= 0.06
    return sigmoid(x, 0.44)


def analyze_image(data: bytes) -> dict:
    img = open_image(data)
    rgb_img = img.convert("RGB")
    small = rgb_img.resize((512, 512), Image.LANCZOS)
    arr = np.asarray(small)
    gray = cv2.cvtColor(arr, cv2.COLOR_RGB2GRAY)

    checks = {
        "exif": lambda: check_exif(img),
        "edge_sharpness": lambda: check_edge_sharpness(gray),
        "pixel_noise": lambda: check_pixel_noise(gray),
        "dct_blocks": lambda: check_dct_blocks(gray),
        "ela": lambda: check_ela(small),
        "color_shift": lambda: check_color_shift(arr, gray),
        "tone_distribution": lambda: check_tone_distribution(gray),
        "texture": lambda: check_texture(arr),
        "fine_detail": lambda: check_fine_detail(gray),
        "color_coherence": lambda: check_color_coherence(arr),
        "symmetry": lambda: check_symmetry(gray),
        "frequency_1f": lambda: check_frequency_1f(gray),
        "jpeg_structure": lambda: check_jpeg_structure(img, data),
    }
    with ThreadPoolExecutor(max_workers=8) as pool:
        futures = {k: pool.submit(fn) for k, fn in checks.items()}
    layers = {}
    for key, future in futures.items():
        try:
            layers[key] = clamp(future.result())
        except Exception:
            layers[key] = 0.5
    layers["model_b"] = ml.predict_image("ai_or_not", rgb_img)
    layers["model_a"] = ml.predict_image("sdxl_detector", rgb_img)
    layers = {k: layers[k] for k in WEIGHTS}

    score = combine(layers)
    found = provenance.scan_bytes(data)
    if found:
        score = max(score, found["score"])
    return build_response(score, THRESHOLD, layers, found)
