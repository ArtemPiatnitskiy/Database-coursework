@echo off
cd /d "%~dp0"
docker compose -f docker-compose.yaml -f stack.yaml up -d --no-deps --force-recreate stress-api
if errorlevel 1 pause
