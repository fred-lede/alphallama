@echo off
rem ============================================================
rem  run-qwen35-3050.cmd — run Qwen3.5-2B (Q4_K_M, 1.19GB)
rem  via locally built latest/ llama-server on an RTX 3050 Laptop
rem  (Ampere sm_86, 4GB VRAM), Windows 11.
rem
rem  usage:  run-qwen35-3050.cmd          (start existing exe)
rem          run-qwen35-3050.cmd build    (configure + build first)
rem  env overrides: MODEL, PORT, CTX, NGL, HOST, ALIAS
rem
rem  Verified 2026-12-20: full GPU offload (-ngl 99) fits in 4GB;
rem  ~99 tok/s generation, ~413 tok/s prompt. Reasoning model:
rem  give clients a generous max_tokens (it thinks before answering).
rem  CTX=49152 + q8_0 KV cache: ~2.4GB VRAM total — sized for
rem  agent clients (e.g. Cherry Studio Claude Code runtime, whose
rem  system prompt + tool defs alone are ~36K tokens).
rem
rem  Build notes (per docs/build-deploy.md):
rem  - Windows MUST build static (BUILD_SHARED_LIBS=OFF); a shared
rem    build links llama-server-impl.dll which is absent from the
rem    release dir -> 0xC0000135 at startup.
rem  - sm_86 = RTX 3050 (Ampere); CUDA 13.x still supports it.
rem  - Default (VS) generator puts the exe in bin\Release\.
rem ============================================================
setlocal

for %%i in ("%~dp0..") do set "REPO=%%~fi"
set "BUILD_DIR=%REPO%\latest\build"
set "EXE=%BUILD_DIR%\bin\Release\llama-server.exe"

rem --- defaults (override by defining the env var before running) ---
if not defined MODEL set "MODEL=D:\Ai\gguf_models\Qwen3.5\Qwen3.5-2B-Q4_K_M.gguf"
if not defined MMPROJ set "MMPROJ=D:\Ai\gguf_models\Qwen3.5\mmproj-F16.gguf"
if not defined PORT  set "PORT=47832"
if not defined CTX   set "CTX=65536"
if not defined NGL   set "NGL=99"
if not defined HOST  set "HOST=127.0.0.1"
if not defined ALIAS set "ALIAS=qwen35-2b"
rem console telemetry (per deploy-latest.cmd.example): enables /experts,
rem /hardware (NVML), /logs endpoints used by tools\serve\web\console.html
if not defined LLAMA_EXPERT_TELEMETRY set "LLAMA_EXPERT_TELEMETRY=1"

if /i "%~1"=="build" (
  echo [1/3] configuring + building llama-server ^(sm_86, static^) ...
  cmake -S "%REPO%\latest" -B "%BUILD_DIR%" -DGGML_CUDA=ON -DCMAKE_CUDA_ARCHITECTURES=86-real -DBUILD_SHARED_LIBS=OFF -DLLAMA_BUILD_TESTS=OFF -DLLAMA_BUILD_EXAMPLES=OFF -DGGML_BUILD_TESTS=OFF -DGGML_BUILD_EXAMPLES=OFF || goto :fail
  cmake --build "%BUILD_DIR%" --config Release --target llama-server || goto :fail
) else (
  echo [1/3] skip build
)

if not exist "%EXE%" (
  echo missing exe "%EXE%" - build it first: %~nx0 build
  goto :fail
)
if not exist "%MODEL%" (
  echo missing model "%MODEL%" - set MODEL=...
  goto :fail
)
if not exist "%MMPROJ%" (
  echo missing mmproj "%MMPROJ%" - vision input needs it; set MMPROJ=... to override
  goto :fail
)

echo [2/3] starting llama-server: %MODEL% on %HOST%:%PORT% ctx=%CTX% ...
rem --path mounts tools\serve\web (runtime console) at / , replacing the
rem embedded chat UI; --metrics enables /metrics for the console's gauges
start "llama-server-qwen35" "%EXE%" -m "%MODEL%" --mmproj "%MMPROJ%" -ngl %NGL% -c %CTX% -fa on --cache-type-k q8_0 --cache-type-v q8_0 --alias "%ALIAS%" --host %HOST% --port %PORT% --metrics --path "%REPO%\tools\serve\web"

echo [3/3] wait 15s, verify /health ...
ping -n 16 127.0.0.1 >nul
curl.exe -s -o nul -w "health: %%{http_code}\n" "http://127.0.0.1:%PORT%/health"
echo done. server logs are in the "llama-server-qwen35" window.
endlocal
exit /b 0

:fail
echo FAILED
endlocal
exit /b 1