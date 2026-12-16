@echo off
rem ============================================================
rem  deploy-latest.bat — build(optional) + deploy + start + verify
rem  usage:  deploy-latest.cmd          (deploy existing exe)
rem          deploy-latest.cmd build    (rebuild first)
rem  NOTE: build tree must be configured with -DBUILD_SHARED_LIBS=OFF
rem        (static libs); a shared build links llama-server-impl.dll which
rem        is absent from the release dir -> 0xC0000135 at startup.
rem ============================================================
setlocal
set BUILD_DIR=D:\Ai\my_opencode\alphallama\latest\build
set EXE=%BUILD_DIR%\bin\Release\llama-server.exe
set DST=D:\Ai\alphallama-v2\alphallama-latest.exe
set KEY=sk-strata-77c95bb73478cd15bec46ea27f67f32ca3093e2b037f071de5e93bae494758db

if /i "%~1"=="build" (
  echo [1/4] building llama-server ...
  cmake --build "%BUILD_DIR%" --config Release --target llama-server || goto :fail
) else (
  echo [1/4] skip build
)

echo [2/4] stop old server + copy exe ...
taskkill /F /IM alphallama-latest.exe >nul 2>&1
ping -n 4 127.0.0.1 >nul
copy /Y "%EXE%" "%DST%" >nul
if errorlevel 1 (
  ping -n 4 127.0.0.1 >nul
  copy /Y "%EXE%" "%DST%" >nul
  if errorlevel 1 (
    ping -n 4 127.0.0.1 >nul
    copy /Y "%EXE%" "%DST%" >nul || goto :fail
  )
)

echo [3/4] start server (LLAMA_EXPERT_TELEMETRY=1) ...
set LLAMA_EXPERT_TELEMETRY=1
start "" "%DST%" --device CUDA1 -m "D:\Ai\gguf_models\Ternary-Bonsai-2.5\Ternary-Bonsai-2.5-27B-Q2_0-mtp.gguf" --mmproj "D:\Ai\gguf_models\Ternary-Bonsai-2.5\Ternary-Bonsai-2.5-27B-mmproj-Q8_0.gguf" -c 131072 --cache-type-k q4_0 --cache-type-v q4_0 -ngl 99 -fa on --host 0.0.0.0 --port 47833 --api-key %KEY% --path D:\Ai\my_opencode\alphallama\tools\serve\web --metrics -np 1 --spec-type draft-mtp --spec-draft-n-min 0 --spec-draft-n-max 3 --spec-draft-p-min 0 >nul 2>&1

echo [4/4] wait 45s, warm up, verify /experts ...
ping -n 46 127.0.0.1 >nul
curl.exe -s -X POST http://127.0.0.1:47833/v1/chat/completions -H "Content-Type: application/json" -H "Authorization: Bearer %KEY%" -d "{\"messages\":[{\"role\":\"user\",\"content\":\"hi\"}],\"max_tokens\":8}" >nul
curl.exe -s http://127.0.0.1:47833/experts -H "Authorization: Bearer %KEY%"
echo.
echo done. open console with Ctrl+F5.
endlocal
exit /b 0

:fail
echo DEPLOY FAILED
endlocal
exit /b 1