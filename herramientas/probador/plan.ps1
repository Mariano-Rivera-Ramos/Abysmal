# Que pruebas y que medidas necesita un cambio, segun los archivos que toca. Lo cargan probar.ps1 y medir.ps1.
# Lo que no conoce no se lo salta: un archivo sin fila lo pide todo, y una prueba que no sale en ninguna fila se pasa
# siempre que haya que pasar alguna.
# Solo ASCII: Windows PowerShell 5.1 lee mal las tildes de un archivo sin BOM.

$TodosEscenarios = @("tranquilo", "batalla", "explosiones", "antiproximidad")

# Grupos de pruebas que se piden juntas (nombres de pruebas/pruebas_*.gd sin "_prueba_").
$Grupos = @{
	movimiento = "movimiento formaciones crisol_con_chicas despegue puesto_de_camino ordenes_seguidas_y_recodo descarte_de_naves arrastre angulo_de_tiro ia_flota"
	batallas = "guiones_de_captura reglas_partida hundimiento final_batalla reaccion_enemiga batalla_defensa escaramuza editor editor_hadal"
	interfaz = "controles_batalla alto_el_fuego punteria_bengalas punteria_aliento ayuda_en_batalla torpedos_de_modulo"
	menus = "titulo glosario"
	tiro = "blindaje armas_forja parabola tiro_adelantado punteria origen_disparo aliados_en_trayectoria arcos_tiro angulo_de_tiro punto_impacto flak torpedos_de_modulo"
	arcas = "aliento apagavelas punteria_aliento"
	efectos = "sonidos efectos_armas generador_explosiones gestor_luces flak punto_impacto"
	modelos = "procesador_modelo prefijos_forja modelo_ascua modelo_martillo modelo_crisol modelos_hadal puntos_gema zonas_forja"
	astillero = "astillero flota_jugador modulos_en_batalla"
	datos = "diseno_valido diseno_invalido firma_por_estado eco_y_amortiguacion caida_con_distancia"
	vision = "sonidos perfiles niebla ping roca_batalla"
	mapas = "atmosferas relieve mapa_abismo roca_batalla fondo_abisal mapa_escaramuza"
	espacio = "rejilla"
	bengala = "bengala punteria_bengalas"
}

# Escenas que ninguna prueba abre: se cargan cuando cambian y en la pasada final.
$EscenasSinPrueba = @("demostracion", "hoja_mapas", "poligono_tiro", "prueba_explosiones", "prueba_ia", "prueba_niebla", "vitrina_ambiente", "vitrina_gemas")

# Vale la primera fila que encaja con la ruta: de lo concreto a lo general.
#   grupos: "*" son todas las pruebas; vacio, ninguna.
#   fps: escenarios de medir_batalla.gd en los que se nota; vacio si esa batalla no usa el archivo.
#   facciones: "una" si las dos ejecutan lo mismo y basta con medir la Forja; "dos" si depende de sus
#   naves o armas (una ruta con /forja/ o /hadal/ deja solo esa).
$Tabla = @(
	@("^VERSIONES\.md$", "titulo", "", "una"),
	@("^(biblia|\.claude|\.github|herramientas|pruebas)/|\.md$|^\.git|^arte/renders/|^arte/.*\.blend$|^skills-lock\.json$", "", "", "una"),

	@("^nucleo/movimiento/dibujo_ordenes", "arrastre interfaz", "tranquilo", "una"),
	@("^nucleo/movimiento/ordenes_ataque", "interfaz hundimiento batallas", "tranquilo batalla", "una"),
	@("^nucleo/movimiento/", "movimiento niebla apagavelas interfaz modulos_en_batalla batallas menus", "tranquilo batalla", "una"),
	@("^nucleo/ia/", "ia_flota ping batallas", "", "una"),
	@("^nucleo/vision/percepcion", "*", "tranquilo batalla", "una"),
	@("^nucleo/vision/", "vision gestor_luces efectos_armas bengala puntos_gema apagavelas modulos_en_batalla batallas ia_flota", "tranquilo batalla", "una"),
	@("^nucleo/espacio/", "*", "tranquilo batalla", "una"),
	@("^nucleo/luces/", "gestor_luces", "tranquilo batalla explosiones antiproximidad", "dos"),
	@("^nucleo/gemas/", "modelos datos astillero", "tranquilo batalla", "dos"),

	@("^nucleo/combate/arcos_tiro", "arcos_tiro controles_batalla", "tranquilo", "una"),
	@("^nucleo/combate/(brasa_)?bengala", "bengala niebla", "", "una"),
	@("^nucleo/combate/hundimiento", "hundimiento final_batalla", "", "una"),
	@("^nucleo/combate/(pulso|anillo|estela)_apagavelas", "arcas", "", "una"),
	@("^nucleo/combate/(rayo_aliento|chorro_aliento|lava|resplandor_haz)", "arcas", "", "una"),
	@("^nucleo/combate/(armamento_nave|montaje_arma|torreta_nave|antiproximidad_nave|superarma_nave|forma_casco)", "*", "batalla antiproximidad", "dos"),
	@("^nucleo/combate/disparo", "tiro efectos arcas roca_batalla batallas", "batalla antiproximidad", "dos"),
	@("^nucleo/combate/torpedo", "tiro apagavelas niebla roca_batalla ayuda_en_batalla", "antiproximidad", "una"),
	@("^nucleo/combate/implosion|^datos/efectos/ruido_implosion", "efectos", "batalla explosiones antiproximidad", "hadal"),
	@("^nucleo/combate/|^datos/(efectos|effekseer)/", "efectos arcas bengala hundimiento", "batalla explosiones antiproximidad", "dos"),
	@("^nucleo/sonido/|^nucleo/datos/sonido_def|^datos/sonidos/|^default_bus_layout", "sonidos ping", "batalla explosiones antiproximidad", "dos"),
	@("^nucleo/datos/explosion_def", "efectos", "batalla explosiones antiproximidad", "dos"),
	@("^nucleo/datos/(aliento|apagavelas)_def", "arcas armas_forja modulos_en_batalla", "", "una"),
	@("^datos/explosiones/", "efectos", "", "una"),

	@("^nucleo/interfaz/(practica_|dibujo_camara|dibujo_formacion|piezas_menu)", "menus ayuda_en_batalla", "", "una"),
	@("^nucleo/interfaz/capturas", "titulo escaramuza", "", "una"),
	@("^nucleo/interfaz/", "interfaz arrastre batallas menus", "", "una"),

	@("^nucleo/ambiente/mapa_escaramuza", "mapa_escaramuza escaramuza", "", "una"),
	@("^nucleo/ambiente/(atmosfera|perfil_atmosfera|zona_atmosfera|luces_ambiente|roca_abismo)|^datos/atmosferas/", "atmosferas gestor_luces", "tranquilo batalla", "una"),
	@("^nucleo/ambiente/|^datos/terreno/|^escenas/mapas/", "mapas vision movimiento batallas", "tranquilo batalla", "una"),

	@("^nucleo/naves/(flota_jugador|hueco_nave)", "astillero armas_forja batallas titulo", "", "una"),
	@("^nucleo/naves/fabrica_naves", "movimiento batallas menus", "", "una"),
	@("^nucleo/naves/|^modelos/|^arte/", "modelos tiro astillero", "tranquilo batalla", "dos"),

	@("^nucleo/datos/ajustes_", "titulo escaramuza editor editor_hadal final_batalla", "", "una"),
	@("^nucleo/datos/(ficha_|tema_glosario|rango_def)|^datos/(glosario|rangos)/", "menus", "", "una"),
	@("^nucleo/datos/(catalogo_modulos|faccion_def)|^datos/(astillero|temas|facciones)/", "astillero batallas titulo", "", "una"),
	@("^nucleo/datos/(perfil_dificultad|reglas_partida)|^datos/dificultad/", "tiro arcas vision titulo batallas", "tranquilo batalla", "una"),
	@("^nucleo/datos/(arma|proyectil)_def|^datos/(armas|proyectiles|modulos|cascos)/", "tiro arcas bengala modelos datos astillero movimiento vision batallas", "batalla antiproximidad", "dos"),

	@("^escenas/capturas/", "guiones_de_captura", "", "una"),
	@("^escenas/(titulo|seleccion_rango)\.", "titulo", "", "una"),
	@("^escenas/glosario\.", "menus ayuda_en_batalla", "", "una"),
	@("^escenas/astillero[./]", "astillero titulo", "", "una"),
	@("^escenas/(editor|batalla_editor)\.", "editor editor_hadal titulo", "", "una"),
	@("^escenas/(escaramuza|batalla_escaramuza)\.", "escaramuza titulo", "", "una"),
	@("^escenas/batalla_defensa\.", "batalla_defensa escaramuza titulo", "", "una"),
	@("^escenas/base/|^escenas/escena_mapa\.", "arrastre interfaz batallas hundimiento astillero titulo", "tranquilo batalla", "una"),
	@("^escenas/batalla_ataque\.", "interfaz batallas hundimiento titulo", "", "una"),
	@("^escenas/(prueba_movimiento|prueba_ataque_arca)\.", "arrastre interfaz batallas", "", "una"),
	@("^escenas/($($EscenasSinPrueba -join '|'))\.", "", "", "una")
)

function Palabras([string]$texto) { @($texto -split " " | Where-Object { $_ }) }

# Archivos distintos entre dos commits. Los .uid no cambian nada y un .import cuenta como su archivo.
function Archivos-Cambiados([string]$base, [string]$sha) {
	@(& git -C $Clon -c core.quotepath=off diff --name-only --no-renames $base $sha | Where-Object { $_ -notmatch "\.uid$" } | ForEach-Object { $_ -replace "\.import$", "" } | Sort-Object -Unique)
}

# De donde sale la rama; si ya esta en main, lo anterior a ella.
function Base-De([string]$sha) {
	$b = "$(& git -C $Clon merge-base origin/main $sha 2>$null)"
	if ($b -eq $sha) { $b = "$(& git -C $Clon rev-parse "$sha^1" 2>$null)" }
	$b
}

# Pruebas (en cualquier orden), escenarios y facciones que piden esos archivos, y los que no tienen fila.
function Planear($archivos) {
	$pruebas = @(); $fps = @(); $facciones = @(); $sinFila = @()
	foreach ($a in $archivos) {
		$fila = $Tabla | Where-Object { $a -match $_[0] } | Select-Object -First 1
		if (-not $fila) { $sinFila += $a; $fila = @("", "*", ($TodosEscenarios -join " "), "dos") }
		foreach ($g in (Palabras $fila[1])) { $pruebas += $(if ($Grupos.ContainsKey($g)) { Palabras $Grupos[$g] } else { $g }) }
		if (-not $fila[2]) { continue }
		$fps += Palabras $fila[2]
		$facciones += $(if ($fila[3] -eq "dos" -and $a -match "/(forja|hadal)[/_]") { $Matches[1] } elseif ($fila[3] -eq "dos") { "forja", "hadal" } else { $fila[3] })
	}
	# "una" se cumple con cualquiera que ya haya que medir.
	$medir = @("forja", "hadal" | Where-Object { $facciones -contains $_ })
	if (-not $medir.Count -and $facciones.Count) { $medir = @("forja") }
	[pscustomobject]@{
		Todas = $pruebas -contains "*"
		Pruebas = @($pruebas | Sort-Object -Unique)
		Escenarios = @($TodosEscenarios | Where-Object { $fps -contains $_ })
		Facciones = $medir
		SinFila = $sinFila
	}
}

# Funciones de un guion de GDScript, cada una con su archivo, primera y ultima linea y texto.
function Funciones([string]$archivo, $lineas) {
	$actual = $null
	for ($i = 0; $i -lt $lineas.Count; $i++) {
		if ($lineas[$i] -match "^(static )?func (\w+)") {
			if ($actual) { $actual }
			$actual = [pscustomobject]@{ Nombre = $Matches[2]; Archivo = $archivo; Desde = $i + 1; Hasta = $i + 1; Texto = "" }
		}
		if ($actual -and $lineas[$i] -match "^(\t|(static )?func )") { $actual.Hasta = $i + 1; $actual.Texto += $lineas[$i] + "`n" }
	}
	if ($actual) { $actual }
}

# Lo que dejo la ultima pasada de esa rama: commit, funciones que fallaron ("*" si no se sabe cual), escenas que
# fallaron o quedaron por cargar y ultimo commit con la bateria entera en verde. Vacio si no hay o si la rama se rehizo sin ese commit.
function Leer-Pasada([string]$archivo, [string]$sha) {
	if (-not (Test-Path $archivo)) { return }
	$p = Get-Content $archivo -Raw | ConvertFrom-Json
	& git -C $Clon merge-base --is-ancestor $p.sha $sha 2>$null
	if ($LASTEXITCODE -eq 0) { $p }
}

function Guardar-Pasada([string]$archivo, [string]$sha, $fallos, $escenas, [string]$entera) {
	New-Item -ItemType Directory -Force (Split-Path $archivo) | Out-Null
	[pscustomobject]@{ sha = $sha; fallos = @($fallos); escenas = @($escenas); entera = $entera } | ConvertTo-Json | Set-Content $archivo
}

# Funciones de prueba con algun fallo en la salida de ejecutar_pruebas.gd.
function Pruebas-Con-Fallo($lineas) {
	$n = @($lineas | Where-Object { $_ -match "^\s*FALLA " }).Count
	$f = @($lineas | Where-Object { $_ -match "^\s{8}en \S+:\d+ \((\w+)\)" } | ForEach-Object { $_ -replace "^.*\((\w+)\).*$", '$1' })
	if ($f.Count -lt $n) { $f += "*" }
	@($f | Sort-Object -Unique)
}

# Escenas que cambian y se pueden abrir.
function Escenas-Tocadas($archivos, [string]$sha) {
	@($archivos | Where-Object { $_ -match "^escenas/(\w+)\.(gd|tscn)$" } | ForEach-Object { $_ -replace "^escenas/(\w+)\..*$", '$1' } | Sort-Object -Unique |
		Where-Object { "$(& git -C $Clon ls-tree --name-only $sha "escenas/$_.tscn")" })
}

# Que pruebas pasar en $sha por lo que cambia desde $base, mas las funciones de $fallos.
# Todas = $true si hay que pasarlas todas, con el motivo.
function Elegir-Pruebas([string]$base, [string]$sha, $fallos = @()) {
	$comun = "pruebas/base_pruebas.gd"
	$guiones = @(& git -C $Clon ls-tree --name-only $sha "pruebas/" | Where-Object { $_ -match "^pruebas/pruebas_\w+\.gd$" })
	if (-not $guiones.Count) { return [pscustomobject]@{ Todas = $true; Motivo = "la rama es anterior a separar las pruebas"; Pruebas = @(); Fuera = @() } }
	$f = @($guiones + $comun | ForEach-Object { Funciones $_ @(& git -C $Clon show "${sha}:$_") })
	# La lista de cada archivo es su funcion todas(): una llamada por linea.
	$lista = @($f | Where-Object { $_.Nombre -eq "todas" } | ForEach-Object { [regex]::Matches($_.Texto, "(?m)^\t(?:await )?_prueba_(\w+)\(\)") } | ForEach-Object { $_.Groups[1].Value })
	$listas = @($f | Where-Object { $_.Nombre -eq "todas" })
	$f = @($f | Where-Object { $_.Nombre -ne "todas" })
	$archivos = @(if ($base) { Archivos-Cambiados $base $sha })
	if ($fallos -contains "*") { return [pscustomobject]@{ Todas = $true; Motivo = "no se sabe que prueba fallo la ultima vez"; Pruebas = $lista; Fuera = @() } }
	if (-not $archivos.Count -and $base -ne $sha) { return [pscustomobject]@{ Todas = $true; Motivo = "no encuentro que cambia"; Pruebas = $lista; Fuera = @() } }
	$plan = Planear $archivos
	if ($plan.Todas) {
		$motivo = $(if ($plan.SinFila.Count) { "sin fila en plan.ps1: " + (($plan.SinFila | Select-Object -First 5) -join ", ") } else { "el cambio toca algo que usan todas" })
		return [pscustomobject]@{ Todas = $true; Motivo = $motivo; Pruebas = $lista; Fuera = @() }
	}
	$quiero = @($plan.Pruebas)
	$conFila = @($Grupos.Values | ForEach-Object { Palabras $_ })
	if ($quiero.Count) { $quiero += @($lista | Where-Object { $conFila -notcontains $_ }) }
	# Las pruebas que cambian o fallaron, y las que llaman a una de esas funciones.
	$tocadas = @($f | Where-Object { $fallos -contains $_.Nombre })
	foreach ($g in @($archivos | Where-Object { $_ -match "^pruebas/" })) {
		if ($g -eq "pruebas/ejecutar_pruebas.gd") { return [pscustomobject]@{ Todas = $true; Motivo = "cambia $g"; Pruebas = $lista; Fuera = @() } }
		$suyas = @($f | Where-Object { $_.Archivo -eq $g })
		# Fuera de las funciones (constantes, variables): afecta a cualquiera de ese archivo, y si es la base, a todas.
		$fuera = $false; $n = 0
		foreach ($l in @(& git -C $Clon diff -U0 $base $sha -- $g)) {
			if ($l -match "^-(static var|const|var|enum|extends)\b") { $fuera = $true }
			if ($l -match "^\+(?!\+\+ )") {
				if ($l -notmatch "^\+\s*(#|$)" -and -not @($suyas + $listas | Where-Object { $_.Archivo -eq $g -and $_.Desde -le $n -and $_.Hasta -ge $n }).Count) { $fuera = $true }
				$n++
			}
			if ($l -notmatch "^@@ .*\+(\d+)(?:,(\d+))? @@") { continue }
			$desde = [int]$Matches[1]; $n = $desde; $hasta = $desde + $(if ($Matches[2]) { [Math]::Max([int]$Matches[2], 1) - 1 } else { 0 })
			$tocadas += @($suyas | Where-Object { $_.Desde -le $hasta -and $_.Hasta -ge $desde })
		}
		if ($fuera -and $g -eq $comun) { return [pscustomobject]@{ Todas = $true; Motivo = "cambia lo comun de $g"; Pruebas = $lista; Fuera = @() } }
		if ($fuera) { $tocadas += $suyas }
	}
	if ($tocadas.Count) {
		do {
			$antes = $tocadas.Count
			$tocadas += @($f | Where-Object { $una = $_; $tocadas -notcontains $una -and @($tocadas | Where-Object { $_.Archivo -in $una.Archivo, $comun -and $una.Texto -match "\b$($_.Nombre)\b" }).Count })
		} while ($tocadas.Count -gt $antes)
		$quiero += @($tocadas | ForEach-Object { $_.Nombre -replace "^_prueba_", "" })
	}
	[pscustomobject]@{
		Todas = $false; Motivo = ""
		Pruebas = @($lista | Where-Object { $quiero -contains $_ })
		Fuera = @($lista | Where-Object { $quiero -notcontains $_ })
	}
}
