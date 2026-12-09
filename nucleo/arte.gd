class_name Arte
## Acceso a las imágenes de la carpeta art/, donde está todo el arte reemplazable del juego.
##
## Los botones, paneles y menús toman sus imágenes desde recursos/tema.tres. Este archivo
## sirve a lo que se dibuja desde código (mapa, minijuegos, retratos): así, cambiar un PNG
## de art/ cambia el juego sin tocar código. Ver art/LEEME.txt.

const CARPETA := "res://art/"

# Mapa
const PARADA_DISPONIBLE := CARPETA + "interfaz/mapa/parada_disponible.png"
const PARADA_SIN_CONTENIDO := CARPETA + "interfaz/mapa/parada_sin_contenido.png"
const PARADA_ACTUAL := CARPETA + "interfaz/mapa/parada_actual.png"
const VIA := CARPETA + "interfaz/mapa/via.png"

# Logotipo del título en el menú principal (si falta, se escribe el título con texto).
const TITULO := CARPETA + "interfaz/titulo/titulo.png"

# Minijuegos arcade
const FICHA := CARPETA + "minijuegos/ficha.png"
const FICHA_BORDE := CARPETA + "minijuegos/ficha_borde.png"
const CARRIL := CARPETA + "minijuegos/carril.png"
const CABECERA_CARRIL := CARPETA + "minijuegos/cabecera_carril.png"
const BANDEJA := CARPETA + "minijuegos/bandeja.png"
const LANZADOR := CARPETA + "minijuegos/lanzador.png"
const ANZUELO := CARPETA + "minijuegos/anzuelo.png"

# Retratos: art/retratos/<personaje>.png o, para una expresión concreta, <personaje>_<expresión>.png.
const CARPETA_RETRATOS := CARPETA + "retratos/"

static var _texturas: Dictionary = {}
static var _cajas: Dictionary = {}


## Devuelve la imagen de una ruta, o null si el PNG no existe (o aún no se importó).
static func textura(ruta: String) -> Texture2D:
	if _texturas.has(ruta):
		return _texturas[ruta]
	var resultado: Texture2D = null
	if ruta != "" and ResourceLoader.exists(ruta):
		resultado = load(ruta) as Texture2D
	_texturas[ruta] = resultado
	return resultado


## Caja estirable de nueve partes: las esquinas (de «margen» píxeles) no se deforman,
## el centro y los lados se estiran. Devuelve null si falta el PNG.
static func caja(ruta: String, margen: float) -> StyleBoxTexture:
	var clave := "%s|%s" % [ruta, margen]
	if _cajas.has(clave):
		return _cajas[clave]
	var imagen := textura(ruta)
	var resultado: StyleBoxTexture = null
	if imagen:
		resultado = StyleBoxTexture.new()
		resultado.texture = imagen
		resultado.set_texture_margin_all(margen)
	_cajas[clave] = resultado
	return resultado


## Retrato de un personaje con una expresión. Si no hay PNG para esa expresión, usa el
## retrato general del personaje; si tampoco existe, devuelve null.
static func retrato(id_personaje: String, id_expresion := "") -> Texture2D:
	if id_personaje == "":
		return null
	if id_expresion != "" and id_expresion != "neutral":
		var con_expresion := textura("%s%s_%s.png" % [CARPETA_RETRATOS, id_personaje, id_expresion])
		if con_expresion:
			return con_expresion
	return textura("%s%s.png" % [CARPETA_RETRATOS, id_personaje])


## Olvida las imágenes guardadas en memoria (útil en pruebas).
static func vaciar_cache() -> void:
	_texturas.clear()
	_cajas.clear()
