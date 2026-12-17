param(
    [string]$Device = "edge",
    [switch]$NoFlutter,
    [switch]$Lan
)

# Levanta la demo completa de MediApp:
#   1. Gateway OTP local (simula la pasarela de SMS) en 127.0.0.1:8090
#   2. API FastAPI en 127.0.0.1:8000 con OTP_CANAL=SMS y backend webhook
#   3. App Flutter en el dispositivo indicado (por defecto Edge)
#
# El codigo OTP se lee en: %TEMP%\mediapp_otp_demo.log
# No se modifican archivos .env: las variables se pasan solo a estos procesos.
#
# -Lan: publica la API en la red local (0.0.0.0) para que un telefono con el
#       APK pueda conectarse. Windows puede pedir permiso de firewall la
#       primera vez; hay que permitir el acceso a python.exe.

$ErrorActionPreference = "Stop"
$root = Split-Path -Parent $MyInvocation.MyCommand.Path
$apiDir = (Resolve-Path (Join-Path $root "..\03_API")).Path
$python = Join-Path $apiDir ".venv\Scripts\python.exe"
$gatewayScript = Join-Path $apiDir "tools\otp_gateway_demo.py"

if (-not (Test-Path $python)) {
    throw "No se encontro el entorno virtual de la API: $python"
}
if (-not (Test-Path $gatewayScript)) {
    throw "No se encontro el gateway de demo: $gatewayScript"
}

$otpFile = Join-Path $env:TEMP "mediapp_otp_demo.log"
$gatewayOut = Join-Path $env:TEMP "mediapp_gateway.out.log"
$gatewayErr = Join-Path $env:TEMP "mediapp_gateway.err.log"
$apiOut = Join-Path $env:TEMP "mediapp_api.out.log"
$apiErr = Join-Path $env:TEMP "mediapp_api.err.log"

# Evita que una DATABASE_URL vieja del shell pise el .env de la API.
Remove-Item Env:DATABASE_URL -ErrorAction SilentlyContinue

# Con -Lan la API escucha en toda la red para que la use el APK del telefono.
$hostBind = if ($Lan) { "0.0.0.0" } else { "127.0.0.1" }
$ipLan = $null
if ($Lan) {
    $ipLan = Get-NetIPAddress -AddressFamily IPv4 -ErrorAction SilentlyContinue |
        Where-Object {
            $_.IPAddress -notlike "127.*" -and
            $_.IPAddress -notlike "169.254.*" -and
            $_.PrefixOrigin -ne "WellKnown"
        } |
        Select-Object -First 1 -ExpandProperty IPAddress
    if (-not $ipLan) {
        Write-Warning "No se detecto una IP de red local; el telefono no podra conectarse."
    }
}
$apiLocal = "http://127.0.0.1:8000"
$apiLan = if ($ipLan) { "http://${ipLan}:8000" } else { $apiLocal }

# Variables solo para los procesos hijos de esta demo.
$env:OTP_CANAL = "SMS"
$env:OTP_DEMO_CODE = "123456"
$env:NOTIFICATION_BACKEND = "webhook"
$env:NOTIFICATION_WEBHOOK_URL = "http://127.0.0.1:8090/webhook"
$env:PYTHONUNBUFFERED = "1"

function Wait-Health {
    param([string]$Url, [int]$Intentos = 40)
    for ($i = 0; $i -lt $Intentos; $i++) {
        Start-Sleep -Milliseconds 500
        try {
            $r = Invoke-WebRequest -UseBasicParsing -Uri $Url -TimeoutSec 2
            if ($r.StatusCode -eq 200) { return $true }
        } catch { }
    }
    return $false
}

Write-Host "== MediApp demo =="
Write-Host "API:      $apiLocal/docs"
if ($Lan) {
    Write-Host "API LAN:  $apiLan  (para el APK del telefono)"
}
Write-Host "Gateway:  http://127.0.0.1:8090/webhook"
Write-Host "OTP:      $otpFile"
Write-Host "OTP demo: 123456 (solo para esta demostracion local)"
Write-Host ""

$gateway = $null
$api = $null
try {
    $argumentosGateway = '"{0}" --port 8090 --log "{1}"' -f $gatewayScript, $otpFile
    $gateway = Start-Process -FilePath $python -ArgumentList $argumentosGateway `
        -WorkingDirectory $apiDir -WindowStyle Hidden -PassThru `
        -RedirectStandardOutput $gatewayOut -RedirectStandardError $gatewayErr

    if (-not (Wait-Health "http://127.0.0.1:8090/health")) {
        throw "El gateway OTP no respondio. Revisa $gatewayErr"
    }
    Write-Host "[OK] Gateway OTP listo."

    $api = Start-Process -FilePath $python `
        -ArgumentList "-m","uvicorn","main:app","--host",$hostBind,"--port","8000" `
        -WorkingDirectory $apiDir -WindowStyle Hidden -PassThru `
        -RedirectStandardOutput $apiOut -RedirectStandardError $apiErr

    if (-not (Wait-Health "http://127.0.0.1:8000/health")) {
        throw "La API no respondio. Revisa $apiErr"
    }
    Write-Host "[OK] API lista."

    if ($NoFlutter) {
        Write-Host ""
        Write-Host "Modo -NoFlutter: API y gateway activos. Ctrl+C para detener."
        while ($true) { Start-Sleep -Seconds 3600 }
    }

    $flutterComando = Get-Command flutter -ErrorAction SilentlyContinue
    if ($flutterComando) {
        $flutter = $flutterComando.Source
    } else {
        $flutter = "C:\Users\gabol\flutter\bin\flutter.bat"
    }
    if (-not (Test-Path $flutter)) {
        throw "No se encontro Flutter. Agrega flutter\bin al PATH o instala el SDK."
    }

    Write-Host "[OK] Abriendo la app en '$Device'..."
    Write-Host "     Codigo OTP: Get-Content `"$otpFile`" -Tail 3"
    Write-Host ""
    Push-Location $root
    try {
        $argumentosFlutter = @("run", "-d", $Device)
        if ($Lan) {
            $argumentosFlutter += "--dart-define=API_BASE_URL=$apiLan"
        }
        & $flutter @argumentosFlutter
    } finally {
        Pop-Location
    }
} finally {
    Write-Host ""
    Write-Host "Deteniendo procesos de la demo..."
    foreach ($proceso in @($api, $gateway)) {
        if ($null -ne $proceso -and -not $proceso.HasExited) {
            Stop-Process -Id $proceso.Id -Force -ErrorAction SilentlyContinue
        }
    }
    Write-Host "Listo."
}
