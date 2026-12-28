## Lo que sale de un arma.
@tool
class_name ProyectilDef
extends Resource

@export var nombre: String = "Proyectil"
@export_range(0.1, 500.0, 0.1) var velocidad: float = 40.0
@export var guiado: Tipos.Guiado = Tipos.Guiado.NINGUNO
## Los torpedos no iluminan su trayectoria; los proyectiles de cañón sí.
@export var estela_luminosa: bool = true
@export_range(0.0, 1000.0, 0.1) var ruido_en_vuelo: float = 5.0
@export_range(0.0, 10000.0, 1.0) var dano: float = 50.0
## Radio iluminado por el impacto a distancia mínima, en metros.
@export_range(0.0, 500.0, 0.5) var radio_luz_impacto: float = 30.0
## Segundos que dura la luz del impacto a distancia mínima.
@export_range(0.0, 30.0, 0.05) var duracion_luz_impacto: float = 1.5
## Parábola: grados de elevación con que hay que disparar para llegar al
## alcance máximo del arma en llano. El agua frena y hunde el pulso, así que
## cae: si falla, sigue bajando hasta el suelo y lo alumbra. 0 = línea recta.
## Ver biblia/tecnologia/armas.md (disparos en parábola).
@export_range(0.0, 45.0, 0.5, "suffix:°") var arco_grados: float = 0.0
## Una bengala ilumina sin hacer daño.
@export var es_bengala: bool = false
## Segundos que tarda cada nave en poder lanzar otra bengala.
@export_range(0.0, 120.0, 0.5, "suffix:s") var recarga_bengala: float = 0.0
@export_group("Brasa")
## Segundos que arde la brasa que suelta la bengala al encenderse y que cae
## parpadeando. 0 = no suelta brasa.
@export_range(0.0, 60.0, 0.5, "suffix:s") var duracion_brasa: float = 0.0
## Metros por segundo a los que se hunde.
@export_range(0.1, 50.0, 0.1, "suffix:m/s") var velocidad_caida_brasa: float = 5.0
## Radio que alumbra la brasa, en metros.
@export_range(1.0, 500.0, 1.0, "suffix:m") var radio_luz_brasa: float = 70.0
@export_group("Aspecto")
## Largo del trazo luminoso del proyectil en vuelo, en metros.
@export_range(0.0, 100.0, 0.1) var largo_trazo: float = 0.0
## Grosor del trazo o del cuerpo, en metros.
@export_range(0.01, 10.0, 0.01) var grosor: float = 0.3
## Burbujas que deja por cada metro recorrido (trazo de burbujas).
@export_range(0.0, 10.0, 0.01) var burbujas_por_metro: float = 0.0
## Radio de la bola de burbujas del impacto a distancia mínima, en metros.
@export_range(0.0, 200.0, 0.1) var radio_explosion: float = 3.0
## Lo que se oye al estallar. Vacío = nada.
@export var sonido: SonidoDef
## Lo que se oye al dispararlo una torreta. Vacío = nada.
@export var sonido_disparo: SonidoDef
