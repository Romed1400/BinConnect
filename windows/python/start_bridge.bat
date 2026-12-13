@echo off
setlocal
cd /d "%~dp0"

set /p ESP32_ADDRESS="Adresse IP de l'ESP32 (exemple: 192.168.1.42): "
if "%ESP32_ADDRESS%"=="" (
    echo Une adresse ESP32 est requise.
    pause
    exit /b 1
)

py -3 esp32_bridge.py --esp32 "%ESP32_ADDRESS%" --port 8088
pause
