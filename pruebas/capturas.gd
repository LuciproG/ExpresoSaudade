extends Node
## Herramienta de capturas: recorre todas las pantallas y guarda imágenes PNG en
## <carpeta del proyecto>/capturas/<proporción>_<texto>/, para revisar el diseño.
## Ejecutar con ventana (no headless):
##   godot --path . res://pruebas/capturas.tscn
## Usa datos temporales propios: no toca tus partidas ni tus ajustes.
## Entre 1280×720 y 1920×1080 solo cambia la escala (estirado «canvas_items»): el diseño
## depende de la proporción, por eso basta capturar 16:9 (1280×720) y 16:10 (1280×800).

const COMBINACIONES := [
	{"nombre": "16x9_normal", "tamano": Vector2i(1280, 720), "texto_grande": false},
	{"nombre": "16x10_normal", "tamano": Vector2i(1280, 800), "texto_grande": false},
	{"nombre": "16x9_grande", "tamano": Vector2i(1280, 720), "texto_grande": true},
	{"nombre": "16x10_grande", "tamano": Vector2i(1280, 800), "texto_grande": true},
]

var _carpeta := ""


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	Guardado.carpeta = "user://capturas_temporal/partidas"
	Preferencias.ruta_archivo = "user://capturas_temporal/preferencias.cfg"
	DirAccess.make_dir_recursive_absolute("user://capturas_temporal")
	if DisplayServer.get_name() == "headless":
		print("Las capturas necesitan ventana: ejecuta sin --headless.")
		get_tree().quit(1)
		return
	DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_WINDOWED)
	for combinacion in COMBINACIONES:
		await _capturar_combinacion(combinacion)
	Guardado.borrar_todos_los_datos()
	print("Capturas guardadas en: " + ProjectSettings.globalize_path("res://capturas"))
	get_tree().quit(0)


func _capturar_combinacion(combinacion: Dictionary) -> void:
	_carpeta = "res://capturas/%s" % combinacion["nombre"]
	# Cada combinación empieza sin partidas (la anterior deja un autoguardado al salir).
	Guardado.borrar_todos_los_datos()
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(_carpeta))
	DisplayServer.window_set_size(combinacion["tamano"])
	Preferencias.texto_grande = combinacion["texto_grande"]
	Preferencias.mostrar_traducciones = true
	Preferencias.aplicar_texto()
	await _esperar(6)

	# --- Menú principal y sus paneles ---
	var menu: Control = load("res://escenas/menus/menu_principal.tscn").instantiate()
	add_child(menu)
	await _capturar("01_menu_principal")
	menu.get_node("%PanelAjustes").abrir()
	await _capturar("02_ajustes")
	menu.get_node("%PanelAjustes").get_node("%ConfirmarBorrado").popup_centered()
	await _capturar("03_confirmar_borrado")
	menu.get_node("%PanelAjustes").get_node("%ConfirmarBorrado").hide()
	menu.get_node("%PanelAjustes").cerrar()
	menu.get_node("%PanelComoJugar").abrir()
	await _capturar("04_como_jugar")
	menu.get_node("%PanelComoJugar").cerrar()
	menu.get_node("%PanelCreditos").abrir()
	await _capturar("05_creditos")
	menu.get_node("%PanelCreditos").cerrar()
	EstadoPartida.nueva_partida()
	Guardado.guardar(1)
	menu._actualizar_continuar()
	menu.get_node("%Cargar").pressed.emit()
	await _capturar("05b_cargar_partida")
	Guardado.borrar_todos_los_datos()
	menu.queue_free()
	await _esperar(2)

	# --- Partida ---
	EstadoPartida.nueva_partida()
	var viaje: Control = load("res://escenas/juego/viaje.tscn").instantiate()
	add_child(viaje)
	await _esperar(2)
	var reproductor = viaje.get_node("%Reproductor")
	reproductor._ir_a("grabacion")
	reproductor._completar_texto()
	await get_tree().create_timer(0.8).timeout
	await _capturar("06_dialogo_carlos_video")
	reproductor._ir_a("interrupcion")
	reproductor._completar_texto()
	await get_tree().create_timer(0.8).timeout
	await _capturar("07_dialogo_narrador")
	reproductor._ir_a("carlos_1")
	reproductor._completar_texto()
	await get_tree().create_timer(0.8).timeout
	await _capturar("07a_carlos_derecha")
	reproductor._ir_a("carlos_4")
	reproductor._completar_texto()
	await get_tree().create_timer(0.6).timeout
	await _capturar("07b_fundido_a_negro")
	await get_tree().create_timer(1.9).timeout
	await _capturar("07b2_rotulo_dia_1")
	await get_tree().create_timer(4.5).timeout
	await _capturar("07c_dialogo_carlos_de_dia")
	reproductor._ir_a("raimundo_siesta")
	reproductor._completar_texto()
	await get_tree().create_timer(3.7).timeout
	await _capturar("07d_dialogo_pleno_dia")
	reproductor._ir_a("raimundo_pregunta")
	await get_tree().create_timer(2.5).timeout
	await _capturar("07e_rotulo_tarde")
	await get_tree().create_timer(3.0).timeout
	await _capturar("07f_rotulo_a_tarde")
	await get_tree().create_timer(4.0).timeout
	reproductor._ir_a("raimundo_1")
	reproductor._completar_texto()
	await _capturar("08_dialogo_raimundo")
	reproductor._ir_a("eleccion_saludo")
	reproductor._completar_texto()
	await _capturar("09_eleccion")
	reproductor._elegir(reproductor._nodo["opciones"][0])
	reproductor._completar_texto()
	var historial = viaje.get_node("%PanelHistorial")
	historial.abrir()
	await _esperar(4)
	await _capturar("09b_historial")
	historial.cerrar()
	reproductor._ir_a("minijuego_presentacion")
	await _capturar("10_minijuego")
	var minijuego = reproductor.get_node("%Minijuego")
	for palabra in ["maquinista", "Eu", "o"]:
		for ficha in minijuego._zona_banco.get_children():
			if ficha.palabra == palabra:
				minijuego._zona_frase.recibir_ficha(ficha)
				break
	minijuego._comprobar()
	minijuego._pedir_pista()
	await _capturar("11_minijuego_reaccion")
	minijuego.hide()
	reproductor._al_terminar_minijuego({"primer_intento": true})
	reproductor._completar_texto()

	# --- Minijuegos arcade: pantalla inicial y en plena partida (con una reacción) ---
	var arcade = reproductor.get_node("%Arcade")
	var nodos: Dictionary = Contenido.obtener_capitulo("cais_do_sodre")["nodos"]
	reproductor._ir_a("minijuego_anuncio")
	await _capturar("11a_atrapar_inicio")
	arcade._empezar()
	for _i in 70:
		arcade._modo._process(0.05)
	arcade._modo._atrapar({"texto": "próximo", "indice": -1, "distractor": nodos["minijuego_anuncio"]["distractores"][0]})
	await _capturar("11b_atrapar_jugando")
	reproductor._ir_a("minijuego_nevera")
	await get_tree().create_timer(1.6).timeout
	await _capturar("11c0_nevera_en_negro")
	await get_tree().create_timer(2.2).timeout
	arcade._empezar()
	for _i in 30:
		arcade._modo._process(0.05)
	for palabra in arcade._modo._palabras:
		if palabra["texto"] == "passagem":
			arcade._modo._alcanzar(palabra, arcade._modo._rect_palabra(palabra))
			break
	arcade._modo.accion()
	arcade._modo._process(0.2)
	await _capturar("11c_disparar_jugando")
	reproductor._ir_a("minijuego_registro")
	arcade._empezar()
	for _i in 3:
		arcade._modo._carril = 0 if "senhor" in arcade._modo._pieza_actual()["categorias"] else 1
		arcade._modo.accion()
		for _j in 20:
			arcade._modo._process(0.05)
	arcade._modo._process(0.8)
	arcade._pedir_pista()
	await _capturar("11d_clasificar_jugando")
	arcade._ayudar()
	await _capturar("11e_arcade_terminado")
	arcade.hide()
	reproductor._al_terminar_minijuego({"primer_intento": true})
	reproductor._completar_texto()

	# --- Alice: llegada de noche, diálogo de día, memoria y despedida ---
	reproductor._ir_a("alice_1")
	await get_tree().create_timer(11.0).timeout
	reproductor._completar_texto()
	await _capturar("12a_alice_noche")
	reproductor._ir_a("alice_dia2")
	await get_tree().create_timer(11.0).timeout
	reproductor._ir_a("alice_presentarse")
	reproductor._completar_texto()
	await _capturar("12b_alice_dia")
	reproductor._ir_a("minijuego_memoria")
	await _capturar("12c_memoria_vista_previa")
	arcade._empezar()
	arcade._modo._process(arcade._modo.TIEMPO_VISTA_PREVIA + 0.1)
	var otra := 1 if arcade._modo._companera(0) != 1 else 2
	arcade._modo.levantar(0)
	arcade._modo.levantar(arcade._modo._companera(0))
	arcade._modo.levantar(otra)
	await _capturar("12d_memoria_jugando")
	arcade.hide()
	reproductor._ir_a("cierre_alice_amistoso")
	await get_tree().create_timer(11.0).timeout
	reproductor._completar_texto()
	await _capturar("12e_alice_despedida")

	viaje.get_node("%PanelCuaderno").abrir()
	await _capturar("12_cuaderno")
	viaje.get_node("%PanelCuaderno").cerrar()
	viaje.get_node("%PanelVinculos").abrir()
	await _capturar("13_vinculos")
	viaje.get_node("%PanelVinculos").cerrar()
	viaje.get_node("%PanelMapa").abrir()
	await _capturar("14_mapa_en_viaje")
	viaje.get_node("%PanelMapa").cerrar()

	var pausa = viaje.get_node("%MenuPausa")
	pausa.abrir()
	await _capturar("15_pausa")
	pausa.get_node("%PanelAjustes").abrir()
	await _capturar("16_pausa_ajustes")
	pausa.get_node("%PanelAjustes").cerrar()
	pausa.get_node("%PanelRanuras").abrir_en_modo(0)
	await _capturar("17_pausa_guardar")
	pausa.get_node("%PanelRanuras").cerrar()
	pausa.cerrar()

	reproductor._ir_a("fin")
	reproductor._completar_texto()
	await _capturar("18_fin_texto")
	reproductor._avanzar()
	await _esperar(2)
	await _capturar("19_cierre")
	viaje.get_node("%PanelCierre").cerrar()
	viaje.get_node("%PanelMapa").abrir()
	await _capturar("20_mapa_completado")
	viaje.queue_free()
	get_tree().paused = false
	await _esperar(2)


func _capturar(nombre: String) -> void:
	await _esperar(4)
	await RenderingServer.frame_post_draw
	var imagen := get_viewport().get_texture().get_image()
	imagen.save_png(ProjectSettings.globalize_path("%s/%s.png" % [_carpeta, nombre]))


func _esperar(fotogramas: int) -> void:
	for _i in fotogramas:
		await get_tree().process_frame
