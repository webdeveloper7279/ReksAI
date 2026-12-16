"""ReksAI tahlil serveri."""
import logging
import threading
from contextlib import asynccontextmanager

from fastapi import FastAPI, File, Form, HTTPException, Request, UploadFile
from fastapi.concurrency import run_in_threadpool
from fastapi.middleware.cors import CORSMiddleware

from . import config, ml
from .audio_analysis import analyze_audio
from .factcheck import FactcheckError, run_factcheck
from .image_analysis import analyze_image
from .ratelimit import RateLimiter
from .video_analysis import analyze_video

logging.basicConfig(level=logging.INFO, format="%(asctime)s %(levelname)s %(name)s: %(message)s")
log = logging.getLogger("reksai")
limiter = RateLimiter()


@asynccontextmanager
async def lifespan(_app: FastAPI):
    # Modellar fonda yuklanadi, server darhol javob bera boshlaydi.
    threading.Thread(target=ml.load_models, daemon=True).start()
    yield


app = FastAPI(title="ReksAI API", version=config.VERSION, lifespan=lifespan,
              description="Rasm, video, ovoz va matnda AI kontentni aniqlash. "
                          "Natija ehtimoliy, yakuniy hukm emas.")
app.add_middleware(
    CORSMiddleware,
    allow_origins=config.ALLOWED_ORIGINS,
    allow_origin_regex=r"http://(localhost|127\.0\.0\.1)(:\d+)?" if config.DEV_MODE else None,
    allow_methods=["GET", "POST"],
    allow_headers=["*"],
)


async def read_upload(file: UploadFile, max_bytes: int) -> bytes:
    data = await file.read(max_bytes + 1)
    if not data:
        raise HTTPException(400, "Fayl bo'sh")
    if len(data) > max_bytes:
        raise HTTPException(400, f"Fayl {max_bytes // (1024 * 1024)} MB dan katta")
    return data


async def run_analysis(fn, data: bytes) -> dict:
    try:
        return await run_in_threadpool(fn, data)
    except ValueError as exc:
        raise HTTPException(400, str(exc)) from exc
    except Exception as exc:
        log.exception("Tahlil xatosi")
        raise HTTPException(500, "Tahlil vaqtida xatolik yuz berdi") from exc


@app.get("/")
def status():
    return {"status": "ok", "name": "ReksAI", "version": config.VERSION,
            "models": ml.loaded_models(), "factcheck": config.factcheck_enabled()}


@app.post("/analyze/image")
async def image_endpoint(file: UploadFile = File(...)):
    return await run_analysis(analyze_image, await read_upload(file, config.MAX_IMAGE_BYTES))


@app.post("/analyze/video")
async def video_endpoint(file: UploadFile = File(...)):
    return await run_analysis(analyze_video, await read_upload(file, config.MAX_VIDEO_BYTES))


@app.post("/analyze/audio")
async def audio_endpoint(file: UploadFile = File(...)):
    return await run_analysis(analyze_audio, await read_upload(file, config.MAX_AUDIO_BYTES))


def client_ip(request: Request) -> str:
    # Proksi (Hugging Face) haqiqiy IP'ni X-Forwarded-For oxiriga qo'shadi.
    forwarded = request.headers.get("x-forwarded-for")
    if forwarded:
        return forwarded.split(",")[-1].strip()
    return request.client.host if request.client else "noma'lum"


@app.post("/factcheck")
async def factcheck_endpoint(request: Request, text: str = Form(""),
                             image: UploadFile | None = File(None)):
    if not config.factcheck_enabled():
        raise HTTPException(503, "Xabar tekshiruvi serverda yoqilmagan")
    if len(text) > config.MAX_TEXT_CHARS:
        raise HTTPException(400, f"Matn {config.MAX_TEXT_CHARS} belgidan uzun")
    data = await read_upload(image, config.MAX_SCREENSHOT_BYTES) if image else None
    if not text.strip() and not data:
        raise HTTPException(400, "Matn yoki skrinshot yuboring")
    if not limiter.allow(client_ip(request)):
        raise HTTPException(429, "Limit tugadi. Birozdan so'ng qayta urinib ko'ring")
    try:
        return await run_in_threadpool(run_factcheck, text, data)
    except FactcheckError as exc:
        raise HTTPException(exc.status, str(exc)) from exc
    except ValueError as exc:
        raise HTTPException(400, str(exc)) from exc
