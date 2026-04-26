@echo off
setlocal EnableDelayedExpansion
title Portable AI - Install
color 0A

echo.
echo  ================================================
echo   PORTABLE AI - ONE TIME SETUP
echo   Ollama + Llama 3 + AnythingLLM
echo  ================================================
echo.

:: Detect location - works from USB or any folder
set "ROOT=%~dp0"
if "%ROOT:~-1%"=="\" set "ROOT=%ROOT:~0,-1%"

set "OLLAMA_DIR=%ROOT%\ollama"
set "OLLAMA_EXE=%ROOT%\ollama\ollama.exe"
set "OLLAMA_DATA=%ROOT%\ollama\data"
set "MODELS_DIR=%ROOT%\models"
set "DATA_DIR=%ROOT%\anythingllm_data"
set "STORAGE_DIR=%ROOT%\anythingllm_data\storage"
set "ENV_FILE=%ROOT%\anythingllm_data\storage\.env"
set "MODEL_TAG_FILE=%ROOT%\models\active-model.txt"
set "TMP_DIR=%ROOT%\_tmp"

echo [INFO] All data will be saved to:
echo        %ROOT%
echo.

:: Create folders
for %%d in ("%OLLAMA_DIR%" "%OLLAMA_DATA%" "%MODELS_DIR%" "%DATA_DIR%" "%STORAGE_DIR%" "%TMP_DIR%") do (
    if not exist %%d mkdir %%d
)

:: Check internet
echo [*] Checking internet...
ping -n 1 8.8.8.8 >nul 2>&1
if errorlevel 1 ( echo [ERROR] No internet connection. & pause & exit /b 1 )
echo [OK] Internet found.
echo.

:: Check curl
where curl >nul 2>&1
if errorlevel 1 ( echo [ERROR] curl not found. Use Windows 10 or later. & pause & exit /b 1 )

:: ════════════════════════════════════════════════════
:: STEP 1 - Ollama
:: ════════════════════════════════════════════════════
echo  --- STEP 1: Ollama ---
if exist "%OLLAMA_EXE%" (
    echo [SKIP] Ollama already installed.
) else (
    echo [*] Downloading Ollama...
    curl -L --progress-bar -o "%TMP_DIR%\OllamaSetup.exe" "https://github.com/ollama/ollama/releases/latest/download/OllamaSetup.exe"
    if errorlevel 1 ( echo [ERROR] Download failed. & pause & exit /b 1 )

    echo [*] Installing Ollama to: %OLLAMA_DIR%
    "%TMP_DIR%\OllamaSetup.exe" /VERYSILENT /DIR="%OLLAMA_DIR%"
    timeout /t 5 /nobreak >nul

    if not exist "%OLLAMA_EXE%" (
        echo [WARN] Installer may have used default location. Searching...
        set "FOUND="
        for /r "%LOCALAPPDATA%" %%f in (ollama.exe) do (
            if not defined FOUND set "FOUND=%%f"
        )
        if defined FOUND (
            echo [*] Found at !FOUND! - copying to USB folder...
            xcopy /e /i /h /y "%LOCALAPPDATA%\Programs\Ollama" "%OLLAMA_DIR%" >nul 2>&1
        )
        if not exist "%OLLAMA_EXE%" (
            echo [ERROR] Ollama install failed.
            pause & exit /b 1
        )
    )
    echo [OK] Ollama ready at: %OLLAMA_DIR%
)
echo.

:: ════════════════════════════════════════════════════
:: STEP 2 - Choose model
:: ════════════════════════════════════════════════════
echo  --- STEP 2: AI Model ---
echo.
echo   A) Llama 3.1 8B      ~4.7 GB  Standard        ^(8+ GB RAM^)
echo   B) Llama 3.2 3B      ~2.0 GB  Lightweight     ^(8 GB RAM^)
echo   C) Dolphin3 8B       ~4.7 GB  Uncensored      ^(8+ GB RAM^)
echo   D) Dolphin-Mistral   ~4.1 GB  Uncensored fast ^(8+ GB RAM^)
echo.

:ASK_MODEL
set /p "CHOICE=Enter A, B, C or D: "
if /i "%CHOICE%"=="A" goto MODEL_A
if /i "%CHOICE%"=="B" goto MODEL_B
if /i "%CHOICE%"=="C" goto MODEL_C
if /i "%CHOICE%"=="D" goto MODEL_D
echo Invalid. Type A, B, C or D.
goto ASK_MODEL

:MODEL_A
set "MODEL_NAME=llama3.1-8b-q4"
set "MODEL_TAG=llama3.1:8b"
set "MODEL_URL=https://huggingface.co/bartowski/Meta-Llama-3.1-8B-Instruct-GGUF/resolve/main/Meta-Llama-3.1-8B-Instruct-Q4_K_M.gguf"
goto MODEL_DONE

:MODEL_B
set "MODEL_NAME=llama3.2-3b-q4"
set "MODEL_TAG=llama3.2:3b"
set "MODEL_URL=https://huggingface.co/bartowski/Llama-3.2-3B-Instruct-GGUF/resolve/main/Llama-3.2-3B-Instruct-Q4_K_M.gguf"
goto MODEL_DONE

:MODEL_C
set "MODEL_NAME=dolphin3-8b-q4"
set "MODEL_TAG=dolphin3:8b"
set "MODEL_URL=https://huggingface.co/bartowski/Dolphin3.0-Llama3.1-8B-GGUF/resolve/main/Dolphin3.0-Llama3.1-8B-Q4_K_M.gguf"
goto MODEL_DONE

:MODEL_D
set "MODEL_NAME=dolphin-mistral-7b-q4"
set "MODEL_TAG=dolphin-mistral:7b"
set "MODEL_URL=https://huggingface.co/TheBloke/dolphin-2.6-mistral-7B-GGUF/resolve/main/dolphin-2.6-mistral-7b.Q4_K_M.gguf"
goto MODEL_DONE

:MODEL_DONE
set "GGUF_FILE=%MODELS_DIR%\%MODEL_NAME%.gguf"

if exist "%GGUF_FILE%" (
    echo [SKIP] Model already downloaded.
) else (
    echo [*] Downloading %MODEL_NAME% - this will take a while...
    curl -L --progress-bar -o "%GGUF_FILE%" "%MODEL_URL%"
    if errorlevel 1 ( echo [ERROR] Download failed. & pause & exit /b 1 )
    echo [OK] Model downloaded.
)
echo.

:: ════════════════════════════════════════════════════
:: STEP 3 - Register model with Ollama
:: ════════════════════════════════════════════════════
echo  --- STEP 3: Register model ---

set "MODELFILE=%MODELS_DIR%\Modelfile"
echo FROM %GGUF_FILE%> "%MODELFILE%"
echo PARAMETER num_ctx 4096>> "%MODELFILE%"
echo PARAMETER temperature 0.7>> "%MODELFILE%"
echo PARAMETER top_p 0.9>> "%MODELFILE%"

set "OLLAMA_MODELS=%OLLAMA_DATA%"
set "OLLAMA_HOST=127.0.0.1:11434"

echo [*] Starting Ollama temporarily...
start /b "" "%OLLAMA_EXE%" serve
timeout /t 6 /nobreak >nul

echo [*] Registering model: %MODEL_TAG%
"%OLLAMA_EXE%" create %MODEL_TAG% -f "%MODELFILE%"

echo [*] Stopping Ollama...
taskkill /F /IM ollama.exe >nul 2>&1
timeout /t 2 /nobreak >nul

echo %MODEL_TAG%> "%MODEL_TAG_FILE%"
echo [OK] Model registered: %MODEL_TAG%
echo.

:: ════════════════════════════════════════════════════
:: STEP 4 - AnythingLLM
::
:: NOTE: AnythingLLM uses Squirrel installer which
:: ALWAYS installs to %LOCALAPPDATA% - cannot change.
:: We redirect STORAGE_DIR so all YOUR DATA (chats,
:: settings, embeddings) stays in this folder.
:: ════════════════════════════════════════════════════
echo  --- STEP 4: AnythingLLM ---
echo.
echo  NOTE: AnythingLLM app installs to this PC's AppData.
echo  Your chats and data will be saved to:
echo  %DATA_DIR%
echo.

set "ANYLLM_DEFAULT=%LOCALAPPDATA%\AnythingLLM-Desktop"
set "ANYLLM_EXE=%ANYLLM_DEFAULT%\AnythingLLM-Desktop.exe"

if exist "%ANYLLM_EXE%" (
    echo [SKIP] AnythingLLM already installed.
) else (
    echo [*] Downloading AnythingLLM...
    curl -L --progress-bar -o "%TMP_DIR%\AnythingLLMSetup.exe" "https://cdn.anythingllm.com/latest/AnythingLLMDesktop.exe"
    if errorlevel 1 ( echo [ERROR] Download failed. & pause & exit /b 1 )

    echo [*] Installing AnythingLLM...
    echo     ^(This will install to AppData - that is normal^)
    "%TMP_DIR%\AnythingLLMSetup.exe"
    timeout /t 10 /nobreak >nul
    echo [OK] AnythingLLM installed.
)
echo.

:: ════════════════════════════════════════════════════
:: STEP 5 - Write config
:: ════════════════════════════════════════════════════
echo  --- STEP 5: Writing config ---

echo LLM_PROVIDER=ollama>                         "%ENV_FILE%"
echo OLLAMA_BASE_PATH=http://127.0.0.1:11434>>    "%ENV_FILE%"
echo OLLAMA_MODEL_PREF=%MODEL_TAG%>>              "%ENV_FILE%"
echo OLLAMA_MODEL_TOKEN_LIMIT=4096>>              "%ENV_FILE%"
echo STORAGE_DIR=%STORAGE_DIR%>>                  "%ENV_FILE%"

:: Also write a shortcut .env to AnythingLLM's default storage
:: so it picks up our custom STORAGE_DIR on first launch
set "DEFAULT_STORAGE=%APPDATA%\anythingllm-desktop\storage"
if not exist "%DEFAULT_STORAGE%" mkdir "%DEFAULT_STORAGE%"
copy /y "%ENV_FILE%" "%DEFAULT_STORAGE%\.env" >nul 2>&1

echo [OK] Config written.
echo.

:: Cleanup
echo [*] Cleaning up temp files...
rd /s /q "%TMP_DIR%" 2>nul

echo.
echo  ================================================
echo   SETUP COMPLETE!
echo.
echo   App:  AnythingLLM (installed on this PC)
echo   Data: %DATA_DIR%
echo.
echo   Your chats and settings are saved to the
echo   folder above - NOT to this PC's AppData.
echo.
echo   Run start.bat to launch.
echo  ================================================
echo.
pause
