#!/usr/bin/env bash
# Portable AI - Mac & Linux Launcher

ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"

OLLAMA_BIN="$ROOT/ollama/ollama"
OLLAMA_DATA="$ROOT/ollama/data"
MODELS_DIR="$ROOT/models"
ANYLLM_DIR="$ROOT/anythingllm"
DATA_DIR="$ROOT/anythingllm_data"
STORAGE_DIR="$ROOT/anythingllm_data/storage"
ENV_FILE="$STORAGE_DIR/.env"
MODEL_TAG_FILE="$MODELS_DIR/active-model.txt"

OS="$(uname -s)"

GREEN="\033[0;32m"; CYAN="\033[0;36m"; RED="\033[0;31m"; NC="\033[0m"
ok()   { echo -e "${GREEN}[OK]${NC}   $1"; }
info() { echo -e "${CYAN}[*]${NC}   $1"; }
err()  { echo -e "${RED}[ERROR]${NC} $1"; read -rp "Press Enter to exit..."; exit 1; }

echo ""
echo " ================================================"
echo "  PORTABLE AI - Launching"
echo " ================================================"
echo ""

# ── Checks ────────────────────────────────────────────────────────────────
[[ -f "$OLLAMA_BIN" ]] || err "Ollama not found. Run: bash install.sh"

# ── Read model tag ────────────────────────────────────────────────────────
MODEL_TAG="llama3.1:8b"
[[ -f "$MODEL_TAG_FILE" ]] && MODEL_TAG="$(cat "$MODEL_TAG_FILE")"

# ── Create dirs if missing ────────────────────────────────────────────────
mkdir -p "$STORAGE_DIR"

# ── Write .env if missing ─────────────────────────────────────────────────
if [[ ! -f "$ENV_FILE" ]]; then
    printf 'LLM_PROVIDER=ollama\nOLLAMA_BASE_PATH=http://127.0.0.1:11434\nOLLAMA_MODEL_PREF=%s\nOLLAMA_MODEL_TOKEN_LIMIT=4096\nSTORAGE_DIR=%s\n' \
        "$MODEL_TAG" "$STORAGE_DIR" > "$ENV_FILE"
fi

# ── Redirect ALL data to our folder ───────────────────────────────────────
export OLLAMA_MODELS="$OLLAMA_DATA"
export OLLAMA_HOST="127.0.0.1:11434"
export STORAGE_DIR="$STORAGE_DIR"

if [[ "$OS" == "Darwin" ]]; then
    # Clear stale Electron cache
    REAL_HOME="$HOME"
    CACHE="$REAL_HOME/Library/Application Support/anythingllm-desktop"
    if [[ -d "$CACHE" ]]; then
        info "Clearing stale AnythingLLM cache..."
        mv "$CACHE" "${CACHE}.bak" 2>/dev/null || true
    fi
    export HOME="$DATA_DIR"
elif [[ "$OS" == "Linux" ]]; then
    export XDG_CONFIG_HOME="$DATA_DIR/config"
    export XDG_DATA_HOME="$DATA_DIR/data"
    export XDG_CACHE_HOME="$DATA_DIR/cache"
    mkdir -p "$XDG_CONFIG_HOME" "$XDG_DATA_HOME" "$XDG_CACHE_HOME"
fi

# ── Start Ollama ──────────────────────────────────────────────────────────
info "Starting Ollama..."
"$OLLAMA_BIN" serve &>/dev/null &
OLLAMA_PID=$!
sleep 4
ok "Ollama running."

# ── Warm up model ─────────────────────────────────────────────────────────
info "Loading model: $MODEL_TAG"
"$OLLAMA_BIN" run "$MODEL_TAG" "" &>/dev/null &
sleep 3

# ── Launch AnythingLLM ────────────────────────────────────────────────────
if [[ "$OS" == "Darwin" ]]; then
    ANYLLM_APP="$ANYLLM_DIR/AnythingLLM.app"
    [[ -d "$ANYLLM_APP" ]] || err "AnythingLLM not found. Run: bash install.sh"
    info "Launching AnythingLLM..."
    STORAGE_DIR="$STORAGE_DIR" open -a "$ANYLLM_APP"
elif [[ "$OS" == "Linux" ]]; then
    ANYLLM_APPIMAGE="$ANYLLM_DIR/AnythingLLM.AppImage"
    [[ -f "$ANYLLM_APPIMAGE" ]] || err "AnythingLLM not found. Run: bash install.sh"
    info "Launching AnythingLLM..."
    STORAGE_DIR="$STORAGE_DIR" "$ANYLLM_APPIMAGE" --no-sandbox &>/dev/null &
fi

echo ""
echo " ================================================"
echo "  AI is running! Use the AnythingLLM window."
echo "  All chats saved locally — zero trace on PC."
echo ""
echo "  Press ENTER here to SHUT DOWN safely."
echo " ================================================"
echo ""
read -rp ""

# ── Shutdown ──────────────────────────────────────────────────────────────
info "Shutting down..."
kill $OLLAMA_PID 2>/dev/null || true
pkill -f "AnythingLLM" 2>/dev/null || true
pkill -f "ollama" 2>/dev/null || true

# Restore cache on Mac
if [[ "$OS" == "Darwin" ]]; then
    REAL_HOME_RESTORED="$(eval echo ~"$USER")"
    CACHE="$REAL_HOME_RESTORED/Library/Application Support/anythingllm-desktop"
    if [[ -d "${CACHE}.bak" && ! -d "$CACHE" ]]; then
        mv "${CACHE}.bak" "$CACHE" 2>/dev/null || true
    fi
fi

ok "Shut down complete. Safe to eject."
