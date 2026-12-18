## Qué sistemas están activos en un nivel de dificultad.
## La dificultad cambia reglas, no estadísticas.
@tool
class_name PerfilDificultad
extends Resource

@export var nombre: String = "Couch General"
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
## Penalización de coordinación al perder el Arca (0 = nada, 1 = total).
@export_range(0.0, 1.0, 0.01) var penalizacion_sin_arca: float = 0.2
