FROM python:3.10-slim

RUN apt-get update && apt-get install -y --no-install-recommends \
    libglib2.0-0 \
    && rm -rf /var/lib/apt/lists/*

WORKDIR /app

COPY backend/requirements.txt /app/requirements.txt

RUN pip install --no-cache-dir --upgrade pip && \
    pip install --no-cache-dir -r requirements.txt

COPY backend/app /app/app
COPY backend/static /app/static
COPY historical_data/monuments.json /app/data/monuments.json

RUN mkdir -p /app/static/images/restorations /app/static/models

ENV HERITAGE_ALLOW_MOCK=false
ENV HERITAGE_DATA_FILE=/app/data/monuments.json
ENV HERITAGE_STATIC_DIR=/app/static

EXPOSE 10000

CMD ["sh", "-c", "uvicorn app.main:app --host 0.0.0.0 --port ${PORT:-10000}"]