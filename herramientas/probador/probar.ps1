# Pasa las pruebas, abre escenas y saca capturas de una rama en un PC con Windows,
# y resume el resultado en pocas lineas. Lo usa el agente .claude/agents/probador.md.
#
#   powershell -NoProfile -ExecutionPolicy Bypass -File probar.ps1 -Ref mi-rama -Pruebas -Cargar todas
#   ... -Ref mi-rama -Base origin/main -Capturas prueba_niebla,prueba_ataque_arca
#   ... -Ref mi-rama -Todas             (la bateria entera; -Pruebas pasa solo las del cambio, segun plan.ps1)
#   ... -Ref mi-rama -Solo movimiento,ping
#   ... -Ref mi-rama -Capturas prueba_ataque_arca -Argumentos solo-hundimiento   (sin guiones)
#
# Trabaja en %TEMP%\abysmal_probador, en copias de trabajo propias que reutiliza para no
# importar todo cada vez. Del clon de Mariano solo usa git fetch y git worktree.
# Ninguna llamada pasa de unos 9 minutos: lo que no cabe sale en "PENDIENTE" con la orden para seguir.
# Solo ASCII: Windows PowerShell 5.1 lee mal las tildes de un archivo sin BOM.
param(
	[Parameter(Mandatory = $true)][string]$Ref,
	[string]$Base = "",
	[switch]$Pruebas,
	[switch]$Todas,
	[string]$Solo = "",
	[string]$Cargar = "",
	[string]$Capturas = "",
	[string]$Argumentos = "",
	[string]$Clon = "C:\Users\maria\Godot\Abysmal",
	[string]$Godot = "",
	[int]$TopeTotal = 540
)
. (Join-Path $PSScriptRoot "comun.ps1")
. (Join-Path $PSScriptRoot "plan.ps1")
$TopePruebas = 180
$TopeCarga = 60
$TopeCapturas = 360
$pendCargar = @()
$pendCapturas = @()
$pendPruebas = $false

# Junta las capturas en una sola imagen: mirar una hoja gasta mucho menos que mirarlas sueltas.
function Hoja([string]$escena) {
	Add-Type -AssemblyName System.Drawing
	$dirRama = Join-Path $Salida "capturas\rama\$escena"
	$fotos = @(Get-ChildItem $dirRama -Recurse -File -ErrorAction SilentlyContinue | Where-Object { $_.Extension -match "^\.(png|jpg)$" } | Sort-Object FullName)
	if (-not $fotos.Count) { return 0 }
	$celdas = @()
	foreach ($f in ($fotos | Select-Object -First 24)) {
		if ($Base) { $celdas += , @("BASE  $($f.BaseName)", $f.FullName.Replace("\capturas\rama\", "\capturas\base\")) }
		$celdas += , @("$(if ($Base) { 'RAMA  ' })$($f.BaseName)", $f.FullName)
	}
	$col = $(if ($Base) { 2 } else { [Math]::Min(3, $celdas.Count) })
	$an = 640; $al = 360; $pie = 22
	$filas = [int][Math]::Ceiling($celdas.Count / $col)
	$hoja = New-Object System.Drawing.Bitmap ($an * $col), (($al + $pie) * $filas)
	$g = [System.Drawing.Graphics]::FromImage($hoja)
	$g.InterpolationMode = "HighQualityBicubic"
	$letra = New-Object System.Drawing.Font "Consolas", 11
	for ($i = 0; $i -lt $celdas.Count; $i++) {
		$x = ($i % $col) * $an; $y = [int][Math]::Floor($i / $col) * ($al + $pie)
		$g.DrawString($celdas[$i][0], $letra, [System.Drawing.Brushes]::White, $x + 4, $y + 2)
		if (Test-Path $celdas[$i][1]) {
			$img = [System.Drawing.Image]::FromFile($celdas[$i][1])
			$k = [Math]::Min($an / $img.Width, $al / $img.Height)
			$g.DrawImage($img, $x, $y + $pie, [int]($img.Width * $k), [int]($img.Height * $k))
			$img.Dispose()
		} else { $g.DrawString("(no esta en la base)", $letra, [System.Drawing.Brushes]::Orange, $x + 4, $y + 60) }
	}
	$hoja.Save((Join-Path $Salida "hoja_$escena.jpg"), [System.Drawing.Imaging.ImageFormat]::Jpeg)
	$g.Dispose(); $hoja.Dispose()
	$fotos.Count
}

$sha = Resolver $Ref
if ($Base) { $shaBase = Resolver $Base }
$extra = (Lista $Argumentos | ForEach-Object { "--" + $_.TrimStart("-") }) -join " "
if ($Todas -or $Solo) { $Pruebas = $true }
if (-not ($Pruebas -or $Cargar -or $Capturas)) { $Pruebas = $true }

Write-Output "Rama: $Ref ($($sha.Substring(0, 8)))$(if ($Base) { "  Base: $Base ($($shaBase.Substring(0, 8)))" })"
Preparar "rama" $sha
if ($Base) { Preparar "base" $shaBase }

# --- Pruebas ---
$elegidas = Lista $Solo
if ($Pruebas -and -not $Todas -and -not $elegidas.Count) {
	$e = Elegir-Pruebas $(if ($Base) { "$(& git -C $Clon merge-base $shaBase $sha)" } else { Base-De $sha }) $sha
	if ($e.Todas) { Write-Output "Pruebas elegidas: todas ($($e.Motivo))" }
	elseif (-not $e.Pruebas.Count) { Write-Output "Pruebas: NINGUNA HACE FALTA, el cambio no toca nada que prueben"; $Pruebas = $false }
	else {
		$elegidas = $e.Pruebas
		Write-Output "Pruebas elegidas ($($elegidas.Count) de $($elegidas.Count + $e.Fuera.Count)): $($elegidas -join ', ')"
	}
}
if ($Pruebas) {
	if ((Queda) -lt $TopePruebas * $(if ($Base) { 2 } else { 1 })) { $pendPruebas = $true } else {
		# Con --fixed-fps no espera en tiempo real: cada fotograma vale 1/60 s y va seguido del siguiente.
		$orden = "--headless --fixed-fps 60 -s res://pruebas/ejecutar_pruebas.gd$(if ($elegidas.Count) { " -- --solo=" + ($elegidas -join ",") })"
		$rb = $(if ($Base) { Lanzar "base" "pruebas_base.txt" $orden $TopePruebas })
		$r = Lanzar "rama" "pruebas_rama.txt" $orden $TopePruebas
		$total = $r.Lineas | Where-Object { $_ -match "\d+ de \d+ comprobaciones pasaron" } | Select-Object -Last 1
		if (-not $total) { $script:rojo = $true; $total = "NO LLEGO AL FINAL" }
		# Godot 4.7.2 a veces revienta al cerrarse (0xC0000005) con las pruebas ya acabadas: se avisa, pero su resultado vale.
		$malCierre = $r.Codigo -eq -1073741819 -and "$total" -match "(\d+) de (\d+)" -and $Matches[1] -eq $Matches[2]
		if ($malCierre) { $r.Codigo = 0 }
		Write-Output "Pruebas: $("$total".Trim()) $(Estado $r)"
		if ($malCierre) { Write-Output "    aviso: Godot revento al cerrarse, despues de pasar todas las pruebas" }
		if ($rb) { Write-Output "  En la base: $("$($rb.Lineas | Where-Object { $_ -match 'comprobaciones pasaron' } | Select-Object -Last 1)".Trim())" }
		$fallosBase = $(if ($rb) { @($rb.Lineas | Where-Object { $_ -match "^\s*FALLA " } | ForEach-Object { $_.Trim() }) } else { @() })
		$seccion = ""
		$detalle = $false
		foreach ($l in $r.Lineas) {
			# Debajo de cada fallo van su linea y, si se sabe, donde buscar la causa.
			if ($detalle -and $l -match "^\s{8}\S") { Write-Output "        $($l.Trim())"; continue }
			$detalle = $l -match "^\s*FALLA "
			if ($l -match "^\S" -and $l -notmatch "ERROR|WARNING") { $seccion = $l.Trim() }
			if ($l -match "^\s*FALLA ") { Write-Output "    $($l.Trim()) [$seccion]$(if ($fallosBase -contains $l.Trim()) { ' (ya en la base)' })" }
		}
		Escribir-Errores $r $rb
	}
}

# --- Escenas que cargan ---
$escenas = $(if ($Cargar -eq "todas") { @(Get-ChildItem (Join-Path $Raiz "rama\escenas") -Filter *.tscn | ForEach-Object { $_.BaseName }) } else { Lista $Cargar })
foreach ($e in $escenas) {
	if (-not (Test-Path (Join-Path $Raiz "rama\escenas\$e.tscn"))) { Write-Output "Carga ${e}: NO EXISTE escenas/$e.tscn"; $script:rojo = $true; continue }
	if ((Queda) -lt $TopeCarga) { $pendCargar += $e; continue }
	$r = Lanzar "rama" "carga_$e.txt" "res://escenas/$e.tscn --quit-after 600" $TopeCarga
	Write-Output "Carga ${e}: $(Estado $r)"
	Escribir-Errores $r $null
}

# --- Capturas ---
foreach ($e in (Lista $Capturas)) {
	$copias = $(if ($Base) { @("base", "rama") } else { @("rama") })
	if ($e -ne "astillero" -and -not (Test-Path (Join-Path $Raiz "rama\escenas\$e.tscn"))) { Write-Output "Capturas ${e}: NO EXISTE escenas/$e.tscn"; $script:rojo = $true; continue }
	# Siempre se intenta al menos una; si no cabe entera, corta el tope de cada proceso.
	if ((Queda) -lt [Math]::Min($TopeCapturas * $copias.Count, $TopeTotal - 60)) { $pendCapturas += $e; continue }
	$res = @{}
	foreach ($c in $copias) {
		$dir = Join-Path $Salida "capturas\$c\$e"
		New-Item -ItemType Directory -Force $dir | Out-Null
		$orden = $(if ($e -eq "astillero") { "-s res://herramientas/capturas_astillero.gd -- `"$dir`"" } else { "res://escenas/$e.tscn -- `"--capturas=$dir`" $extra" })
		$tope = $(if ($Base) { [Math]::Min($TopeCapturas, [int]((Queda) / $(if ($c -eq "base") { 2 } else { 1 }))) } else { $TopeCapturas })
		$res[$c] = Lanzar $c "capturas_${c}_$e.txt" $orden $tope
	}
	$n = Hoja $e
	if (-not $n) { $script:rojo = $true }
	Write-Output "Capturas ${e}: $(Estado $res['rama']), $n imagenes$(if ($n -gt 24) { ' (la hoja lleva las 24 primeras)' })"
	if ($Base -and $res['base'].Tope) { Write-Output "    la base tambien paso el tope de tiempo" }
	if ($n) { Write-Output "    hoja: $(Join-Path $Salida "hoja_$e.jpg")" }
	Escribir-Errores $res['rama'] $res['base']
}

# --- Cierre ---
$pend = ""
if ($pendPruebas) { $pend += $(if ($Todas) { " -Todas" } elseif ($Solo) { " -Solo $Solo" } else { " -Pruebas" }) }
if ($pendCargar) { $pend += " -Cargar " + ($pendCargar -join ",") }
if ($pendCapturas) { $pend += " -Capturas " + ($pendCapturas -join ",") }
if ($pend) { Write-Output "PENDIENTE (no cabia en esta llamada). Repite la orden con: -Ref $Ref$(if ($Base) { " -Base $Base" })$pend$(if ($Argumentos) { " -Argumentos $Argumentos" })" }
Write-Output "Resultados: $Salida ($([int]$reloj.Elapsed.TotalSeconds) s)"
if ($script:rojo) { Write-Output "ARREGLAR LA RAIZ: explica por que falla antes de tocar nada. No vale aflojar la prueba, alargar la espera ni recortar lo que falla." }
Write-Output "VEREDICTO: $(if ($script:rojo) { 'ROJO' } elseif ($pend) { 'VERDE HASTA AHORA, falta lo pendiente' } else { 'VERDE' })"
# Solo se guardan los ultimos 8 resultados.
Get-ChildItem (Join-Path $Raiz "resultados") -Directory | Sort-Object Name -Descending | Select-Object -Skip 8 | Remove-Item -Recurse -Force -ErrorAction SilentlyContinue
$candado.Close()
exit $(if ($script:rojo) { 1 } else { 0 })
