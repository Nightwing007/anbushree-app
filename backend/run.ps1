$ErrorActionPreference = "Stop"

Set-Location $PSScriptRoot

if (-not (Test-Path ".venv")) {
    py -m venv .venv
}

& .\.venv\Scripts\python.exe -m pip install --upgrade pip
& .\.venv\Scripts\python.exe -m pip install -r requirements.txt

if (-not (Test-Path ".env")) {
    Copy-Item .env.example .env
}

Write-Host "Backend starting on http://0.0.0.0:8000"

$lanIps = Get-NetIPAddress -AddressFamily IPv4 -ErrorAction SilentlyContinue |
    Where-Object {
        $_.IPAddress -notlike "127.*" -and
        $_.IPAddress -notlike "169.254.*" -and
        $_.IPAddress -notlike "0.*"
    } |
    Select-Object -ExpandProperty IPAddress -Unique

if ($lanIps) {
    Write-Host "Use one of these URLs from phones on the same Wi-Fi:" -ForegroundColor Cyan
    foreach ($ip in $lanIps) {
        Write-Host "  http://$ip:8000"
    }
}

Write-Host "App health check URL: http://127.0.0.1:8000/api/ping"
& .\.venv\Scripts\python.exe -m uvicorn app.main:app --host 0.0.0.0 --port 8000 --reload
