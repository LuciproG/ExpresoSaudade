extends Control
## Minijuego de ordenar palabras para formar una frase en portugués.
##
## Los datos salen del nodo «ordenar» del capítulo (ver README). Los errores no castigan:
## el pasajero reacciona, se ofrece una pista y, tras varios intentos, se puede ver la solución.

signal terminado(resultado: Dictionary)

## Intentos fallidos tras los que aparece el botón «Ver solución».
const INTENTOS_PARA_SOLUCION := 3

var _datos: Dictionary = {}
var _intentos := 0
var _pistas_usadas := 0
var _solucion_vista := false
var _resuelto := false
var _indice_reaccion := 0

@onready var _titulo: Label = %Titulo
@onready var _consigna: Label = %Consigna
@onready var _significado: Label = %Significado
@onready var _zona_frase = %ZonaFrase
@onready var _zona_banco = %ZonaBanco
@onready var _reaccion: Label = %Reaccion
@onready var _reaccion_traduccion: Label = %ReaccionTraduccion
@onready var _pista: Label = %Pista
@onready var _boton_pista: Button = %PedirPista
@onready var _boton_devolver: Button = %Devolver
@onready var _boton_solucion: Button = %Solucion
@onready var _boton_comprobar: Button = %Comprobar
@onready var _boton_continuar: Button = %Continuar


func _ready() -> void:
	_boton_pista.pressed.connect(_pedir_pista)
	_boton_devolver.pressed.connect(_devolver_palabras)
	_boton_solucion.pressed.connect(_ver_solucion)
	_boton_comprobar.pressed.connect(_comprobar)
	_boton_continuar.pressed.connect(_continuar)
	Preferencias.preferencias_cambiadas.connect(_actualizar_traducciones)


## Prepara el ejercicio con los datos del nodo y lo muestra.
func iniciar(datos: Dictionary) -> void:
	_datos = datos
	_intentos = 0
	_pistas_usadas = 0
	_solucion_vista = false
	_resuelto = false
	_indice_reaccion = 0
	_titulo.text = str(datos.get("titulo", "Arma la frase"))
	_consigna.text = str(datos.get("consigna", "Ordena las palabras."))
	_significado.text = "Significado: " + str(datos.get("traduccion", ""))
	_reaccion.text = ""
	_reaccion_traduccion.text = ""
	_pista.text = ""
	_zona_frase.vaciar()
	_zona_banco.vaciar()
	var palabras: Array = datos.get("palabras", []).duplicate()
	_barajar(palabras)
	for palabra in palabras:
		var ficha := FichaPalabra.new(str(palabra))
		ficha.pulsada.connect(_al_pulsar_ficha)
		_zona_banco.add_child(ficha)
	_poner_estado_botones()
	_actualizar_traducciones()
	show()
	if _zona_banco.get_child_count() > 0:
		_zona_banco.get_child(0).grab_focus.call_deferred()


func _barajar(palabras: Array) -> void:
	# Se evita que el banco aparezca ya ordenado como una respuesta válida.
	for _i in 10:
		palabras.shuffle()
		if _buscar_respuesta(palabras).is_empty():
			return


func _al_pulsar_ficha(ficha: FichaPalabra) -> void:
	if _resuelto:
		return
	var destino = _zona_banco if ficha.get_parent() == _zona_frase else _zona_frase
	destino.recibir_ficha(ficha)
	ficha.grab_focus.call_deferred()


func _devolver_palabras() -> void:
	for ficha in _zona_frase.get_children():
		_zona_banco.recibir_ficha(ficha)


func _comprobar() -> void:
	var frase: Array = _zona_frase.palabras()
	if frase.is_empty():
		_mostrar_reaccion({}, "Arrastra palabras hasta «Tu frase» o haz clic en ellas.")
		return
	if _zona_banco.get_child_count() > 0:
		# No cuenta como intento: solo se recuerda que faltan palabras.
		_mostrar_reaccion({}, "Todavía quedan palabras en el banco. Usa todas para armar la frase.")
		return
	_intentos += 1

	# 1) Respuestas válidas: se acepta y se felicita.
	if not _buscar_respuesta(frase).is_empty():
		_resolver(_datos.get("reaccion_exito", {}), "")
		return
	# 2) Variantes conocidas: algunas también son correctas (con un matiz), otras no.
	for variante in _datos.get("variantes", []):
		if _normalizar(variante.get("frase", [])) == _normalizar(frase):
			if variante.get("valida", false):
				_resolver(variante.get("reaccion", {}), str(variante.get("nota", "")))
			else:
				_mostrar_reaccion(variante.get("reaccion", {}), str(variante.get("pista", "")))
				_tras_fallo()
			return
	# 3) Error genérico: reacción del personaje y una pista sobre lo que ya está bien.
	var reacciones: Array = _datos.get("reacciones_error", [])
	var reaccion: Dictionary = {}
	if not reacciones.is_empty():
		reaccion = reacciones[_indice_reaccion % reacciones.size()]
		_indice_reaccion += 1
	_mostrar_reaccion(reaccion, _pista_por_posicion(frase))
	_tras_fallo()


func _tras_fallo() -> void:
	if _intentos >= INTENTOS_PARA_SOLUCION:
		_boton_solucion.show()


func _pista_por_posicion(frase: Array) -> String:
	var respuesta: Array = _datos.get("respuestas_validas", [[]])[0]
	var aciertos := 0
	for i in mini(frase.size(), respuesta.size()):
		if str(frase[i]).to_lower() != str(respuesta[i]).to_lower():
			break
		aciertos += 1
	if aciertos == 0:
		return "Revisa cómo empieza la frase. Puedes pedir una pista."
	return "Las primeras %d palabras ya están en su sitio. Revisa lo que sigue." % aciertos


func _pedir_pista() -> void:
	var pistas: Array = _datos.get("pistas", [])
	var respuesta: Array = _datos.get("respuestas_validas", [[]])[0]
	if _pistas_usadas < pistas.size():
		_pista.text = "Pista: " + str(pistas[_pistas_usadas])
	elif _pistas_usadas - pistas.size() < respuesta.size():
		var posicion := _pistas_usadas - pistas.size()
		_pista.text = "Pista: la palabra número %d es «%s»." % [posicion + 1, respuesta[posicion]]
	else:
		_pista.text = "Ya no quedan más pistas. Puedes ver la solución."
		_boton_solucion.show()
	_pistas_usadas += 1


## Coloca las fichas en el orden de la primera respuesta válida.
func _ver_solucion() -> void:
	_devolver_palabras()
	var respuesta: Array = _datos.get("respuestas_validas", [[]])[0]
	for palabra in respuesta:
		for ficha in _zona_banco.get_children():
			if ficha.palabra.to_lower() == str(palabra).to_lower():
				_zona_frase.recibir_ficha(ficha)
				break
	_solucion_vista = true
	_resolver(_datos.get("reaccion_con_ayuda", _datos.get("reaccion_exito", {})), "")


func _resolver(reaccion: Dictionary, nota: String) -> void:
	_resuelto = true
	_mostrar_reaccion(reaccion, nota)
	_poner_estado_botones()
	_boton_continuar.grab_focus.call_deferred()


func _continuar() -> void:
	hide()
	terminado.emit({
		"primer_intento": _intentos == 1 and _pistas_usadas == 0 and not _solucion_vista,
		"intentos": _intentos,
		"pistas_usadas": _pistas_usadas,
		"solucion_vista": _solucion_vista,
	})


## Muestra la reacción del personaje ({"personaje", "texto", "traduccion"}) y una pista.
func _mostrar_reaccion(reaccion: Dictionary, pista: String) -> void:
	if reaccion.is_empty():
		_reaccion.text = ""
		_reaccion_traduccion.text = ""
	else:
		var nombre := Contenido.nombre_personaje(str(reaccion.get("personaje", "")))
		var gesto := Contenido.describir_expresion(str(reaccion.get("expresion", "")))
		var prefijo := nombre
		if gesto != "":
			prefijo += " (%s)" % gesto
		_reaccion.text = "%s: «%s»" % [prefijo, reaccion.get("texto", "")] if prefijo != "" else str(reaccion.get("texto", ""))
		_reaccion_traduccion.text = str(reaccion.get("traduccion", ""))
	_pista.text = pista
	_actualizar_traducciones()


func _poner_estado_botones() -> void:
	_boton_comprobar.visible = not _resuelto
	_boton_pista.visible = not _resuelto
	_boton_devolver.visible = not _resuelto
	_boton_continuar.visible = _resuelto
	if _resuelto or _intentos < INTENTOS_PARA_SOLUCION:
		_boton_solucion.hide()


func _actualizar_traducciones() -> void:
	_significado.visible = Preferencias.mostrar_traducciones
	_reaccion_traduccion.visible = Preferencias.mostrar_traducciones and _reaccion_traduccion.text != ""


## Devuelve la respuesta válida que coincide con la frase, o un arreglo vacío.
func _buscar_respuesta(frase: Array) -> Array:
	var normalizada := _normalizar(frase)
	for respuesta in _datos.get("respuestas_validas", []):
		if _normalizar(respuesta) == normalizada:
			return respuesta
	return []


func _normalizar(frase: Array) -> String:
	var partes: PackedStringArray = []
	for palabra in frase:
		partes.append(str(palabra).to_lower().strip_edges())
	return " ".join(partes)
