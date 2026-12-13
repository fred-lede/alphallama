# Runtime console (`console.html`)

A single-file, dependency-free live console for a running `alphallama-latest`
(`llama-server`) instance, laid out after the Basalt web console: hero row
(Decode / Prefill sparklines + Experts column), tabs **Requests / Slots /
Hardware / Logs**, and a footer ticker.

Data sources are the stock llama.cpp endpoints `/props`, `/slots`, `/metrics`
(Prometheus) and — with an engine patched for expert telemetry — `/experts`.
The Hardware pane is a real NVML snapshot (`/hardware`, dlopen'd so it degrades
to a note on hosts without the NVIDIA management library); the Logs pane shows
the server's own last 512 log lines (`/logs`, a ring captured through the
process log callback) above the client-side event stream; the Prefix cache pane
reads live slot cache counts plus the `llamacpp:prompt_tokens_cached_total`
counter. The Requests tab's recent-request table, per-request bars and totals
are accumulated client-side from `/slots` state transitions.

The Experts hero column is a real hex heat map: the engine counts expert
routing hits (`ggml_argsort_top_k` output in every MoE layer) and serves them
at `GET /experts`; the page colors one hex per expert by hits/s in the current
poll window (idle hexes = no hits since the last poll). Heat/Share buttons
switch between per-second hits and cumulative hit share, and the layer
selector groups the map by Inkling loop pass (prelude / pass 1-3 / coda).

Other console behavior: request list and served-request count persist in
localStorage across reloads; Totals/Best read the server's cumulative
/metrics counters; the warn bar turns into an alert strip when a GPU goes
over 85 C, over 95% VRAM, over 92% of its power limit, or its ECC counters
move between polls.

## Serve it

No build step. Mount the directory with the server's static-path option and
enable the two endpoints the page reads:

```sh
LLAMA_EXPERT_TELEMETRY=1 ./alphallama-latest \
  -m /path/to/model.gguf \
  -ngl 99 -c 8192 \
  --metrics --slots \
  --path /home/fred/ai/alphallama/tools/serve/web \
  --host 0.0.0.0 --port 8080
```

then open `http://<host>:<port>/console.html` (`/` redirects there).

Notes:

- `--path` (env `LLAMA_ARG_STATIC_PATH`) mounts the directory at the API prefix
  root and replaces the embedded chat UI; the console is same-origin with the
  API, so no CORS or API-key handling is needed for it.
- `/metrics` requires `--metrics`; `/slots` works by default
  (`LLAMA_ARG_ENDPOINT_SLOTS` is on). Without `--metrics` the hero falls back to
  per-slot token counts from `/slots` and the gauges show `–`.
- If the server runs behind `--api-prefix`, keep the page in the same tree; the
  page derives its base URL from its own directory, so it works as-is.
- Uptime is shown only when the server exposes a real epoch start time
  (`Process-Start-Time-Unix` header). Builds that report a monotonic clock
  instead show `–`.

## Endpoints used

| Endpoint | Used for |
| --- | --- |
| `GET /props` | model alias/path, slot count, ctx, build info, template |
| `GET /slots` | live slot state (id, task, prompt/decoded/remain, cache) |
| `GET /metrics` | `llamacpp:*` Prometheus counters/gauges + start-time header |
| `GET /experts` | expert routing hits (`LLAMA_EXPERT_TELEMETRY=1` required) for the hex map |
| `GET /hardware` | per-GPU NVML snapshot (util, memory, power, temp, SM clock) |
| `GET /logs` | ring of the server's last 512 log lines |

The page polls every 2 s while `live` is on and keeps the last data when paused.
## Combination support matrix

The console and telemetry degrade per host, they never assume one combo:

| Combo | /hardware | /experts | Console | Notes |
|---|---|---|---|---|
| Linux + datacenter GPU (P40, A100, …) | full, incl. ECC counts | works | works | ECC alerts armed |
| Windows + GeForce (5090, 4070 Ti Super, …) | full minus ECC (`ecc_supported:false`) | works | works | NVML via `nvml64.dll`; ECC row shows "n/a", ECC alert never fires |
| Linux/Windows, no NVIDIA mgmt lib | `enabled:false` | works | works | Hardware pane explains why |
| Single GPU | 1 card | works | works | `-ts 1.0,0.0` or omit split |
| Multi GPU, one model | all cards | works | works | Do NOT pipeline-split one model across mismatched cards (per-token split overhead + slowest card dominates); one model per card, second card for a second instance |

Arch-dependent kernel paths (measured in-tree): MMVQ for `mul_mat_id` needs CC ≥ Turing
(`get_mmvq_mmid_max_batch_turing_plus`, mmvq.cu:184) — Pascal CC 6.1 falls back to MMQ/MMF;
Blackwell (sm_120) uses native W4A4 FP4 (mmq.cu:116, `BLACKWELL_NATIVE_FP4`, ggml-cuda.cu:4803).
Build with the arch list of the actual cards, e.g. `-DCMAKE_CUDA_ARCHITECTURES="89;120"` for
5090 + 4070 Ti Super.
