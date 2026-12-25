## Lo colocado en el editor de naves: qué naves hay en el mapa, de qué bando, dónde
## y hacia dónde miran. Lo escribe editor.tscn y lo lee su batalla. Dura mientras el
## juego está abierto.
class_name AjustesEditor
extends RefCounted

const CASCOS := "res://datos/cascos"
const MAX_POR_BANDO := 20


class NaveColocada extends RefCounted:
	var diseno: DisenoNave
	## 0 = tuya, 1 = enemiga.
	var bando := 0
	var posicion := Vector3.ZERO
	## rotation.y
	var rumbo := 0.0

	func _init(diseno_: DisenoNave, bando_: int, posicion_: Vector3, rumbo_: float) -> void:
		diseno = diseno_
		bando = bando_
		posicion = posicion_
		rumbo = rumbo_


static var naves: Array[NaveColocada] = _ejemplo()
## Índice de PERFILES: 0 Couch General, 1 Comandante, 2 Abisal.
static var dificultad := 1


## Los diseños que se pueden colocar: facción -> diseños, del más grande al más
## chico. Sale de las carpetas de CASCOS: una facción nueva con sus `diseno_*.tres`
## aparece sola.
static func catalogo() -> Dictionary[String, Array]:
	var res: Dictionary[String, Array] = {}
	for carpeta in ResourceLoader.list_directory(CASCOS):
		if not carpeta.ends_with("/"):
			continue
		var disenos: Array[DisenoNave] = []
		for archivo in ResourceLoader.list_directory(CASCOS.path_join(carpeta)):
			if archivo.begins_with("diseno_"):
				disenos.append(load(CASCOS.path_join(carpeta).path_join(archivo)))
		if disenos.is_empty():
			continue
		disenos.sort_custom(func(a: DisenoNave, b: DisenoNave) -> bool: return a.casco.tonelaje > b.casco.tonelaje)
		res[carpeta.trim_suffix("/").capitalize()] = disenos
	return res


static func colocar(diseno: DisenoNave, bando: int, posicion: Vector3, rumbo: float) -> NaveColocada:
	var n := NaveColocada.new(diseno, bando, posicion, rumbo)
	naves.append(n)
	return n


static func de_bando(bando: int) -> Array[NaveColocada]:
	return naves.filter(func(n: NaveColocada) -> bool: return n.bando == bando)


## Lo primero que se ve: una nave de cada clase por bando, frente a frente.
static func _ejemplo() -> Array[NaveColocada]:
	var lista: Array[NaveColocada] = []
	for bando in 2:
		var disenos := FlotaJugador.fabrica(&"forja")
		for i in disenos.size():
			lista.append(NaveColocada.new(disenos[i], bando, sitio_inicial(bando, i), rumbo_inicial(bando)))
	return lista


## Tres sitios libres por bando, el del medio para el Arca.
static func sitio_inicial(bando: int, i: int) -> Vector3:
	return Vector3([-1500.0, -760.0][bando], 0.0, [0.0, 160.0, -140.0][i])


## Tus naves miran al este y las enemigas al oeste.
static func rumbo_inicial(bando: int) -> float:
	return -PI * 0.5 if bando == 0 else PI * 0.5
