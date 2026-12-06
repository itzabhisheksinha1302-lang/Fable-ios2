FROM python:3.11-slim

WORKDIR /app
COPY fable_backend.py /app/fable_backend.py

ENV FABLE_HOST=0.0.0.0
ENV FABLE_PORT=8080
ENV FABLE_PROVIDER=openai_compatible

EXPOSE 8080

CMD ["python3", "fable_backend.py"]
