extends Node
## Prueba de humo automática. Ejecutar desde la carpeta del proyecto:
##   godot --headless --path . res://pruebas/prueba_humo.tscn
## Termina con código 0 si todo pasa y 1 si algo falla. Usa carpetas temporales propias,
## así que no toca tus partidas ni tus preferencias reales.

const CARPETA_PRUEBA := "user://prueba_humo"

var _fallos: PackedStringArray = []
var _comprobaciones := 0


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
	await _probar_menu_cargar()
	await _probar_autoguardado()
	await _probar_arte()
	await _probar_historial()
	await _probar_minijuego()
	await _probar_minijuegos_arcade()
	await _probar_panel_desarrollo()
	await _probar_audio()

	Guardado.borrar_todos_los_datos()
	DirAccess.remove_absolute(CARPETA_PRUEBA)
	Guardado.carpeta = carpeta_original
	Preferencias.ruta_archivo = preferencias_originales
	Preferencias.cargar()

	OS.remove_logger(_registro)
	_comprobar(_registro.errores_script == 0, "no hubo errores de script durante la prueba (%d)" % _registro.errores_script)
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
	_comprobar(Contenido.validar_estaciones([{"id": "alfama", "capitulo": "alfama_dia1"}]).size() == 1,
		"una estación cuyo capítulo tiene otro nombre se detecta")
	_comprobar(Contenido.validar_estaciones([{"id": "alfama", "capitulo": "alfama"}, {"id": "belem", "capitulo": null}]).is_empty(),
		"las estaciones con capítulo del mismo nombre o sin capítulo son válidas")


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
	_comprobar(Contenido.fondo_inicial_de_capitulo("cais_do_sodre") == "negro", "la partida nueva empieza con la pantalla en negro")
	var inicio: Dictionary = Contenido.obtener_capitulo("cais_do_sodre")["nodos"]
	_comprobar(inicio["grabacion"].get("fondo") == "tv_carlos" and inicio["grabacion"].get("retrato") == "oculto",
		"luego aparece el televisor con el vídeo de Carlos, centrado")
	_comprobar(inicio["interrupcion"].get("fondo") == "tren_oscuro" and bool(Contenido.obtener_fondo("tren_oscuro").get("vitrales", false)),
		"al cortarse el vídeo, cambio de plano al vagón a oscuras")
	_comprobar(inicio["carlos_1"].get("retrato") == "derecha", "Carlos aparece a tu derecha")
	_comprobar(Contenido.paisaje_inicial_de_capitulo("cais_do_sodre") == "luz_blanca", "Cais do Sodré empieza con luz blanca tras las ventanas")
	var retrato_malo := {"inicio": "a", "nodos": {"a": {"tipo": "fin", "retrato": "arriba"}}}
	_comprobar(Contenido.validar_capitulo(retrato_malo).size() == 1, "se detectan posiciones de retrato desconocidas")
	var malo := {"inicio": "a", "fondo": "no_existe", "nodos": {"a": {"tipo": "fin", "paisaje": "tampoco"}}}
	_comprobar(Contenido.validar_capitulo(malo).size() == 2, "se detectan fondos y paisajes desconocidos")
	var transicion_mala := {"inicio": "a", "nodos": {"a": {"tipo": "fin", "transicion": "remolino"}}}
	_comprobar(Contenido.validar_capitulo(transicion_mala).size() == 1, "se detectan transiciones desconocidas")
	var rotulo_suelto := {"inicio": "a", "nodos": {"a": {"tipo": "fin", "rotulo": ["Día 1"]}}}
	_comprobar(Contenido.validar_capitulo(rotulo_suelto).size() == 1, "un rótulo sin fundido a negro se detecta")
	_comprobar(Contenido.fondos.has("tren_interior_dia") and Contenido.paisajes.has("en_la_via_dia"), "existen el tren y la vía de día")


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
	EstadoPartida.aplicar_efectos(nodos["eleccion_pasaje"]["opciones"][0]["efectos"])
	EstadoPartida.aplicar_efectos(nodos["eleccion_pesca"]["opciones"][0]["efectos"])
	_comprobar(EstadoPartida.cumple_condicion(nodos["condicion_amistad"]["si"]), "el camino amable llega al cierre amistoso")
	_comprobar(EstadoPartida.tiene_marca("pasaje_perdonado"), "perdonar el pasaje mojado queda registrado")
	# Saludo informal sin bonificaciones de minijuegos: se queda en cordial; con ellas, llega a amistad.
	EstadoPartida.nueva_partida()
	EstadoPartida.aplicar_efectos(nodos["conocer_raimundo"]["efectos"])
	EstadoPartida.aplicar_efectos(nodos["eleccion_saludo"]["opciones"][1]["efectos"])
	EstadoPartida.aplicar_efectos(nodos["eleccion_pasaje"]["opciones"][0]["efectos"])
	EstadoPartida.aplicar_efectos(nodos["eleccion_pesca"]["opciones"][0]["efectos"])
	_comprobar(not EstadoPartida.cumple_condicion(nodos["condicion_amistad"]["si"]) and EstadoPartida.cumple_condicion(nodos["condicion_cordial"]["si"]), "el camino informal sin bonificaciones queda en cordial")
	EstadoPartida.aplicar_efectos(nodos["minijuego_nevera"]["efectos_primer_intento"])
	EstadoPartida.aplicar_efectos(nodos["minijuego_presentacion"]["efectos_primer_intento"])
	_comprobar(EstadoPartida.cumple_condicion(nodos["condicion_amistad"]["si"]), "los minijuegos bien hechos pueden llevar a la amistad")
	# Camino frío: saludo seco e indiferencia.
	EstadoPartida.nueva_partida()
	EstadoPartida.aplicar_efectos(nodos["conocer_raimundo"]["efectos"])
	EstadoPartida.aplicar_efectos(nodos["eleccion_saludo"]["opciones"][2]["efectos"])
	EstadoPartida.aplicar_efectos(nodos["eleccion_pasaje"]["opciones"][2]["efectos"])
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
	Preferencias.establecer_volumen("Musica", 0.35)
	Preferencias.establecer_volumen("SFX", 0.6)
	Preferencias.establecer_texto_grande(true)
	Preferencias.establecer_traducciones(false)
	Preferencias.establecer_pantalla_completa(true)
	Preferencias.establecer_velocidad_texto(0)
	Preferencias.cargar()
	_comprobar(Preferencias.indice_resolucion == 3, "la resolución persiste")
	_comprobar(Preferencias.indice_velocidad == 0 and Preferencias.velocidad_texto() < 55.0, "la velocidad del texto persiste")
	_comprobar(is_equal_approx(Preferencias.volumen_musica, 0.35) and is_equal_approx(Preferencias.volumen_sfx, 0.6), "los volúmenes de música y efectos persisten por separado")
	_comprobar(Preferencias.texto_grande, "el texto grande persiste")
	_comprobar(not Preferencias.mostrar_traducciones, "ocultar traducciones persiste")
	_comprobar(Preferencias.pantalla_completa, "la pantalla completa persiste")
	_comprobar(Preferencias.indice_resolucion == 3, "la resolución de ventana se conserva en pantalla completa")
	_escribir(Preferencias.ruta_archivo, "[preferencias\nbasura = = =")
	Preferencias.cargar()
	_comprobar(Preferencias.indice_resolucion == 0 and Preferencias.aviso_carga != "", "unas preferencias dañadas vuelven a los valores iniciales")
	_escribir(Preferencias.ruta_archivo, "[preferencias]\nindice_resolucion=99\nvolumen=7.0\nindice_velocidad=-4\n")
	Preferencias.cargar()
	_comprobar(Preferencias.indice_velocidad == 0, "una velocidad de texto fuera de rango se corrige")
	_comprobar(Preferencias.indice_resolucion == 3 and Preferencias.volumen_musica == 1.0 and Preferencias.volumen_sfx == 1.0, "valores fuera de rango se corrigen (y el volumen antiguo se reparte)")
	Preferencias.restablecer()


func _probar_audio() -> void:
	print("Música y sonidos")
	# Cada nombre que el código pide a Sonidos.reproducir tiene su archivo en audio/sfx/.
	# Sin contar las claves de diccionario (nodo["sonido"]).
	var regex := RegEx.create_from_string("(?<!\\[)\"([a-z_]+)\"")
	var faltan: PackedStringArray = []
	for ruta in _scripts_en("res://escenas") + _scripts_en("res://nucleo"):
		for linea in FileAccess.get_file_as_string(ruta).split("\n"):
			if not "reproducir" in linea:
				continue
			for coincidencia in regex.search_all(linea):
				if not Sonidos.existe(coincidencia.get_string(1)):
					faltan.append("%s: %s" % [ruta.get_file(), coincidencia.get_string(1)])
	_comprobar(faltan.is_empty(), "cada sonido que pide el código existe en audio/sfx/ %s" % [faltan])
	_comprobar(Contenido.ambiente_de("tren_interior", "en_la_via") == "tren_ambiente" and Contenido.ambiente_de("tren_interior_dia", "en_la_via_dia") == "tren_ambiente", "el traqueteo suena en el vagón con paisaje de vía")
	_comprobar(Contenido.ambiente_de("tren_interior", "cais_do_sodre") == "" and Contenido.ambiente_de("tren_oscuro", "luz_blanca") == "", "en una estación o con el vagón a oscuras no hay traqueteo")
	_comprobar(Contenido.ambiente_de("tv_carlos", "luz_blanca") == "tv_estatica", "la TV de Carlos lleva estática")
	for ruta in Musica.LISTA_VIAJE + [Musica.PISTA_MENU]:
		_comprobar(ResourceLoader.exists(ruta), "existe la pista %s" % ruta)
	Musica.silenciar()
	await get_tree().create_timer(Musica.FUNDIDO + 0.3).timeout
	_comprobar(not Musica.playing, "la música se puede callar (el negro del principio)")
	Musica.menu()
	_comprobar(Musica.playing and Musica.stream.loop and Musica.bus == &"Musica", "la música del menú suena en bucle por su bus")
	Musica.viaje()
	await get_tree().create_timer(Musica.FUNDIDO + 0.3).timeout
	_comprobar(Musica.playing and not Musica.stream.loop and Musica.stream.resource_path in Musica.LISTA_VIAJE, "en el viaje suena la lista de pistas, una tras otra")
	Musica.silenciar()
	await get_tree().create_timer(Musica.FUNDIDO + 0.3).timeout


func _scripts_en(carpeta: String) -> PackedStringArray:
	var rutas: PackedStringArray = []
	for archivo in DirAccess.get_files_at(carpeta):
		if archivo.ends_with(".gd"):
			rutas.append(carpeta.path_join(archivo))
	for sub in DirAccess.get_directories_at(carpeta):
		rutas.append_array(_scripts_en(carpeta.path_join(sub)))
	return rutas


func _probar_borrado() -> void:
	print("Borrar todos los datos")
	EstadoPartida.nueva_partida()
	Guardado.guardar(1)
	Preferencias.establecer_volumen("Musica", 0.1)
	var ajeno := (Guardado.carpeta + "/../archivo_ajeno.txt").simplify_path()
	_escribir(ajeno, "no tocar")
	Guardado.borrar_todos_los_datos()
	Preferencias.restablecer()
	_comprobar(not FileAccess.file_exists(Guardado.ruta_ranura(1)), "se borran las partidas")
	_comprobar(not FileAccess.file_exists(Preferencias.ruta_archivo), "se borran las preferencias")
	_comprobar(is_equal_approx(Preferencias.volumen_musica, 0.8), "los ajustes vuelven a sus valores iniciales")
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
		"res://escenas/juego/historial.tscn",
		"res://escenas/juego/minijuegos/minijuego_ordenar.tscn",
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
	var visitados := _recorrer(reproductor, terminado, 0, true)
	_comprobar(terminado[0], "el capítulo se puede recorrer de principio a fin")
	_comprobar(EstadoPartida.tiene_recuerdo("anzol_da_sorte"), "el camino amable desbloquea el anzuelo")
	_comprobar(EstadoPartida.vocabulario.size() >= 20, "el cuaderno registra el vocabulario escuchado")
	var minijuegos_vistos := 0
	for tipo in ["atrapar", "disparar", "ordenar", "clasificar", "memoria"]:
		if tipo in visitados.values():
			minijuegos_vistos += 1
	_comprobar(minijuegos_vistos == 5, "el capítulo tiene cinco tipos de minijuego distintos")
	_comprobar(visitados.has("alice_noche") and visitados.has("alice_te") and visitados.has("alice_carta_mae") and visitados.has("alice_disculpa"), "con buena relación Alice se muestra gentil, comparte la carta y se disculpa")
	_comprobar(EstadoPartida.tiene_recuerdo("foto_janela_alfama") and EstadoPartida.tiene_recuerdo("postal_alfama"), "el camino amable con Alice desbloquea la foto y la postal")
	_comprobar(visitados.has("recuerdo_alice_bienvenida") and visitados.has("cierre_alice_amistoso"), "Alice recuerda la bienvenida y se despide como amiga")
	_comprobar(EstadoPartida.vocabulario.has("preterito_perfeito") and EstadoPartida.vocabulario.has("cansado"), "la historia de Alice añade género y pretérito al cuaderno")
	_comprobar(visitados.has("carlos_anuncio_excelente") and visitados.has("raimundo_anuncio_excelente") and visitados.has("carlos_cierre_anuncio_excelente"), "un anuncio excelente lo comentan Carlos, Raimundo y el cierre")
	_comprobar(visitados.has("recuerdo_saludo_formal") and visitados.has("recuerdo_pasaje"), "Raimundo recuerda el saludo y el pasaje al despedirse")
	_comprobar(EstadoPartida.vocabulario.has("polvo") and EstadoPartida.vocabulario.has("valeu"), "los minijuegos añaden vocabulario al cuaderno")
	_comprobar(visitados.has("reaccion_jason_informal") and visitados.has("reaccion_presentar_amigos") and visitados.has("recuerdo_jason_informal"), "Jason responde al saludo de tú a tú y lo recuerda al bajar")
	_comprobar(visitados.has("cierre_jason_amistoso") and EstadoPartida.tiene_recuerdo("carta_jason"), "el camino amable con Jason desbloquea su carta")
	_comprobar(EstadoPartida.vocabulario.has("sou_eu") and EstadoPartida.vocabulario.has("falou") and EstadoPartida.vocabulario.has("esse_essa"), "la historia de Jason añade el trato entre amigos al cuaderno")

	# Camino frío: última opción siempre y minijuegos con ayuda.
	EstadoPartida.nueva_partida()
	terminado[0] = false
	reproductor.iniciar("cais_do_sodre")
	visitados = _recorrer(reproductor, terminado, -1, false)
	_comprobar(terminado[0], "el camino frío también llega al final")
	_comprobar(visitados.has("carlos_anuncio_bien") and not visitados.has("raimundo_anuncio_excelente") and visitados.has("recuerdo_saludo_seco"), "el camino frío recuerda el saludo seco")
	_comprobar(EstadoPartida.tiene_marca("anuncio_bien"), "un anuncio con errores queda recordado como aceptable")

	_comprobar(not visitados.has("recuerdo_pasaje") and visitados.has("cierre_frio"), "el camino frío no recuerda favores y termina frío")
	_comprobar(visitados.has("alice_dia2_seca") and visitados.has("alice_carta_cerrada") and visitados.has("cierre_alice_frio"), "con mala relación Alice sigue seca, no enseña la carta y se despide fría")
	_comprobar(visitados.has("alice_llamada") and not EstadoPartida.tiene_recuerdo("postal_alfama"), "aun así la llamada revela lo de su madre, pero sin postal")
	_comprobar(visitados.has("recuerdo_alice_senhora") == false and visitados.has("recuerdo_alice_bemvindo"), "Alice recuerda el «bem-vindo» en masculino")
	_comprobar(visitados.has("reaccion_presentar_nada") and visitados.has("carlos_beto_desanimo") and visitados.has("recuerdo_jason_seco") and visitados.has("cierre_jason_frio"), "con mala relación Jason se despide frío")
	_comprobar(not EstadoPartida.tiene_recuerdo("carta_jason"), "el camino frío no da la carta de Jason")

	# Camino intermedio: segunda opción siempre y minijuegos sin bonificación.
	EstadoPartida.nueva_partida()
	terminado[0] = false
	reproductor.iniciar("cais_do_sodre")
	visitados = _recorrer(reproductor, terminado, 1, false)
	_comprobar(terminado[0] and visitados.has("reaccion_alice_senhora") and visitados.has("carlos_obrigada") and visitados.has("carlos_presentacion_femenino"), "el camino intermedio corrige el género (senhora, obrigada, maquinista)")
	_comprobar(visitados.has("cierre_alice_cordial") and visitados.has("recuerdo_alice_senhora"), "el camino intermedio termina cordial con Alice")
	_comprobar(visitados.has("reaccion_jason_senhor") and visitados.has("alice_ri_jason") and visitados.has("recuerdo_jason_senhor") and visitados.has("cierre_jason_cordial"), "el camino intermedio con Jason: «senhor está no céu» y despedida cordial")
	# Anuncio terminado con ayuda de Carlos: reacciones propias, sin castigo, y se recuerda al final.
	EstadoPartida.nueva_partida()
	terminado[0] = false
	reproductor.iniciar("cais_do_sodre", "minijuego_anuncio")
	reproductor._arcade.hide()
	reproductor._al_terminar_minijuego({"primer_intento": false, "ayuda_usada": true})
	visitados = _recorrer(reproductor, terminado, 0, true)
	_comprobar(EstadoPartida.tiene_marca("anuncio_con_ayuda") and not EstadoPartida.tiene_marca("anuncio_excelente"), "un anuncio con ayuda queda recordado")
	_comprobar(visitados.has("carlos_anuncio_ayuda") and visitados.has("raimundo_anuncio_ayuda") and visitados.has("carlos_cierre_anuncio_ayuda"), "con ayuda reaccionan Carlos y Raimundo, y Carlos lo recuerda al final")
	_comprobar(EstadoPartida.tiene_recuerdo("anzol_da_sorte"), "necesitar ayuda en el anuncio no impide la amistad con Raimundo")
	var nivel := ["", "", ""]
	nivel[0] = reproductor.nivel_resultado({"primer_intento": true})
	nivel[1] = reproductor.nivel_resultado({"primer_intento": false, "errores": 2})
	nivel[2] = reproductor.nivel_resultado({"primer_intento": false, "solucion_vista": true})
	_comprobar(nivel == ["excelente", "bien", "con_ayuda"], "los tres niveles de resultado se calculan bien")

	# Retomar el mismo diálogo tras cargar no vuelve a contar sus palabras.
	EstadoPartida.nueva_partida()
	reproductor.iniciar("cais_do_sodre", "raimundo_1")
	var veces := int(EstadoPartida.vocabulario.get("bom_dia", 0))
	EstadoPartida.desde_diccionario(JSON.parse_string(JSON.stringify(EstadoPartida.a_diccionario())))
	reproductor.iniciar("cais_do_sodre", EstadoPartida.nodo_actual)
	_comprobar(veces == 1 and int(EstadoPartida.vocabulario.get("bom_dia", 0)) == 1, "cargar no vuelve a contar el vocabulario del diálogo visible")
	reproductor.queue_free()
	await get_tree().process_frame


## El historial guarda lo que se mostró (con quién lo dijo y lo que eligió el jugador),
## sobrevive al guardado y se abre con botón, tecla H y rueda del ratón.
func _probar_historial() -> void:
	print("Historial de diálogos")
	var reproductor = (load("res://escenas/juego/reproductor_dialogo.tscn") as PackedScene).instantiate()
	add_child(reproductor)
	await get_tree().process_frame
	EstadoPartida.nueva_partida()
	_comprobar(EstadoPartida.historial.size() == 1 and EstadoPartida.historial[0]["tipo"] == "parada" and "Cais do Sodré" in EstadoPartida.historial[0]["texto"], "al empezar el viaje se anota la parada")
	reproductor.iniciar("cais_do_sodre")
	var primera: Dictionary = EstadoPartida.historial.back()
	_comprobar(primera["tipo"] == "linea" and primera["nombre"] == "" and "televisor" in primera["texto"], "la narración se anota sin nombre")
	_dar_paso(reproductor, 0, true)
	var video: Dictionary = EstadoPartida.historial.back()
	_comprobar(video["nombre"] == "Carlos (vídeo en la TV)" and video["personaje"] == "carlos_video", "se anota quién habla, incluido Carlos en el vídeo de la TV")
	_comprobar("Bem-vindo a bordo" in video["traduccion"], "se anota la traducción")
	# Cargar en el mismo diálogo no lo repite en el historial.
	var tamano := EstadoPartida.historial.size()
	EstadoPartida.desde_diccionario(JSON.parse_string(JSON.stringify(EstadoPartida.a_diccionario())))
	_comprobar(EstadoPartida.historial.size() == tamano and EstadoPartida.historial.back() == video, "el historial se conserva al guardar y cargar")
	reproductor.iniciar("cais_do_sodre", EstadoPartida.nodo_actual)
	_comprobar(EstadoPartida.historial.size() == tamano, "retomar el diálogo visible no lo duplica en el historial")

	# Recorrer hasta la primera elección y elegir: se anota la respuesta del jugador.
	for _paso in 60:
		if str(reproductor._nodo.get("tipo", "")) == "eleccion":
			break
		_dar_paso(reproductor, 0, true)
	var opcion: Dictionary = reproductor._nodo["opciones"][0]
	_dar_paso(reproductor, 0, true)
	var respuestas := EstadoPartida.historial.filter(func(e): return e["tipo"] == "opcion")
	_comprobar(respuestas.size() == 1 and respuestas[0]["texto"] == opcion["texto"], "se anota la opción que eligió el jugador")
	var terminado := [false]
	reproductor.capitulo_terminado.connect(func(_id): terminado[0] = true)
	_recorrer(reproductor, terminado, 0, true)
	_comprobar(EstadoPartida.historial.back()["tipo"] == "fin", "el cierre del capítulo queda en el historial")
	reproductor.queue_free()

	# Datos dañados o enormes: se descartan las entradas malas y se respeta el máximo.
	var datos := EstadoPartida.a_diccionario()
	datos["historial"] = [{"tipo": "linea", "nombre": 5, "texto": "Olá"}, "basura", {"tipo": "raro"}]
	_comprobar(EstadoPartida.desde_diccionario(datos) and EstadoPartida.historial.size() == 1 and EstadoPartida.historial[0]["nombre"] == "", "un historial dañado no impide cargar la partida")
	datos["historial"] = "basura"
	_comprobar(EstadoPartida.desde_diccionario(datos) and EstadoPartida.historial.is_empty(), "un historial que no es una lista se ignora")
	datos.erase("historial")
	_comprobar(EstadoPartida.desde_diccionario(datos), "las partidas antiguas sin historial se cargan")
	for i in EstadoPartida.MAXIMO_HISTORIAL + 20:
		EstadoPartida.registrar_en_historial("linea", "", "", "Línea %d" % i)
	_comprobar(EstadoPartida.historial.size() == EstadoPartida.MAXIMO_HISTORIAL and EstadoPartida.historial[0]["texto"] == "Línea 20", "el historial olvida lo más antiguo al pasar del máximo")

	# En la pantalla de juego: botón, tecla H y rueda del ratón.
	EstadoPartida.nueva_partida()
	var viaje = (load("res://escenas/juego/viaje.tscn") as PackedScene).instantiate()
	add_child(viaje)
	await get_tree().process_frame
	var panel = viaje.get_node("%PanelHistorial")
	viaje.get_node("%BotonHistorial").pressed.emit()
	_comprobar(panel.visible, "el botón «Historial» abre el panel")
	await get_tree().process_frame
	await get_tree().process_frame
	await get_tree().process_frame
	_comprobar(panel.get_node("%Contenido").get_child_count() == EstadoPartida.historial.size(), "el panel muestra una entrada por mensaje")
	_comprobar(panel._esta_al_final(), "el historial se abre mostrando lo más reciente")
	Input.parse_input_event(_tecla(KEY_H))
	await get_tree().process_frame
	_comprobar(not panel.visible, "la tecla H cierra el historial")
	Input.parse_input_event(_tecla(KEY_H))
	await get_tree().process_frame
	_comprobar(panel.visible, "la tecla H abre el historial")
	Input.parse_input_event(_rueda(MOUSE_BUTTON_WHEEL_DOWN))
	await get_tree().process_frame
	_comprobar(not panel.visible, "girar la rueda hacia abajo al final cierra el historial")
	Input.parse_input_event(_rueda(MOUSE_BUTTON_WHEEL_UP))
	await get_tree().process_frame
	_comprobar(panel.visible, "girar la rueda hacia arriba abre el historial")
	panel.cerrar()
	viaje.queue_free()
	await get_tree().process_frame


func _tecla(codigo: Key) -> InputEventKey:
	var evento := InputEventKey.new()
	evento.physical_keycode = codigo
	evento.keycode = codigo
	evento.pressed = true
	return evento


func _rueda(boton: MouseButton) -> InputEventMouseButton:
	var evento := InputEventMouseButton.new()
	evento.button_index = boton
	evento.pressed = true
	evento.position = Vector2(400, 600)
	evento.global_position = evento.position
	return evento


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
	escenario.mostrar("tren_interior", "en_la_via", true)
	escenario.mostrar("tren_interior_dia", "en_la_via_dia", false, true)
	var cortina: Node = escenario.get_node_or_null("Cortina")
	_comprobar(cortina != null and not escenario._composicion.visible,
		"el fundido a negro tapa la escena antes de mostrar la nueva")
	_comprobar(cortina is CanvasLayer and cortina.layer > 10 and escenario.en_fundido_a_negro(),
		"el fundido a negro tapa toda la pantalla, también la interfaz y la pausa")
	_comprobar(cortina != null and cortina.get_node("Negro").mouse_filter == Control.MOUSE_FILTER_STOP,
		"durante el fundido a negro no se puede pulsar la interfaz")
	_comprobar(escenario.DURACION_EN_NEGRO >= 1.0 and escenario.DURACION_MEDIO_NEGRO > 0.7,
		"el fundido es lento y la pantalla se queda en negro un segundo completo")
	await get_tree().create_timer(escenario.DURACION_MEDIO_NEGRO + escenario.DURACION_EN_NEGRO * 0.5).timeout
	_comprobar(escenario.get_node_or_null("Cortina") != null and is_equal_approx(cortina.get_node("Negro").modulate.a, 1.0),
		"a mitad del fundido la pantalla está totalmente en negro")
	await get_tree().create_timer(escenario.DURACION_MEDIO_NEGRO + escenario.DURACION_EN_NEGRO * 0.5 + 0.3).timeout
	_comprobar(escenario.get_child_count() == 1 and escenario._composicion.visible and escenario.id_fondo == "tren_interior_dia",
		"tras el fundido a negro queda solo la escena de día, visible")
	_comprobar(not escenario.en_fundido_a_negro(), "al acabar el fundido se puede volver a jugar")
	escenario.mostrar("tren_interior_dia", "en_la_via_dia", false, true)
	_comprobar(escenario.en_fundido_a_negro(), "se puede pasar por negro sin cambiar de fondo")
	var rotulo_tarde := ["Día 1", "Cais do Sodré", {"texto": "Tarde", "luego": "À tarde"}]
	escenario.mostrar("tren_interior", "en_la_via", false, true, rotulo_tarde)
	var rotulo: Node = escenario.get_node("Cortina").get_node_or_null("Rotulo")
	_comprobar(rotulo != null and rotulo.get_child(0).get_child_count() == 3 and rotulo.get_child(0).get_child(0).text == "Día 1",
		"el rótulo del fundido muestra sus tres líneas centradas")
	_comprobar(escenario.duracion_en_negro(rotulo_tarde) > escenario.duracion_en_negro(["Día 1"])
		and escenario.duracion_en_negro(["Día 1"]) > escenario.duracion_en_negro(),
		"con rótulo el negro dura más, y más aún si una línea cambia")
	var linea_tarde: Label = rotulo.get_child(0).get_child(2)
	_comprobar(linea_tarde.text == "Tarde", "el rótulo empieza diciendo «Tarde»")
	await get_tree().create_timer(escenario.DURACION_MEDIO_NEGRO + escenario.DURACION_ROTULO_APARECER
		+ escenario.DURACION_ROTULO_VISIBLE + escenario.DURACION_ROTULO_CAMBIO * 2.0 + 0.3).timeout
	_comprobar(linea_tarde.text == "À tarde", "tras un rato, «Tarde» pasa a portugués: «À tarde»")
	escenario.mostrar("tren_interior", "en_la_via", false, true)
	escenario.mostrar("menu_principal", "", true)
	await get_tree().process_frame
	_comprobar(escenario.get_child_count() == 1 and escenario._composicion.visible,
		"un fundido a negro interrumpido no deja la cortina ni la escena oculta")
	escenario.queue_free()

	var reproductor = (load("res://escenas/juego/reproductor_dialogo.tscn") as PackedScene).instantiate()
	add_child(reproductor)
	await get_tree().process_frame
	var pedidos: Array = []
	var a_negro: Array = []
	var rotulos: Array = []
	reproductor.escena_cambiada.connect(func(fondo, paisaje, _instantaneo, por_negro, rotulo):
		pedidos.append([fondo, paisaje])
		a_negro.append(por_negro)
		rotulos.append(rotulo))
	EstadoPartida.nueva_partida()
	reproductor.iniciar("cais_do_sodre")
	_comprobar(pedidos.size() == 1 and pedidos[0] == ["negro", "luz_blanca"], "al empezar se pide la pantalla en negro")
	for _paso in 10:
		if reproductor._id_nodo == "carlos_4":
			break
		_dar_paso(reproductor, 0, true)
	_comprobar(reproductor._id_nodo == "carlos_4" and pedidos.back() == ["tren_interior_dia", "en_la_via_dia"] and a_negro.back() == true,
		"tras la línea de Carlos sobre el portugués de Brasil se hace de día con fundido a negro")
	_comprobar(rotulos.back() == ["Día 1", "Cais do Sodré", "Mañana"],
		"en ese negro aparece el rótulo «Día 1 · Cais do Sodré · Mañana»")
	reproductor._ir_a("grabacion")
	_comprobar(not reproductor._retrato.visible, "con el vídeo de Carlos en la TV no sale su retrato")
	reproductor._ir_a("carlos_1")
	_comprobar(reproductor._retrato.visible and reproductor._retrato.anchor_left > 0.5, "Carlos, de pie, sale a la derecha")
	reproductor._ir_a("carlos_4")
	_comprobar(reproductor._retrato.anchor_left < 0.5, "los demás retratos vuelven a la izquierda")
	for _paso in 30:
		if reproductor._id_nodo == "llegada":
			break
		_dar_paso(reproductor, 0, true)
	_comprobar(EstadoPartida.paisaje_actual == "cais_do_sodre" and pedidos.back() == ["tren_interior_dia", "cais_do_sodre"] and a_negro.back() == false, "al llegar a la parada cambia el paisaje de los vitrales")
	var nodos_cap: Dictionary = Contenido.obtener_capitulo("cais_do_sodre")["nodos"]
	_comprobar(nodos_cap["minijuego_nevera"]["siguiente"] == "raimundo_siesta"
		and nodos_cap["raimundo_siesta"].get("fondo") == "tren_interior_pleno_dia"
		and nodos_cap["raimundo_siesta"].get("paisaje") == "cais_do_sodre_pleno_dia"
		and nodos_cap["raimundo_siesta"].get("transicion") == "negro",
		"tras la nevera de Raimundo se pasa a pleno día con fundido a negro")
	_comprobar(nodos_cap["raimundo_siesta"]["personaje"] == "seu_raimundo"
		and "cochilo" in str(nodos_cap["raimundo_siesta"]["texto"])
		and nodos_cap["raimundo_siesta"]["siguiente"] == "raimundo_pregunta",
		"tras la nevera, Seu Raimundo dice en portugués que va a echarse una siesta")
	_comprobar(nodos_cap["raimundo_pregunta"]["personaje"] == "seu_raimundo"
		and nodos_cap["raimundo_pregunta"]["siguiente"] == "presentacion",
		"al despertar y antes de presentarte, Seu Raimundo dice que olvidó preguntar quién eres")
	EstadoPartida.desde_diccionario(JSON.parse_string(JSON.stringify(EstadoPartida.a_diccionario())))
	_comprobar(EstadoPartida.paisaje_actual == "cais_do_sodre", "el paisaje se conserva al guardar y cargar")
	pedidos.clear()
	reproductor.iniciar("cais_do_sodre", EstadoPartida.nodo_actual)
	_comprobar(pedidos.size() == 1 and pedidos[0] == ["tren_interior_dia", "cais_do_sodre"], "al cargar se recupera el fondo y el paisaje guardados")
	pedidos.clear()
	a_negro.clear()
	reproductor._ir_a("minijuego_nevera")
	_comprobar(reproductor.minijuego_abierto() and a_negro == [true] and pedidos[0] == [EstadoPartida.fondo_actual, EstadoPartida.paisaje_actual],
		"al entrar en el minijuego de la nevera hay fundido a negro sin cambiar de fondo")
	a_negro.clear()
	reproductor.iniciar("cais_do_sodre", "minijuego_nevera")
	_comprobar(a_negro == [false], "al cargar en el minijuego de la nevera no se repite el fundido")
	reproductor._ir_a("raimundo_siesta")
	_comprobar(a_negro.back() == true, "al salir del minijuego de la nevera hay fundido a negro (a pleno día)")
	reproductor._ir_a("raimundo_pregunta")
	_comprobar(a_negro.back() == true and rotulos.back() == ["Día 1", "Cais do Sodré", {"texto": "Tarde", "luego": "À tarde"}],
		"después de la siesta, fundido a negro con «Día 1 · Cais do Sodré · Tarde → À tarde»")
	EstadoPartida.completar_capitulo()
	_comprobar(EstadoPartida.paisaje_actual == "", "al terminar el capítulo se olvida el paisaje")
	reproductor.queue_free()
	await get_tree().process_frame


## El menú principal tiene «Cargar partida», que abre las ranuras en modo cargar.
func _probar_menu_cargar() -> void:
	print("Menú principal · Cargar partida")
	Guardado.borrar_todos_los_datos()
	var menu := (load("res://escenas/menus/menu_principal.tscn") as PackedScene).instantiate()
	add_child(menu)
	await get_tree().process_frame
	var boton := menu.get_node_or_null("%Cargar") as Button
	_comprobar(boton != null and boton.text == "Cargar partida", "el menú principal tiene el botón «Cargar partida»")
	_comprobar(boton != null and boton.disabled, "sin partidas guardadas, «Cargar partida» está desactivado")
	_comprobar(menu.get_node("%ImagenTitulo").visible and not menu.get_node("%Titulo").visible,
		"el menú muestra el logotipo de art/interfaz/titulo/ en lugar del título escrito")
	menu.queue_free()
	await get_tree().process_frame

	EstadoPartida.nueva_partida()
	Guardado.guardar(2)
	menu = (load("res://escenas/menus/menu_principal.tscn") as PackedScene).instantiate()
	add_child(menu)
	await get_tree().process_frame
	boton = menu.get_node("%Cargar") as Button
	_comprobar(not boton.disabled, "con una partida guardada, «Cargar partida» se puede pulsar")
	boton.pressed.emit()
	await get_tree().process_frame
	var panel = menu.get_node("%PanelRanuras")
	_comprobar(panel.visible and panel.modo == panel.Modo.CARGAR, "«Cargar partida» abre las ranuras en modo cargar")
	var botones_cargar := 0
	for fila in panel.get_node("%Contenido").get_children():
		var accion := fila.get_node_or_null("Accion") as Button
		if accion and accion.text == "Cargar" and not accion.disabled:
			botones_cargar += 1
	_comprobar(botones_cargar == 1, "solo la ranura con partida se puede cargar")
	panel.cerrar()
	await get_tree().process_frame
	_comprobar(not panel.visible, "el panel de ranuras se cierra y vuelve al menú")
	menu.queue_free()
	Guardado.borrar_todos_los_datos()
	await get_tree().process_frame


## El autoguardado (ranura 0) se escribe solo en las decisiones y al salir de la partida.
func _probar_autoguardado() -> void:
	print("Autoguardado")
	Guardado.borrar_todos_los_datos()
	EstadoPartida.nueva_partida()
	var viaje := (load("res://escenas/juego/viaje.tscn") as PackedScene).instantiate()
	add_child(viaje)
	await get_tree().process_frame
	_comprobar(not Guardado.info_ranura(0)["existe"], "al empezar no hay autoguardado")
	Preferencias.establecer_velocidad_texto(Preferencias.VELOCIDADES_TEXTO.find(0.0))
	viaje.get_node("%Reproductor")._ir_a("carlos_1")
	_comprobar(viaje.get_node("%Reproductor")._texto_completo(), "con velocidad «Instantánea» el diálogo aparece entero")
	Preferencias.restablecer()
	viaje.get_node("%Reproductor")._ir_a("eleccion_saludo")
	_comprobar(Guardado.info_ranura(0)["valida"], "una decisión crea el autoguardado")
	_comprobar(Guardado.ranura_mas_reciente() == 0, "Continuar usa el autoguardado si es lo más reciente")
	var opciones: Array = Contenido.obtener_capitulo("cais_do_sodre")["nodos"]["eleccion_saludo"]["opciones"]
	_comprobar(viaje.get_node("%Reproductor").get_node("%Opciones").get_child(1).get_child(0).text == "2. " + str(opciones[1]["texto"]), "las opciones muestran su número")
	var tecla := InputEventKey.new()
	tecla.keycode = KEY_2
	tecla.pressed = true
	# Directo al reproductor: la pantalla está en pleno fundido inicial, que bloquea las teclas.
	viaje.get_node("%Reproductor")._unhandled_input(tecla)
	var elegidas := EstadoPartida.historial.filter(func(e): return e["tipo"] == "opcion")
	_comprobar(EstadoPartida.nodo_actual != "eleccion_saludo" and elegidas.size() == 1 and elegidas[0]["texto"] == opciones[1]["texto"], "la tecla 2 elige la segunda opción")
	viaje._avisar("Aviso de prueba", viaje.Prioridad.SISTEMA)
	await get_tree().process_frame
	viaje.get_node("%Reproductor")._ir_a("minijuego_anuncio")
	_comprobar(viaje._aviso.modulate.a == 0.0 and not viaje._tween_aviso.is_running(), "al abrirse un minijuego, el aviso en pantalla se retira")
	_comprobar(viaje._cola_avisos.any(func(a): return a["texto"] == "Aviso de prueba"), "el aviso retirado espera a que se cierre el minijuego")
	viaje.get_node("%Reproductor")._ir_a("raimundo_2")
	viaje.propagate_notification(NOTIFICATION_WM_CLOSE_REQUEST)
	viaje.free()
	EstadoPartida.reiniciar()
	_comprobar(Guardado.cargar(0)["ok"] and EstadoPartida.nodo_actual == "raimundo_2", "al cerrar la ventana se autoguarda donde estabas")
	_comprobar(not Guardado.guardar(-1)["ok"] and not Guardado.guardar(Guardado.NUMERO_RANURAS + 1)["ok"], "las ranuras fuera de rango se rechazan")

	var menu := (load("res://escenas/menus/menu_principal.tscn") as PackedScene).instantiate()
	add_child(menu)
	await get_tree().process_frame
	_comprobar(menu.get_node("%AyudaContinuar").text.begins_with("Autoguardado"), "el menú dice que Continuar usa el autoguardado")
	menu.get_node("%Nuevo").pressed.emit()
	_comprobar(menu._confirmar_nuevo.visible, "con autoguardado, «Nuevo viaje» pide confirmación")
	menu._confirmar_nuevo.hide()
	EstadoPartida.nueva_partida()
	Guardado.guardar(1)
	var ranuras = menu.get_node("%PanelRanuras")
	ranuras.abrir_en_modo(ranuras.Modo.GUARDAR)
	var marca := FileAccess.get_modified_time(Guardado.ruta_ranura(1))
	ranuras.get_node("%Contenido").get_child(0).get_node("Accion").pressed.emit()
	_comprobar(ranuras._confirmar_sobrescribir.visible, "guardar encima de una partida pide confirmación")
	ranuras._confirmar_sobrescribir.hide()
	ranuras.get_node("%Contenido").get_child(1).get_node("Accion").pressed.emit()
	_comprobar(not ranuras._confirmar_sobrescribir.visible and Guardado.info_ranura(2)["valida"], "una ranura vacía se guarda sin preguntar")
	_comprobar(FileAccess.get_modified_time(Guardado.ruta_ranura(1)) == marca, "cancelar no sobrescribe la ranura")
	ranuras.cerrar()
	menu.get_node("%Cargar").pressed.emit()
	var filas: Array = menu.get_node("%PanelRanuras").get_node("%Contenido").get_children()
	_comprobar(filas.size() == Guardado.NUMERO_RANURAS + 1 and filas[0].get_child(0).get_child(0).text == "Autoguardado",
		"al cargar, el autoguardado aparece primero")
	menu.free()

	# Tras «Borrar todos los datos» no queda partida y salir no la vuelve a crear.
	EstadoPartida.nueva_partida()
	Guardado.borrar_todos_los_datos()
	EstadoPartida.reiniciar()
	Guardado.autoguardar()
	_comprobar(not Guardado.info_ranura(0)["existe"], "sin partida en curso no se autoguarda")


## Archivos de art/ que el juego usa. Si se renombra o borra alguno, esta lista avisa.
const ARCHIVOS_ARTE := [
	"interfaz/botones/boton_normal.png", "interfaz/botones/boton_encima.png",
	"interfaz/botones/boton_pulsado.png", "interfaz/botones/boton_desactivado.png",
	"interfaz/botones/boton_foco.png", "interfaz/botones/ficha_palabra_normal.png",
	"interfaz/botones/ficha_palabra_encima.png", "interfaz/botones/interruptor_encendido.png",
	"interfaz/botones/interruptor_apagado.png",
	"interfaz/paneles/panel.png", "interfaz/paneles/marco.png", "interfaz/paneles/marco_translucido.png",
	"interfaz/paneles/caja_dialogo.png", "interfaz/paneles/barra_superior.png",
	"interfaz/paneles/ventana.png", "interfaz/paneles/menu_desplegable.png", "interfaz/paneles/fondo_aviso.png",
	"interfaz/controles/campo_texto.png", "interfaz/controles/barra_fondo.png",
	"interfaz/controles/barra_relleno.png", "interfaz/controles/deslizador_agarre.png",
	"interfaz/controles/deslizador_agarre_encima.png",
	"interfaz/mapa/parada_disponible.png", "interfaz/mapa/parada_sin_contenido.png",
	"interfaz/mapa/parada_actual.png", "interfaz/mapa/via.png",
	"minijuegos/ficha.png", "minijuegos/ficha_borde.png", "minijuegos/carril.png",
	"minijuegos/cabecera_carril.png", "minijuegos/bandeja.png", "minijuegos/lanzador.png",
	"minijuegos/anzuelo.png", "interfaz/titulo/titulo.png",
	"retratos/carlos.png", "retratos/carlos_video.png", "retratos/seu_raimundo.png",
	"retratos/carlos_severo.png", "retratos/carlos_sonrisa.png", "retratos/carlos_sorpresa.png",
	"retratos/seu_raimundo_sonrisa.png", "retratos/seu_raimundo_risa.png",
	"retratos/seu_raimundo_risa_nerviosa.png", "retratos/seu_raimundo_disgusto.png",
	"retratos/seu_raimundo_sorpresa.png", "retratos/seu_raimundo_tristeza.png",
	"retratos/seu_raimundo_orgullo.png", "retratos/seu_raimundo_pensativo.png",
	"retratos/seu_raimundo_nostalgia.png",
	"retratos/alice.png", "retratos/alice_enfado.png", "retratos/alice_disgusto.png",
	"retratos/alice_cansancio.png", "retratos/alice_sonrisa.png", "retratos/alice_sonrisa_gentil.png",
	"retratos/alice_risa.png", "retratos/alice_sorpresa.png", "retratos/alice_tristeza.png",
	"retratos/alice_nostalgia.png", "retratos/alice_verguenza.png",
	"fondos/tren_interior.png", "fondos/tren_interior_dia.png", "fondos/menu_principal.png",
	"fondos/negro.png", "fondos/tv_carlos.png", "fondos/tren_oscuro.png",
	"fondos/paisajes/en_la_via_dia.png", "fondos/paisajes/luz_blanca.png", "fondos/tren_interior_pleno_dia.png",
	"fondos/paisajes/cais_do_sodre_pleno_dia.png",
]


func _probar_arte() -> void:
	print("Arte reemplazable (art/)")
	var faltan: PackedStringArray = []
	for archivo in ARCHIVOS_ARTE:
		if not load(Arte.CARPETA + archivo) is Texture2D:
			faltan.append(archivo)
	_comprobar(faltan.is_empty(), "todas las imágenes de art/ existen y cargan %s" % [faltan])
	var leeme := FileAccess.get_file_as_string("res://art/LEEME.txt")
	var sin_documentar: PackedStringArray = []
	for archivo in ARCHIVOS_ARTE:
		if not archivo.get_file() in leeme:
			sin_documentar.append(archivo)
	_comprobar(sin_documentar.is_empty(), "art/LEEME.txt describe cada imagen %s" % [sin_documentar])

	# El tema dibuja botones, paneles y menús con imágenes de art/, no con estilos de código.
	var tema := load("res://recursos/tema.tres") as Theme
	var estilos := [
		["Button", "normal"], ["Button", "hover"], ["Button", "pressed"], ["Button", "disabled"], ["Button", "focus"],
		["PanelContainer", "panel"], ["Marco", "panel"], ["MarcoTranslucido", "panel"], ["CajaDialogo", "panel"],
		["BarraSuperior", "panel"], ["FichaPalabra", "normal"], ["FichaPalabra", "hover"], ["LineEdit", "normal"],
		["ProgressBar", "background"], ["ProgressBar", "fill"], ["PopupMenu", "panel"], ["Window", "embedded_border"],
		["AcceptDialog", "panel"], ["HSlider", "slider"], ["VScrollBar", "grabber"],
	]
	var sin_textura: PackedStringArray = []
	for par in estilos:
		var estilo := tema.get_stylebox(par[1], par[0])
		if not (estilo is StyleBoxTexture and estilo.texture and estilo.texture.resource_path.begins_with(Arte.CARPETA)):
			sin_textura.append("%s/%s" % par)
	_comprobar(sin_textura.is_empty(), "botones, paneles y menús usan texturas de art/ %s" % [sin_textura])
	var planos := 0
	for tipo in tema.get_stylebox_type_list():
		for nombre in tema.get_stylebox_list(tipo):
			if tema.get_stylebox(nombre, tipo) is StyleBoxFlat:
				planos += 1
	_comprobar(planos == 0, "el tema ya no tiene estilos planos dibujados por código")
	var icono := tema.get_icon("checked", "CheckButton")
	_comprobar(icono != null and icono.resource_path.begins_with(Arte.CARPETA), "los interruptores usan imágenes de art/")

	# Fondos y paisajes viven en art/fondos/.
	var rutas_malas: PackedStringArray = []
	for id in Contenido.fondos:
		var ruta := str(Contenido.fondos[id].get("imagen", ""))
		if not ruta.begins_with(Arte.CARPETA + "fondos/") or not ResourceLoader.exists(ruta):
			rutas_malas.append(id)
	for id in Contenido.paisajes:
		var ruta := str(Contenido.paisajes[id].get("imagen", ""))
		if not ruta.begins_with(Arte.CARPETA + "fondos/paisajes/") or not ResourceLoader.exists(ruta):
			rutas_malas.append(id)
	_comprobar(rutas_malas.is_empty(), "cada fondo y paisaje tiene su PNG en art/fondos/ %s" % [rutas_malas])
	var escenario = (load("res://escenas/comunes/escenario.tscn") as PackedScene).instantiate()
	add_child(escenario)
	escenario.mostrar("tren_interior", "cascais", true)
	await get_tree().process_frame
	var composicion: Node = escenario.get_child(0)
	_comprobar(not escenario.es_provisional and composicion.has_node("Paisaje") and composicion.has_node("Fondo"),
		"el tren se compone con las imágenes de art/: paisaje detrás y vagón delante")
	escenario.queue_free()

	# Ayudante Arte.
	_comprobar(Arte.textura("res://art/no_existe.png") == null, "una imagen que falta devuelve null sin romper nada")
	_comprobar(Arte.caja(Arte.FICHA, 12) is StyleBoxTexture, "las fichas de los minijuegos usan art/minijuegos/ficha.png")
	_comprobar(Arte.retrato("carlos", "risa") == Arte.retrato("carlos"), "sin PNG de la expresión se usa el retrato general")
	_comprobar(Arte.retrato("carlos", "sonrisa") != null and Arte.retrato("carlos", "sonrisa") != Arte.retrato("carlos"),
		"con PNG de la expresión se usa ese retrato")
	_comprobar(Arte.retrato("narrador") == null, "el narrador no tiene retrato")

	# Retratos en el diálogo.
	var reproductor = (load("res://escenas/juego/reproductor_dialogo.tscn") as PackedScene).instantiate()
	add_child(reproductor)
	await get_tree().process_frame
	var imagen: TextureRect = reproductor.get_node("%ImagenRetrato")
	reproductor._mostrar_personaje("carlos", "sonrisa")
	_comprobar(imagen.visible and imagen.texture == Arte.retrato("carlos", "sonrisa") and not reproductor.get_node("%ColorRetrato").visible,
		"el diálogo muestra el retrato de art/retratos/")
	Contenido.personajes["prueba_sin_retrato"] = {"nombre": "Prueba", "color": "#123456"}
	reproductor._mostrar_personaje("prueba_sin_retrato", "")
	_comprobar(not imagen.visible and reproductor.get_node("%ColorRetrato").visible,
		"sin PNG el retrato vuelve al recuadro de color con la inicial")
	Contenido.personajes.erase("prueba_sin_retrato")
	reproductor.queue_free()

	# Mapa: paradas y vía con imágenes.
	var mapa = (load("res://escenas/juego/mapa.tscn") as PackedScene).instantiate()
	add_child(mapa)
	await get_tree().process_frame
	mapa.abrir()
	await get_tree().process_frame
	var paradas := mapa.find_children("Parada", "TextureRect", true, false)
	var vias := mapa.find_children("Via", "TextureRect", true, false)
	var sin_imagen := paradas.filter(func(parada): return parada.texture == null)
	_comprobar(paradas.size() == Contenido.estaciones.size() and sin_imagen.is_empty() and vias.size() == paradas.size() - 1,
		"el mapa dibuja paradas y vía con imágenes de art/interfaz/mapa/")
	mapa.queue_free()
	await get_tree().process_frame


func _probar_minijuego() -> void:
	print("Minijuego de ordenar")
	var minijuego = (load("res://escenas/juego/minijuegos/minijuego_ordenar.tscn") as PackedScene).instantiate()
	add_child(minijuego)
	await get_tree().process_frame
	var datos: Dictionary = Contenido.obtener_capitulo("cais_do_sodre")["nodos"]["minijuego_presentacion"]
	var resultado := [{}]
	minijuego.terminado.connect(func(r): resultado[0] = r)
	minijuego.iniciar(datos)
	_comprobar(minijuego._zona_banco.get_child_count() == 5, "el banco tiene las cinco palabras")

	# Error: orden incorrecto. Debe reaccionar sin terminar el ejercicio.
	_colocar(minijuego, ["maquinista", "Eu", "o", "sou", "novo"])
	minijuego._comprobar()
	_comprobar(not minijuego._resuelto and minijuego._reaccion.text != "", "un error produce una reacción y no termina el ejercicio")

	# Variante válida con matiz: se acepta.
	_colocar(minijuego, ["Eu", "sou", "o", "maquinista", "novo"])
	minijuego._comprobar()
	_comprobar(minijuego._resuelto, "una variante correcta se acepta con un matiz")
	minijuego._continuar()
	_comprobar(resultado[0].get("primer_intento") == false, "con errores previos no cuenta como primer intento")

	# Acierto directo al primer intento.
	minijuego.iniciar(datos)
	_colocar(minijuego, ["Eu", "sou", "o", "novo", "maquinista"])
	minijuego._comprobar()
	minijuego._continuar()
	_comprobar(resultado[0].get("primer_intento") == true, "acertar a la primera se reconoce")

	# Guardar a mitad del ejercicio conserva fichas e intentos: no se recupera la bonificación.
	minijuego.iniciar(datos)
	_colocar(minijuego, ["maquinista", "Eu", "o", "sou", "novo"])
	minijuego._comprobar()
	_colocar(minijuego, ["Eu", "sou"])
	var estado: Dictionary = JSON.parse_string(JSON.stringify(minijuego.obtener_estado()))
	minijuego.iniciar(datos, estado)
	_comprobar(str(minijuego._zona_frase.palabras()) == str(["Eu", "sou"]), "al retomar, las fichas siguen donde estaban")
	_colocar(minijuego, ["Eu", "sou", "o", "novo", "maquinista"])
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


## Recorre el capítulo con el reproductor eligiendo siempre la opción indicada (-1 = la última).
## Devuelve los nodos visitados (id -> tipo).
func _recorrer(reproductor, terminado: Array, opcion: int, primer_intento: bool) -> Dictionary:
	var visitados := {}
	for _paso in 800:
		if terminado[0]:
			break
		visitados[reproductor._id_nodo] = str(reproductor._nodo.get("tipo", ""))
		_dar_paso(reproductor, opcion, primer_intento)
	return visitados


func _dar_paso(reproductor, opcion: int, primer_intento: bool) -> void:
	var tipo := str(reproductor._nodo.get("tipo", ""))
	if tipo == "eleccion":
		var opciones: Array = reproductor._nodo["opciones"]
		reproductor._elegir(opciones[opcion if opcion >= 0 else opciones.size() + opcion])
	elif reproductor.minijuego_abierto():
		reproductor._minijuego.hide()
		reproductor._arcade.hide()
		reproductor._al_terminar_minijuego({"primer_intento": primer_intento})
	else:
		reproductor._completar_texto()
		reproductor._avanzar()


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


## Los tres minijuegos arcade: se pueden jugar de verdad (con un «jugador» automático),
## los errores no castigan, la ayuda aparece tras varios errores y el estado se guarda.
func _probar_minijuegos_arcade() -> void:
	print("Minijuegos arcade")
	var nodos: Dictionary = Contenido.obtener_capitulo("cais_do_sodre")["nodos"]
	var minijuego = (load("res://escenas/juego/minijuegos/minijuego_arcade.tscn") as PackedScene).instantiate()
	add_child(minijuego)
	var resultado := [{}]
	minijuego.terminado.connect(func(r): resultado[0] = r)

	# --- Atrapar: anuncio de la estación ---
	await _empezar_arcade(minijuego, nodos["minijuego_anuncio"])
	var modo: ModoArcade = minijuego._modo
	_comprobar(modo is ModoAtrapar and modo.activo, "el anuncio usa el modo atrapar y empieza al pulsar «Empezar»")
	modo._atrapar({"texto": "próximo", "indice": -1, "distractor": nodos["minijuego_anuncio"]["distractores"][0]})
	_comprobar(minijuego._errores == 1 and not minijuego._resuelto and "femenina" in minijuego._pista.text, "atrapar una palabra equivocada da una pista y no termina")
	_comprobar(minijuego._reaccion.text != "", "atrapar una palabra equivocada produce una reacción")
	modo._atrapar({"texto": "estação:", "indice": 3, "distractor": {}})
	_comprobar(minijuego._errores == 2 and "más adelante" in minijuego._pista.text, "atrapar una palabra fuera de orden avisa de que va más adelante")
	await _jugar_atrapar(modo)
	_comprobar(minijuego._resuelto and minijuego._boton_continuar.visible, "se puede completar el anuncio moviendo la bandeja")
	_comprobar("Cais do Sodré." in minijuego._progreso.text, "la frase atrapada se muestra completa")
	minijuego._continuar()
	_comprobar(resultado[0].get("primer_intento") == false and resultado[0].get("errores", 0) >= 2, "con errores no hay bonificación")

	await _empezar_arcade(minijuego, nodos["minijuego_anuncio"])
	await _jugar_atrapar(minijuego._modo)
	minijuego._continuar()
	_comprobar(resultado[0].get("primer_intento") == true, "un anuncio sin errores cuenta como primer intento %s" % str(resultado[0]))

	# --- Disparar: la nevera de Raimundo ---
	await _empezar_arcade(minijuego, nodos["minijuego_nevera"])
	modo = minijuego._modo
	_comprobar(modo is ModoDisparar and modo._palabras.size() == 10, "la nevera usa el modo disparar con diez palabras")
	var poeira: Dictionary = {}
	for palabra in modo._palabras:
		if palabra["texto"] == "poeira":
			poeira = palabra
	modo._alcanzar(poeira, Rect2())
	_comprobar(minijuego._errores == 1 and "Poeira?" in minijuego._reaccion.text, "acertar a un distractor da la reacción propia de Raimundo")
	_comprobar(modo._palabras.size() == 9, "el distractor alcanzado se esfuma para no tapar a los demás")
	modo._desplazamiento.y = minijuego._arena.size.y
	modo._mover_formacion(0.01)
	_comprobar(modo._desplazamiento.y < 20.0, "si la formación llega abajo vuelve a subir, sin perder")
	await _jugar_disparar(modo)
	_comprobar(minijuego._resuelto, "se puede vaciar la nevera disparando (quedan %d)" % modo._objetivos_restantes())
	minijuego._continuar()

	# --- Clasificar: registro formal e informal ---
	await _empezar_arcade(minijuego, nodos["minijuego_registro"])
	modo = minijuego._modo
	_comprobar(modo is ModoClasificar and modo._orden.size() == 7, "el repaso usa el modo clasificar con siete piezas")
	# Se pone primero una pieza que solo vale en una columna y se suelta en la otra.
	for i in modo._orden.size():
		if modo._orden[i]["categorias"].size() == 1:
			var primera = modo._orden[0]
			modo._orden[0] = modo._orden[i]
			modo._orden[i] = primera
			break
	var pieza: Dictionary = modo._pieza_actual()
	modo._carril = 1 if str(modo._categorias()[0]["id"]) in pieza["categorias"] else 0
	modo.accion()
	for _i in 60:
		if minijuego._errores > 0:
			break
		modo._process(0.05)
	_comprobar(minijuego._errores == 1 and modo._pieza_actual() == pieza and modo._y < 60.0, "una pieza en la columna equivocada vuelve a subir")
	await _jugar_clasificar(modo)
	_comprobar(minijuego._resuelto, "se pueden colocar todas las piezas")
	_comprobar(modo._lineas >= 1, "las filas completas desaparecen como en los juegos de bloques")
	minijuego._continuar()

	# --- Memoria: presente y pasado con Alice ---
	await _empezar_arcade(minijuego, nodos["minijuego_memoria"])
	modo = minijuego._modo
	_comprobar(modo is ModoMemoria and modo._cartas.size() == 12, "el juego de Alice usa el modo memoria con doce cartas")
	modo.levantar(0)
	_comprobar(modo._levantadas.is_empty() and modo._boca_arriba(5), "durante la vista previa se ven todas y no se pueden levantar")
	modo._process(modo.TIEMPO_VISTA_PREVIA + 0.1)
	_comprobar(not modo._boca_arriba(5), "tras la vista previa las cartas se dan la vuelta")
	var pareja_0: int = modo._companera(0)
	var otra := 1 if pareja_0 != 1 else 2
	modo.levantar(pareja_0)
	modo.levantar(otra)
	_comprobar(minijuego._errores == 0 and modo._espera_fallo > 0.0, "fallar con cartas nunca vistas no cuenta como error")
	modo._process(modo.TIEMPO_FALLO + 0.1)
	modo.levantar(0)
	modo.levantar(otra)
	_comprobar(minijuego._errores == 1 and "ya había salido" in minijuego._pista.text, "fallar una pareja ya vista es un error con pista")
	modo.levantar(0)
	modo.levantar(pareja_0)
	_comprobar(modo._encontradas == 1 and "→" in minijuego._pista.text, "encontrar una pareja muestra el presente y su pasado")
	_jugar_memoria(modo)
	_comprobar(minijuego._resuelto and "Ganhou" in minijuego._reaccion.text, "se pueden encontrar todas las parejas")
	minijuego._continuar()

	# --- Ayuda sin castigo, pausa y guardado ---
	await _empezar_arcade(minijuego, nodos["minijuego_registro"])
	modo = minijuego._modo
	for _i in minijuego.ERRORES_PARA_AYUDA:
		modo.fallo.emit({"pista": "prueba"})
	_comprobar(minijuego._boton_ayuda.visible and modo.velocidad < 1.0, "tras varios errores el juego va más despacio y aparece la ayuda de Carlos")
	minijuego.pausar(true)
	_comprobar(not modo.activo, "el minijuego se detiene con un panel encima")
	minijuego.pausar(false)
	_comprobar(modo.activo, "el minijuego sigue al cerrar el panel")
	var estado: Dictionary = JSON.parse_string(JSON.stringify(minijuego.obtener_estado()))
	minijuego.iniciar(nodos["minijuego_registro"], estado)
	_comprobar(minijuego._errores == minijuego.ERRORES_PARA_AYUDA and minijuego._modo.velocidad < 1.0, "al retomar se conservan los errores y la calma")
	await _empezar_arcade(minijuego, nodos["minijuego_registro"], estado)
	minijuego._ayudar()
	_comprobar(minijuego._resuelto and "máquina es vieja" in minijuego._reaccion.text, "Carlos puede terminar el ejercicio por ti")
	minijuego._continuar()
	_comprobar(resultado[0].get("ayuda_usada") == true and resultado[0].get("primer_intento") == false, "con ayuda no hay bonificación")

	# --- Validación del contenido ---
	var malo := {"inicio": "a", "nodos": {
		"a": {"tipo": "atrapar", "siguiente": "b"},
		"b": {"tipo": "clasificar", "categorias": [{"id": "x"}, {"id": "y"}], "piezas": [{"texto": "z", "categorias": ["w"]}], "siguiente": "c"},
		"c": {"tipo": "fin"}}}
	malo["nodos"]["c"] = {"tipo": "memoria", "parejas": [{"a": "eu sou", "b": "eu fui"}], "siguiente": "d"}
	malo["nodos"]["d"] = {"tipo": "fin"}
	_comprobar(Contenido.validar_capitulo(malo).size() == 3, "se detectan minijuegos arcade mal escritos")
	minijuego.queue_free()
	await get_tree().process_frame


func _empezar_arcade(minijuego, datos: Dictionary, estado: Dictionary = {}) -> void:
	minijuego.iniciar(datos, estado)
	await get_tree().process_frame
	await get_tree().process_frame
	minijuego._empezar()


## Coloca la bandeja bajo la palabra que toca y evita las demás.
func _jugar_atrapar(modo: ModoAtrapar) -> void:
	for _i in 3000:
		if modo.terminado:
			return
		var destino := -1.0
		for palabra in modo._cayendo:
			if palabra["indice"] == modo._siguiente:
				destino = palabra["pos"].x + palabra["ancho"] / 2.0
				# Si otra palabra más baja caería antes en la bandeja, primero se esquiva.
				for otra in modo._cayendo:
					if otra != palabra and otra["pos"].y > palabra["pos"].y and absf(otra["pos"].x + otra["ancho"] / 2.0 - destino) < modo.ANCHO_BANDEJA / 2.0 + otra["ancho"] / 2.0 + 10.0:
						destino = -1.0
		if destino < 0.0:
			# Sin la palabra buscada, la bandeja se coloca donde no cae ninguna otra.
			var mejor_distancia := -1.0
			for paso in 21:
				var x: float = lerpf(modo.ANCHO_BANDEJA / 2.0, modo.size.x - modo.ANCHO_BANDEJA / 2.0, paso / 20.0)
				var distancia := INF
				for palabra in modo._cayendo:
					distancia = minf(distancia, absf(palabra["pos"].x + palabra["ancho"] / 2.0 - x) - palabra["ancho"] / 2.0)
				if distancia > mejor_distancia:
					mejor_distancia = distancia
					destino = x
		modo.mover_a(destino)
		modo._process(0.05)


## Apunta a la palabra objetivo más baja y dispara.
func _jugar_disparar(modo: ModoDisparar) -> void:
	for _i in 4000:
		if modo.terminado:
			return
		var mejor: Rect2 = Rect2()
		for palabra in modo._palabras:
			if palabra["objetivo"]:
				var rect: Rect2 = modo._rect_palabra(palabra)
				if mejor.size == Vector2.ZERO or rect.end.y > mejor.end.y:
					mejor = rect
		if mejor.size != Vector2.ZERO:
			# Se apunta un poco por delante, como haría una persona.
			var vuelo: float = (modo.size.y - 40.0 - mejor.get_center().y) / modo.VELOCIDAD_DISPARO
			modo.mover_a(mejor.get_center().x + modo._sentido * modo.VELOCIDAD_FORMACION * modo.velocidad * vuelo)
			modo.accion()
		modo._process(0.02)


## Lleva cada pieza a una columna válida y la deja caer.
func _jugar_clasificar(modo: ModoClasificar) -> void:
	for _i in 2000:
		if modo.terminado:
			return
		var pieza := modo._pieza_actual()
		for i in modo._categorias().size():
			if str(modo._categorias()[i]["id"]) in pieza.get("categorias", []):
				modo._carril = i
				break
		modo.accion()
		modo._process(0.05)


## Levanta cada carta junto a su pareja.
func _jugar_memoria(modo: ModoMemoria) -> void:
	for i in modo._cartas.size():
		if modo.terminado:
			return
		if not modo._cartas[i]["encontrada"]:
			modo._process(modo.TIEMPO_FALLO + 0.1)
			modo.levantar(i)
			modo.levantar(modo._companera(i))


func _probar_panel_desarrollo() -> void:
	print("Panel de desarrollo")
	var panel = get_node_or_null("/root/PanelDesarrollo")
	_comprobar(panel != null, "el panel de desarrollo existe en compilaciones de depuración")
	if panel == null:
		return
	var fps: Dictionary = panel.estadisticas_fps([1.0 / 60.0, 1.0 / 60.0, 1.0 / 60.0, 0.1])
	_comprobar(is_equal_approx(fps["bajo_1"], 10.0), "el 1 %% bajo toma el cuadro más lento (%s)" % fps["bajo_1"])
	_comprobar(absf(fps["promedio"] - 4.0 / 0.15) < 0.01, "el promedio de FPS sale del tiempo total (%s)" % fps["promedio"])
	var marcas: PackedStringArray = panel.marcas_del_capitulo("cais_do_sodre")
	_comprobar("pasaje_perdonado" in marcas and "saludo_seco" in marcas, "el panel encuentra las marcas del guion")
	_comprobar(panel.buscar_siguiente("cais_do_sodre", "carlos_1", ["atrapar"]) == "minijuego_anuncio", "busca el siguiente minijuego")
	_comprobar(panel.buscar_siguiente("cais_do_sodre", "", ["eleccion"]) == "eleccion_saludo", "busca la primera elección")

	EstadoPartida.reiniciar()
	panel.preparar_salto("cais_do_sodre", "alice_dia3")
	_comprobar(EstadoPartida.en_partida and EstadoPartida.nodo_actual == "alice_dia3", "preparar un salto empieza partida y fija el nodo")

	# Ganar un minijuego con el panel aplica los efectos y sigue el guion.
	var reproductor = (load("res://escenas/juego/reproductor_dialogo.tscn") as PackedScene).instantiate()
	add_child(reproductor)
	await get_tree().process_frame
	EstadoPartida.nueva_partida()
	EstadoPartida.conocer("seu_raimundo")
	reproductor.iniciar("cais_do_sodre", "minijuego_nevera")
	_comprobar(reproductor.minijuego_abierto(), "el minijuego del salto está abierto")
	reproductor.forzar_fin_minijuego(panel.RESULTADOS["excelente"])
	_comprobar(not reproductor.minijuego_abierto(), "ganar con el panel cierra el minijuego")
	_comprobar(EstadoPartida.nodo_actual != "minijuego_nevera", "tras ganar, el guion avanza (%s)" % EstadoPartida.nodo_actual)
	reproductor.queue_free()
	EstadoPartida.reiniciar()
