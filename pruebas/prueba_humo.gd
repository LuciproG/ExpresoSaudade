extends Node
## Prueba de humo automática. Ejecutar desde la carpeta del proyecto:
##   godot --headless --path . res://pruebas/prueba_humo.tscn
## Termina con código 0 si todo pasa y 1 si algo falla. Usa carpetas temporales propias,
## así que no toca tus partidas ni tus preferencias reales.

const CARPETA_PRUEBA := "user://prueba_humo"

var _fallos: PackedStringArray = []
var _comprobaciones := 0


func _ready() -> void:
	# Aislar guardado y preferencias de los datos reales del jugador.
	var carpeta_original := Guardado.carpeta
	var preferencias_originales := Preferencias.ruta_archivo
	Guardado.carpeta = CARPETA_PRUEBA + "/partidas"
	Preferencias.ruta_archivo = CARPETA_PRUEBA + "/preferencias.cfg"
	DirAccess.make_dir_recursive_absolute(CARPETA_PRUEBA)

	_probar_contenido()
	_probar_fondos()
	_probar_recorrido_capitulo()
	_probar_guardado_y_carga()
	_probar_modo_practica()
	_probar_archivos_danados()
	_probar_preferencias()
	_probar_borrado()
	await _probar_escenas()
	await _probar_escenario()
	await _probar_minijuego()

	Guardado.borrar_todos_los_datos()
	DirAccess.remove_absolute(CARPETA_PRUEBA)
	Guardado.carpeta = carpeta_original
	Preferencias.ruta_archivo = preferencias_originales
	Preferencias.cargar()

	print("")
	print("Comprobaciones: %d · Fallos: %d" % [_comprobaciones, _fallos.size()])
	for fallo in _fallos:
		print("  FALLO: " + fallo)
	print("RESULTADO: " + ("CORRECTO" if _fallos.is_empty() else "CON FALLOS"))
	get_tree().quit(0 if _fallos.is_empty() else 1)


func _comprobar(condicion: bool, descripcion: String) -> void:
	_comprobaciones += 1
	if condicion:
		print("  ok  " + descripcion)
	else:
		_fallos.append(descripcion)
		print("  MAL " + descripcion)


func _probar_contenido() -> void:
	print("Contenido")
	Contenido.cargar_todo()
	_comprobar(Contenido.estaciones.size() == 5, "hay cinco estaciones")
	_comprobar(Contenido.personajes.has("carlos"), "existe Carlos")
	_comprobar(Contenido.vocabulario.size() > 10, "hay vocabulario")
	var capitulo := Contenido.obtener_capitulo("cais_do_sodre")
	_comprobar(not capitulo.is_empty(), "se carga el capítulo de Cais do Sodré")
	var problemas := Contenido.validar_capitulo(capitulo)
	_comprobar(problemas.is_empty(), "el capítulo no tiene referencias rotas %s" % str(problemas))
	_comprobar(Contenido.errores.is_empty(), "no hubo errores de lectura %s" % str(Contenido.errores))
	_comprobar(not Contenido.existe_capitulo("alfama"), "Alfama aún no tiene contenido")


func _probar_fondos() -> void:
	print("Fondos")
	_comprobar(Contenido.fondos.has("tren_interior"), "existe el fondo del interior del tren")
	_comprobar(bool(Contenido.obtener_fondo("tren_interior").get("vitrales", false)), "el tren tiene vitrales para ver el paisaje")
	_comprobar(Contenido.fondos.has("menu_principal"), "existe el fondo del menú principal")
	_comprobar(Contenido.paisajes.has(Contenido.paisaje_por_defecto), "existe el paisaje por defecto (en la vía)")
	var sin_paisaje: PackedStringArray = []
	for estacion in Contenido.estaciones:
		if not Contenido.paisajes.has(str(estacion.get("paisaje", ""))):
			sin_paisaje.append(str(estacion.get("id", "")))
	_comprobar(sin_paisaje.is_empty(), "cada estación tiene un paisaje definido %s" % str(sin_paisaje))
	_comprobar(Contenido.fondo_inicial_de_capitulo("cais_do_sodre") == "tren_interior", "Cais do Sodré empieza en el tren")
	_comprobar(Contenido.paisaje_inicial_de_capitulo("cais_do_sodre") == "en_la_via", "Cais do Sodré empieza en la vía")
	var malo := {"inicio": "a", "fondo": "no_existe", "nodos": {"a": {"tipo": "fin", "paisaje": "tampoco"}}}
	_comprobar(Contenido.validar_capitulo(malo).size() == 2, "se detectan fondos y paisajes desconocidos")


## Simula decisiones aplicando los mismos efectos que el reproductor.
func _probar_recorrido_capitulo() -> void:
	print("Recorrido del capítulo")
	var nodos: Dictionary = Contenido.obtener_capitulo("cais_do_sodre")["nodos"]
	# Camino amable: saludo formal, ánimo y minijuego al primer intento.
	EstadoPartida.nueva_partida()
	_comprobar(EstadoPartida.capitulo_actual == "cais_do_sodre", "la partida nueva empieza en Cais do Sodré")
	EstadoPartida.aplicar_efectos(nodos["conocer_raimundo"]["efectos"])
	_comprobar(EstadoPartida.obtener_vinculo("seu_raimundo") == EstadoPartida.VINCULO_INICIAL, "conocer a Raimundo da el vínculo inicial")
	EstadoPartida.aplicar_efectos(nodos["eleccion_saludo"]["opciones"][0]["efectos"])
	EstadoPartida.aplicar_efectos(nodos["eleccion_pesca"]["opciones"][0]["efectos"])
	_comprobar(EstadoPartida.cumple_condicion(nodos["condicion_amistad"]["si"]), "el camino amable llega al cierre amistoso")
	# Camino frío: saludo seco e indiferencia.
	EstadoPartida.nueva_partida()
	EstadoPartida.aplicar_efectos(nodos["conocer_raimundo"]["efectos"])
	EstadoPartida.aplicar_efectos(nodos["eleccion_saludo"]["opciones"][2]["efectos"])
	EstadoPartida.aplicar_efectos(nodos["eleccion_pesca"]["opciones"][2]["efectos"])
	_comprobar(not EstadoPartida.cumple_condicion(nodos["condicion_amistad"]["si"]), "el camino frío no llega al cierre amistoso")
	_comprobar(not EstadoPartida.cumple_condicion(nodos["condicion_cordial"]["si"]), "el camino frío llega al cierre frío")
	_comprobar(EstadoPartida.tiene_marca("saludo_seco"), "se registra la marca de la decisión")


func _probar_guardado_y_carga() -> void:
	print("Guardado y carga")
	EstadoPartida.nueva_partida()
	EstadoPartida.cambiar_vinculo("seu_raimundo", 3)
	EstadoPartida.registrar_vocablo("bom_dia")
	EstadoPartida.desbloquear_recuerdo("foto_itapua")
	EstadoPartida.nodo_actual = "raimundo_2"
	var resultado := Guardado.guardar(1)
	_comprobar(resultado["ok"], "se guarda en la ranura 1")
	var vinculo := EstadoPartida.obtener_vinculo("seu_raimundo")
	EstadoPartida.reiniciar()
	resultado = Guardado.cargar(1)
	_comprobar(resultado["ok"], "se carga la ranura 1")
	_comprobar(EstadoPartida.obtener_vinculo("seu_raimundo") == vinculo, "el vínculo se conserva")
	_comprobar(typeof(EstadoPartida.vinculos["seu_raimundo"]) == TYPE_INT, "el vínculo vuelve a ser entero")
	_comprobar(EstadoPartida.vocabulario.has("bom_dia"), "el vocabulario se conserva")
	_comprobar(EstadoPartida.tiene_recuerdo("foto_itapua"), "los recuerdos se conservan")
	_comprobar(EstadoPartida.nodo_actual == "raimundo_2", "la posición en la historia se conserva")
	_comprobar(Guardado.ranura_mas_reciente() == 1, "Continuar encuentra la ranura 1")
	_comprobar(not Guardado.cargar(2)["ok"], "una ranura vacía no se carga")


## Repetir un capítulo completado no debe acumular vínculo, recuerdos ni marcas.
func _probar_modo_practica() -> void:
	print("Modo práctica")
	var nodos: Dictionary = Contenido.obtener_capitulo("cais_do_sodre")["nodos"]
	EstadoPartida.nueva_partida()
	EstadoPartida.aplicar_efectos(nodos["conocer_raimundo"]["efectos"])
	EstadoPartida.aplicar_efectos(nodos["eleccion_saludo"]["opciones"][0]["efectos"])
	EstadoPartida.completar_capitulo()
	var vinculo_real := EstadoPartida.obtener_vinculo("seu_raimundo")
	_comprobar(EstadoPartida.estacion_completada("cais_do_sodre"), "el capítulo queda completado")
	EstadoPartida.iniciar_capitulo("cais_do_sodre")
	_comprobar(EstadoPartida.en_practica(), "repetir una parada completada entra en modo práctica")
	_comprobar(not EstadoPartida.conoce_a("seu_raimundo"), "la práctica parte del estado previo al capítulo")
	# Guardar y cargar en mitad de la práctica conserva el respaldo.
	Guardado.guardar(1)
	EstadoPartida.reiniciar()
	Guardado.cargar(1)
	_comprobar(EstadoPartida.en_practica(), "la práctica sobrevive a guardar y cargar")
	EstadoPartida.aplicar_efectos(nodos["conocer_raimundo"]["efectos"])
	EstadoPartida.aplicar_efectos(nodos["eleccion_saludo"]["opciones"][2]["efectos"])
	EstadoPartida.completar_capitulo()
	_comprobar(EstadoPartida.obtener_vinculo("seu_raimundo") == vinculo_real, "al terminar la práctica se recupera el vínculo real")
	_comprobar(EstadoPartida.tiene_marca("saludo_formal") and not EstadoPartida.tiene_marca("saludo_seco"), "las decisiones de la práctica no se mezclan con las reales")
	_comprobar(not EstadoPartida.en_practica(), "se sale del modo práctica")
	Guardado.borrar_todos_los_datos()


func _probar_archivos_danados() -> void:
	print("Archivos dañados")
	EstadoPartida.nueva_partida()
	Guardado.guardar(2)
	EstadoPartida.registrar_vocablo("tchau")
	Guardado.guardar(2)  # El segundo guardado deja el primero como respaldo.
	_comprobar(FileAccess.file_exists(Guardado.ruta_respaldo(2)), "se crea una copia de respaldo")

	_escribir(Guardado.ruta_ranura(2), "{esto no es json")
	var resultado := Guardado.cargar(2)
	_comprobar(resultado["ok"] and "respaldo" in resultado["mensaje"], "un archivo dañado se recupera desde el respaldo")

	DirAccess.remove_absolute(Guardado.ruta_respaldo(2))
	_escribir(Guardado.ruta_ranura(2), "{esto no es json")
	EstadoPartida.cambiar_vinculo("seu_raimundo", 5)
	var vinculo_antes := EstadoPartida.obtener_vinculo("seu_raimundo")
	resultado = Guardado.cargar(2)
	_comprobar(not resultado["ok"], "un archivo dañado sin respaldo no se carga")
	_comprobar(EstadoPartida.obtener_vinculo("seu_raimundo") == vinculo_antes, "un fallo de carga no altera la partida en curso")
	_comprobar(not Guardado.info_ranura(2)["valida"], "la ranura dañada se marca como no válida")

	# Archivo bien formado pero modificado: la suma de verificación lo detecta.
	Guardado.guardar(3)
	var texto := FileAccess.get_file_as_string(Guardado.ruta_ranura(3))
	_escribir(Guardado.ruta_ranura(3), texto.replace("seu_raimundo", "seu_raimundx"))
	_comprobar(not Guardado.cargar(3)["ok"], "un archivo alterado se detecta como dañado")

	_escribir(Guardado.ruta_ranura(3), "")
	_comprobar(not Guardado.cargar(3)["ok"], "un archivo vacío se detecta como dañado")


func _probar_preferencias() -> void:
	print("Preferencias")
	Preferencias.restablecer()
	Preferencias.establecer_resolucion(3)
	Preferencias.establecer_volumen(0.35)
	Preferencias.establecer_texto_grande(true)
	Preferencias.establecer_traducciones(false)
	Preferencias.establecer_pantalla_completa(true)
	Preferencias.cargar()
	_comprobar(Preferencias.indice_resolucion == 3, "la resolución persiste")
	_comprobar(is_equal_approx(Preferencias.volumen, 0.35), "el volumen persiste")
	_comprobar(Preferencias.texto_grande, "el texto grande persiste")
	_comprobar(not Preferencias.mostrar_traducciones, "ocultar traducciones persiste")
	_comprobar(Preferencias.pantalla_completa, "la pantalla completa persiste")
	_comprobar(Preferencias.indice_resolucion == 3, "la resolución de ventana se conserva en pantalla completa")
	_escribir(Preferencias.ruta_archivo, "[preferencias\nbasura = = =")
	Preferencias.cargar()
	_comprobar(Preferencias.indice_resolucion == 0 and Preferencias.aviso_carga != "", "unas preferencias dañadas vuelven a los valores iniciales")
	_escribir(Preferencias.ruta_archivo, "[preferencias]\nindice_resolucion=99\nvolumen=7.0\n")
	Preferencias.cargar()
	_comprobar(Preferencias.indice_resolucion == 3 and Preferencias.volumen == 1.0, "valores fuera de rango se corrigen")
	Preferencias.restablecer()


func _probar_borrado() -> void:
	print("Borrar todos los datos")
	EstadoPartida.nueva_partida()
	Guardado.guardar(1)
	Preferencias.establecer_volumen(0.1)
	var ajeno := Guardado.carpeta + "/../archivo_ajeno.txt"
	_escribir(ajeno, "no tocar")
	Guardado.borrar_todos_los_datos()
	Preferencias.restablecer()
	_comprobar(not FileAccess.file_exists(Guardado.ruta_ranura(1)), "se borran las partidas")
	_comprobar(not FileAccess.file_exists(Preferencias.ruta_archivo), "se borran las preferencias")
	_comprobar(is_equal_approx(Preferencias.volumen, 0.8), "los ajustes vuelven a sus valores iniciales")
	_comprobar(FileAccess.file_exists(ajeno), "no se borran archivos ajenos al juego")
	DirAccess.remove_absolute(ajeno)


## Instancia cada escena para detectar nodos o scripts rotos.
func _probar_escenas() -> void:
	print("Escenas")
	var escenas := [
		"res://escenas/menus/menu_principal.tscn",
		"res://escenas/menus/ajustes.tscn",
		"res://escenas/menus/menu_pausa.tscn",
		"res://escenas/menus/panel_ranuras.tscn",
		"res://escenas/menus/como_jugar.tscn",
		"res://escenas/menus/creditos.tscn",
		"res://escenas/juego/mapa.tscn",
		"res://escenas/juego/cuaderno.tscn",
		"res://escenas/juego/vinculos.tscn",
		"res://escenas/juego/minijuego_ordenar.tscn",
		"res://escenas/juego/reproductor_dialogo.tscn",
		"res://escenas/juego/cierre_capitulo.tscn",
		"res://escenas/juego/viaje.tscn",
		"res://escenas/comunes/escenario.tscn",
	]
	for ruta in escenas:
		var empaquetada := load(ruta) as PackedScene
		_comprobar(empaquetada != null, "carga %s" % ruta)
		if empaquetada:
			var instancia := empaquetada.instantiate()
			add_child(instancia)
			await get_tree().process_frame
			if instancia is PanelSuperpuesto:
				instancia.abrir()
				await get_tree().process_frame
			instancia.queue_free()

	# El reproductor recorre el capítulo entero eligiendo siempre la primera opción.
	var reproductor = (load("res://escenas/juego/reproductor_dialogo.tscn") as PackedScene).instantiate()
	add_child(reproductor)
	await get_tree().process_frame
	EstadoPartida.nueva_partida()
	var terminado := [false]
	reproductor.capitulo_terminado.connect(func(_id): terminado[0] = true)
	reproductor.iniciar("cais_do_sodre")
	for _paso in 200:
		if terminado[0]:
			break
		var tipo := str(reproductor._nodo.get("tipo", ""))
		if tipo == "eleccion":
			reproductor._elegir(reproductor._nodo["opciones"][0])
		elif tipo == "ordenar":
			reproductor._minijuego.hide()
			reproductor._al_terminar_minijuego({"primer_intento": true})
		else:
			reproductor._completar_texto()
			reproductor._avanzar()
	_comprobar(terminado[0], "el capítulo se puede recorrer de principio a fin")
	_comprobar(EstadoPartida.tiene_recuerdo("anzol_da_sorte"), "el camino amable desbloquea el anzuelo")
	_comprobar(EstadoPartida.vocabulario.size() >= 10, "el cuaderno registra el vocabulario escuchado")

	# Retomar el mismo diálogo tras cargar no vuelve a contar sus palabras.
	EstadoPartida.nueva_partida()
	reproductor.iniciar("cais_do_sodre", "raimundo_1")
	var veces := int(EstadoPartida.vocabulario.get("bom_dia", 0))
	EstadoPartida.desde_diccionario(JSON.parse_string(JSON.stringify(EstadoPartida.a_diccionario())))
	reproductor.iniciar("cais_do_sodre", EstadoPartida.nodo_actual)
	_comprobar(veces == 1 and int(EstadoPartida.vocabulario.get("bom_dia", 0)) == 1, "cargar no vuelve a contar el vocabulario del diálogo visible")
	reproductor.queue_free()
	await get_tree().process_frame


## El fondo cambia con el guion, se guarda con la partida y se dibuja aunque falten los PNG.
func _probar_escenario() -> void:
	print("Escenario")
	var escenario = (load("res://escenas/comunes/escenario.tscn") as PackedScene).instantiate()
	add_child(escenario)
	await get_tree().process_frame
	_comprobar(escenario.id_fondo == Contenido.fondo_por_defecto and escenario.get_child_count() == 1, "sin datos muestra el fondo por defecto")
	escenario.mostrar("tren_interior", "cascais")
	_comprobar(escenario.id_paisaje == "cascais", "cambiar de paisaje actualiza el escenario")
	escenario.mostrar("tren_interior", "alfama")
	escenario.mostrar("menu_principal", "", true)
	await get_tree().process_frame
	_comprobar(escenario.get_child_count() == 1, "los fundidos interrumpidos no dejan capas sobrantes")
	escenario.mostrar("fondo_inexistente", "", true)
	_comprobar(escenario.get_child_count() >= 1, "un fondo desconocido no rompe el escenario")
	escenario.queue_free()

	var reproductor = (load("res://escenas/juego/reproductor_dialogo.tscn") as PackedScene).instantiate()
	add_child(reproductor)
	await get_tree().process_frame
	var pedidos: Array = []
	reproductor.escena_cambiada.connect(func(fondo, paisaje, _instantaneo): pedidos.append([fondo, paisaje]))
	EstadoPartida.nueva_partida()
	reproductor.iniciar("cais_do_sodre")
	_comprobar(pedidos.size() == 1 and pedidos[0] == ["tren_interior", "en_la_via"], "al empezar se pide el tren en la vía")
	for _paso in 20:
		if reproductor._id_nodo == "llegada":
			break
		reproductor._completar_texto()
		reproductor._avanzar()
	_comprobar(EstadoPartida.paisaje_actual == "cais_do_sodre" and pedidos.back() == ["tren_interior", "cais_do_sodre"], "al llegar a la parada cambia el paisaje de los vitrales")
	EstadoPartida.desde_diccionario(JSON.parse_string(JSON.stringify(EstadoPartida.a_diccionario())))
	_comprobar(EstadoPartida.paisaje_actual == "cais_do_sodre", "el paisaje se conserva al guardar y cargar")
	pedidos.clear()
	reproductor.iniciar("cais_do_sodre", EstadoPartida.nodo_actual)
	_comprobar(pedidos.size() == 1 and pedidos[0] == ["tren_interior", "cais_do_sodre"], "al cargar se recupera el paisaje guardado")
	EstadoPartida.completar_capitulo()
	_comprobar(EstadoPartida.paisaje_actual == "", "al terminar el capítulo se olvida el paisaje")
	reproductor.queue_free()
	await get_tree().process_frame


func _probar_minijuego() -> void:
	print("Minijuego de ordenar")
	var minijuego = (load("res://escenas/juego/minijuego_ordenar.tscn") as PackedScene).instantiate()
	add_child(minijuego)
	await get_tree().process_frame
	var datos: Dictionary = Contenido.obtener_capitulo("cais_do_sodre")["nodos"]["minijuego_presentacion"]
	var resultado := [{}]
	minijuego.terminado.connect(func(r): resultado[0] = r)
	minijuego.iniciar(datos)
	_comprobar(minijuego._zona_banco.get_child_count() == 5, "el banco tiene las cinco palabras")

	# Error: orden incorrecto. Debe reaccionar sin terminar el ejercicio.
	_colocar(minijuego, ["condutor", "Eu", "o", "sou", "novo"])
	minijuego._comprobar()
	_comprobar(not minijuego._resuelto and minijuego._reaccion.text != "", "un error produce una reacción y no termina el ejercicio")

	# Variante válida con matiz: se acepta.
	_colocar(minijuego, ["Eu", "sou", "o", "condutor", "novo"])
	minijuego._comprobar()
	_comprobar(minijuego._resuelto, "una variante correcta se acepta con un matiz")
	minijuego._continuar()
	_comprobar(resultado[0].get("primer_intento") == false, "con errores previos no cuenta como primer intento")

	# Acierto directo al primer intento.
	minijuego.iniciar(datos)
	_colocar(minijuego, ["Eu", "sou", "o", "novo", "condutor"])
	minijuego._comprobar()
	minijuego._continuar()
	_comprobar(resultado[0].get("primer_intento") == true, "acertar a la primera se reconoce")

	# Guardar a mitad del ejercicio conserva fichas e intentos: no se recupera la bonificación.
	minijuego.iniciar(datos)
	_colocar(minijuego, ["condutor", "Eu", "o", "sou", "novo"])
	minijuego._comprobar()
	_colocar(minijuego, ["Eu", "sou"])
	var estado: Dictionary = JSON.parse_string(JSON.stringify(minijuego.obtener_estado()))
	minijuego.iniciar(datos, estado)
	_comprobar(str(minijuego._zona_frase.palabras()) == str(["Eu", "sou"]), "al retomar, las fichas siguen donde estaban")
	_colocar(minijuego, ["Eu", "sou", "o", "novo", "condutor"])
	minijuego._comprobar()
	minijuego._continuar()
	_comprobar(resultado[0].get("primer_intento") == false and resultado[0].get("intentos") == 2, "al retomar se conservan los intentos y no hay bonificación")
	var estado_raro := {"frase": ["Eu", "sou", "hacker"], "banco": []}
	minijuego.iniciar(datos, estado_raro)
	_comprobar(minijuego._zona_banco.get_child_count() == 5, "un estado guardado que no coincide se descarta")

	# Mover fichas con la función de arrastrar y soltar.
	minijuego.iniciar(datos)
	var ficha: Control = minijuego._zona_banco.get_child(0)
	minijuego._zona_frase._drop_data(Vector2.ZERO, {"tipo": "ficha_palabra", "ficha": ficha})
	_comprobar(ficha.get_parent() == minijuego._zona_frase, "soltar una ficha la mueve a la frase")
	minijuego.queue_free()
	await get_tree().process_frame


func _colocar(minijuego, orden: Array) -> void:
	minijuego._devolver_palabras()
	for palabra in orden:
		for ficha in minijuego._zona_banco.get_children():
			if ficha.palabra == palabra:
				minijuego._zona_frase.recibir_ficha(ficha)
				break


func _escribir(ruta: String, texto: String) -> void:
	var archivo := FileAccess.open(ruta, FileAccess.WRITE)
	if archivo:
		archivo.store_string(texto)
		archivo.close()
