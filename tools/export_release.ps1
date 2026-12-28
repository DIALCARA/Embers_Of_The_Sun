# Exporta el AAB firmado para subir a Google Play (preset "Android Play" -> build/embers-release.aab).
# La llave de subida y su contraseña NO están en el repositorio: se leen de
#   D:\Dialcara_keys\embers-upload.properties   (path, alias, password)
# y se pasan a Godot por variables de entorno, solo durante la exportación.
# Antes de cada subida a Play: subir version/code (y version/name) en export_presets.cfg (preset.1)
# y config/version en project.godot.
#   Uso:  powershell -File tools\export_release.ps1
param([string]$Keys = "D:\Dialcara_keys\embers-upload.properties")

$ErrorActionPreference = "Stop"
$project = Split-Path -Parent $PSScriptRoot
$godot = "$env:LOCALAPPDATA\Microsoft\WinGet\Packages\GodotEngine.GodotEngine_Microsoft.Winget.Source_8wekyb3d8bbwe\Godot_v4.7.2-stable_win64_console.exe"
if (-not (Test-Path $Keys)) { throw "No encuentro la llave: $Keys" }

$props = @{}
Get-Content $Keys | Where-Object { $_ -match "^\s*([a-z]+)=(.*)$" } | ForEach-Object { $props[$Matches[1]] = $Matches[2].Trim() }
$env:GODOT_ANDROID_KEYSTORE_RELEASE_PATH = $props.path
$env:GODOT_ANDROID_KEYSTORE_RELEASE_USER = $props.alias
$env:GODOT_ANDROID_KEYSTORE_RELEASE_PASSWORD = $props.password
if (-not $env:JAVA_HOME) {
    $jdk = Get-ChildItem "$env:LOCALAPPDATA\Programs\Java", "C:\Program Files\Eclipse Adoptium" -Directory -ErrorAction SilentlyContinue | Where-Object Name -like "jdk-17*" | Select-Object -First 1
    $env:JAVA_HOME = $jdk.FullName
}

$out = Join-Path $project "build\embers-release.aab"
if (Test-Path $out) { Remove-Item $out }
$log = Join-Path $project "build\export_release.log"
New-Item -ItemType Directory -Force (Join-Path $project "build") | Out-Null
# Godot headless se queda colgado tras "[ DONE ] export": se espera ese texto y se cierra.
$proc = Start-Process $godot -ArgumentList "--headless", "--path", "`"$project`"", "--export-release", "`"Android Play`"", "build/embers-release.aab" `
    -PassThru -NoNewWindow -RedirectStandardOutput $log -RedirectStandardError "$log.err"
$t = 0
while ($t -lt 900) {
    Start-Sleep 5; $t += 5
    if ((Get-Content $log -Raw -ErrorAction SilentlyContinue) -match "DONE.{0,12}export") { break }
    if ($proc.HasExited) { break }
}
if (-not $proc.HasExited) { $proc.Kill() }
Remove-Item Env:GODOT_ANDROID_KEYSTORE_RELEASE_PASSWORD

if (Test-Path $out) {
    "AAB listo: $out ($([math]::Round((Get-Item $out).Length / 1MB, 1)) MB)"
} else {
    Get-Content $log, "$log.err" | Select-String "ERROR|error" | Select-Object -First 15
    throw "No se generó el AAB (mira $log)"
}
