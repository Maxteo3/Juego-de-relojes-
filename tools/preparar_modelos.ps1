# Prepara los modelos 3D de la carpeta "modelos_ia" para el juego.
#  1. Los descomprime y les baja los triángulos (tools/convertir_modelo.js, necesita Node).
#  2. Los copia a game/assets/models con el mismo nombre.
#  3. Godot los importa con texturas comprimidas de 2048 px (para que tu GPU vaya fluida).
# Uso (desde la carpeta "Juego de relojes"):  powershell -ExecutionPolicy Bypass -File tools\preparar_modelos.ps1
# Opcional: -Triangulos 30000  (por defecto 60000; muebles grandes o personas pueden necesitar menos)
param([int]$Triangulos = 60000)
$ErrorActionPreference = "Stop"
$raiz = Split-Path -Parent $PSScriptRoot
$origen = Join-Path $raiz "modelos_ia"
$destino = Join-Path $raiz "game\assets\models"
$godot = Join-Path $raiz "Godot_v4.8-stable_win64.exe"
New-Item -ItemType Directory -Force $destino | Out-Null

# Piezas sueltas de los relojes: son chicas, alcanzan 10.000 triángulos y texturas de 512 (biseles, 1024).
$piezas = '^reloj_(rotor|bisel|volante|barrilete|jaula)'
$modelos = Get-ChildItem $origen -Filter *.glb
if ($modelos.Count -eq 0) { Write-Host "No hay modelos en $origen"; exit }
foreach ($m in $modelos) {
	$salida = Join-Path $destino $m.Name
	if ((Test-Path $salida) -and (Get-Item $salida).LastWriteTime -gt $m.LastWriteTime) {
		Write-Host "Sin cambios: $($m.Name)"; continue
	}
	& node (Join-Path $PSScriptRoot "convertir_modelo.js") $m.FullName $salida $(if ($m.Name -match $piezas) { 10000 } else { $Triangulos })
	if ($LASTEXITCODE -ne 0) { Write-Host "No se pudo convertir $($m.Name)"; continue }
}

Write-Host "Importando en Godot..."
& $godot --headless --path (Join-Path $raiz "game") --import 2>&1 | Out-Null
# Texturas de los modelos: comprimidas en la GPU y como mucho de 2048 px.
$cambiadas = 0
foreach ($imp in Get-ChildItem $destino -Include *.webp.import, *.png.import, *.jpg.import -Recurse) {
	$t = Get-Content $imp.FullName -Raw
	$tam = if ($imp.Name -match '^reloj_bisel') { 1024 } elseif ($imp.Name -match $piezas) { 512 } else { 2048 }
	$n = $t -replace "compress/mode=\d+", "compress/mode=2" -replace "process/size_limit=0(?=\r?\n)", "process/size_limit=$tam" -replace "detect_3d/compress_to=\d+", "detect_3d/compress_to=0"
	if ($n -ne $t) { [IO.File]::WriteAllText($imp.FullName, $n); $cambiadas++ }
}
if ($cambiadas -gt 0) { & $godot --headless --path (Join-Path $raiz "game") --import 2>&1 | Out-Null }
Write-Host "Listo: $($modelos.Count) modelos en game\assets\models"
