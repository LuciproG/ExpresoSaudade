extends Node
## Guardado y carga local de partidas.
##
## Cada ranura es un archivo JSON en user://partidas/. El estado se guarda como texto junto
## con su suma MD5: si el archivo se corta o alguien lo edita mal, la suma no coincide y la
## partida se considera dañada. Antes de sobrescribir una ranura válida se conserva una copia
## de respaldo (.bak), que se usa automáticamente si el archivo principal está dañado.

const CARPETA_POR_DEFECTO := "user://partidas"
const NUMERO_RANURAS := 3
## Ranura del autoguardado: el juego la escribe solo (en decisiones, minijuegos y al salir).
## No se puede elegir para guardar a mano, pero sí para cargar.
const RANURA_AUTOMATICA := 0
const VERSION_FORMATO := 1
const IDENTIFICADOR_JUEGO := "expreso_saudade"

## Carpeta de partidas. Las pruebas automáticas la cambian para no tocar los datos reales.
var carpeta := CARPETA_POR_DEFECTO


func ruta_ranura(ranura: int) -> String:
	return "%s/ranura_%d.json" % [carpeta, ranura]


func ruta_respaldo(ranura: int) -> String:
	return ruta_ranura(ranura) + ".bak"


# --- Guardar ---------------------------------------------------------------------------

## Guarda la partida actual. Devuelve {"ok": bool, "mensaje": String}.
func guardar(ranura: int) -> Dictionary:
	if ranura < RANURA_AUTOMATICA or ranura > NUMERO_RANURAS:
		return _resultado(false, "La ranura %d no existe." % ranura)
	if not EstadoPartida.en_partida:
		return _resultado(false, "No hay ninguna partida en curso para guardar.")
	var error := DirAccess.make_dir_recursive_absolute(carpeta)
	if error != OK:
		return _resultado(false, "No se pudo crear la carpeta de partidas (%s)." % error_string(error))

	var texto_estado := JSON.stringify(EstadoPartida.a_diccionario(), "", true)
	var envoltorio := {
		"juego": IDENTIFICADOR_JUEGO,
		"formato": VERSION_FORMATO,
		"fecha": Time.get_datetime_string_from_system(false, true),
		"marca_tiempo": Time.get_unix_time_from_system(),
		"resumen": _resumen_partida(),
		"estado": texto_estado,
		"suma": texto_estado.md5_text(),
	}
	var ruta := ruta_ranura(ranura)
	var respaldo := ruta_respaldo(ranura)
	var temporal := ruta + ".tmp"
	var archivo := FileAccess.open(temporal, FileAccess.WRITE)
	if archivo == null:
		return _resultado(false, "No se pudo escribir la partida (%s). Comprueba el espacio libre y los permisos." % error_string(FileAccess.get_open_error()))
	archivo.store_string(JSON.stringify(envoltorio, "\t"))
	archivo.close()

	# 1) El temporal debe leerse bien antes de tocar nada: si el disco falló, la partida anterior sigue intacta.
	if not _leer_y_validar(temporal)["ok"]:
		DirAccess.remove_absolute(temporal)
		return _resultado(false, "La partida no se escribió correctamente (¿disco lleno?). Se conserva la partida anterior.")

	# 2) La partida anterior válida pasa a ser el respaldo. Si no se puede copiar, no se sigue.
	if FileAccess.file_exists(ruta):
		if _leer_y_validar(ruta)["ok"]:
			error = DirAccess.copy_absolute(ruta, respaldo)
			if error != OK or not _leer_y_validar(respaldo)["ok"]:
				DirAccess.remove_absolute(temporal)
				return _resultado(false, "No se pudo crear la copia de respaldo (%s). Se conserva la partida anterior." % error_string(error))
		error = DirAccess.remove_absolute(ruta)
		if error != OK:
			DirAccess.remove_absolute(temporal)
			return _resultado(false, "No se pudo reemplazar la partida anterior (%s). Se conserva tal como estaba." % error_string(error))

	# 3) El temporal ocupa su lugar. Si falla, se recupera el respaldo para no dejar la ranura vacía.
	error = DirAccess.rename_absolute(temporal, ruta)
	if error != OK:
		if FileAccess.file_exists(respaldo):
			DirAccess.copy_absolute(respaldo, ruta)
		return _resultado(false, "No se pudo completar el guardado (%s). La ranura conserva la partida anterior." % error_string(error))
	return _resultado(true, "Partida guardada en la ranura %d." % ranura)


## Guarda en la ranura automática si hay partida. Un fallo solo se avisa en la consola:
## el autoguardado nunca debe interrumpir el juego.
func autoguardar() -> void:
	if not EstadoPartida.en_partida:
		return
	var resultado := guardar(RANURA_AUTOMATICA)
	if not resultado["ok"]:
		push_warning("Autoguardado: " + resultado["mensaje"])


static func nombre_ranura(ranura: int) -> String:
	return "Autoguardado" if ranura == RANURA_AUTOMATICA else "Ranura %d" % ranura


# --- Cargar ----------------------------------------------------------------------------

## Carga una ranura en EstadoPartida. Devuelve {"ok": bool, "mensaje": String}.
## Si el archivo principal está dañado y hay respaldo válido, se carga el respaldo.
func cargar(ranura: int) -> Dictionary:
	var lectura := _leer_y_validar(ruta_ranura(ranura))
	var mensaje := "Partida cargada (%s)." % nombre_ranura(ranura).to_lower()
	if not lectura["ok"]:
		var respaldo := _leer_y_validar(ruta_respaldo(ranura))
		if not respaldo["ok"]:
			return _resultado(false, lectura["mensaje"])
		lectura = respaldo
		mensaje = "La partida (%s) estaba dañada. Se cargó su copia de respaldo anterior." % nombre_ranura(ranura).to_lower()
	if not EstadoPartida.desde_diccionario(lectura["estado"]):
		return _resultado(false, "La partida (%s) tiene datos incompatibles con esta versión." % nombre_ranura(ranura).to_lower())
	return _resultado(true, mensaje)


## Lee un archivo y comprueba que sea una partida íntegra.
## Devuelve {"ok", "mensaje", "envoltorio", "estado"}.
func _leer_y_validar(ruta: String) -> Dictionary:
	var fallo := {"ok": false, "mensaje": "", "envoltorio": {}, "estado": {}}
	if not FileAccess.file_exists(ruta):
		fallo["mensaje"] = "La ranura está vacía."
		return fallo
	fallo["mensaje"] = "El archivo de partida está dañado y no se puede cargar."
	var texto := FileAccess.get_file_as_string(ruta)
	if texto.strip_edges().is_empty():
		return fallo
	var json := JSON.new()
	if json.parse(texto) != OK or not json.data is Dictionary:
		return fallo
	var envoltorio: Dictionary = json.data
	if str(envoltorio.get("juego", "")) != IDENTIFICADOR_JUEGO:
		return fallo
	if int(envoltorio.get("formato", 0)) > VERSION_FORMATO:
		fallo["mensaje"] = "La partida se creó con una versión más nueva del juego."
		return fallo
	var texto_estado = envoltorio.get("estado")
	if not texto_estado is String or texto_estado.md5_text() != str(envoltorio.get("suma", "")):
		return fallo
	var json_estado := JSON.new()
	if json_estado.parse(texto_estado) != OK or not json_estado.data is Dictionary:
		return fallo
	return {"ok": true, "mensaje": "", "envoltorio": envoltorio, "estado": json_estado.data}


# --- Información de ranuras ------------------------------------------------------------

## Información para mostrar en la lista de ranuras:
## {"existe", "valida", "solo_respaldo", "fecha", "resumen", "marca_tiempo"}
func info_ranura(ranura: int) -> Dictionary:
	var info := {"existe": false, "valida": false, "solo_respaldo": false, "fecha": "", "resumen": "", "marca_tiempo": 0.0}
	var ruta := ruta_ranura(ranura)
	info["existe"] = FileAccess.file_exists(ruta) or FileAccess.file_exists(ruta_respaldo(ranura))
	if not info["existe"]:
		return info
	var lectura := _leer_y_validar(ruta)
	if not lectura["ok"]:
		lectura = _leer_y_validar(ruta_respaldo(ranura))
		info["solo_respaldo"] = lectura["ok"]
	if lectura["ok"]:
		var envoltorio: Dictionary = lectura["envoltorio"]
		info["valida"] = true
		info["fecha"] = str(envoltorio.get("fecha", "")).replace("T", " ")
		info["resumen"] = str(envoltorio.get("resumen", ""))
		info["marca_tiempo"] = float(envoltorio.get("marca_tiempo", 0.0))
	return info


## info_ranura de todas las ranuras, en orden y con el autoguardado primero
## (la ranura N está en el índice N; la automática es la 0).
func infos_ranuras() -> Array:
	var infos: Array = []
	for ranura in range(RANURA_AUTOMATICA, NUMERO_RANURAS + 1):
		infos.append(info_ranura(ranura))
	return infos


## Ranura válida guardada más recientemente, o -1 si no hay ninguna.
## Acepta las infos ya leídas (infos_ranuras) para no volver a leer los archivos.
func ranura_mas_reciente(infos: Array = []) -> int:
	if infos.is_empty():
		infos = infos_ranuras()
	var mejor := -1
	var mejor_tiempo := -1.0
	for ranura in range(RANURA_AUTOMATICA, NUMERO_RANURAS + 1):
		var info: Dictionary = infos[ranura]
		if info["valida"] and info["marca_tiempo"] > mejor_tiempo:
			mejor = ranura
			mejor_tiempo = info["marca_tiempo"]
	return mejor


## Borra solo los archivos que crea el juego: partidas, respaldos, temporales y preferencias.
func borrar_todos_los_datos() -> void:
	for ranura in range(RANURA_AUTOMATICA, NUMERO_RANURAS + 1):
		for ruta in [ruta_ranura(ranura), ruta_respaldo(ranura), ruta_ranura(ranura) + ".tmp"]:
			if FileAccess.file_exists(ruta):
				DirAccess.remove_absolute(ruta)
	if DirAccess.dir_exists_absolute(carpeta):
		var directorio := DirAccess.open(carpeta)
		# Solo se elimina la carpeta si quedó vacía, para no tocar nada ajeno.
		if directorio and directorio.get_files().is_empty() and directorio.get_directories().is_empty():
			DirAccess.remove_absolute(carpeta)
	if FileAccess.file_exists(Preferencias.ruta_archivo):
		DirAccess.remove_absolute(Preferencias.ruta_archivo)


func _resumen_partida() -> String:
	var partes: PackedStringArray = []
	var estacion := Contenido.obtener_estacion(EstadoPartida.capitulo_actual)
	partes.append(str(estacion.get("nombre", "En el mapa")))
	partes.append("%d palabras" % EstadoPartida.vocabulario.size())
	partes.append("%d recuerdos" % EstadoPartida.recuerdos.size())
	return " · ".join(partes)


func _resultado(ok: bool, mensaje: String) -> Dictionary:
	return {"ok": ok, "mensaje": mensaje}
