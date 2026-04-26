@echo off
setlocal EnableDelayedExpansion
title Portable AI - Launcher
color 0A

set "ROOT=%~dp0"
if "%ROOT:~-1%"=="\" set "ROOT=%ROOT:~0,-1%"

set "OLLAMA_EXE=%ROOT%\ollama\ollama.exe"
set "OLLAMA_DATA=%ROOT%\ollama\data"
set "DATA_DIR=%ROOT%\anythingllm_data"
set "STORAGE_DIR=%ROOT%\anythingllm_data\storage"
set "ENV_FILE=%ROOT%\anythingllm_data\storage\.env"
set "MODEL_TAG_FILE=%ROOT%\models\active-model.txt"
:: Search for AnythingLLM in all possible install locations
set "ANYLLM_EXE="
for %%p in (
    "%LOCALAPPDATA%\Programs\AnythingLLM\AnythingLLM.exe"
    "%LOCALAPPDATA%\Programs\AnythingLLM\AnythingLLMDesktop.exe"
    "%LOCALAPPDATA%\AnythingLLM-Desktop\AnythingLLM-Desktop.exe"
    "%LOCALAPPDATA%\AnythingLLM\AnythingLLM.exe"
    "%PROGRAMFILES%\AnythingLLM\AnythingLLM.exe"
) do (
    if exist %%p if not defined ANYLLM_EXE set "ANYLLM_EXE=%%~p"
)
:: Fallback - deep search in LocalAppData
if not defined ANYLLM_EXE (
    for /r "%LOCALAPPDATA%" %%f in (AnythingLLM*.exe) do (
        if not defined ANYLLM_EXE set "ANYLLM_EXE=%%f"
    )
)

echo.
echo  ================================================
echo   PORTABLE AI - Starting
echo  ================================================
echo.

:: Check installed
if not exist "%OLLAMA_EXE%" (
    echo [ERROR] Ollama not found. Run install.bat first.
    pause & exit /b 1
)
if not exist "%ANYLLM_EXE%" (
    echo [ERROR] AnythingLLM not found. Run install.bat first.
    pause & exit /b 1
)

:: Read model tag
set "MODEL_TAG=llama3.1:8b"
if exist "%MODEL_TAG_FILE%" set /p MODEL_TAG=<"%MODEL_TAG_FILE%"

:: Ensure dirs
if not exist "%DATA_DIR%"    mkdir "%DATA_DIR%"
if not exist "%STORAGE_DIR%" mkdir "%STORAGE_DIR%"

:: Write .env if missing
if not exist "%ENV_FILE%" (
    echo LLM_PROVIDER=ollama>                         "%ENV_FILE%"
    echo OLLAMA_BASE_PATH=http://127.0.0.1:11434>>    "%ENV_FILE%"
    echo OLLAMA_MODEL_PREF=%MODEL_TAG%>>              "%ENV_FILE%"
    echo OLLAMA_MODEL_TOKEN_LIMIT=4096>>              "%ENV_FILE%"
    echo STORAGE_DIR=%STORAGE_DIR%>>                  "%ENV_FILE%"
)

:: Also sync .env to AnythingLLM default storage location
:: so it reads our STORAGE_DIR on launch
set "DEFAULT_STORAGE=%APPDATA%\anythingllm-desktop\storage"
if not exist "%DEFAULT_STORAGE%" mkdir "%DEFAULT_STORAGE%"
copy /y "%ENV_FILE%" "%DEFAULT_STORAGE%\.env" >nul 2>&1

:: ── Set Ollama env to use our data folder ────────────────────────────────
set "OLLAMA_MODELS=%OLLAMA_DATA%"
set "OLLAMA_HOST=127.0.0.1:11434"

:: ── Start Ollama ──────────────────────────────────────────────────────────
echo [*] Starting Ollama AI engine...
start /b "" "%OLLAMA_EXE%" serve
timeout /t 5 /nobreak >nul
echo [OK] Ollama running.

:: ── Warm up model ─────────────────────────────────────────────────────────
echo [*] Loading model: %MODEL_TAG%
start /b "" "%OLLAMA_EXE%" run %MODEL_TAG% ""
timeout /t 3 /nobreak >nul

:: ── Launch AnythingLLM with STORAGE_DIR pointing to our folder ────────────
echo [*] Launching AnythingLLM...
echo     (Your data folder: %STORAGE_DIR%)
start "" "%ANYLLM_EXE%"

echo.
echo  ================================================
echo   AI is running! Use the AnythingLLM window.
echo.
echo   Your chats are saved to:
echo   %STORAGE_DIR%
echo.
echo   Press ENTER to SHUT DOWN safely.
echo  ================================================
echo.
pause >nul

:: ── Shutdown ──────────────────────────────────────────────────────────────
echo [*] Shutting down...
taskkill /F /IM ollama.exe            >nul 2>&1
taskkill /F /IM AnythingLLM-Desktop.exe >nul 2>&1

echo [OK] Done. Your data is in:
echo      %STORAGE_DIR%
timeout /t 3 /nobreak >nul
