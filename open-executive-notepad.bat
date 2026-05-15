@echo off
setlocal
cd /d "%~dp0"

set "NODE_EXE=node"
where node >nul 2>nul
if errorlevel 1 (
  if exist "%LOCALAPPDATA%\OpenAI\Codex\bin\node.exe" (
    set "NODE_EXE=%LOCALAPPDATA%\OpenAI\Codex\bin\node.exe"
  ) else (
    echo Node.js was not found.
    echo Install Node.js or open index.html directly in your browser.
    pause
    exit /b 1
  )
)

start "Executive Notepad Server" "%NODE_EXE%" server.js 5188
timeout /t 2 /nobreak >nul
start "" "http://127.0.0.1:5188"
endlocal
