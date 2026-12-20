#!/usr/bin/env bash
# run-lfm3-850m.sh — run LFM3-1.7B via the locally built latest/ llama-server on a GTX 850M
# (Maxwell sm_50, 4GB VRAM) with CUDA 12.8 toolchain (CUDA 13 dropped sm_50).
#
# Prereq: build first (see docs comment at bottom for the verified cmake cmd).
# Stop Atomic Chat first if you want the full 4GB (its daemon keeps ~3GB busy).
#
# usage:  ./scripts/run-lfm3-850m.sh
# env overrides: MODEL, PORT, CTX, NGL, API_KEY, CUDA_HOME
set -euo pipefail

REPO="$(cd "$(dirname "$0")/.." && pwd)"
BIN="${BIN:-$REPO/latest/build/bin/llama-server}"
CUDA_HOME="${CUDA_HOME:-$HOME/.local/cuda128}"
MODEL="${MODEL:-$HOME/.local/share/Atomic Chat/data/llamacpp/models/AtomicChat/LFM3-1.7B-AD-Q4_K_M/model.gguf}"
PORT="${PORT:-47832}"          # NOT 3310 (Atomic Chat), NOT 47833 (P40 convention)
CTX="${CTX:-262144}"           # model native ctx = 262144 (lfm3.context_length); KV is light (hybrid arch, 11/24 layers have KV)
NGL="${NGL:-99}"               # offload everything that fits
API_KEY="${API_KEY:-}"
# runtime console stack (same as the 3050 .cmd scripts): telemetry endpoints + metrics + static console UI
export LLAMA_EXPERT_TELEMETRY="${LLAMA_EXPERT_TELEMETRY:-1}"
CONSOLE="${CONSOLE:-$REPO/tools/serve/web}"

[[ -x "$BIN" ]]        || { echo "missing binary $BIN — build it first (see docs comment at bottom)" >&2; exit 1; }
[[ -f "$MODEL" ]]      || { echo "missing model $MODEL — set MODEL=..." >&2; exit 1; }
[[ -d "$CUDA_HOME" ]]  || { echo "missing CUDA 12.8 toolchain $CUDA_HOME" >&2; exit 1; }

export LD_LIBRARY_PATH="$CUDA_HOME/lib${LD_LIBRARY_PATH:+:$LD_LIBRARY_PATH}"

HOST="${HOST:-127.0.0.1}"      # set HOST=0.0.0.0 to expose on LAN (add API_KEY when doing so)
ALIAS="${ALIAS:-lfm3-1.7b}"    # short model ID for clients; set ALIAS= to use the raw path
EXTRA=()
[[ -n "$ALIAS" ]] && EXTRA=(--alias "$ALIAS")
AUTH=()
[[ -n "$API_KEY" ]] && AUTH=(--api-key "$API_KEY")
if [[ -d "$CONSOLE" ]]; then EXTRA+=(--metrics --path "$CONSOLE"); else echo "[warn] console dir missing ($CONSOLE) — built-in UI only, no monitoring" >&2; fi

# NOTE: no -fa on — Flash Attention is unsupported on sm_50 and gets
# auto-disabled ("Flash Attention over K/V rows not supported").
#
# Measured 2026-12-18 (850M, LFM3-1.7B Q4_K_M, ctx 262144 q4_0):
#   load ~2s · all layers offloaded · 2772 MiB VRAM at 256K ctx (16K = 1251 MiB)
#   decode 13-16 t/s · prefill 208-357 t/s on long prompts (16K prompt ≈ 77s;
#   small prompts show ~30-50 t/s due to per-call overhead)
#   model native ctx = 262144 (GGUF lfm3.context_length)

echo "[run] $BIN  $HOST:$PORT  ctx=$CTX  model=$MODEL"
exec "$BIN" \
  -m "$MODEL" \
  -ngl "$NGL" \
  -c "$CTX" \
  --cache-type-k q4_0 --cache-type-v q4_0 \
  --host "$HOST" --port "$PORT" \
  ${EXTRA[@]+"${EXTRA[@]}"} \
  ${AUTH[@]+"${AUTH[@]}"}

# Verified build (this machine, 2026-12-18):
#   micromamba env: ~/.local/cuda128 (cuda-toolkit 12.8.1 + conda-forge gcc 13.4)
#   cmake -S latest -B latest/build -G "Unix Makefiles" -DCMAKE_BUILD_TYPE=Release \
#     -DGGML_CUDA=ON -DCMAKE_CUDA_ARCHITECTURES=50 \
#     -DCMAKE_CUDA_COMPILER=$CUDA_HOME/bin/nvcc \
#     -DCMAKE_CUDA_HOST_COMPILER=$CUDA_HOME/bin/x86_64-conda-linux-gnu-g++ \
#     -DCUDAToolkit_ROOT=$CUDA_HOME -DBUILD_SHARED_LIBS=ON \
#     -DLLAMA_BUILD_TESTS=OFF -DLLAMA_BUILD_EXAMPLES=OFF \
#     -DGGML_BUILD_TESTS=OFF -DGGML_BUILD_EXAMPLES=OFF -DLLAMA_CURL=OFF
#   cmake --build latest/build -j --target llama-server
# (system gcc 16 breaks cudafe++; use the conda host compiler. Ninja not needed.)
