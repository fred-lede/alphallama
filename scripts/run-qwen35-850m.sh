#!/usr/bin/env bash
# run-qwen35-850m.sh — run Qwen3.5-2B (GGUF) on a GTX 850M (Maxwell sm_50, 4GB VRAM).
# Companion to run-lfm3-850m.sh (LFM3-1.7B). Same port 47832 by default —
# the two models do NOT fit on the card at once; stop one before starting the other.
#
# usage:  ./scripts/run-qwen35-850m.sh
# env overrides: MODEL, PORT, CTX, NGL, API_KEY, HOST, ALIAS, CUDA_HOME
set -euo pipefail

REPO="$(cd "$(dirname "$0")/.." && pwd)"
BIN="${BIN:-$REPO/latest/build/bin/llama-server}"
CUDA_HOME="${CUDA_HOME:-$HOME/.local/cuda128}"
MODEL="${MODEL:-/home/fred/ai/gguf_models/Qwen3.5/Qwen3.5-2B-Q4_K_M.gguf}"
HOST="${HOST:-127.0.0.1}"      # set HOST=0.0.0.0 to expose on LAN (add API_KEY when doing so)
PORT="${PORT:-47832}"          # same port as the LFM3 script — only one runs at a time
CTX="${CTX:-131072}"           # native max is 262144; 128K leaves VRAM headroom (256K + mmproj hit 3917/4038 MiB)
NGL="${NGL:-99}"
ALIAS="${ALIAS:-qwen35-2b}"
MMPROJ="${MMPROJ:-/home/fred/ai/gguf_models/Qwen3.5/mmproj-F16.gguf}"
API_KEY="${API_KEY:-}"
# runtime console stack (same as the 3050 .cmd scripts): telemetry endpoints + metrics + static console UI
export LLAMA_EXPERT_TELEMETRY="${LLAMA_EXPERT_TELEMETRY:-1}"
CONSOLE="${CONSOLE:-$REPO/tools/serve/web}"

[[ -x "$BIN" ]]        || { echo "missing binary $BIN — build it first" >&2; exit 1; }
[[ -f "$MODEL" ]]      || { echo "missing model $MODEL — set MODEL=..." >&2; exit 1; }
[[ -d "$CUDA_HOME" ]]  || { echo "missing CUDA 12.8 toolchain $CUDA_HOME" >&2; exit 1; }
[[ -f "$MMPROJ" ]]     || echo "[warn] mmproj missing ($MMPROJ) — starting text-only" >&2

export LD_LIBRARY_PATH="$CUDA_HOME/lib${LD_LIBRARY_PATH:+:$LD_LIBRARY_PATH}"

EXTRA=()
[[ -n "$ALIAS" ]] && EXTRA=(--alias "$ALIAS")
# Qwen3.5 small models think by default and can loop for thousands of tokens;
# reasoning budget 0 keeps answers direct. Remove if you want thinking mode.
EXTRA+=(--reasoning-budget 0)
# Qwen-VL grounding warning suggests >=1024 image tokens for accuracy
EXTRA+=(--image-min-tokens 1024)
if [[ -f "$MMPROJ" ]]; then EXTRA+=(--mmproj "$MMPROJ"); fi
AUTH=()
[[ -n "$API_KEY" ]] && AUTH=(--api-key "$API_KEY")
if [[ -d "$CONSOLE" ]]; then EXTRA+=(--metrics --path "$CONSOLE"); else echo "[warn] console dir missing ($CONSOLE) — built-in UI only, no monitoring" >&2; fi

echo "[run] $BIN  $HOST:$PORT  ctx=$CTX  model=$MODEL"
exec "$BIN" \
  -m "$MODEL" \
  -ngl "$NGL" \
  -c "$CTX" \
  --cache-type-k q4_0 --cache-type-v q4_0 \
  --host "$HOST" --port "$PORT" \
  ${EXTRA[@]+"${EXTRA[@]}"} \
  ${AUTH[@]+"${AUTH[@]}"}

# Model: unsloth/Qwen3.5-2B-GGUF · Qwen3.5-2B-Q4_K_M.gguf (1.19 GiB) — verified
# GGUF v3, arch qwen35, 24 blocks, GQA 8q/2kv heads, native ctx 262144.
# Build the server once with the CUDA 12.8 toolchain (see run-lfm3-850m.sh footer).
