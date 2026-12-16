---
title: ReksAI
sdk: docker
app_port: 7860
---

# ReksAI server

## Mahalliy ishga tushirish (shu papkada)
    .venv\Scripts\python -m uvicorn app.main:app --port 7860
Sinash: http://localhost:7860/docs

Birinchi ishga tushishda modellar Hugging Face'dan yuklab olinadi.
Modellarsiz (signal 0,50): `$env:REKS_LOAD_MODELS="0"`

## Testlar
    .venv\Scripts\python -m pytest -q

## Muhit o'zgaruvchilari (Hugging Face > Settings > Secrets)
| Nomi | Vazifasi |
|---|---|
| ANTHROPIC_API_KEY | Xabar tekshiruvi kaliti (faqat Secrets'da) |
| REKS_FACTCHECK | `1` bo'lsa xabar tekshiruvi yoqiladi |
| FACTCHECK_MODEL | standart: claude-opus-5-5 |
| REKS_ALLOWED_ORIGINS | CORS ruxsat etilgan saytlar (vergul bilan) |
| REKS_LIMIT_IP_10MIN / REKS_LIMIT_IP_DAY / REKS_LIMIT_TOTAL_DAY | 5 / 30 / 300 |

## Hugging Face Spaces'ga joylash
Docker turidagi Space yarating va `Dockerfile`, `requirements.txt`, `app/`, `README.md` ni yuklang.
