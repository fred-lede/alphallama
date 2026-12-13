# Engine patches for the runtime console

These patches add the telemetry endpoints the console in `../web/` reads
(`/experts`, `/hardware`, `/logs`). They target **llama.cpp**, not this repo,
so they are kept out of the directory mounted by `--path` (anything under
`../web/` would be downloadable over HTTP).

## Contents

| Patch | Against | What it adds |
|---|---|---|
| `0001-server-runtime-console-telemetry-endpoints-experts-h.patch` | llama.cpp `2477ee0b6` | expert routing hits per MoE layer (`LLAMA_EXPERT_TELEMETRY=1`), public `llama_expert_telemetry_*` API, `GET /experts`; NVML `/hardware` snapshot (dlopen on POSIX, `nvml64.dll` on Windows) with driver version and `ecc_supported`; server log ring at `GET /logs`; the three routes added to the unauthenticated public path list |

## Applying

```sh
git clone https://github.com/ggml-org/llama.cpp && cd llama.cpp
git checkout 2477ee0b6
git am /path/to/alphallama/tools/serve/patches/0001-*.patch   # or: git apply -p1 < patch
cmake -B build -DGGML_CUDA=ON && cmake --build build -j --target llama llama-server
```

Run the server with `LLAMA_EXPERT_TELEMETRY=1` for `/experts` to report hits;
`/hardware` and `/logs` need no env. Build with the CUDA arch list of the
actual cards (e.g. `-DCMAKE_CUDA_ARCHITECTURES="89;120"` for 5090 + 4070 Ti
Super, `61` for Tesla P40).

The patch is verified applied and running on `2477ee0b6` with CUDA 12.0 /
sm_61 and on the Windows NVML symbol names (untested on a Windows host).
