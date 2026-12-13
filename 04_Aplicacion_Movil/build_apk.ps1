param(
    # URL de la API que quedara compilada en el APK.
    # Por defecto usa la IP de red local del PC (puerto 8000).
    [string]$ApiUrl = "",
    [switch]$Debug
)

# Compila el APK de MediApp.
#
# Ejemplos:
#   .\build_apk.ps1
#   .\build_apk.ps1 -ApiUrl http://192.168.1.50:8000
#   .\build_apk.ps1 -Debug
#
# Requiere: Flutter, JDK 17 y Android SDK (ver README.md, seccion APK).

$ErrorActionPreference = "Stop"
$root = Split-Path -Parent $MyInvocation.MyCommand.Path

# Rutas de la instalacion local del SDK (fuera de OneDrive).
$jdk = "C:\Users\gabol\Android\jdk17"
$sdk = "C:\Users\gabol\Android\sdk"

if (-not (Test-Path (Join-Path $jdk "bin\java.exe"))) {
    throw "No se encontro el JDK 17 en $jdk. Ver README.md, seccion APK."
}
if (-not (Test-Path (Join-Path $sdk "platform-tools"))) {
    throw "No se encontro el Android SDK en $sdk. Ver README.md, seccion APK."
}

$env:JAVA_HOME = $jdk
$env:ANDROID_HOME = $sdk
$env:ANDROID_SDK_ROOT = $sdk
$env:PATH = "$jdk\bin;$sdk\platform-tools;$env:PATH"

if (-not $ApiUrl) {
    $ip = Get-NetIPAddress -AddressFamily IPv4 -ErrorAction SilentlyContinue |
        Where-Object {
            $_.IPAddress -notlike "127.*" -and
            $_.IPAddress -notlike "169.254.*" -and
            $_.PrefixOrigin -ne "WellKnown"
        } |
        Select-Object -First 1 -ExpandProperty IPAddress
    if (-not $ip) {
        throw "No se detecto IP local. Usa -ApiUrl http://<host>:8000"
    }
    $ApiUrl = "http://${ip}:8000"
}

$flutter = Get-Command flutter -ErrorAction SilentlyContinue
if ($flutter) {
    $flutterExe = $flutter.Source
} else {
    $flutterExe = "C:\Users\gabol\flutter\bin\flutter.bat"
}
if (-not (Test-Path $flutterExe)) {
    throw "No se encontro Flutter. Agrega flutter\bin al PATH."
}

Write-Host "== Compilando APK de MediApp =="
Write-Host "API compilada: $ApiUrl"

$modo = if ($Debug) { "debug" } else { "release" }
Push-Location $root
try {
    & $flutterExe build apk "--$modo" "--dart-define=API_BASE_URL=$ApiUrl"
} finally {
    Pop-Location
}

$apk = Join-Path $root "build\app\outputs\flutter-apk\app-$modo.apk"
if (-not (Test-Path $apk)) {
    throw "La compilacion no genero el APK esperado: $apk"
}

$dist = Join-Path $root "dist"
New-Item -ItemType Directory -Force -Path $dist | Out-Null
$version = (Select-String -Path (Join-Path $root "pubspec.yaml") -Pattern "^version:\s*(.+)$").Matches[0].Groups[1].Value.Split("+")[0]
$destino = Join-Path $dist "MediaApp-$version-$modo.apk"
Copy-Item $apk $destino -Force

Write-Host ""
Write-Host "[OK] APK: $destino"
Write-Host "     Tamano: $([math]::Round((Get-Item $destino).Length/1MB,1)) MB"
Write-Host ""
Write-Host "Instalar en un telefono conectado por USB:"
Write-Host "  adb install -r `"$destino`""
Write-Host ""
Write-Host "Recordatorio: el telefono debe estar en la misma red que la API"
Write-Host "y el PC debe exponerla con: .\run_demo.ps1 -Lan -NoFlutter"
