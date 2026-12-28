# Compara los FPS de una rama con los de su base en un PC con Windows y dice si algo empeora.
# Lo usa el agente .claude/agents/vigilante.md.
#
#   powershell -NoProfile -ExecutionPolicy Bypass -File medir.ps1 -Ref mi-rama
#   ... -Ref mi-rama -Base origin/main -Pares 5
#   ... -Ref mi-rama -Faccion hadal     (la misma batalla con las naves y armas de Hadal)
#   ... -Ref mi-rama -Escenarios batalla,explosiones     (o "todos")
#
# Sin -Faccion ni -Escenarios, plan.ps1 elige los que el cambio puede afectar.
# Alterna las dos versiones con la misma batalla (herramientas/medir_batalla.tscn de cada una),
# unos tres minutos por pareja, y ocupa la pantalla mientras mide. No empieza si alguien usa el PC o hay
# otro programa cargandolo, y se quita en cuanto tocan el raton o el teclado.
# Guarda las parejas en %TEMP%\abysmal_probador\medidas: repetir la misma orden sigue donde iba.
# Solo ASCII: Windows PowerShell 5.1 lee mal las tildes de un archivo sin BOM.
param(
	[Parameter(Mandatory = $true)][string]$Ref,
	[string]$Base = "",        # por defecto, el punto de main del que sale la rama
	[ValidateSet("", "forja", "hadal")][string]$Faccion = "",  # la de los dos bandos; se guardan aparte
	[string]$Escenarios = "",  # claves de ESCENARIOS en medir_batalla.gd
	[int]$Pares = 3,
	[switch]$Forzar,           # mide aunque el PC este en uso: cifras orientativas, no se guardan
	[switch]$DeCero,           # olvida las parejas guardadas
	[int]$Quieto = 120,        # segundos sin tocar el PC para empezar
	[string]$Clon = "C:\Users\maria\Godot\Abysmal",
	[string]$Godot = "",
	[int]$TopeTotal = 540
)
. (Join-Path $PSScriptRoot "comun.ps1")
. (Join-Path $PSScriptRoot "plan.ps1")
[System.Threading.Thread]::CurrentThread.CurrentCulture = [System.Globalization.CultureInfo]::InvariantCulture
$TopePasada = 150
# Empeora si pasa de estos dos limites a la vez y casi todas las pasadas lo confirman.
$Limites = @{ media = @(0.05, 0.3); p95 = @(0.12, 1.0) }  # fraccion, ms

Add-Type -AssemblyName System.Windows.Forms
Add-Type @"
using System; using System.Runtime.InteropServices;
public static class Pc {
	[StructLayout(LayoutKind.Sequential)] struct Info { public uint tam; public uint tick; }
	[DllImport("user32.dll")] static extern bool GetLastInputInfo(ref Info i);
	[DllImport("kernel32.dll")] public static extern uint SetThreadExecutionState(uint f);
	public static uint Toque() { var i = new Info(); i.tam = 8; GetLastInputInfo(ref i); return i.tick; }
	public static double SegundosQuieto() { return unchecked((uint)Environment.TickCount - Toque()) / 1000.0; }
}
"@

# Por que no es buen momento para medir; vacio si lo es.
function Estorbos {
	if ([System.Windows.Forms.SystemInformation]::PowerStatus.PowerLineStatus -eq "Offline") { "el portatil va con bateria" }
	$hace = [Pc]::SegundosQuieto()
	if ($hace -lt $Quieto) { "alguien uso el raton o el teclado hace $([int]$hace) s" }
	$antes = @{}
	Get-Process | ForEach-Object { $antes[$_.Id] = $_.CPU }
	$gpu = @()
	$t = [System.Diagnostics.Stopwatch]::StartNew()
	while ($t.Elapsed.TotalSeconds -lt 5) {
		$g = "$(& nvidia-smi --query-gpu=utilization.gpu --format=csv,noheader,nounits 2>$null | Select-Object -First 1)".Trim()
		if ($g -match "^\d+$") { $gpu += [int]$g }
		Start-Sleep -Milliseconds 500
	}
	$seg = $t.Elapsed.TotalSeconds * [Environment]::ProcessorCount
	$uso = @(Get-Process | Where-Object { $_.Id -ne $PID -and $_.CPU -and $antes[$_.Id] -ne $null } |
		ForEach-Object { [pscustomobject]@{ Nombre = $_.ProcessName; Pct = 100 * ($_.CPU - $antes[$_.Id]) / $seg } } | Sort-Object Pct -Descending)
	$cpu = ($uso | Measure-Object Pct -Sum).Sum
	$mayores = ($uso | Select-Object -First 3 | ForEach-Object { "{0} {1:0.0} %" -f $_.Nombre, $_.Pct }) -join ", "
	if ($cpu -gt 10) { "otros programas usan el {0:0} % del procesador ({1})" -f $cpu, $mayores }
	$mediaGpu = ($gpu | Measure-Object -Average).Average
	if ($mediaGpu -gt 15) { "otros programas usan el {0:0} % de la grafica" -f $mediaGpu }
}

function Mediana($a) {
	$b = @($a | Sort-Object); $n = $b.Count
	if ($n % 2) { $b[($n - 1) / 2] } else { ($b[$n / 2 - 1] + $b[$n / 2]) / 2 }
}

# --- Que se compara ---
$sha = Resolver $Ref
if ($Base) { $shaBase = Resolver $Base } else {
	$shaBase = Base-De $sha
	if (-not $shaBase) { Parar "no encuentro la base de $Ref; indicala con -Base" }
}
Write-Output "Rama: $Ref ($($sha.Substring(0, 8)))  Base: $(if ($Base) { "$Base " })($($shaBase.Substring(0, 8)))"
$plan = Planear (Archivos-Cambiados $shaBase $sha)
$elegidos = @(if ($Escenarios -eq "todos") { $TodosEscenarios } elseif ($Escenarios) { @($TodosEscenarios | Where-Object { (Lista $Escenarios) -contains $_ }) } else { $plan.Escenarios })
if (-not $elegidos.Count) {
	if ($Escenarios) { Parar "no conozco los escenarios '$Escenarios'; hay: $($TodosEscenarios -join ', ')" }
	Write-Output "VEREDICTO: NADA QUE MEDIR (la batalla que se mide no usa lo que cambia la rama; no lleva IA, interfaz, bengalas, superarmas ni hundimientos)"
	$candado.Close(); exit 0
}
$otra = ""
if (-not $Faccion) {
	$Faccion = $(if ($plan.Facciones.Count) { $plan.Facciones[0] } else { "forja" })
	if ($plan.Facciones.Count -gt 1) { $otra = $plan.Facciones[1] }
}
Write-Output "Se mide: $Faccion, $($elegidos -join ', ')"
if (-not $Escenarios) {
	$fuera = @($TodosEscenarios | Where-Object { $elegidos -notcontains $_ })
	if ($fuera.Count) { Write-Output "No se mide porque el cambio no lo toca: $($fuera -join ', ')" }
	if ($plan.SinFila.Count) { Write-Output "Sin fila en plan.ps1, por eso se mide todo: $(($plan.SinFila | Select-Object -First 5) -join ', ')" }
}

# Las parejas dependen tambien del medidor: si cambia, no se mezclan.
$medidor = @("medir_batalla.gd", "medir_batalla.tscn", "medidor_batalla.gd", "batalla_medida.gd", "batalla_medida.tscn") | ForEach-Object { Join-Path (Split-Path $PSScriptRoot) $_ }
foreach ($m in $medidor) { if (-not (Test-Path $m)) { Parar "falta $m" } }
$huella = (($medidor | ForEach-Object { (Get-FileHash $_).Hash.Substring(0, 3) }) -join "")
$dirMedidas = Join-Path $Raiz "medidas"
New-Item -ItemType Directory -Force $dirMedidas | Out-Null
$archivo = Join-Path $dirMedidas "$($shaBase.Substring(0, 8))_$($sha.Substring(0, 8))_${huella}_${Faccion}_$(($elegidos | ForEach-Object { $_.Substring(0, 1) }) -join '').csv"
if ($DeCero -and (Test-Path $archivo)) { Remove-Item $archivo }
$filas = @(if (-not $Forzar -and (Test-Path $archivo)) { Import-Csv $archivo })
$hechas = @($filas | ForEach-Object { $_.pareja } | Sort-Object -Unique).Count
if ($hechas) { Write-Output "Ya habia $hechas parejas guardadas." }

# --- Medir ---
$pendiente = ""
if ($hechas -lt $Pares) {
	$estorbos = @(Estorbos)
	if ($estorbos.Count -and -not $Forzar) {
		Write-Output "VEREDICTO: NO MEDIDO, no es buen momento: $($estorbos -join '; ')"
		$candado.Close(); exit 3
	}
	if ($estorbos.Count) { Write-Output "OJO, cifras orientativas: $($estorbos -join '; ')" }
	Preparar "rama" $sha
	Preparar "base" $shaBase
	# Cada version usa su medidor, que llama a su codigo; el de estos scripts solo cubre a la que no lo tenga.
	$distintos = @()
	foreach ($m in $medidor) {
		$suyos = @("rama", "base" | ForEach-Object { Join-Path $Raiz "$_\herramientas\$(Split-Path $m -Leaf)" })
		foreach ($s in $suyos) { if (-not (Test-Path $s)) { Copy-Item $m $s } }
		if (@($suyos | ForEach-Object { (Get-FileHash $_).Hash } | Sort-Object -Unique).Count -gt 1) { $distintos += Split-Path $m -Leaf }
	}
	if ($distintos.Count) { Write-Output "OJO, el medidor cambia entre las dos versiones ($($distintos -join ', ')): comprueba que mide la misma batalla" }
	$null = [Pc]::SetThreadExecutionState([uint32]2147483651)  # que no se apague la pantalla
	$dura = $TopePasada
	while ($hechas -lt $Pares -and -not $pendiente) {
		if ((Queda) -lt 2 * $dura + 10) { $pendiente = "no cabia en esta llamada"; break }
		# Se alterna el orden para que el calentamiento del equipo no favorezca a nadie.
		$orden = $(if ($hechas % 2) { @("rama", "base") } else { @("base", "rama") })
		$nuevas = @(); $dura = 0
		foreach ($c in $orden) {
			$toque = [Pc]::Toque()
			$vigilar = $(if ($Forzar) { $null } else { { if ([Pc]::Toque() -ne $toque) { "alguien ha vuelto al PC" } } })
			$r = Lanzar $c "medida_$($hechas + 1)_$c.txt" "res://herramientas/medir_batalla.tscn -- --faccion=$Faccion --escenarios=$($elegidos -join ',')" $TopePasada $vigilar
			if ($r.Corte) { $pendiente = $r.Corte; break }
			$dura = [Math]::Max($dura, $r.Segundos)
			$lineas = @($r.Lineas | Where-Object { $_ -match "^MEDIDA;" })
			if ($r.Tope -or $r.Codigo -ne 0 -or $lineas.Count -ne $elegidos.Count) {
				Write-Output "La medida de la $c no acabo bien: $(Estado $r)"
				Escribir-Errores $r $null
				Write-Output "VEREDICTO: NO MEDIDO, fallo la $c ($($r.Log))"
				$candado.Close(); exit 2
			}
			if ($c -eq "rama") { $errores = $r }
			foreach ($l in $lineas) {
				$p = $l.Split(";")
				$nuevas += [pscustomobject]@{ pareja = $hechas + 1; copia = $c; escenario = $p[1]; media = $p[2]; p95 = $p[3]; gpu = $p[4]; dibujo = $p[5]; scripts = $p[6]; llamadas = $p[7]; nodos = $p[8] }
			}
		}
		if ($pendiente) { break }
		$filas += $nuevas; $hechas++
		if (-not $Forzar) { $filas | Export-Csv $archivo -NoTypeInformation -Encoding UTF8 }
	}
	$null = [Pc]::SetThreadExecutionState([uint32]2147483648)
	if ($errores) { Escribir-Errores $errores $null }
}

# --- Resumen ---
$peor = @(); $mejor = @(); $duda = @()
# Que mirar segun la cifra que mas sube con la media de cada fotograma.
$Raices = @{
	gpu = "la grafica: sombreadores caros, transparencias que se pisan, luces o sombras. Se mira con medir_iluminacion.tscn"
	dibujo = "el procesador al dibujar: materiales o mallas sin compartir, que suben las llamadas de dibujo. Se mira con medir_procesador.tscn"
	scripts = "los scripts: trabajo repetido en cada fotograma o por cada nave. Se mira con medir_procesador.tscn"
}
if ($hechas) {
	Write-Output "Media de cada fotograma en ms, base -> rama (mediana de $hechas parejas):"
	foreach ($e in ($filas | ForEach-Object { $_.escenario } | Select-Object -Unique)) {
		$v = @{}
		foreach ($c in @("base", "rama")) {
			$suyas = @($filas | Where-Object { $_.escenario -eq $e -and $_.copia -eq $c })
			foreach ($m in @("media", "p95", "gpu", "dibujo", "scripts", "llamadas", "nodos")) { $v["$c$m"] = @($suyas | ForEach-Object { [double]$_.$m }) }
		}
		$notas = @()
		foreach ($m in @("media", "p95")) {
			$b = Mediana $v["base$m"]; $r = Mediana $v["rama$m"]; $d = $r - $b
			if ([Math]::Abs($d) -lt $Limites[$m][1] -or [Math]::Abs($d) / $b -lt $Limites[$m][0]) { continue }
			# De todos los cruces base-rama, cuantos van en el mismo sentido: con ruido salen mezclados.
			$favor = 0
			foreach ($x in $v["base$m"]) { foreach ($y in $v["rama$m"]) { if (($y - $x) * $d -gt 0) { $favor++ } } }
			$que = "$e ($m {0:+0.0;-0.0} ms, {1:+0;-0} %)" -f $d, (100 * $d / $b)
			if ($hechas -lt 3 -or $favor / ($hechas * $hechas) -lt 0.9) { $duda += $que; $notas += "$m dudosa" }
			elseif ($d -gt 0) { $peor += $que; $notas += "$m PEOR" } else { $mejor += $que; $notas += "$m mejor" }
		}
		$t = @("media", "p95", "gpu", "dibujo", "scripts", "llamadas", "nodos") | ForEach-Object { Mediana $v["base$_"]; Mediana $v["rama$_"] }
		Write-Output ("  {0}: {1:0.0} -> {2:0.0} ({3:0} -> {4:0} FPS), p95 {5:0.0} -> {6:0.0}  {7}" -f $e, $t[0], $t[1], (1000 / $t[0]), (1000 / $t[1]), $t[2], $t[3], ($notas -join ", "))
		Write-Output ("      GPU {0:0.0} -> {1:0.0}, CPU de dibujo {2:0.0} -> {3:0.0}, pico de scripts {4:0.0} -> {5:0.0}, llamadas de dibujo {6:0} -> {7:0}, nodos {8:0} -> {9:0}" -f $t[4..13])
		if ($notas -match "PEOR|dudosa") {
			$sube = @("gpu", "dibujo", "scripts") | Sort-Object { (Mediana $v["base$_"]) - (Mediana $v["rama$_"]) } | Select-Object -First 1
			$cuanto = (Mediana $v["rama$sube"]) - (Mediana $v["base$sube"])
			if ($cuanto -gt 0.1) { Write-Output ("      BUSCA LA CAUSA EN {0} (+{1:0.0} ms)" -f $Raices[$sube], $cuanto) }
			else { Write-Output "      Ni la grafica, ni el dibujo, ni los scripts suben: puede ser espera entre ellos; mide con medir_procesador.tscn" }
		}
		Write-Output ("      pasadas: base {0} | rama {1}" -f (($v["basemedia"] | ForEach-Object { "{0:0.0}" -f $_ }) -join " "), (($v["ramamedia"] | ForEach-Object { "{0:0.0}" -f $_ }) -join " "))
	}
}
if ($pendiente) { Write-Output "PENDIENTE ($pendiente): van $hechas de $Pares parejas. Repite la misma orden, sin -DeCero, y sigue donde iba." }
elseif (($peor.Count -or $duda.Count) -and $Pares -lt 5 -and -not $Forzar) { Write-Output "CONFIRMAR: repite con -Ref $Ref -Faccion $Faccion -Escenarios $($elegidos -join ',')$(if ($Base) { " -Base $Base" }) -Pares 5 (aprovecha estas parejas)." }
if ($otra -and -not $pendiente) { Write-Output "FALTA LA OTRA FACCION: repite con -Ref $Ref -Faccion $otra -Escenarios $($elegidos -join ',')$(if ($Base) { " -Base $Base" })" }
Write-Output "Datos: $(if ($Forzar) { $Salida } else { $archivo }) ($([int]$reloj.Elapsed.TotalSeconds) s)"
if ($peor.Count) { Write-Output "ARREGLAR LA RAIZ: recortar el efecto (menos particulas, tamano, duracion o luces) sube los FPS pero no quita la causa. Eso solo se hace si Mariano lo elige." }
$fin = $(if ($peor.Count) { "EMPEORA: " + ($peor -join "; ") } elseif ($duda.Count) { "DUDOSO: " + ($duda -join "; ") } elseif ($mejor.Count) { "MEJORA: " + ($mejor -join "; ") } else { "IGUAL (sin cambios por encima del ruido)" })
Write-Output "VEREDICTO$(if ($pendiente) { ' PROVISIONAL' })$(if ($Forzar) { ' ORIENTATIVO' }): $(if ($hechas) { $fin } else { 'NO MEDIDO' })"
$candado.Close()
exit $(if ($pendiente -or -not $hechas) { 3 } elseif ($peor.Count) { 1 } else { 0 })
