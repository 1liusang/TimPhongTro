FROM python:3.11-slim-bookworm
ENV PYTHONUNBUFFERED=1 \
    PYTHONDONTWRITEBYTECODE=1 \
    TROTOT_DB=/data/trotot.sqlite3 \
    TROTOT_HEALTH=http://backend:8765/health
WORKDIR /app
COPY dashboard/server.py dashboard/index.html dashboard/console.html dashboard/dashboard.css dashboard/*.js ./
COPY assets/fonts/ ./fonts/
USER 1000:1000
EXPOSE 8080
CMD ["python", "server.py", "--host", "0.0.0.0"]
