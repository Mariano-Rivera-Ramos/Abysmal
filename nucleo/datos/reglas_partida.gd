## Las reglas en vigor para los dos bandos. Las de dificultad salen del PerfilDificultad.
##
##   ReglasPartida.actual.fuego_amigo
##
## Cada batalla estrena las suyas y al salir vuelven las de serie (escena_mapa.gd): lo que una escena
## cambie no llega a la siguiente.
class_name ReglasPartida
extends RefCounted

static var actual := ReglasPartida.new()

## Los disparos y las superarmas alcanzan también a las naves del propio bando.
var fuego_amigo := true
## Cada zona del casco quita su parte del daño.
var blindaje_por_zonas := false
## La roca frena el sonar. Si no, el sonido la atraviesa.
var roca_amortigua_sonar := true
## Las naves se hunden al agotar el casco. Se apaga donde los blancos tienen que aguantar
## (polígono de tiro, mediciones, recorrido guiado).
var naves_hundibles := true
## Torretas y proa apuntan a donde estará el blanco cuando llegue el disparo. Solo se apaga para medir.
var anticipar := true


## Pone las reglas de esa dificultad y deja las demás como estén.
func poner_dificultad(perfil: PerfilDificultad) -> void:
	fuego_amigo = perfil.fuego_amigo
	blindaje_por_zonas = perfil.blindaje_por_zonas
	roca_amortigua_sonar = perfil.roca_amortigua_sonar
