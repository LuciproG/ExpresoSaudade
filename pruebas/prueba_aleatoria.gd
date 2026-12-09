extends Node
## Jugador aleatorio: juega partidas completas con la pantalla de viaje real, eligiendo al
## azar, abriendo paneles, pulsando Esc, cambiando ajustes y guardando y cargando a mitad.
## Busca bloqueos (el guion no avanza), errores del guion y estados imposibles.
##   godot --headless --path . res://pruebas/prueba_aleatoria.tscn [-- partidas=20 semilla=1]
## Usa carpetas temporales propias: no toca tus partidas ni tus ajustes.

const CARPETA_PRUEBA := "user://prueba_aleatoria"
const PASOS_MAXIMOS := 3000
const RESULTADOS := [
	{"primer_intento": true, "errores": 0, "pistas_usadas": 0, "ayuda_usada": false},
	{"primer_intento": false, "errores": 2, "pistas_usadas": 1, "ayuda_usada": false},
	{"primer_intento": false, "errores": 4, "pistas_usadas": 0, "ayuda_usada": true},
]

var _fallos: PackedStringArray = []
var _viaje: Control
var _azar := RandomNumberGenerator.new()


## Cuenta los errores de script (llamadas a null, índices fuera de rango...). Un error así corta
## la sección en curso sin marcar ningún fallo, así que también hace fallar la prueba.
class RegistroErrores extends Logger:
	var errores_script := 0

	func _log_error(_funcion: String, _archivo: String, _linea: int, _codigo: String, _motivo: String,
			_editor: bool, tipo: int, _pila: Array[ScriptBacktrace]) -> void:
		if tipo == ERROR_TYPE_SCRIPT:
			errores_script += 1


var _registro := RegistroErrores.new()


func _ready() -> void:
	OS.add_logger(_registro)
	process_mode = Node.PROCESS_MODE_ALWAYS
	var partidas := 20
	_azar.seed = 1
	for argumento in OS.get_cmdline_user_args():
		if argumento.begins_with("partidas="):
			partidas = int(argumento.get_slice("=", 1))
		elif argumento.begins_with("semilla="):
			_azar.seed = int(argumento.get_slice("=", 1))
	var carpeta_original := Guardado.carpeta
	var preferencias_originales := Preferencias.ruta_archivo
	Guardado.carpeta = CARPETA_PRUEBA + "/partidas"
	Preferencias.ruta_archivo = CARPETA_PRUEBA + "/preferencias.cfg"
	DirAccess.make_dir_recursive_absolute(CARPETA_PRUEBA)

	for i in partidas:
		await _jugar_partida(i)
	await _aporrear_minijuegos()

	if _viaje:
		_viaje.free()
	Guardado.borrar_todos_los_datos()
	DirAccess.remove_absolute(CARPETA_PRUEBA)
	Guardado.carpeta = carpeta_original
	Preferencias.ruta_archivo = preferencias_originales
	Preferencias.cargar()
	OS.remove_logger(_registro)
	if _registro.errores_script > 0:
		_fallos.append("hubo %d errores de script (ver la consola)" % _registro.errores_script)
	print("Partidas: %d · Fallos: %d" % [partidas, _fallos.size()])
	for fallo in _fallos:
		print("  FALLO: " + fallo)
	print("RESULTADO: " + ("CORRECTO" if _fallos.is_empty() else "CON FALLOS"))
	get_tree().quit(0 if _fallos.is_empty() else 1)


func _fallar(texto: String) -> void:
	var completo := "%s (nodo %s)" % [texto, EstadoPartida.nodo_actual]
	_fallos.append(completo)
	print("  MAL " + completo)


func _abrir_viaje() -> void:
	if _viaje:
		_viaje.queue_free()
		await get_tree().process_frame
	_viaje = (load("res://escenas/juego/viaje.tscn") as PackedScene).instantiate()
	add_child(_viaje)
	await get_tree().process_frame


func _jugar_partida(numero: int) -> void:
	EstadoPartida.nueva_partida()
	await _abrir_viaje()
	var reproductor = _viaje.get_node("%Reproductor")
	var terminado := [false]
	reproductor.capitulo_terminado.connect(func(_id): terminado[0] = true)
	var ultimo_nodo := ""
	var pasos_en_nodo := 0
	var cargas := 0
	for paso in PASOS_MAXIMOS:
		if terminado[0]:
			break
		if reproductor.get_node("%Nombre").text == "Error en el guion":
			_fallar("error en el guion: " + reproductor.get_node("%Texto").text)
			return
		# Un mismo nodo no debería necesitar tantos pasos: el guion se ha bloqueado.
		if EstadoPartida.nodo_actual == ultimo_nodo:
			pasos_en_nodo += 1
			if pasos_en_nodo > 40:
				_fallar("el guion no avanza")
				return
		else:
			ultimo_nodo = EstadoPartida.nodo_actual
			pasos_en_nodo = 0
		_comprobar_invariantes()

		var dado := _azar.randf()
		if dado < 0.03:
			# Guardar y cargar a mitad (como quien sale y vuelve).
			var ranura := _azar.randi_range(1, Guardado.NUMERO_RANURAS)
			var antes := EstadoPartida.a_diccionario()
			if not Guardado.guardar(ranura)["ok"] or not Guardado.cargar(ranura)["ok"]:
				_fallar("no se pudo guardar y cargar")
				return
			var despues := EstadoPartida.a_diccionario()
			if JSON.stringify(antes, "", true) != JSON.stringify(despues, "", true):
				_fallar("cargar no devuelve el mismo estado")
			await _abrir_viaje()
			reproductor = _viaje.get_node("%Reproductor")
			reproductor.capitulo_terminado.connect(func(_id): terminado[0] = true)
			cargas += 1
			continue
		# Durante un fundido a negro el escenario bloquea toda pulsación (también Esc).
		if dado < 0.08 and not _viaje.get_node("%Escenario").en_fundido_a_negro():
			await _abrir_y_cerrar_panel()
			continue
		if dado < 0.10:
			Preferencias.mostrar_traducciones = not Preferencias.mostrar_traducciones
			Preferencias.preferencias_cambiadas.emit()
		await _dar_paso(reproductor)
		await get_tree().process_frame

	if not terminado[0]:
		_fallar("la partida %d no terminó en %d pasos" % [numero, PASOS_MAXIMOS])
		return
	await get_tree().process_frame
	var cierre = _viaje.get_node("%PanelCierre")
	if not cierre.visible:
		_fallar("al terminar no se ve el cierre")
	if not EstadoPartida.estacion_completada("cais_do_sodre"):
		_fallar("la parada no queda completada")
	if EstadoPartida.capitulo_actual != "":
		_fallar("tras el cierre sigue habiendo capítulo en curso")
	# A veces se repite en modo práctica: al terminar debe volver el estado real.
	if _azar.randf() < 0.3:
		var real := JSON.stringify([EstadoPartida.vinculos, EstadoPartida.recuerdos, EstadoPartida.marcas.keys()])
		cierre.get_node("%Repetir").pressed.emit()
		await get_tree().process_frame
		if not EstadoPartida.en_practica():
			_fallar("repetir no entra en modo práctica: capitulo=%s previos=%s completadas=%s" % [EstadoPartida.capitulo_actual, EstadoPartida.estados_previos.keys(), EstadoPartida.estaciones_completadas])
		terminado[0] = false
		for paso in PASOS_MAXIMOS:
			if terminado[0]:
				break
			await _dar_paso(reproductor)
		var tras := JSON.stringify([EstadoPartida.vinculos, EstadoPartida.recuerdos, EstadoPartida.marcas.keys()])
		if real != tras:
			_fallar("la práctica cambió el estado real")
	print("Partida %d: %d cargas · vínculos %s · recuerdos %d · palabras %d" % [numero, cargas, EstadoPartida.vinculos, EstadoPartida.recuerdos.size(), EstadoPartida.vocabulario.size()])


func _dar_paso(reproductor) -> void:
	if reproductor.minijuego_abierto():
		reproductor.forzar_fin_minijuego(RESULTADOS[_azar.randi_range(0, RESULTADOS.size() - 1)])
		return
	var opciones: Control = reproductor.get_node("%PanelOpciones")
	if opciones.visible:
		var botones: Array = []
		for bloque in reproductor.get_node("%Opciones").get_children():
			if not bloque.is_queued_for_deletion():
				botones.append(bloque.get_child(0))
		if botones.is_empty():
			_fallar("una elección sin opciones")
			return
		botones[_azar.randi_range(0, botones.size() - 1)].pressed.emit()
		return
	var siguiente: Button = reproductor.get_node("%Siguiente")
	if siguiente.visible:
		siguiente.pressed.emit()
		if _azar.randf() < 0.5:
			siguiente.pressed.emit()


func _abrir_y_cerrar_panel() -> void:
	var nombres := ["%PanelCuaderno", "%PanelVinculos", "%PanelHistorial", "%PanelMapa"]
	var panel = _viaje.get_node(nombres[_azar.randi_range(0, nombres.size() - 1)])
	panel.abrir()
	await get_tree().process_frame
	var esc := InputEventAction.new()
	esc.action = "ui_cancel"
	esc.pressed = true
	get_viewport().push_input(esc)
	await get_tree().process_frame
	if panel.visible:
		_fallar("Esc no cierra %s" % panel.name)
		panel.cerrar()
	if get_tree().paused:
		_fallar("Esc al cerrar %s también abrió la pausa" % panel.name)
		_viaje.get_node("%MenuPausa").cerrar()


func _comprobar_invariantes() -> void:
	for id_personaje in EstadoPartida.vinculos:
		var valor := EstadoPartida.obtener_vinculo(id_personaje)
		if valor < EstadoPartida.VINCULO_MINIMO or valor > EstadoPartida.VINCULO_MAXIMO:
			_fallar("vínculo fuera de rango: %s = %d" % [id_personaje, valor])
	for id_vocablo in EstadoPartida.vocabulario:
		if not Contenido.vocabulario.has(id_vocablo):
			_fallar("palabra sin entrada en el cuaderno: " + id_vocablo)
	for id_recuerdo in EstadoPartida.recuerdos:
		if not Contenido.recuerdos.has(id_recuerdo):
			_fallar("recuerdo inexistente: " + id_recuerdo)
	if EstadoPartida.historial.size() > EstadoPartida.MAXIMO_HISTORIAL:
		_fallar("el historial supera su máximo")


## Cada minijuego del capítulo recibe clics, teclas y botones al azar durante un rato.
## Luego se pide la ayuda de Carlos (o se termina) y el guion debe seguir.
func _aporrear_minijuegos() -> void:
	var nodos: Dictionary = Contenido.obtener_capitulo("cais_do_sodre")["nodos"]
	for id_nodo in nodos:
		var tipo := str(nodos[id_nodo].get("tipo", ""))
		if not tipo in ["ordenar", "atrapar", "disparar", "clasificar", "memoria"]:
			continue
		EstadoPartida.nueva_partida()
		await _abrir_viaje()
		var reproductor = _viaje.get_node("%Reproductor")
		reproductor.iniciar("cais_do_sodre", id_nodo)
		for i in 10:
			await get_tree().process_frame
		var juego: Control = reproductor.get_node("%Arcade") if tipo != "ordenar" else reproductor.get_node("%Minijuego")
		if not juego.visible:
			_fallar("el minijuego %s no se abrió" % id_nodo)
			continue
		var rect := juego.get_global_rect()
		for paso in 600:
			var dado := _azar.randf()
			if dado < 0.35:
				var clic := InputEventMouseButton.new()
				clic.button_index = MOUSE_BUTTON_LEFT
				clic.position = rect.position + Vector2(_azar.randf(), _azar.randf()) * rect.size
				clic.global_position = clic.position
				clic.pressed = true
				get_viewport().push_input(clic)
				var suelta := clic.duplicate()
				suelta.pressed = false
				get_viewport().push_input(suelta)
			elif dado < 0.75:
				var tecla := InputEventKey.new()
				tecla.keycode = [KEY_LEFT, KEY_RIGHT, KEY_SPACE, KEY_DOWN, KEY_ENTER][_azar.randi_range(0, 4)]
				tecla.physical_keycode = tecla.keycode
				tecla.pressed = true
				get_viewport().push_input(tecla)
				var suelta := tecla.duplicate()
				suelta.pressed = false
				get_viewport().push_input(suelta)
			elif dado < 0.80:
				# Botones del marco (Empezar, Pista, Devolver, Comprobar...), si se ven.
				var botones := juego.find_children("*", "Button", true, false).filter(
					func(b): return b.is_visible_in_tree() and not b.disabled and b.name != "Continuar" and b.name != "Ayuda")
				if not botones.is_empty():
					botones[_azar.randi_range(0, botones.size() - 1)].pressed.emit()
			elif dado < 0.81:
				_viaje.get_node("%PanelCuaderno").abrir()
				await get_tree().process_frame
				_viaje.get_node("%PanelCuaderno").cerrar()
			await get_tree().process_frame
			if not juego.visible:
				break
		var resumen := "errores %s, intentos %s, resuelto %s" % [juego.get("_errores"), juego.get("_intentos"), juego.get("_resuelto")]
		if juego.visible:
			var ayuda := juego.find_child("Ayuda", true, false) as Button
			if ayuda and ayuda.is_visible_in_tree():
				ayuda.pressed.emit()
				for i in 5:
					await get_tree().process_frame
			var continuar := juego.find_child("Continuar", true, false) as Button
			if continuar and continuar.is_visible_in_tree():
				continuar.pressed.emit()
			else:
				reproductor.forzar_fin_minijuego(RESULTADOS[2])
		await get_tree().process_frame
		if reproductor.minijuego_abierto() and EstadoPartida.nodo_actual == id_nodo:
			_fallar("el minijuego %s no se cerró" % id_nodo)
		elif reproductor.get_node("%Nombre").text == "Error en el guion":
			_fallar("tras %s el guion falla" % id_nodo)
		else:
			print("Minijuego %s aporreado sin problemas (%s)" % [id_nodo, resumen])
