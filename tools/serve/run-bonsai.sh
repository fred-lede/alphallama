#!/usr/bin/env bash
# Run Ternary-Bonsai-2.5-27B (Q2_0-mtp) on a chosen GPU via alphallama-serve.
# Overrides (env): DEVICE, MODEL_DIR, PORT, API_KEY, BIN
set -euo pipefail

BIN="${BIN:-/home/fred/ai/alphallama/latest/build/bin/llama-server}"
# NOTE: alphallama-serve (tools/serve, "local" fused backend) crashes with
# "CUDA error: an illegal memory access" on qwen35+Q2_0 ternary at CC 6.1;
# llama-server (latest/) supports the arch/quant natively. Override BIN to switch.
# Empty = use all devices (llama.cpp auto-splits across them, per
# docs/linux-build-plan.md); set (e.g. CUDA0/CUDA1) to pin a single card.
DEVICE="${DEVICE:-}"
MODEL_DIR="${MODEL_DIR:-/home/fred/ai/gguf_models/Ternary-Bonsai-2.5}"
PORT="${PORT:-47833}"
CTX="${CTX:-131072}"
API_KEY="${API_KEY:-}"
export LLAMA_EXPERT_TELEMETRY="${LLAMA_EXPERT_TELEMETRY:-1}"
AUTH=()
[[ -n "$API_KEY" ]] && AUTH=(--api-key "$API_KEY")

WEBDIR="${WEBDIR:-/home/fred/ai/alphallama/tools/serve/web}"
MODEL="$MODEL_DIR/Ternary-Bonsai-2.5-27B-Q2_0-mtp.gguf"
MMPROJ="$MODEL_DIR/Ternary-Bonsai-2.5-27B-mmproj-Q8_0.gguf"
DEV=()
[[ -n "$DEVICE" ]] && DEV=(--device "$DEVICE")

for f in "$BIN" "$MODEL" "$MMPROJ"; do
  [[ -f "$f" ]] || { echo "run-bonsai: missing $f" >&2; exit 1; }
done

exec "$BIN" \
  ${DEV[@]+"${DEV[@]}"} \
  -m "$MODEL" \
  --mmproj "$MMPROJ" \
  -c "$CTX" \
  --cache-type-k q4_0 --cache-type-v q4_0 \
  -ngl 99 -fa on \
  --host 0.0.0.0 --port "$PORT" \
  --path "$WEBDIR" \
  ${AUTH[@]+"${AUTH[@]}"}