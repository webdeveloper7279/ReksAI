@echo off
rem ReksAI: server (7860) va veb ilovani (8080) ishga tushiradi.
cd /d "%~dp0"
start "ReksAI server" /d "%~dp0server" cmd /k ".venv\Scripts\python.exe -m uvicorn app.main:app --host 127.0.0.1 --port 7860"
start "ReksAI veb" /d "%~dp0app\build\web" cmd /k "python -m http.server 8080 --bind 127.0.0.1"
timeout /t 5 >nul
start http://localhost:8080
