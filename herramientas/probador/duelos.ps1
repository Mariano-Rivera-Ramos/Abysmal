# Duelos uno contra uno de todas las naves de fabrica entre si, de frente y de lado, en un PC con
# Windows. Deja un dashboard (duelos.html) donde se elige una nave y se ve cuanto tarda en hundir a
# cada otra y cuanto tardan en hundirla. No juzga: que una nave gane a otra puede ser su papel.
#
#   powershell -NoProfile -ExecutionPolicy Bypass -File duelos.ps1 -Ref main
#   ... -Ref mi-rama -Comparar                    (tambien mide el punto de main del que sale la rama)
#   ... -Ref main -Distancias 300,600,900 -Naves vigilia,ascua
#
# Usa herramientas/medir_duelos.gd sin ventana: no ocupa la pantalla y da igual que alguien use el PC.
# Guarda cada duelo en %TEMP%\abysmal_probador\duelos: repetir la misma orden sigue donde iba.
# Solo ASCII: Windows PowerShell 5.1 lee mal las tildes de un archivo sin BOM.
param(
	[Parameter(Mandatory = $true)][string]$Ref,
	[switch]$Comparar,
	[string]$Base = "",        # con -Comparar; por defecto, el punto de main del que sale la rama
	[string]$Distancias = "600",
	[string]$Naves = "",       # por defecto, todos los diseno_*.tres de datos/cascos/<faccion>
	[switch]$SinBlindaje,      # como en Couch General; de serie, con blindaje
	[string]$Clon = "C:\Users\maria\Godot\Abysmal",
	[string]$Godot = "",
	[int]$TopeTotal = 540
)
. (Join-Path $PSScriptRoot "comun.ps1")

$medidor = Join-Path (Split-Path $PSScriptRoot) "medir_duelos.gd"
$plantilla = Join-Path $PSScriptRoot "duelos.html"
foreach ($f in $medidor, $plantilla) { if (-not (Test-Path $f)) { Parar "falta $f" } }
if ($Distancias -notmatch "^\d+(,\d+)*$" -or $Naves -notmatch "^(\w+(,\w+)*)?$") { Parar "-Distancias y -Naves van separadas por comas y sin espacios" }

$sha = Resolver $Ref
$versiones = [ordered]@{ rama = @{ Nombre = $Ref; Sha = $sha } }
if ($Comparar -or $Base) {
	if ($Base) { $shaBase = Resolver $Base } else { $shaBase = "$(& git -C $Clon merge-base origin/main $sha 2>$null)" }
	if (-not $shaBase) { Parar "no encuentro la base de $Ref; indicala con -Base" }
	if ($shaBase -ne $sha) { $versiones["base"] = @{ Nombre = $(if ($Base) { $Base } else { "main" }); Sha = $shaBase } }
}

$dirDuelos = Join-Path $Raiz "duelos"
New-Item -ItemType Directory -Force $dirDuelos | Out-Null
$huella = (Get-FileHash $medidor).Hash.Substring(0, 6)
$blindaje = $(if ($SinBlindaje) { "no" } else { "si" })
$opciones = "--distancias=$Distancias --blindaje=$blindaje$(if ($Naves) { " --naves=$Naves" })"
$utf8 = New-Object System.Text.UTF8Encoding($false)
function Leer([string]$archivo) { if (Test-Path $archivo) { [System.IO.File]::ReadAllLines($archivo, $utf8) } }

# --- Medir ---
$pendiente = $false
foreach ($v in $versiones.Keys) {
	$archivo = Join-Path $dirDuelos "$($versiones[$v].Sha.Substring(0, 8))_${huella}_$blindaje.txt"
	$versiones[$v].Archivo = $archivo
	if (@(Leer $archivo) -contains "FIN $opciones") { continue }
	# Importar puede tardar minutos: si no queda sitio, se deja para la llamada siguiente.
	if ((Queda) -lt 180) { $pendiente = $true; continue }
	Preparar $v $versiones[$v].Sha
	$queda = Queda
	if ($queda -lt 60) { $pendiente = $true; continue }
	$r = Lanzar $v "duelos_$v.txt" "--headless --fixed-fps 60 -s `"$medidor`" -- $opciones `"--hechos=$archivo`"" ($queda - 15)
	if ((Errores $r.Lineas).Graves.Count) {
		Write-Output "Errores en la ${v}:"
		Escribir-Errores $r $null
		Write-Output "NO MEDIDO: con errores del juego los duelos no valen y no se guardan ($($r.Log))"
		$candado.Close(); exit 2
	}
	# Al cortar por tiempo, la ultima linea puede quedar a medias.
	$nuevas = @($r.Lineas | Where-Object { $_ -match '^\{"' -and $_ -match '\}$' })
	$fin = $r.Lineas -contains "FIN"
	if ($fin) { $nuevas += "FIN $opciones" }
	if ($nuevas.Count) { [System.IO.File]::AppendAllLines($archivo, [string[]]$nuevas, $utf8) }
	if ($fin) { continue }
	# Sin ningun duelo nuevo en una llamada casi entera, repetir no serviria.
	$avanza = @($nuevas | Where-Object { $_ -match '"tipo":"duelo"' }).Count
	if ($r.Tope -and ($avanza -or $queda -lt $TopeTotal * 0.75)) { $pendiente = $true; continue }
	Write-Output "NO MEDIDO, los duelos de la $v no acabaron: $(Estado $r) ($($r.Log))"
	$candado.Close(); exit 2
}

# --- Dashboard ---
$partes = foreach ($v in $versiones.Values) {
	$lineas = @(Leer $v.Archivo | Where-Object { $_.StartsWith("{") } | Select-Object -Unique)
	'{{"nombre":"{0}","sha":"{1}","lineas":[{2}]}}' -f $v.Nombre, $v.Sha.Substring(0, 8), ($lineas -join ",`n")
}
$json = '{{"fecha":"{0}","blindaje":{1},"versiones":[{2}]}}' -f (Get-Date -Format "dd/MM/yyyy"), $(if ($SinBlindaje) { "false" } else { "true" }), ($partes -join ",`n")
$panel = Join-Path $dirDuelos "duelos.html"
[System.IO.File]::WriteAllText($panel, [System.IO.File]::ReadAllText($plantilla, $utf8).Replace("__DATOS__", $json.Replace("<", "\u003c")), $utf8)
$total = @(Leer $versiones["rama"].Archivo | Where-Object { $_ -match '"tipo":"duelo"' }).Count
Write-Output "Rama: $Ref ($($sha.Substring(0, 8))), $total combinaciones medidas ($([int]$reloj.Elapsed.TotalSeconds) s)"
Write-Output "Dashboard: $panel"
Write-Output $(if ($pendiente) { "PENDIENTE (no cabia en esta llamada): repite la misma orden y sigue donde iba." } else { "MEDIDO" })
$candado.Close()
exit $(if ($pendiente) { 3 } else { 0 })
