#!/usr/bin/env bash
# Portable AI - Mac & Linux Installer
set -euo pipefail

ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"

OLLAMA_DIR="$ROOT/ollama"
OLLAMA_DATA="$ROOT/ollama/data"
MODELS_DIR="$ROOT/models"
ANYLLM_DIR="$ROOT/anythingllm"
DATA_DIR="$ROOT/anythingllm_data"
STORAGE_DIR="$ROOT/anythingllm_data/storage"
ENV_FILE="$STORAGE_DIR/.env"
MODEL_TAG_FILE="$MODELS_DIR/active-model.txt"
TMP_DIR="$ROOT/_tmp"

OS="$(uname -s)"
ARCH="$(uname -m)"

GREEN="\033[0;32m"; YELLOW="\033[1;33m"; CYAN="\033[0;36m"; RED="\033[0;31m"; NC="\033[0m"
ok()   { echo -e "${GREEN}[OK]${NC}   $1"; }
info() { echo -e "${CYAN}[*]${NC}   $1"; }
skip() { echo -e "${YELLOW}[SKIP]${NC} $1"; }
err()  { echo -e "${RED}[ERROR]${NC} $1"; exit 1; }

echo ""
echo " ================================================"
echo "  PORTABLE AI - ONE TIME SETUP"
echo "  OS: $OS  ARCH: $ARCH"
echo "  Folder: $ROOT"
echo " ================================================"
echo ""

# ── Create dirs ───────────────────────────────────────────────────────────
mkdir -p "$OLLAMA_DIR" "$OLLAMA_DATA" "$MODELS_DIR" "$ANYLLM_DIR" "$STORAGE_DIR" "$TMP_DIR"

# ── Internet check ────────────────────────────────────────────────────────
info "Checking internet..."
ping -c1 8.8.8.8 &>/dev/null || err "No internet. Required for first-time setup only."
ok "Internet found."
echo ""

# ── Download helper ───────────────────────────────────────────────────────
download() {
    local url="$1" dest="$2" label="$3"
    info "Downloading $label..."
    for i in 1 2 3; do
        curl -fL --progress-bar -o "$dest" "$url" && return 0
        echo "  Attempt $i/3 failed. Retrying..."
        sleep 3
    done
    err "Failed to download $label after 3 attempts."
}

# ════════════════════════════════════════════════════════════════════════
# STEP 1 - Ollama
# ════════════════════════════════════════════════════════════════════════
echo " --- STEP 1: Ollama ---"

OLLAMA_BIN="$OLLAMA_DIR/ollama"

if [[ -f "$OLLAMA_BIN" ]]; then
    skip "Ollama already installed."
else
    if [[ "$OS" == "Darwin" ]]; then
        [[ "$ARCH" == "arm64" ]] \
            && URL="https://github.com/ollama/ollama/releases/latest/download/ollama-darwin-arm64.tgz" \
            || URL="https://github.com/ollama/ollama/releases/latest/download/ollama-darwin-amd64.tgz"
        download "$URL" "$TMP_DIR/ollama.tgz" "Ollama (Mac)"
        tar -xzf "$TMP_DIR/ollama.tgz" -C "$OLLAMA_DIR"
    elif [[ "$OS" == "Linux" ]]; then
        [[ "$ARCH" == "aarch64" || "$ARCH" == "arm64" ]] \
            && URL="https://github.com/ollama/ollama/releases/latest/download/ollama-linux-arm64.tgz" \
            || URL="https://github.com/ollama/ollama/releases/latest/download/ollama-linux-amd64.tgz"
        download "$URL" "$TMP_DIR/ollama.tgz" "Ollama (Linux)"
        tar -xzf "$TMP_DIR/ollama.tgz" -C "$OLLAMA_DIR"
    else
        err "Unsupported OS: $OS"
    fi
    chmod +x "$OLLAMA_BIN"
    ok "Ollama installed."
fi
echo ""

# ════════════════════════════════════════════════════════════════════════
# STEP 2 - Model selection
# ════════════════════════════════════════════════════════════════════════
echo " --- STEP 2: AI Model ---"
echo ""
echo "  A) Llama 3.1 8B      ~4.7 GB  Standard        (8+ GB RAM)"
echo "  B) Llama 3.2 3B      ~2.0 GB  Lightweight     (8 GB RAM)"
echo "  C) Dolphin3 8B       ~4.7 GB  Uncensored      (8+ GB RAM)"
echo "  D) Dolphin-Mistral   ~4.1 GB  Uncensored fast (8+ GB RAM)"
echo ""

CHOICE=""
while [[ "$CHOICE" != "A" && "$CHOICE" != "B" && "$CHOICE" != "C" && "$CHOICE" != "D" ]]; do
    read -rp "  Enter A, B, C or D: " CHOICE
    CHOICE="${CHOICE^^}"
done

case "$CHOICE" in
    A)
        MODEL_NAME="llama3.1-8b-q4"
        MODEL_TAG="llama3.1:8b"
        MODEL_URL="https://huggingface.co/bartowski/Meta-Llama-3.1-8B-Instruct-GGUF/resolve/main/Meta-Llama-3.1-8B-Instruct-Q4_K_M.gguf"
        ;;
    B)
        MODEL_NAME="llama3.2-3b-q4"
        MODEL_TAG="llama3.2:3b"
        MODEL_URL="https://huggingface.co/bartowski/Llama-3.2-3B-Instruct-GGUF/resolve/main/Llama-3.2-3B-Instruct-Q4_K_M.gguf"
        ;;
    C)
        MODEL_NAME="dolphin3-8b-q4"
        MODEL_TAG="dolphin3:8b"
        MODEL_URL="https://huggingface.co/bartowski/Dolphin3.0-Llama3.1-8B-GGUF/resolve/main/Dolphin3.0-Llama3.1-8B-Q4_K_M.gguf"
        ;;
    D)
        MODEL_NAME="dolphin-mistral-7b-q4"
        MODEL_TAG="dolphin-mistral:7b"
        MODEL_URL="https://huggingface.co/TheBloke/dolphin-2.6-mistral-7B-GGUF/resolve/main/dolphin-2.6-mistral-7b.Q4_K_M.gguf"
        ;;
esac

GGUF_FILE="$MODELS_DIR/$MODEL_NAME.gguf"

if [[ -f "$GGUF_FILE" && $(stat -f%z "$GGUF_FILE" 2>/dev/null || stat -c%s "$GGUF_FILE") -gt 1000000 ]]; then
    skip "Model already downloaded."
else
    info "Downloading $MODEL_NAME — this may take 10-30 minutes..."
    download "$MODEL_URL" "$GGUF_FILE" "$MODEL_NAME"
    ok "Model downloaded."
fi
echo ""

# ════════════════════════════════════════════════════════════════════════
# STEP 3 - Register model
# ════════════════════════════════════════════════════════════════════════
echo " --- STEP 3: Register model ---"

MODELFILE="$MODELS_DIR/Modelfile"
printf 'FROM %s\nPARAMETER num_ctx 4096\nPARAMETER temperature 0.7\nPARAMETER top_p 0.9\n' \
    "$GGUF_FILE" > "$MODELFILE"

export OLLAMA_MODELS="$OLLAMA_DATA"
export OLLAMA_HOST="127.0.0.1:11434"

info "Starting Ollama server..."
"$OLLAMA_BIN" serve &>/dev/null &
OLLAMA_PID=$!
sleep 5

info "Creating model: $MODEL_TAG"
"$OLLAMA_BIN" create "$MODEL_TAG" -f "$MODELFILE" || true

kill $OLLAMA_PID 2>/dev/null || true
sleep 2

echo "$MODEL_TAG" > "$MODEL_TAG_FILE"
ok "Model registered: $MODEL_TAG"
echo ""

# ════════════════════════════════════════════════════════════════════════
# STEP 4 - AnythingLLM
# ════════════════════════════════════════════════════════════════════════
echo " --- STEP 4: AnythingLLM ---"

if [[ "$OS" == "Darwin" ]]; then
    ANYLLM_APP="$ANYLLM_DIR/AnythingLLM.app"
    if [[ -d "$ANYLLM_APP" ]]; then
        skip "AnythingLLM already installed."
    else
        download "https://cdn.anythingllm.com/latest/AnythingLLMDesktop.dmg" \
                 "$TMP_DIR/AnythingLLM.dmg" "AnythingLLM (Mac)"
        info "Mounting DMG..."
        MOUNT="$(hdiutil attach "$TMP_DIR/AnythingLLM.dmg" -nobrowse | grep Volumes | awk '{print $3}')"
        cp -R "$MOUNT/AnythingLLM.app" "$ANYLLM_DIR/"
        hdiutil detach "$MOUNT" -quiet
        ok "AnythingLLM installed."
    fi
elif [[ "$OS" == "Linux" ]]; then
    ANYLLM_APPIMAGE="$ANYLLM_DIR/AnythingLLM.AppImage"
    if [[ -f "$ANYLLM_APPIMAGE" ]]; then
        skip "AnythingLLM already installed."
    else
        download "https://cdn.anythingllm.com/latest/AnythingLLMDesktop.AppImage" \
                 "$ANYLLM_APPIMAGE" "AnythingLLM (Linux)"
        chmod +x "$ANYLLM_APPIMAGE"
        ok "AnythingLLM installed."
    fi
fi
echo ""

# ════════════════════════════════════════════════════════════════════════
# STEP 5 - Write config
# ════════════════════════════════════════════════════════════════════════
echo " --- STEP 5: Writing config ---"

printf 'LLM_PROVIDER=ollama\nOLLAMA_BASE_PATH=http://127.0.0.1:11434\nOLLAMA_MODEL_PREF=%s\nOLLAMA_MODEL_TOKEN_LIMIT=4096\nSTORAGE_DIR=%s\n' \
    "$MODEL_TAG" "$STORAGE_DIR" > "$ENV_FILE"

ok "Config written."
echo ""

# Cleanup
rm -rf "$TMP_DIR"
echo ""
echo " ================================================"
echo "  SETUP COMPLETE!"
echo "  Run: bash start.sh"
echo " ================================================"
echo ""
