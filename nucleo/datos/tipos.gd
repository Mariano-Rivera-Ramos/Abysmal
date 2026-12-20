## Enumeraciones compartidas por todos los datos de Abysmal.
class_name Tipos
extends RefCounted

## Grado de una gema, de menor a mayor.
enum GradoGema { ESQUIRLA, GEMA, GEMA_TITAN, NUCLEO }

## Estado de trabajo de una gema.
enum EstadoGema { APAGADA, FUNCIONANDO, SOBRECARGADA, DANADA }

## Elemento que libera una gema según su afinación.
enum Elemento { NINGUNO, FUEGO, HIELO }

## Tonelaje (clase) de una nave. Provisional.
enum Tonelaje { LIGERA, MEDIA, PESADA, CAPITAL, INSIGNIA }

## Tipo de punto de anclaje de un casco o cuerpo.
## Los nuevos van al final para no cambiar los valores ya guardados en .tres.
enum TipoAnclaje { TORRETA, TUBO_PROA, MOTOR, SENSOR, POPA, NUCLEO, ORGANO, ANTIPROX, ALIENTO, PURGA, ESCUDO }

## Tipo de módulo montable.
enum TipoModulo { MOTOR, SONAR, COMUNICACIONES, BLINDAJE, MINAS, NUCLEO, ARMA }

## Cómo se guía un proyectil.
enum Guiado { NINGUNO, POR_SONIDO, POR_MARCA }

## Tipo de montaje de un arma.
enum Montaje { TORRETA_GIRATORIA, TUBO_FIJO }

## Modelo de visión de un perfil de dificultad.
enum Vision { NIEBLA_CLASICA, LINEA_DE_VISION, CASI_NULA }

## Metadatos que el importador deja en los nodos del modelo.
const META_ANCLAJE := &"abysmal_anclaje"
const META_GEMA := &"abysmal_gema"
## Nombre de la zona de impacto ("proa", "babor"...) en el área de una zona_.
const META_ZONA := &"abysmal_zona"
## Capa de física de las zonas de impacto (bit 5).
const CAPA_ZONAS := 1 << 4
## Capa física de la forma real del casco (malla), solo para saber dónde
## pega exactamente un disparo; no choca con nada.
const CAPA_CASCO := 1 << 5
## Zonas de impacto de un casco (biblia, naves.md). La ciudadela no tiene caja.
const ZONAS := ["proa", "babor", "estribor", "torre", "popa", "vientre"]

## Nombres legibles para los prefijos de anclaje usados en Blender.
const PREFIJOS_ANCLAJE := {
	"torreta": TipoAnclaje.TORRETA,
	"tubo": TipoAnclaje.TUBO_PROA,
	"motor": TipoAnclaje.MOTOR,
	"sensor": TipoAnclaje.SENSOR,
	"popa": TipoAnclaje.POPA,
	"nucleo": TipoAnclaje.NUCLEO,
	"organo": TipoAnclaje.ORGANO,
	"antiprox": TipoAnclaje.ANTIPROX,
	"aliento": TipoAnclaje.ALIENTO,
	"purga": TipoAnclaje.PURGA,
	"escudo": TipoAnclaje.ESCUDO,
}
