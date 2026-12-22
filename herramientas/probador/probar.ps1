# Pasa las pruebas, abre escenas y saca capturas de una rama en un PC con Windows,
# y resume el resultado en pocas lineas. Lo usa el agente .claude/agents/probador.md.
#
#   powershell -NoProfile -ExecutionPolicy Bypass -File probar.ps1 -Ref mi-rama -Pruebas -Cargar todas
#   ... -Ref mi-rama -Base origin/main -Capturas prueba_niebla,prueba_ataque_arca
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
	[string]$Cargar = "",
	[string]$Capturas = "",
	[string]$Argumentos = "",
	[string]$Clon = "C:\Users\maria\Godot\Abysmal",
	[string]$Godot = "",
	[int]$TopeTotal = 540
)
$ErrorActionPreference = "Continue"
[Console]::OutputEncoding = [System.Text.Encoding]::UTF8
$reloj = [System.Diagnostics.Stopwatch]::StartNew()
$Raiz = Join-Path $env:TEMP "abysmal_probador"
$Salida = Join-Path $Raiz ("resultados\" + (Get-Date -Format "yyyyMMdd_HHmmss"))
$TopePruebas = 180
$TopeCarga = 60
$TopeCapturas = 360
$script:rojo = $false
$pendCargar = @()
$pendCapturas = @()
$pendPruebas = $false

function Lista([string]$texto) { @($texto -split "," | ForEach-Object { $_.Trim() } | Where-Object { $_ }) }
function Queda { $TopeTotal - [int]$reloj.Elapsed.TotalSeconds }
# Por consola directa: con Write-Output el mensaje se perderia dentro de una asignacion.
function Parar([string]$motivo) { [Console]::WriteLine("NO SE PUDO PROBAR: $motivo"); exit 2 }

# Lanza Godot con tope de tiempo. Si lo pasa, cierra solo ese proceso y sus hijos.
function Lanzar([string]$copia, [string]$registro, [string]$orden, [int]$tope) {
	$dir = Join-Path $Raiz $copia
	$log = Join-Path $Salida $registro
	$t = [System.Diagnostics.Stopwatch]::StartNew()
	$p = Start-Process -FilePath $Godot -ArgumentList ("--path `"$dir`" " + $orden) -WorkingDirectory $dir -PassThru -NoNewWindow `
		-RedirectStandardOutput $log -RedirectStandardError "$log.err"
	$null = $p.Handle  # sin esto, ExitCode sale vacio
	$aTiempo = $p.WaitForExit($tope * 1000)
	if ($aTiempo) { $p.WaitForExit() } else { & taskkill /PID $p.Id /T /F 2>&1 | Out-Null; Start-Sleep -Seconds 1 }
	$lineas = @(Get-Content $log, "$log.err" -Encoding UTF8 -ErrorAction SilentlyContinue | ForEach-Object { $_ -replace "\x1b\[[0-9;]*m", "" })
	[pscustomobject]@{ Tope = -not $aTiempo; Codigo = $(if ($aTiempo) { $p.ExitCode } else { -1 }); Lineas = $lineas; Segundos = [int]$t.Elapsed.TotalSeconds; Log = $log }
}

# Errores sin repetir: mensaje -> donde y cuantas veces. "graves" son los del proyecto; el resto, del motor.
function Errores($lineas) {
	$graves = [ordered]@{}; $motor = [ordered]@{}
	for ($i = 0; $i -lt $lineas.Count; $i++) {
		if ($lineas[$i] -notmatch "^\s*(USER )?(SCRIPT ERROR|SHADER ERROR|ERROR|Parse Error)\b") { continue }
		$msg = $lineas[$i].Trim()
		$donde = ""
		if ($i + 1 -lt $lineas.Count -and $lineas[$i + 1] -match "^\s+at: (.*)$") { $donde = $Matches[1] }
		$grave = $msg -match "SCRIPT ERROR|SHADER ERROR|Parse Error|USER ERROR|Failed to load" -or $donde -match "res://"
		$bolsa = $(if ($grave) { $graves } else { $motor })
		if ($bolsa.Contains($msg)) { $bolsa[$msg].Veces++ } else { $bolsa[$msg] = [pscustomobject]@{ Donde = $donde; Veces = 1 } }
	}
	[pscustomobject]@{ Graves = $graves; Motor = $motor }
}

function Escribir-Errores($r, $rBase) {
	$e = Errores $r.Lineas
	$previos = $(if ($rBase) { (Errores $rBase.Lineas) } else { $null })
	$n = 0
	foreach ($m in $e.Graves.Keys) {
		$ya = $previos -and $previos.Graves.Contains($m)
		if (-not $ya) { $script:rojo = $true }
		if (++$n -le 12) { Write-Output ("    {0}{1} [{2}] x{3}" -f $(if ($ya) { "(ya en la base) " } else { "" }), $m, $e.Graves[$m].Donde, $e.Graves[$m].Veces) }
	}
	if ($n -gt 12) { Write-Output "    ... y $($n - 12) errores distintos mas en $($r.Log)" }
	$nuevos = @($e.Motor.Keys | Where-Object { -not ($previos -and $previos.Motor.Contains($_)) })
	if ($nuevos.Count) { Write-Output ("    avisos del motor: {0} distintos, p. ej. {1}" -f $nuevos.Count, $nuevos[0]) }
}

function Estado($r) {
	if ($r.Tope) { $script:rojo = $true; return "TOPE DE TIEMPO a los $($r.Segundos) s, ultima linea: $($r.Lineas | Where-Object { $_.Trim() } | Select-Object -Last 1)" }
	if ($r.Codigo -ne 0) { $script:rojo = $true; return "salio con codigo $($r.Codigo) ($($r.Segundos) s)" }
	"ok ($($r.Segundos) s)"
}

# Deja la copia en ese commit. No borra .godot, asi la importacion siguiente es corta.
function Preparar([string]$copia, [string]$sha) {
	$dir = Join-Path $Raiz $copia
	if (-not (Test-Path (Join-Path $dir ".git"))) {
		& git -C $Clon worktree prune 2>&1 | Out-Null
		& git -C $Clon worktree add --detach --force $dir $sha 2>&1 | Out-Null
	} else {
		& git -C $dir checkout --detach --force $sha 2>&1 | Out-Null
	}
	if ("$(& git -C $dir rev-parse HEAD 2>$null)" -ne $sha -or "$(& git -C $dir rev-parse --show-toplevel 2>$null)" -notmatch "abysmal_probador") { Parar "no pude preparar la copia $dir" }
	& git -C $dir clean -fdq 2>&1 | Out-Null
	$marca = Join-Path $Raiz "$copia.importado"
	if ((Test-Path $marca) -and (Get-Content $marca) -eq $sha) { return }
	# La primera vez hacen falta dos pasadas para que se registren las clases y Effekseer.
	$veces = $(if (Test-Path (Join-Path $dir ".godot")) { 1 } else { 2 })
	for ($i = 1; $i -le $veces; $i++) {
		$r = Lanzar $copia "importar_$copia.txt" "--headless --import" ([Math]::Max(30, (Queda)))
		if ($r.Tope) { Parar "la importacion de $copia no acabo a tiempo; repite la misma orden y seguira donde iba" }
	}
	Set-Content $marca $sha
	if ($copia -eq "rama") {
		Write-Output "Importacion: $(Estado $r)"
		Escribir-Errores $r $null
		# Los .import nuevos se callan: los de datos/effekseer salen siempre.
		$sucios = @(& git -C $dir status --porcelain 2>$null | Where-Object { $_ -notmatch "^\?\? .*\.import$" })
		if ($sucios.Count) { Write-Output ("  Godot creo o cambio $($sucios.Count) archivos al importar (falta subirlos?): " + (($sucios | Select-Object -First 8) -join "; ")) }
	}
}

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

# --- Preparacion ---
New-Item -ItemType Directory -Force $Salida | Out-Null
$candado = $null
while (-not $candado) {
	try { $candado = [System.IO.File]::Open((Join-Path $Raiz "candado"), "OpenOrCreate", "ReadWrite", "None") }
	catch { if ($reloj.Elapsed.TotalSeconds -gt 60) { Parar "otra prueba esta usando el PC; repite en unos minutos" }; Start-Sleep -Seconds 5 }
}
if (-not $Godot) {
	$exes = @(Get-ChildItem "C:\Program Files (x86)\GODOT" -Recurse -Filter "Godot*.exe" -ErrorAction SilentlyContinue | Sort-Object { $_.Name -notmatch "console" }, @{ Expression = "Name"; Descending = $true })
	if (-not $exes.Count) { Parar "no encuentro Godot en C:\Program Files (x86)\GODOT" }
	$Godot = $exes[0].FullName
}
& git -C $Clon fetch -q origin 2>&1 | Out-Null
if ($LASTEXITCODE -ne 0) { Parar "git fetch fallo en $Clon" }
function Resolver([string]$r) {
	foreach ($c in @("origin/$r", $r)) {
		$s = "$(& git -C $Clon rev-parse --verify --quiet "$c^{commit}" 2>$null)"
		if ($s) { return $s }
	}
	Parar "no existe la rama o el commit '$r' (esta subido?)"
}
$sha = Resolver $Ref
if ($Base) { $shaBase = Resolver $Base }
$extra = (Lista $Argumentos | ForEach-Object { "--" + $_.TrimStart("-") }) -join " "
if (-not ($Pruebas -or $Cargar -or $Capturas)) { $Pruebas = $true }

Write-Output "Rama: $Ref ($($sha.Substring(0, 8)))$(if ($Base) { "  Base: $Base ($($shaBase.Substring(0, 8)))" })"
Preparar "rama" $sha
if ($Base) { Preparar "base" $shaBase }

# --- Pruebas ---
if ($Pruebas) {
	if ((Queda) -lt $TopePruebas * $(if ($Base) { 2 } else { 1 })) { $pendPruebas = $true } else {
		$orden = "--headless -s res://pruebas/ejecutar_pruebas.gd"
		$rb = $(if ($Base) { Lanzar "base" "pruebas_base.txt" $orden $TopePruebas })
		$r = Lanzar "rama" "pruebas_rama.txt" $orden $TopePruebas
		$total = $r.Lineas | Where-Object { $_ -match "\d+ de \d+ comprobaciones pasaron" } | Select-Object -Last 1
		if (-not $total) { $script:rojo = $true; $total = "NO LLEGO AL FINAL" }
		Write-Output "Pruebas: $("$total".Trim()) $(Estado $r)"
		if ($rb) { Write-Output "  En la base: $("$($rb.Lineas | Where-Object { $_ -match 'comprobaciones pasaron' } | Select-Object -Last 1)".Trim())" }
		$fallosBase = $(if ($rb) { @($rb.Lineas | Where-Object { $_ -match "^\s*FALLA " } | ForEach-Object { $_.Trim() }) } else { @() })
		$seccion = ""
		foreach ($l in $r.Lineas) {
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
if ($pendPruebas) { $pend += " -Pruebas" }
if ($pendCargar) { $pend += " -Cargar " + ($pendCargar -join ",") }
if ($pendCapturas) { $pend += " -Capturas " + ($pendCapturas -join ",") }
if ($pend) { Write-Output "PENDIENTE (no cabia en esta llamada). Repite la orden con: -Ref $Ref$(if ($Base) { " -Base $Base" })$pend$(if ($Argumentos) { " -Argumentos $Argumentos" })" }
Write-Output "Resultados: $Salida ($([int]$reloj.Elapsed.TotalSeconds) s)"
Write-Output "VEREDICTO: $(if ($script:rojo) { 'ROJO' } elseif ($pend) { 'VERDE HASTA AHORA, falta lo pendiente' } else { 'VERDE' })"
# Solo se guardan los ultimos 8 resultados.
Get-ChildItem (Join-Path $Raiz "resultados") -Directory | Sort-Object Name -Descending | Select-Object -Skip 8 | Remove-Item -Recurse -Force -ErrorAction SilentlyContinue
$candado.Close()
exit $(if ($script:rojo) { 1 } else { 0 })
