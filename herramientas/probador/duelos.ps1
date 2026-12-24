# Compara cuanto tarda cada nave en hundir a otra en una rama y en su base, en un PC con Windows,
# y dice que duelos cambian y que naves quedan por encima de su equivalente.
# Lo usa el agente .claude/agents/balanceador.md.
#
#   powershell -NoProfile -ExecutionPolicy Bypass -File duelos.ps1 -Ref mi-rama
#   ... -Ref main -Casos vigilia:ascua:600,ascua:vigilia:600     (sin rama: solo como esta ahora)
#
# Usa herramientas/medir_duelos.gd sin ventana: no ocupa la pantalla y da igual que alguien use el PC.
# Guarda cada duelo en %TEMP%\abysmal_probador\duelos: repetir la misma orden sigue donde iba.
# Solo ASCII: Windows PowerShell 5.1 lee mal las tildes de un archivo sin BOM.
param(
	[Parameter(Mandatory = $true)][string]$Ref,
	[string]$Base = "",        # por defecto, el punto de main del que sale la rama
	[string]$Casos = "",       # tirador:blanco:metros,... (por defecto, los de medir_duelos.gd)
	[switch]$SinBlindaje,      # como en Couch General; de serie, con blindaje
	[string]$Clon = "C:\Users\maria\Godot\Abysmal",
	[string]$Godot = "",
	[int]$TopeTotal = 540
)
. (Join-Path $PSScriptRoot "comun.ps1")
[System.Threading.Thread]::CurrentThread.CurrentCulture = [System.Globalization.CultureInfo]::InvariantCulture
$LimiteCambio = 0.15   # un duelo cambia si su media se mueve mas que esto
$LimiteVentaja = 0.25  # una nave destaca si hunde a su rival en este tanto menos de tiempo que al reves

$sha = Resolver $Ref
if ($Base) { $shaBase = Resolver $Base } else { $shaBase = "$(& git -C $Clon merge-base origin/main $sha 2>$null)" }
if (-not $shaBase) { Parar "no encuentro la base de $Ref; indicala con -Base" }
$versiones = [ordered]@{ rama = $sha }
if ($shaBase -ne $sha) { $versiones["base"] = $shaBase }
Write-Output "Rama: $Ref ($($sha.Substring(0, 8)))$(if ($versiones.Contains('base')) { "  Base: $($shaBase.Substring(0, 8))" } else { '  (es la propia base: no hay con que comparar)' })"

$medidor = Join-Path (Split-Path $PSScriptRoot) "medir_duelos.gd"
if (-not (Test-Path $medidor)) { Parar "falta $medidor" }
$huella = (Get-FileHash $medidor).Hash.Substring(0, 6)
$dirDuelos = Join-Path $Raiz "duelos"
New-Item -ItemType Directory -Force $dirDuelos | Out-Null
$blindaje = $(if ($SinBlindaje) { "no" } else { "si" })
if ($Casos) { $lista = @(Lista $Casos) } else {
	$lista = @([regex]::Matches((Get-Content $medidor -Raw -Encoding UTF8), '\["(\w+)", "(\w+)", (\d+)\.0\]') | ForEach-Object { "$($_.Groups[1].Value):$($_.Groups[2].Value):$($_.Groups[3].Value)" })
}
if (-not $lista.Count) { Parar "no hay duelos que medir" }
foreach ($c in $lista) { if ($c -notmatch "^\w+:\w+:\d+$") { Parar "duelo mal escrito: '$c' (tirador:blanco:metros)" } }

# Caso -> campos de su linea DUELO, de lo ya guardado.
function Guardados([string]$archivo) {
	$res = @{}
	foreach ($l in @(Get-Content $archivo -ErrorAction SilentlyContinue)) {
		$p = $l.Split(";")
		if ($p[0] -eq "DUELO" -and $p[4] -eq $blindaje) { $res["$($p[1]):$($p[2]):$($p[3])"] = $p }
	}
	$res
}

# --- Medir ---
$datos = @{}
$pendiente = $false
foreach ($v in $versiones.Keys) {
	$archivo = Join-Path $dirDuelos "$($versiones[$v].Substring(0, 8))_$huella.txt"
	$datos[$v] = Guardados $archivo
	$faltan = @($lista | Where-Object { -not $datos[$v].ContainsKey($_) })
	if (-not $faltan.Count) { continue }
	Preparar $v $versiones[$v]
	$queda = Queda
	if ($queda -lt 60) { $pendiente = $true; continue }
	$r = Lanzar $v "duelos_$v.txt" "--headless --fixed-fps 60 -s `"$medidor`" -- --casos=$($faltan -join ',') --blindaje=$blindaje" ($queda - 15)
	$nuevas = @($r.Lineas | Where-Object { $_ -match "^DUELO;" })
	if ($nuevas.Count) { Add-Content $archivo $nuevas -Encoding ASCII }
	$datos[$v] = Guardados $archivo
	$quedan = @($lista | Where-Object { -not $datos[$v].ContainsKey($_) })
	Escribir-Errores $r $null
	if (-not $quedan.Count) { continue }
	if ($r.Tope -and $nuevas.Count) { $pendiente = $true; continue }
	Write-Output "VEREDICTO: NO MEDIDO, los duelos de la $v no acabaron: $(Estado $r) ($($r.Log))"
	$candado.Close(); exit 2
}

# --- Resumen ---
function Media($p) { if ($p -and $p[5] -ne "FALTA") { [double]$p[5] } }
function Texto($p) {
	if (-not $p) { return "sin medir" }
	if ($p[5] -eq "FALTA") { return "no existe" }
	"{0:0} s ({1:0} a {2:0}{3})" -f [double]$p[5], [double]$p[6], [double]$p[7], $(if ([int]$p[8]) { ", $($p[8]) de 8 sin hundir" })
}
$cambian = @(); $destacan = @()
Write-Output "Segundos en hundir al blanco, media de 8 duelos (de la mas corta a la mas larga), $(if ($SinBlindaje) { 'sin' } else { 'con' }) blindaje:"
foreach ($c in $lista) {
	$t, $b, $m = $c.Split(":")
	$ahora = $datos["rama"][$c]
	if (-not $versiones.Contains("base")) { Write-Output "  $t contra $b a $m m: $(Texto $ahora)"; continue }
	$antes = $datos["base"][$c]
	$nota = ""
	$x = Media $antes; $y = Media $ahora
	if ($x -and $y -and [Math]::Abs($y - $x) / $x -ge $LimiteCambio) {
		$nota = "  CAMBIA {0:+0;-0} %" -f (100 * ($y - $x) / $x)
		$cambian += "$t contra $b a $m m ({0:0} -> {1:0} s)" -f $x, $y
	}
	Write-Output "  $t contra $b a $m m: $(Texto $antes) -> $(Texto $ahora)$nota"
}
foreach ($c in $lista) {
	$t, $b, $m = $c.Split(":")
	if ($t -ge $b -or $lista -notcontains "${b}:${t}:$m") { continue }  # cada pareja, una vez
	$suyo = Media $datos["rama"][$c]; $otro = Media $datos["rama"]["${b}:${t}:$m"]
	if (-not $suyo -or -not $otro) { continue }
	$gana, $pierde = $(if ($suyo -le $otro) { $t, $b } else { $b, $t })
	$menos = 1 - [Math]::Min($suyo, $otro) / [Math]::Max($suyo, $otro)
	$linea = "{0} hunde a {1} en un {2:0} % menos de tiempo que al reves, a {3} m" -f $gana, $pierde, (100 * $menos), $m
	Write-Output "  PAREJA: $linea"
	if ($menos -ge $LimiteVentaja) { $destacan += $linea }
}
if ($pendiente) { Write-Output "PENDIENTE (no cabia en esta llamada): repite la misma orden y sigue donde iba." }
Write-Output "Datos: $dirDuelos ($([int]$reloj.Elapsed.TotalSeconds) s)"
$fin = @()
if ($cambian.Count) { $fin += "CAMBIA: " + ($cambian -join "; ") }
if ($destacan.Count) { $fin += "DESTACA: " + ($destacan -join "; ") }
if (-not $fin.Count) { $fin = @("SIN DIFERENCIAS por encima de los limites") }
Write-Output "VEREDICTO$(if ($pendiente) { ' PROVISIONAL' }): $($fin -join ' | ')"
$candado.Close()
exit $(if ($pendiente) { 3 } else { 0 })
