FROM python:3.10-slim

# Install system dependencies required for OpenCV, PyTorch, and TensorFlow
RUN apt-get update && apt-get install -y --no-install-recommends \
    ffmpeg \
    libsm6 \
    libxext6 \
    libgl1 \
    libglib2.0-0 \
    curl \
    && rm -rf /var/lib/apt/lists/*

WORKDIR /code

# Copy requirements and install packages
COPY requirements.txt /code/requirements.txt

RUN pip install --no-cache-dir --upgrade pip && \
    pip install --no-cache-dir -r requirements.txt && \
    pip install --no-cache-dir tensorflow-cpu==2.16.1 && \
    pip install --no-cache-dir torch torchvision --index-url https://download.pytorch.org/whl/cpu

# Copy application files and model assets
COPY . /code/backend

WORKDIR /code/backend

# Create static directories and persistent data directory
RUN mkdir -p /code/backend/static/images/restorations /code/backend/static/models /data

# Set environment variables for production
ENV HERITAGE_ALLOW_MOCK=false
ENV HERITAGE_DB_PATH=/data/history.db
ENV PORT=7860

EXPOSE 7860

CMD ["uvicorn", "app.main:app", "--host", "0.0.0.0", "--port", "7860"]
