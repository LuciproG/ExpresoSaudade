extends PanelSuperpuesto
## Panel de ajustes: resolución, pantalla completa, volumen, texto grande, traducciones
## y borrado de datos. Se usa tanto desde el menú principal como desde la pausa.

@onready var _resolucion: OptionButton = %Resolucion
@onready var _pantalla_completa: CheckButton = %PantallaCompleta
@onready var _nota_pantalla: Label = %NotaPantalla
@onready var _volumen: HSlider = %Volumen
@onready var _valor_volumen: Label = %ValorVolumen
@onready var _texto_grande: CheckButton = %TextoGrande
@onready var _traducciones: CheckButton = %Traducciones
@onready var _confirmar_borrado: ConfirmationDialog = %ConfirmarBorrado

var _arrastrando_volumen := false


func _ready() -> void:
	super()
	for i in Preferencias.RESOLUCIONES.size():
		_resolucion.add_item(Preferencias.NOMBRES_RESOLUCIONES[i], i)
	_resolucion.item_selected.connect(Preferencias.establecer_resolucion)
	_pantalla_completa.toggled.connect(Preferencias.establecer_pantalla_completa)
	_volumen.value_changed.connect(_al_cambiar_volumen)
	_volumen.drag_started.connect(func() -> void: _arrastrando_volumen = true)
	_volumen.drag_ended.connect(_al_soltar_volumen)
	_texto_grande.toggled.connect(Preferencias.establecer_texto_grande)
	_traducciones.toggled.connect(Preferencias.establecer_traducciones)
	%BorrarDatos.pressed.connect(_confirmar_borrado.popup_centered)
	# Cancelar el diálogo no hace nada: solo «confirmed» borra datos.
	_confirmar_borrado.confirmed.connect(GestorEscenas.borrar_todos_los_datos)
	Preferencias.preferencias_cambiadas.connect(_refrescar)
	_refrescar()


func _al_abrir() -> void:
	_refrescar()


func _control_con_foco_inicial() -> Control:
	return _resolucion


## Muestra los valores actuales sin disparar señales (evita guardar en bucle).
func _refrescar() -> void:
	_resolucion.select(Preferencias.indice_resolucion)
	_pantalla_completa.set_pressed_no_signal(Preferencias.pantalla_completa)
	_volumen.set_value_no_signal(roundf(Preferencias.volumen * 100.0))
	_valor_volumen.text = "%d %%" % roundi(Preferencias.volumen * 100.0)
	_texto_grande.set_pressed_no_signal(Preferencias.texto_grande)
	_traducciones.set_pressed_no_signal(Preferencias.mostrar_traducciones)
	var elegida: Vector2i = Preferencias.RESOLUCIONES[Preferencias.indice_resolucion]
	if Preferencias.pantalla_completa:
		var nativa := Preferencias.resolucion_nativa()
		var texto_nativa := "%d×%d" % [nativa.x, nativa.y] if nativa != Vector2i.ZERO else "la del monitor"
		_nota_pantalla.text = "En pantalla completa se usa la resolución nativa del monitor (%s). Al volver a ventana se usará %d×%d." % [texto_nativa, elegida.x, elegida.y]
	else:
		var efectiva := Preferencias.tamano_ventana_efectivo()
		if efectiva != elegida:
			_nota_pantalla.text = "La resolución elegida no cabe en este monitor: la ventana se reduce a %d×%d manteniendo la proporción." % [efectiva.x, efectiva.y]
		else:
			_nota_pantalla.text = "La interfaz se adapta a 16:9 y 16:10 sin deformarse."


func _al_cambiar_volumen(valor: float) -> void:
	_valor_volumen.text = "%d %%" % roundi(valor)
	# Al arrastrar llegan muchos valores seguidos: se oyen al momento, pero se guarda al soltar.
	Preferencias.establecer_volumen(valor / 100.0, not _arrastrando_volumen)


func _al_soltar_volumen(_cambio: bool) -> void:
	_arrastrando_volumen = false
	Preferencias.establecer_volumen(_volumen.value / 100.0)
