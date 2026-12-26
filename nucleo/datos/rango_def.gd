## Un rango de la pantalla «Select Rank»: cómo se presenta al jugador un nivel de
## dificultad. El nombre y las reglas de verdad están en PerfilDificultad.
@tool
class_name RangoDef
extends Resource

## Cuándo ataca el enemigo. Elige lo que se ve en PracticaRango.
enum Conducta { AL_ENTRAR_EN_ALCANCE, AL_ENTERARSE, BUSCA_Y_DESTRUYE }

## Regla -> si el juego ya la cumple. Las que no, salen como pendientes.
@export var reglas: Dictionary[String, bool] = {}
@export var conducta: Conducta = Conducta.AL_ENTRAR_EN_ALCANCE
@export var conducta_texto: String = ""
## La IA ya se comporta así en este nivel.
@export var conducta_lista: bool = false
