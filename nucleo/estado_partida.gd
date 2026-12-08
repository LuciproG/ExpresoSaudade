extends Node
## Estado de la partida en curso.
##
## Guarda los vínculos con cada personaje, el vocabulario descubierto, los recuerdos
## desbloqueados, las marcas de decisiones y la posición en la historia. No sabe nada de
## archivos: Guardado se encarga de convertir este estado en JSON y viceversa.

signal vinculo_cambiado(id_personaje: String, valor: int, diferencia: int)
signal vocabulario_descubierto(id_vocablo: String)
signal recuerdo_desbloqueado(id_recuerdo: String)
## Se añadió una entrada al historial de diálogos.
signal historial_ampliado(entrada: Dictionary)

const VERSION_ESTADO := 1
const ESTACION_INICIAL := "cais_do_sodre"
const VINCULO_MINIMO := 0
const VINCULO_MAXIMO := 10
## Valor con el que empieza el vínculo al conocer a un personaje (deja margen para bajar).
const VINCULO_INICIAL := 2

## Nombre de cada tramo del medidor de vínculo, de menor a mayor: [valor mínimo, nombre].
const NIVELES_VINCULO := [[0, "Distante"], [3, "Cordial"], [6, "Cercano"], [9, "Amistad"]]
## Entradas máximas del historial de diálogos. Al pasarse, se olvidan las más antiguas.
const MAXIMO_HISTORIAL := 400
## Tipos de entrada del historial: «linea» (alguien habla o narra), «opcion» (lo que eligió
## el jugador), «parada» (empieza un capítulo) y «fin» (cierre de capítulo).
const TIPOS_HISTORIAL := ["linea", "opcion", "parada", "fin"]

## Indica si hay una partida cargada o empezada.
var en_partida := false
## Personaje -> valor del vínculo (0 a 10). Un personaje aparece aquí desde que se conoce.
var vinculos: Dictionary = {}
## Término -> número de veces que se escuchó o usó.
var vocabulario: Dictionary = {}
var recuerdos: Array = []
## Marcas de decisiones tomadas (por ejemplo, «saludo_formal»). Sirven para condiciones futuras.
var marcas: Dictionary = {}
var estaciones_completadas: Array = []
## Capítulo y nodo donde está el jugador. Vacíos cuando el tren espera en el mapa.
var capitulo_actual := ""
var nodo_actual := ""
## Último nodo cuyo vocabulario ya se registró. Evita contar dos veces una palabra
## al volver a mostrar el mismo diálogo tras cargar una partida.
var nodo_registrado := ""
## Fondo y paisaje (vista tras los vitrales) que se ven ahora. Vacíos = los iniciales del capítulo.
## Se guardan porque un nodo puede cambiarlos y, al cargar, los nodos anteriores no se repiten.
var fondo_actual := ""
var paisaje_actual := ""
## Estado del minijuego en curso (fichas, intentos, pistas...), para retomarlo al cargar.
## Incluye la clave «nodo» con el nodo al que pertenece. Vacío si no hay minijuego abierto.
var estado_minijuego: Dictionary = {}
## Capítulo -> foto de vínculos, recuerdos y marcas justo antes de jugarlo por primera vez.
var estados_previos: Dictionary = {}
## Foto del estado real mientras se repite un capítulo en modo práctica ({} si no se practica).
var respaldo_practica: Dictionary = {}
## Mensajes ya mostrados, del más antiguo al más reciente, para poder releerlos.
## Cada entrada: {"tipo", "personaje", "nombre", "texto", "traduccion"} (ver registrar_en_historial).
var historial: Array = []


func nueva_partida() -> void:
	reiniciar()
	en_partida = true
	iniciar_capitulo(ESTACION_INICIAL)


func reiniciar() -> void:
	en_partida = false
	vinculos.clear()
	vocabulario.clear()
	recuerdos.clear()
	marcas.clear()
	estaciones_completadas.clear()
	capitulo_actual = ""
	nodo_actual = ""
	nodo_registrado = ""
	fondo_actual = ""
	paisaje_actual = ""
	estado_minijuego.clear()
	estados_previos.clear()
	respaldo_practica.clear()
	historial.clear()


# --- Historia -------------------------------------------------------------------------

## Empieza un capítulo. Si ya se completó, se juega en modo práctica: se parte del estado
## que había antes de jugarlo la primera vez y, al terminar, se recupera el estado real.
## Así repetir no acumula vínculo, recuerdos ni decisiones incompatibles.
func iniciar_capitulo(id_capitulo: String) -> void:
	var capitulo := Contenido.obtener_capitulo(id_capitulo)
	capitulo_actual = id_capitulo if not capitulo.is_empty() else ""
	nodo_actual = str(capitulo.get("inicio", ""))
	nodo_registrado = ""
	fondo_actual = ""
	paisaje_actual = ""
	estado_minijuego.clear()
	if capitulo_actual == "":
		return
	if estacion_completada(id_capitulo) and estados_previos.has(id_capitulo):
		respaldo_practica = _foto()
		_aplicar_foto(estados_previos[id_capitulo])
	else:
		respaldo_practica = {}
		estados_previos[id_capitulo] = _foto()
	var practica := " (práctica)" if en_practica() else ""
	registrar_en_historial("parada", "", "", str(capitulo.get("titulo", id_capitulo)) + practica)


func en_practica() -> bool:
	return not respaldo_practica.is_empty()


func completar_capitulo() -> void:
	if en_practica():
		_aplicar_foto(respaldo_practica)
		respaldo_practica = {}
	elif capitulo_actual != "" and not capitulo_actual in estaciones_completadas:
		estaciones_completadas.append(capitulo_actual)
	capitulo_actual = ""
	nodo_actual = ""
	nodo_registrado = ""
	fondo_actual = ""
	paisaje_actual = ""
	estado_minijuego.clear()


## Copia de lo que cambia al jugar un capítulo (el vocabulario aprendido no se deshace).
func _foto() -> Dictionary:
	return {"vinculos": vinculos.duplicate(), "recuerdos": recuerdos.duplicate(), "marcas": marcas.keys()}


func _aplicar_foto(foto: Dictionary) -> void:
	vinculos.clear()
	var foto_vinculos: Dictionary = foto.get("vinculos", {})
	for id_personaje in foto_vinculos:
		vinculos[str(id_personaje)] = clampi(int(foto_vinculos[id_personaje]), VINCULO_MINIMO, VINCULO_MAXIMO)
	recuerdos.clear()
	for id_recuerdo in foto.get("recuerdos", []):
		recuerdos.append(str(id_recuerdo))
	marcas.clear()
	for id_marca in foto.get("marcas", []):
		marcas[str(id_marca)] = true


func _foto_valida(foto: Variant) -> bool:
	return foto is Dictionary and foto.get("vinculos") is Dictionary and foto.get("recuerdos") is Array and foto.get("marcas") is Array


func estacion_completada(id_estacion: String) -> bool:
	return id_estacion in estaciones_completadas


# --- Historial de diálogos -----------------------------------------------------------

## Añade un mensaje al historial. «nombre» se guarda tal como se mostró (por ejemplo,
## «Carlos (vídeo en la TV)»), así el historial no cambia si luego se renombra un personaje.
func registrar_en_historial(tipo: String, id_personaje: String, nombre: String, texto: String, traduccion := "") -> void:
	var entrada := {"tipo": tipo, "personaje": id_personaje, "nombre": nombre, "texto": texto, "traduccion": traduccion}
	historial.append(entrada)
	while historial.size() > MAXIMO_HISTORIAL:
		historial.pop_front()
	historial_ampliado.emit(entrada)


## Convierte una entrada leída de un archivo en una válida, o devuelve {} si no sirve.
static func _entrada_historial_valida(entrada: Variant) -> Dictionary:
	if not entrada is Dictionary or not str(entrada.get("tipo", "")) in TIPOS_HISTORIAL:
		return {}
	var limpia := {}
	for clave in ["tipo", "personaje", "nombre", "texto", "traduccion"]:
		var valor = entrada.get(clave, "")
		limpia[clave] = valor if valor is String else ""
	return limpia


# --- Vínculos, vocabulario, recuerdos y marcas ------------------------------------

func conoce_a(id_personaje: String) -> bool:
	return vinculos.has(id_personaje)


func obtener_vinculo(id_personaje: String) -> int:
	return int(vinculos.get(id_personaje, 0))


## Registra que el jugador conoce a un personaje, con el vínculo inicial. No cambia un vínculo existente.
func conocer(id_personaje: String) -> void:
	if conoce_a(id_personaje):
		return
	vinculos[id_personaje] = VINCULO_INICIAL
	vinculo_cambiado.emit(id_personaje, VINCULO_INICIAL, 0)


func cambiar_vinculo(id_personaje: String, diferencia: int) -> void:
	conocer(id_personaje)
	var anterior := obtener_vinculo(id_personaje)
	var nuevo := clampi(anterior + diferencia, VINCULO_MINIMO, VINCULO_MAXIMO)
	vinculos[id_personaje] = nuevo
	vinculo_cambiado.emit(id_personaje, nuevo, nuevo - anterior)


static func nombre_nivel_vinculo(valor: int) -> String:
	var nombre := ""
	for nivel in NIVELES_VINCULO:
		if valor >= nivel[0]:
			nombre = nivel[1]
	return nombre


func registrar_vocablo(id_vocablo: String) -> void:
	var es_nuevo := not vocabulario.has(id_vocablo)
	vocabulario[id_vocablo] = int(vocabulario.get(id_vocablo, 0)) + 1
	if es_nuevo:
		vocabulario_descubierto.emit(id_vocablo)


func desbloquear_recuerdo(id_recuerdo: String) -> void:
	if id_recuerdo in recuerdos:
		return
	recuerdos.append(id_recuerdo)
	recuerdo_desbloqueado.emit(id_recuerdo)


func tiene_recuerdo(id_recuerdo: String) -> bool:
	return id_recuerdo in recuerdos


func poner_marca(id_marca: String) -> void:
	marcas[id_marca] = true


func tiene_marca(id_marca: String) -> bool:
	return marcas.has(id_marca)


## Aplica los efectos descritos en el contenido. Formato:
## {"conocer": ["personaje"], "vinculos": {"personaje": 2}, "vocabulario": ["bom_dia"],
##  "recuerdos": ["id"], "marcas": ["id"]}
func aplicar_efectos(efectos: Dictionary) -> void:
	for id_personaje in efectos.get("conocer", []):
		conocer(id_personaje)
	var cambios_vinculo: Dictionary = efectos.get("vinculos", {})
	for id_personaje in cambios_vinculo:
		cambiar_vinculo(id_personaje, int(cambios_vinculo[id_personaje]))
	for id_vocablo in efectos.get("vocabulario", []):
		registrar_vocablo(id_vocablo)
	for id_recuerdo in efectos.get("recuerdos", []):
		desbloquear_recuerdo(id_recuerdo)
	for id_marca in efectos.get("marcas", []):
		poner_marca(id_marca)


## Evalúa una condición del contenido. Todas las claves deben cumplirse. Formato:
## {"vinculo_minimo": {"personaje": 4}, "vinculo_maximo": {"personaje": 1},
##  "marcas": ["id"], "sin_marcas": ["id"], "recuerdos": ["id"]}
func cumple_condicion(condicion: Dictionary) -> bool:
	var minimos: Dictionary = condicion.get("vinculo_minimo", {})
	for id_personaje in minimos:
		if obtener_vinculo(id_personaje) < int(minimos[id_personaje]):
			return false
	var maximos: Dictionary = condicion.get("vinculo_maximo", {})
	for id_personaje in maximos:
		if obtener_vinculo(id_personaje) > int(maximos[id_personaje]):
			return false
	for id_marca in condicion.get("marcas", []):
		if not tiene_marca(id_marca):
			return false
	for id_marca in condicion.get("sin_marcas", []):
		if tiene_marca(id_marca):
			return false
	for id_recuerdo in condicion.get("recuerdos", []):
		if not tiene_recuerdo(id_recuerdo):
			return false
	return true


# --- Conversión para el guardado -----------------------------------------------------

func a_diccionario() -> Dictionary:
	return {
		"version": VERSION_ESTADO,
		"vinculos": vinculos.duplicate(),
		"vocabulario": vocabulario.duplicate(),
		"recuerdos": recuerdos.duplicate(),
		"marcas": marcas.keys(),
		"estaciones_completadas": estaciones_completadas.duplicate(),
		"capitulo_actual": capitulo_actual,
		"nodo_actual": nodo_actual,
		"nodo_registrado": nodo_registrado,
		"fondo_actual": fondo_actual,
		"paisaje_actual": paisaje_actual,
		"estado_minijuego": estado_minijuego.duplicate(true),
		"estados_previos": estados_previos.duplicate(true),
		"respaldo_practica": respaldo_practica.duplicate(true),
		"historial": historial.duplicate(true),
	}


## Restaura el estado desde un diccionario. Devuelve false (sin cambiar nada) si los datos no son válidos.
func desde_diccionario(datos: Dictionary) -> bool:
	if int(datos.get("version", 0)) < 1 or int(datos.get("version", 0)) > VERSION_ESTADO:
		return false
	var claves_diccionario := ["vinculos", "vocabulario"]
	var claves_lista := ["recuerdos", "marcas", "estaciones_completadas"]
	for clave in claves_diccionario:
		if not datos.get(clave) is Dictionary:
			return false
	for clave in claves_lista:
		if not datos.get(clave) is Array:
			return false
	if not datos.get("capitulo_actual") is String or not datos.get("nodo_actual") is String:
		return false
	# Claves opcionales (añadidas después): si faltan se usan valores vacíos.
	var previos = datos.get("estados_previos", {})
	var practica = datos.get("respaldo_practica", {})
	var minijuego = datos.get("estado_minijuego", {})
	var historial_guardado = datos.get("historial", [])
	if not historial_guardado is Array:
		historial_guardado = []
	if not previos is Dictionary or not practica is Dictionary or not minijuego is Dictionary:
		return false
	for id_capitulo in previos:
		if not _foto_valida(previos[id_capitulo]):
			return false
	if not practica.is_empty() and not _foto_valida(practica):
		return false

	reiniciar()
	# JSON convierte los enteros en decimales: se vuelven a convertir aquí.
	for id_personaje in datos["vinculos"]:
		vinculos[str(id_personaje)] = clampi(int(datos["vinculos"][id_personaje]), VINCULO_MINIMO, VINCULO_MAXIMO)
	for id_vocablo in datos["vocabulario"]:
		vocabulario[str(id_vocablo)] = maxi(1, int(datos["vocabulario"][id_vocablo]))
	for id_recuerdo in datos["recuerdos"]:
		recuerdos.append(str(id_recuerdo))
	for id_marca in datos["marcas"]:
		marcas[str(id_marca)] = true
	for id_estacion in datos["estaciones_completadas"]:
		estaciones_completadas.append(str(id_estacion))
	capitulo_actual = datos["capitulo_actual"]
	nodo_actual = datos["nodo_actual"]
	nodo_registrado = str(datos.get("nodo_registrado", ""))
	var fondo = datos.get("fondo_actual", "")
	var paisaje = datos.get("paisaje_actual", "")
	fondo_actual = fondo if fondo is String else ""
	paisaje_actual = paisaje if paisaje is String else ""
	estado_minijuego = minijuego.duplicate(true)
	estados_previos = previos.duplicate(true)
	respaldo_practica = practica.duplicate(true)
	# Un historial dañado no impide cargar: solo se descartan las entradas que no sirven.
	for entrada in historial_guardado.slice(-MAXIMO_HISTORIAL):
		var limpia := _entrada_historial_valida(entrada)
		if not limpia.is_empty():
			historial.append(limpia)
	en_partida = true
	return true
