## Qué sistemas están activos en un nivel de dificultad.
## La dificultad cambia reglas, no estadísticas.
@tool
class_name PerfilDificultad
extends Resource

@export var nombre: String = "Armchair"
@export_multiline var descripcion: String = ""
@export var vision: Tipos.Vision = Tipos.Vision.NIEBLA_CLASICA
## Los contactos empiezan como «objeto sumergible no identificado».
@export var identificacion_progresiva: bool = false
## Un ping activo revela tu posición a quien escucha.
@export var ping_delata: bool = false
## Las gemas sobrecargadas pueden fracturarse.
@export var gemas_pueden_fracturarse: bool = false
## Las criaturas que cazan por sonido reaccionan al ruido.
@export var criaturas_reaccionan_al_ruido: bool = false
## Los disparos y las superarmas alcanzan también a las naves del propio bando.
@export var fuego_amigo: bool = false
## Cada zona del casco (proa, costados, popa...) quita su parte del daño.
@export var blindaje_por_zonas: bool = false
## Desde la roca el sonido va a mitad de velocidad (llega menos lejos), y lo que
## se oye a través de ella lleva marca discontinua. Sin esto, el sonar pasivo la atraviesa.
@export var roca_amortigua_sonar: bool = false
## Penalización de coordinación al perder el Arca (0 = nada, 1 = total).
@export_range(0.0, 1.0, 0.01) var penalizacion_sin_arca: float = 0.2

@export_group("Visión")
## Metros que ve cada nave por sí misma. En Línea es solo lo que alumbran sus
## propias luces; en los otros niveles, su radio de visión.
@export_range(0.0, 3000.0, 1.0, "suffix:m") var radio_vision: float = 450.0
## Lo explorado queda en el mapa, en penumbra.
@export var recordar_explorado: bool = true
## Cuánto se aclara todo lo que tus naves ven, fondo incluido. 0 = sin aclarar.
@export_range(0.0, 3.0, 0.01) var realce_lectura: float = 0.0
## Factor de la luz que despega del fondo el casco de las naves a la vista
## (SistemaVision.energia_luz_lectura). No aclara el fondo lejos de ellas.
@export_range(0.0, 1.5, 0.01) var luz_lectura_naves: float = 1.0
## Brillo que conserva lo explorado que ya no ves (0 = negro).
@export_range(0.0, 1.0, 0.01) var penumbra_explorado: float = 0.35
## Brillo que conserva lo que nunca has visto (0 = negro).
@export_range(0.0, 1.0, 0.01) var penumbra_sin_explorar: float = 0.05
## Las luces (fogonazos, impactos, rayos, bengalas) abren la niebla mientras
## brillan. Factor sobre el alcance de cada luz.
@export_range(0.0, 2.0, 0.01) var revelado_por_luz: float = 0.8
## Hasta dónde se distingue la luz propia de una nave enemiga que no ves
## (sus gemas como puntos, menos cuanto más lejos). 0 = no se ve.
@export_range(0.0, 5000.0, 1.0, "suffix:m") var alcance_luz_propia: float = 0.0
## Al apuntar bengalas, un círculo rayado enseña lo que alumbrará cada una.
@export var mostrar_alcance_bengala: bool = true
