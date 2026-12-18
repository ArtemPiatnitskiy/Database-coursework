FROM python:3.13-slim
WORKDIR /backend
COPY requirements.txt .
RUN pip install --no-cache-dir -r requirements.txt
COPY app ./app
COPY main.py .
USER 10001
CMD ["python", "main.py"]
