FROM python:3.11-slim-bookworm

ENV PYTHONDONTWRITEBYTECODE=1 \
    PYTHONUNBUFFERED=1 \
    TZ=Asia/Ho_Chi_Minh \
    TROTOT_DB=/data/trotot.sqlite3

WORKDIR /app
COPY *.py ./
RUN mkdir /data && chown 1000:1000 /data

USER 1000:1000
EXPOSE 8765
CMD ["python", "server.py", "--host", "0.0.0.0"]
