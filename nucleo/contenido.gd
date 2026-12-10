extends Node
## Carga el contenido narrativo desde archivos JSON editables en res://contenido/.
##
## La lógica del juego nunca contiene diálogos: todo texto de la historia, el vocabulario,
## los personajes, los recuerdos y las estaciones viven en JSON. Este singleton los lee,
## los guarda en memoria y ofrece funciones de consulta y validación.

const CARPETA_CONTENIDO := "res://contenido/"
const CARPETA_CAPITULOS := "res://contenido/capitulos/"

## Tipos de nodo que entiende el reproductor de capítulos.
const TIPOS_NODO := ["dialogo", "eleccion", "ordenar", "atrapar", "disparar", "clasificar", "memoria", "efecto", "condicion", "fin"]
## Los minijuegos arcade y las posiciones de retrato se validan con las listas de quien los usa.
const MinijuegoArcade := preload("res://escenas/juego/minijuegos/minijuego_arcade.gd")
const ReproductorDialogo := preload("res://escenas/juego/reproductor_dialogo.gd")

var estaciones: Array = []
var personajes: Dictionary = {}
var expresiones: Dictionary = {}
var vocabulario: Dictionary = {}
var recuerdos: Dictionary = {}
## Fondos a pantalla completa (tren, menú...) y paisajes que se ven tras los vitrales del tren.
var fondos: Dictionary = {}
var paisajes: Dictionary = {}
var fondo_por_defecto := "tren_interior"
var paisaje_por_defecto := "en_la_via"
## Errores encontrados al leer archivos. Se muestran en la consola de Godot.
var errores: PackedStringArray = []

var _capitulos: Dictionary = {}


func _ready() -> void:
	cargar_todo()


## Vuelve a leer todos los archivos de contenido (útil tras editar los JSON).
func cargar_todo() -> void:
	errores.clear()
	_capitulos.clear()
	var datos_estaciones = leer_json(CARPETA_CONTENIDO + "estaciones.json")
	estaciones = datos_estaciones.get("estaciones", []) if datos_estaciones is Dictionary else []
	for problema in validar_estaciones(estaciones):
		_registrar_error(problema)
	var datos_personajes = leer_json(CARPETA_CONTENIDO + "personajes.json")
	if datos_personajes is Dictionary:
		personajes = datos_personajes.get("personajes", {})
		expresiones = datos_personajes.get("expresiones", {})
	var datos_vocabulario = leer_json(CARPETA_CONTENIDO + "vocabulario.json")
	vocabulario = datos_vocabulario.get("vocabulario", {}) if datos_vocabulario is Dictionary else {}
	var datos_recuerdos = leer_json(CARPETA_CONTENIDO + "recuerdos.json")
	recuerdos = datos_recuerdos.get("recuerdos", {}) if datos_recuerdos is Dictionary else {}
	var datos_fondos = leer_json(CARPETA_CONTENIDO + "fondos.json")
	if datos_fondos is Dictionary:
		fondos = datos_fondos.get("fondos", {})
		paisajes = datos_fondos.get("paisajes", {})
		fondo_por_defecto = str(datos_fondos.get("fondo_por_defecto", fondo_por_defecto))
		paisaje_por_defecto = str(datos_fondos.get("paisaje_por_defecto", paisaje_por_defecto))
		for catalogo in [fondos, paisajes]:
			for id_escena in catalogo:
				var ambiente := str(catalogo[id_escena].get("ambiente", ""))
				if ambiente != "" and not Sonidos.existe(ambiente):
					_registrar_error("fondos.json: «%s» usa el ambiente desconocido «%s»." % [id_escena, ambiente])


## Lee un archivo JSON. Si falta o está mal escrito, registra el error y devuelve un diccionario vacío.
func leer_json(ruta: String) -> Variant:
	if not FileAccess.file_exists(ruta):
		_registrar_error("No existe el archivo de contenido %s" % ruta)
		return {}
	var texto := FileAccess.get_file_as_string(ruta)
	var json := JSON.new()
	if json.parse(texto) != OK:
		_registrar_error("JSON inválido en %s (línea %d): %s" % [ruta, json.get_error_line(), json.get_error_message()])
		return {}
	return json.data


func existe_capitulo(id_capitulo: String) -> bool:
	return id_capitulo != "" and FileAccess.file_exists(CARPETA_CAPITULOS + id_capitulo + ".json")


## Devuelve el capítulo con ese identificador, o un diccionario vacío si no existe.
func obtener_capitulo(id_capitulo: String) -> Dictionary:
	if _capitulos.has(id_capitulo):
		return _capitulos[id_capitulo]
	if not existe_capitulo(id_capitulo):
		return {}
	var datos = leer_json(CARPETA_CAPITULOS + id_capitulo + ".json")
	if not datos is Dictionary or not datos.has("nodos"):
		_registrar_error("El capítulo %s no tiene la sección «nodos»." % id_capitulo)
		return {}
	for problema in validar_capitulo(datos):
		_registrar_error("[%s] %s" % [id_capitulo, problema])
	_capitulos[id_capitulo] = datos
	return datos


func obtener_estacion(id_estacion: String) -> Dictionary:
	for estacion in estaciones:
		if estacion.get("id", "") == id_estacion:
			return estacion
	return {}


## Estación cuyo «capitulo» es este archivo (o cuyo id coincide), o un diccionario vacío.
func estacion_de_capitulo(id_capitulo: String) -> Dictionary:
	for estacion in estaciones:
		if str(estacion.get("capitulo", "")) == id_capitulo:
			return estacion
	return obtener_estacion(id_capitulo)


func obtener_fondo(id_fondo: String) -> Dictionary:
	return fondos.get(id_fondo, {})


func obtener_paisaje(id_paisaje: String) -> Dictionary:
	return paisajes.get(id_paisaje, {})


## Sonido en bucle de una escena: el del fondo o, si el fondo tiene vitrales, el del paisaje.
func ambiente_de(id_fondo: String, id_paisaje: String) -> String:
	var fondo := obtener_fondo(id_fondo)
	if fondo.has("ambiente"):
		return str(fondo["ambiente"])
	return str(obtener_paisaje(id_paisaje).get("ambiente", "")) if fondo.get("vitrales", false) else ""


## Fondo con el que empieza un capítulo: el suyo, o el fondo por defecto (el tren).
func fondo_inicial_de_capitulo(id_capitulo: String) -> String:
	var fondo := str(obtener_capitulo(id_capitulo).get("fondo", ""))
	return fondo if fondo != "" else fondo_por_defecto


## Paisaje con el que empieza un capítulo: el suyo, el de su estación o el de la vía.
func paisaje_inicial_de_capitulo(id_capitulo: String) -> String:
	var paisaje := str(obtener_capitulo(id_capitulo).get("paisaje", ""))
	if paisaje != "":
		return paisaje
	var estacion := estacion_de_capitulo(id_capitulo)
	paisaje = str(estacion.get("paisaje", estacion.get("id", "")))
	return paisaje if paisajes.has(paisaje) else paisaje_por_defecto


func obtener_personaje(id_personaje: String) -> Dictionary:
	return personajes.get(id_personaje, {})


func nombre_personaje(id_personaje: String) -> String:
	return str(obtener_personaje(id_personaje).get("nombre", ""))


## Texto que describe una expresión facial («sonríe», «frunce el ceño»...).
func describir_expresion(id_expresion: String) -> String:
	return str(expresiones.get(id_expresion, ""))


## El mapa, el guardado y las paradas completadas usan el mismo id para la estación y su
## capítulo, así que el archivo del capítulo debe llamarse como la estación.
static func validar_estaciones(lista: Array) -> PackedStringArray:
	var problemas: PackedStringArray = []
	for estacion in lista:
		var capitulo = estacion.get("capitulo")
		if capitulo is String and capitulo != str(estacion.get("id", "")):
			problemas.append("La estación «%s» usa el capítulo «%s»: el archivo debe ser contenido/capitulos/%s.json." % [estacion.get("id", ""), capitulo, estacion.get("id", "")])
	return problemas


## Revisa que un capítulo esté bien formado. Devuelve una lista de problemas legibles.
func validar_capitulo(capitulo: Dictionary) -> PackedStringArray:
	var problemas: PackedStringArray = []
	var nodos: Dictionary = capitulo.get("nodos", {})
	var inicio := str(capitulo.get("inicio", ""))
	if not nodos.has(inicio):
		problemas.append("El nodo de inicio «%s» no existe." % inicio)
	problemas.append_array(_validar_escena("capítulo", capitulo))
	for id_nodo in nodos:
		var nodo: Dictionary = nodos[id_nodo]
		var tipo := str(nodo.get("tipo", "dialogo"))
		if not tipo in TIPOS_NODO:
			problemas.append("Nodo «%s»: tipo desconocido «%s»." % [id_nodo, tipo])
		var personaje := str(nodo.get("personaje", ""))
		if personaje != "" and not personajes.has(personaje):
			problemas.append("Nodo «%s»: personaje desconocido «%s»." % [id_nodo, personaje])
		problemas.append_array(_validar_escena("Nodo «%s»" % id_nodo, nodo))
		var destinos: Array = []
		match tipo:
			"dialogo", "efecto", "ordenar", "atrapar", "disparar", "clasificar", "memoria":
				destinos.append(nodo.get("siguiente", ""))
			"condicion":
				destinos.append(nodo.get("entonces", ""))
				destinos.append(nodo.get("sino", ""))
			"eleccion":
				var opciones: Array = nodo.get("opciones", [])
				if opciones.is_empty():
					problemas.append("Nodo «%s»: la elección no tiene opciones." % id_nodo)
				for opcion in opciones:
					destinos.append(opcion.get("siguiente", ""))
					problemas.append_array(_validar_efectos(id_nodo, opcion.get("efectos", {})))
					problemas.append_array(_validar_vocabulario(id_nodo, opcion.get("vocabulario", [])))
		for destino in destinos:
			if not nodos.has(str(destino)):
				problemas.append("Nodo «%s»: el destino «%s» no existe." % [id_nodo, destino])
		problemas.append_array(_validar_efectos(id_nodo, nodo.get("efectos", {})))
		problemas.append_array(_validar_efectos(id_nodo, nodo.get("efectos_primer_intento", {})))
		var segun_resultado: Dictionary = nodo.get("efectos_segun_resultado", {})
		for nivel in segun_resultado:
			if not nivel in ["excelente", "bien", "con_ayuda"]:
				problemas.append("Nodo «%s»: nivel de resultado desconocido «%s»." % [id_nodo, nivel])
			problemas.append_array(_validar_efectos(id_nodo, segun_resultado[nivel]))
		problemas.append_array(_validar_vocabulario(id_nodo, nodo.get("vocabulario", [])))
		if tipo == "ordenar":
			var palabras: Array = nodo.get("palabras", [])
			var respuestas: Array = nodo.get("respuestas_validas", [])
			if palabras.is_empty() or respuestas.is_empty():
				problemas.append("Nodo «%s»: el ejercicio necesita «palabras» y «respuestas_validas»." % id_nodo)
			for respuesta in respuestas:
				if respuesta.size() != palabras.size():
					problemas.append("Nodo «%s»: una respuesta válida no usa todas las palabras." % id_nodo)
		if MinijuegoArcade.es_tipo_arcade(tipo):
			for problema in MinijuegoArcade.validar_nodo(nodo):
				problemas.append("Nodo «%s»: %s." % [id_nodo, problema])
	return problemas


## Comprueba que «fondo» y «paisaje» (si están) existan en contenido/fondos.json, que
## «sonido» (si está) exista en audio/sfx/, y que
## «transicion» (si está) sea una conocida: "negro" (fundido a negro y vuelta).
func _validar_escena(donde: String, datos: Dictionary) -> PackedStringArray:
	var problemas: PackedStringArray = []
	var fondo := str(datos.get("fondo", ""))
	if fondo != "" and not fondos.has(fondo):
		problemas.append("%s: fondo desconocido «%s»." % [donde, fondo])
	var paisaje := str(datos.get("paisaje", ""))
	if paisaje != "" and not paisajes.has(paisaje):
		problemas.append("%s: paisaje desconocido «%s»." % [donde, paisaje])
	if datos.has("sonido") and not Sonidos.existe(str(datos["sonido"])):
		problemas.append("%s: sonido desconocido «%s» (falta audio/sfx/%s.ogg)." % [donde, datos["sonido"], datos["sonido"]])
	var transicion := str(datos.get("transicion", ""))
	if transicion != "" and transicion != "negro":
		problemas.append("%s: transición desconocida «%s» (usa \"negro\")." % [donde, transicion])
	if datos.has("retrato") and not str(datos["retrato"]) in ReproductorDialogo.POSICIONES_RETRATO_VALIDAS:
		problemas.append("%s: «retrato» debe ser \"izquierda\", \"derecha\" u \"oculto\"." % donde)
	if datos.has("rotulo") and (not datos["rotulo"] is Array or transicion != "negro"):
		problemas.append("%s: «rotulo» debe ser una lista de líneas y va con \"transicion\": \"negro\"." % donde)
	elif datos.has("rotulo"):
		for linea in datos["rotulo"]:
			if not (linea is String or (linea is Dictionary and linea.has("texto"))):
				problemas.append("%s: cada línea del «rotulo» es un texto o {\"texto\": ..., \"luego\": ...}." % donde)
				break
	return problemas


func _validar_efectos(id_nodo: String, efectos: Dictionary) -> PackedStringArray:
	var problemas: PackedStringArray = []
	for id_personaje in efectos.get("vinculos", {}).keys() + efectos.get("conocer", []):
		if not personajes.has(id_personaje):
			problemas.append("Nodo «%s»: vínculo con personaje desconocido «%s»." % [id_nodo, id_personaje])
	for id_recuerdo in efectos.get("recuerdos", []):
		if not recuerdos.has(id_recuerdo):
			problemas.append("Nodo «%s»: recuerdo desconocido «%s»." % [id_nodo, id_recuerdo])
	problemas.append_array(_validar_vocabulario(id_nodo, efectos.get("vocabulario", [])))
	return problemas


func _validar_vocabulario(id_nodo: String, ids: Array) -> PackedStringArray:
	var problemas: PackedStringArray = []
	for id_vocablo in ids:
		if not vocabulario.has(id_vocablo):
			problemas.append("Nodo «%s»: término de vocabulario desconocido «%s»." % [id_nodo, id_vocablo])
	return problemas


func _registrar_error(mensaje: String) -> void:
	errores.append(mensaje)
	push_error("Contenido: " + mensaje)
