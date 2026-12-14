param(
  [int]$Port = 47833,
  [string]$Key = ""
)

# Verifies the Basalt-style console lock flow:
#   - static pages under --path load WITHOUT a key (browser navigation cannot send Authorization)
#   - API routes still require the key (401 without / with wrong key, 200 with it)
# Server must run with --path pointing at tools/serve/web (and --metrics for /metrics data).

$base = "http://127.0.0.1:$Port"

function Probe($label, $path, $apiKey) {
  $headers = @{}
  if ($apiKey) { $headers["Authorization"] = "Bearer $apiKey" }
  try {
    $r = Invoke-WebRequest -Uri "$base$path" -Headers $headers -UseBasicParsing -TimeoutSec 5
    "{0,-34} {1}" -f $label, $r.StatusCode
  } catch {
    "{0,-34} {1}" -f $label, [int]$_.Exception.Response.StatusCode
  }
}

Probe "GET /console.html (no key)"  "/console.html" ""
Probe "GET /console.html (key)"     "/console.html" $Key
Probe "GET /props (no key)"         "/props"        ""
Probe "GET /props (wrong key)"      "/props"        "sk-wrong"
Probe "GET /props (key)"            "/props"        $Key
Probe "GET /v1/models (key)"        "/v1/models"    $Key

"expected: console.html 200/200 - props 401/401/200 - v1/models 200"
