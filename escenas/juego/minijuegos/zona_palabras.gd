extends HFlowContainer
## Zona que acepta fichas de palabras arrastradas. Se usa para la frase y para el banco.

signal contenido_cambiado


func _can_drop_data(_posicion: Vector2, datos: Variant) -> bool:
	return datos is Dictionary and datos.get("tipo", "") == "ficha_palabra" and is_instance_valid(datos.get("ficha"))


func _drop_data(posicion: Vector2, datos: Variant) -> void:
	Sonidos.reproducir("ficha_soltar")
	recibir_ficha(datos["ficha"], _indice_en_posicion(posicion))


## Mueve la ficha a esta zona, en la posición indicada (-1 = al final).
func recibir_ficha(ficha: Control, indice := -1) -> void:
	if ficha.get_parent() == self and indice > ficha.get_index():
		indice -= 1  # Al sacarla de su sitio, las siguientes se corren una posición.
	if ficha.get_parent() != self:
		ficha.reparent(self, false)
	if indice < 0 or indice >= get_child_count():
		indice = get_child_count() - 1
	move_child(ficha, indice)
	contenido_cambiado.emit()


func palabras() -> Array[String]:
	var lista: Array[String] = []
	for hijo in get_children():
		if hijo is FichaPalabra:
			lista.append(hijo.palabra)
	return lista


func vaciar() -> void:
	for hijo in get_children():
		remove_child(hijo)
		hijo.queue_free()


## Índice donde caería una ficha soltada en esa posición, siguiendo el orden de lectura.
func _indice_en_posicion(posicion: Vector2) -> int:
	for hijo in get_children():
		var rect: Rect2 = hijo.get_rect()
		if posicion.y < rect.position.y:
			return hijo.get_index()
		if posicion.y <= rect.end.y and posicion.x < rect.get_center().x:
			return hijo.get_index()
	return -1
