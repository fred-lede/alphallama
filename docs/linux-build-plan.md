# AlphaLlama Linux Build Plan

Target: Ubuntu 24.04, 2× Tesla P40 (Pascal sm_61, 24GB each).
For the Linux-side agent. Windows build flow lives in `scripts/deploy-latest.cmd`.

## Environment

- Ubuntu 24.04 ships cmake 3.28 / gcc 13 — OK.
- Install CUDA toolkit matching the driver (apt `nvidia-cuda-toolkit` or NVIDIA repo).
- P40 = Pascal compute capability 6.1 → `CMAKE_CUDA_ARCHITECTURES=61-real`. Do NOT use 89.
- P40 has no tensor cores; FP16 math is slow. FP32 compute path is fine; keep
  `--cache-type-k q4_0 --cache-type-v q4_0` to save VRAM.
- 2×24GB = 48GB total; a 27B Q2 model may exceed one card → let llama.cpp split
  across both with `-ngl 99` (add `-sm row` or lower `-c` if OOM).

## Step 1 — Engine build (latest/)

```bash
cmake -S latest -B latest/build -G Ninja -DCMAKE_BUILD_TYPE=Release \
  -DBUILD_SHARED_LIBS=ON -DGGML_CUDA=ON -DCMAKE_CUDA_ARCHITECTURES=61-real \
  -DLLAMA_BUILD_TESTS=OFF -DLLAMA_BUILD_EXAMPLES=OFF \
  -DGGML_BUILD_TESTS=OFF -DGGML_BUILD_EXAMPLES=OFF \
  -DCMAKE_INSTALL_RPATH='$ORIGIN' -DCMAKE_BUILD_WITH_INSTALL_RPATH=ON
cmake --build latest/build -j --target llama-server
```

Linux uses `BUILD_SHARED_LIBS=ON` + RPATH `$ORIGIN` (Windows uses static OFF — do not copy the Windows flag).

## Step 2 — Product build (root, recommended)

```bash
cmake -S . -B build -G Ninja -DCMAKE_BUILD_TYPE=Release -DGGML_CUDA=ON \
  -DCMAKE_CUDA_ARCHITECTURES=61-real -DBUILD_SHARED_LIBS=ON \
  -DLLAMA_BUILD_TESTS=OFF -DLLAMA_CURL=OFF
cmake --build build -j --target alphallama-serve alphallama alphachat \
  llama-cli llama-quantize llama-bench alphallama-latest
```

## Step 3 — Deploy & start (dual GPU)

```bash
LLAMA_EXPERT_TELEMETRY=1 ./latest/build/bin/llama-server \
  -m <gguf> --mmproj <mmproj.gguf> -c 131072 \
  --cache-type-k q4_0 --cache-type-v q4_0 -ngl 99 -fa on \
  --host 0.0.0.0 --port 47833 --api-key <key>
```

## Step 4 — Verification checklist

- [ ] `nvidia-smi` shows weights loaded on both cards
- [ ] `/health` returns 200
- [ ] `/experts` returns `n_groups=6`, `layer_groups` length 390
- [ ] one chat completion responds normally
- [ ] console.html hex heat map renders, no layout jumps
- [ ] SHARED build: `ldd` shows no unresolved libs, RPATH `$ORIGIN` works

## Known pitfalls (learned on Windows)

- Windows requires `BUILD_SHARED_LIBS=OFF` (static); Linux the opposite (ON + RPATH).
- Missing `LLAMA_BUILD_TESTS/EXAMPLES` + `GGML_BUILD_TESTS/EXAMPLES` OFF flags makes
  configure fail because the vendored `latest/` tree lacks tests/examples dirs.
- `scripts/deploy-latest.cmd` is Windows-only; write an equivalent Linux script
  (stop / copy / start / verify) if needed.