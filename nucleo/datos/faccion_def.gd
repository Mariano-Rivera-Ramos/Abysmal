## Una facción jugable: cómo se llama, sus naves de serie y los módulos que monta.
class_name FaccionDef
extends Resource

## Nombre corto, para botones. El completo está en `catalogo.faccion`.
@export var nombre: String = ""
## Una nave por clase, de la más grande (el Arca) a la más chica.
@export var disenos: Array[DisenoNave] = []
@export var catalogo: CatalogoModulos
