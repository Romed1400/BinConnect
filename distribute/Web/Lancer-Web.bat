@echo off
setlocal
cd /d "%~dp0"

start "" "http://127.0.0.1:8090"
py -3 -m http.server 8090
