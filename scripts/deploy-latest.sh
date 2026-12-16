#!/usr/bin/env bash
# deploy-latest.sh — build(optional) + start + verify (Linux).
# usage:  ./scripts/deploy-latest.sh          (start existing binary)
#         ./scripts/deploy-latest.sh build    (rebuild first)
# No API key by default (local/LAN). Set API_KEY to enable auth.
# Build flags per docs/linux-build-plan.md (SHARED=ON + RPATH $ORIGIN, sm_61 for P40).
set -euo pipefail

REPO="$(cd "$(dirname "$0")/.." && pwd)"
BUILD="$REPO/latest/build"
PORT="${PORT:-47833}"

if [[ "${1:-}" == "build" ]]; then
  echo "[1/3] building llama-server ..."
  cmake -S "$REPO/latest" -B "$BUILD" -G Ninja -DCMAKE_BUILD_TYPE=Release \
    -DBUILD_SHARED_LIBS=ON -DGGML_CUDA=ON \
    -DCMAKE_CUDA_ARCHITECTURES="${CUDA_ARCHS:-61-real}" \
    -DLLAMA_BUILD_TESTS=OFF -DLLAMA_BUILD_EXAMPLES=OFF \
    -DGGML_BUILD_TESTS=OFF -DGGML_BUILD_EXAMPLES=OFF \
    -DCMAKE_INSTALL_RPATH='$ORIGIN' -DCMAKE_BUILD_WITH_INSTALL_RPATH=ON
  cmake --build "$BUILD" -j --target llama-server
else
  echo "[1/3] skip build"
fi

echo "[2/3] starting server ..."
pkill -f 'bin/llama-server' 2>/dev/null || true
sleep 2
BIN="$BUILD/bin/llama-server" PORT="$PORT" \
  "$REPO/tools/serve/run-bonsai.sh" >/tmp/alphallama-latest.log 2>&1 &

echo "[3/3] wait 45s, warm up, verify /experts ..."
sleep 45
curl -s -X POST "http://127.0.0.1:$PORT/v1/chat/completions" \
  -H "Content-Type: application/json" \
  -d '{"messages":[{"role":"user","content":"hi"}],"max_tokens":8}' >/dev/null
curl -s "http://127.0.0.1:$PORT/experts"
echo
echo "done. log: /tmp/alphallama-latest.log"