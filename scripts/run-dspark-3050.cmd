@echo off
rem ============================================================
rem  run-dspark-3050.cmd — run dspark-Inkling-2-Mini (Q8_0, 0.47GB)
rem  via locally built latest/ llama-server on an RTX 3050 Laptop
rem  (Ampere sm_86, 4GB VRAM), Windows 11.
rem
rem  usage:  run-dspark-3050.cmd          (start existing exe)
rem          run-dspark-3050.cmd build    (configure + build first)
rem  env overrides: MODEL, PORT, CTX, NGL, HOST, ALIAS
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
if not defined MODEL set "MODEL=D:\Ai\gguf_models\Inkling-2-Mini\dspark-Inkling-2-Mini-Q8_0.gguf"
if not defined PORT  set "PORT=47833"
if not defined CTX   set "CTX=32768"
if not defined NGL   set "NGL=99"
if not defined HOST  set "HOST=127.0.0.1"
if not defined ALIAS set "ALIAS=dspark-inkling"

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

echo [2/3] starting llama-server: %MODEL% on %HOST%:%PORT% ctx=%CTX% ...
start "llama-server-dspark" "%EXE%" -m "%MODEL%" -ngl %NGL% -c %CTX% -fa on --alias "%ALIAS%" --host %HOST% --port %PORT%

echo [3/3] wait 15s, verify /health ...
ping -n 16 127.0.0.1 >nul
curl.exe -s -o nul -w "health: %%{http_code}\n" "http://127.0.0.1:%PORT%/health"
echo done. server logs are in the "llama-server-dspark" window.
endlocal
exit /b 0

:fail
echo FAILED
endlocal
exit /b 1