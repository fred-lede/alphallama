# AlphaLlama Build & Deploy (Windows + Linux)

Single source for compile/deploy flows. Engine = `latest/` (llama-server);
product targets = root CMake. Build tree lives in `latest/build` (git-ignored).

## Windows

Prereqs: CUDA toolkit, MSVC + Ninja/cmake. GPU arch example: `89-real` (4070 Ti SUPER).

```
cmake -S latest -B latest/build -DBUILD_SHARED_LIBS=OFF -DGGML_CUDA=ON ^
  -DCMAKE_CUDA_ARCHITECTURES=89-real -DLLAMA_BUILD_TESTS=OFF -DLLAMA_BUILD_EXAMPLES=OFF ^
  -DGGML_BUILD_TESTS=OFF -DGGML_BUILD_EXAMPLES=OFF
```

Deploy: `scripts\deploy-latest.cmd [build]` (git-ignored local copy of the tracked
`deploy-latest.cmd.example`; no API key — server runs unauthenticated).
Pitfall: Windows MUST build static (`BUILD_SHARED_LIBS=OFF`); a shared build links
`llama-server-impl.dll` which is absent from the release dir → 0xC0000135 at startup.

## Linux

Prereqs: Ubuntu 24.04, cmake ≥3.28, Ninja, CUDA toolkit. P40 = `61-real` (see
docs/linux-build-plan.md for 2× Tesla P40 specifics).

```
cmake -S latest -B latest/build -G Ninja -DCMAKE_BUILD_TYPE=Release \
  -DBUILD_SHARED_LIBS=ON -DGGML_CUDA=ON -DCMAKE_CUDA_ARCHITECTURES=61-real \
  -DLLAMA_BUILD_TESTS=OFF -DLLAMA_BUILD_EXAMPLES=OFF \
  -DGGML_BUILD_TESTS=OFF -DGGML_BUILD_EXAMPLES=OFF \
  -DCMAKE_INSTALL_RPATH='$ORIGIN' -DCMAKE_BUILD_WITH_INSTALL_RPATH=ON
```

Deploy: `scripts/deploy-latest.sh [build]` (wraps `tools/serve/run-bonsai.sh`;
no API key unless `API_KEY` env is set). Linux uses SHARED=ON + RPATH `$ORIGIN`
(the opposite of Windows — do not copy the Windows flag).

## Verify (both)

- `/health` → 200
- `/experts` → `n_groups=6`, `layer_groups` length 390
- one chat completion responds; console hex heat map renders