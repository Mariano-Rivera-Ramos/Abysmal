# Lo comun de probar.ps1, medir.ps1 y duelos.ps1, que lo cargan justo despues de sus parametros:
# copias de trabajo en %TEMP%\abysmal_probador, lanzar Godot con tope, leer errores y el candado
# que impide que dos agentes usen el PC a la vez. Necesita $Clon, $Godot y $TopeTotal.
# Solo ASCII: Windows PowerShell 5.1 lee mal las tildes de un archivo sin BOM.
$ErrorActionPreference = "Continue"
[Console]::OutputEncoding = [System.Text.Encoding]::UTF8
$reloj = [System.Diagnostics.Stopwatch]::StartNew()
$Raiz = Join-Path $env:TEMP "abysmal_probador"
$Salida = Join-Path $Raiz ("resultados\" + (Get-Date -Format "yyyyMMdd_HHmmss"))
$script:rojo = $false

function Lista([string]$texto) { @($texto -split "," | ForEach-Object { $_.Trim() } | Where-Object { $_ }) }
function Queda { $TopeTotal - [int]$reloj.Elapsed.TotalSeconds }
# Por consola directa: con Write-Output el mensaje se perderia dentro de una asignacion.
function Parar([string]$motivo) { [Console]::WriteLine("NO SE PUDO PROBAR: $motivo"); exit 2 }

# Lanza Godot sin sonido (el PC es de Mariano) y con tope de tiempo. Si lo pasa, cierra solo ese proceso y sus hijos.
# $vigilar (opcional) se llama cada medio segundo; si devuelve un texto, corta y queda en Corte.
function Lanzar([string]$copia, [string]$registro, [string]$orden, [int]$tope, [scriptblock]$vigilar = $null) {
	$dir = Join-Path $Raiz $copia
	$log = Join-Path $Salida $registro
	$t = [System.Diagnostics.Stopwatch]::StartNew()
	$p = Start-Process -FilePath $Godot -ArgumentList ("--audio-driver Dummy --path `"$dir`" " + $orden) -WorkingDirectory $dir -PassThru -NoNewWindow `
		-RedirectStandardOutput $log -RedirectStandardError "$log.err"
	$null = $p.Handle  # sin esto, ExitCode sale vacio
	$corte = $null
	if ($vigilar) {
		do { $aTiempo = $p.WaitForExit(500); if (-not $aTiempo) { $corte = & $vigilar } } until ($aTiempo -or $corte -or $t.Elapsed.TotalSeconds -ge $tope)
	} else { $aTiempo = $p.WaitForExit($tope * 1000) }
	if ($aTiempo) { $p.WaitForExit() } else { & taskkill /PID $p.Id /T /F 2>&1 | Out-Null; Start-Sleep -Seconds 1 }
	$lineas = @(Get-Content $log, "$log.err" -Encoding UTF8 -ErrorAction SilentlyContinue | ForEach-Object { $_ -replace "\x1b\[[0-9;]*m", "" })
	[pscustomobject]@{ Tope = -not $aTiempo -and -not $corte; Corte = $corte; Codigo = $(if ($aTiempo) { $p.ExitCode } else { -1 }); Lineas = $lineas; Segundos = [int]$t.Elapsed.TotalSeconds; Log = $log }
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
	# Los .import de datos/effekseer no estan en git: si se borran y no se vuelve a importar, el juego sale
	# sin Effekseer y una copia parece mas rapida que la otra.
	& git -C $dir clean -fdq -e "*.import" 2>&1 | Out-Null
	$marca = Join-Path $Raiz "$copia.importado"
	$efectos = Join-Path $dir "datos\effekseer"
	$sinImportar = @(Get-ChildItem $efectos -Filter *.efkefc -ErrorAction SilentlyContinue | Where-Object { -not (Test-Path "$($_.FullName).import") })
	if ((Test-Path $marca) -and (Get-Content $marca) -eq $sha -and -not $sinImportar.Count) { return }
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

# Cada version usa su medidor, que llama a su codigo; el de estos scripts solo cubre al que falte.
function Completar-Medidor([string]$copia, $medidor) {
	foreach ($m in $medidor) {
		$suyo = Join-Path $Raiz "$copia\herramientas\$(Split-Path $m -Leaf)"
		if (-not (Test-Path $suyo)) { Copy-Item $m $suyo }
	}
}

function Avisar-Medidor([string]$shaBase, [string]$sha, $medidor) {
	$cambian = @(& git -C $Clon diff --name-only $shaBase $sha -- @($medidor | ForEach-Object { "herramientas/$(Split-Path $_ -Leaf)" }))
	if ($cambian.Count) { Write-Output "OJO, el medidor cambia entre las dos versiones ($($cambian -join ', ')): comprueba que las dos miden lo mismo" }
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
