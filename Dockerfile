FROM python:3.8-slim-bullseye

ENV PYTHONDONTWRITEBYTECODE=1 \
    PYTHONUNBUFFERED=1 \
    PIP_NO_CACHE_DIR=1 \
    PORT=8501

WORKDIR /app

RUN apt-get update \
    && apt-get install -y --no-install-recommends \
        apache2-utils \
        gcc \
        libxml2-dev \
        libxslt1-dev \
        nginx \
        zlib1g-dev \
    && rm -rf /var/lib/apt/lists/*

COPY requirements.txt ./

RUN pip install --upgrade pip \
    && pip install -r requirements.txt

# Local parquet datasets are required at runtime (not external blob storage).
COPY interactive.py README.md setup.sh ./
COPY ookla.parquet combined.parquet ./
COPY .streamlit/ .streamlit/
COPY docker/nginx.conf /app/docker/nginx.conf
COPY docker/entrypoint.sh /app/docker/entrypoint.sh

RUN chmod +x /app/docker/entrypoint.sh

EXPOSE 8501

CMD ["/app/docker/entrypoint.sh"]
