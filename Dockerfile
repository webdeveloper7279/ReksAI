# Render uchun (repo ildizidan yig'iladi). Server kodi server/ papkasida.
FROM python:3.12-slim

RUN apt-get update && apt-get install -y --no-install-recommends ffmpeg \
    && rm -rf /var/lib/apt/lists/*

RUN useradd -m -u 1000 user
USER user
# Bepul tarifda xotira 512 MB: neyron modellar sig'maydi, shuning uchun o'chiq.
# Kamida 2 GB xotirali tarifda Render'da REKS_LOAD_MODELS=1 qo'ying.
ENV PATH="/home/user/.local/bin:$PATH" HF_HOME=/home/user/.cache/huggingface REKS_DEV=0 REKS_LOAD_MODELS=0

WORKDIR /home/user/app
COPY --chown=user server/requirements.txt .
RUN pip install --no-cache-dir torch --index-url https://download.pytorch.org/whl/cpu \
    && pip install --no-cache-dir -r requirements.txt
COPY --chown=user server/app ./app

CMD ["sh", "-c", "uvicorn app.main:app --host 0.0.0.0 --port ${PORT:-7860}"]
