# Expreso Saudade

Novela visual educativa para aprender **portugués de Brasil** a bordo de un tren histórico de Lisboa. Eres el nuevo maquinista del Expreso Saudade: cada parada es un capítulo, y tus palabras y decisiones cambian tus vínculos con los pasajeros.

Este repositorio contiene la **primera base funcional** del juego, no el juego completo.

- **Motor:** Godot 4.3 o superior (estable), con GDScript y el renderizador *Compatibility*. No usa plugins.
- **Idioma de la interfaz y del código:** español.
- **Idioma que se enseña:** portugués de Brasil, con un alcance futuro de A1 a B2. Todavía no se asignan niveles a las paradas.

## Cómo ejecutarlo

1. Instala [Godot 4.3 o una versión 4.x posterior](https://godotengine.org/download) (la versión estándar, no la de .NET).
2. Abre Godot, pulsa **Importar** y elige el archivo `project.godot` de esta carpeta.
3. Pulsa **F5** (o el botón ▶) para iniciar desde el menú principal.

Para probar solo la partida, abre `escenas/juego/viaje.tscn` y pulsa **F6**: si no hay partida cargada, empieza una nueva.

### Prueba automática

Hay una prueba de humo que revisa el contenido, recorre el capítulo, guarda y carga, simula archivos dañados, prueba las preferencias, el borrado de datos y los minijuegos (los arcade se juegan de verdad con un «jugador» automático):

```
godot --headless --path . res://pruebas/prueba_humo.tscn
```

Termina con `RESULTADO: CORRECTO` (código 0) o con la lista de fallos (código 1). Cualquier error de script durante la prueba también cuenta como fallo. Usa una carpeta temporal propia, así que no toca tus partidas ni tus ajustes. La primera vez, abre el proyecto en el editor (o ejecuta `godot --headless --path . --import`) para que Godot registre las clases.

También hay un **jugador aleatorio** que juega partidas completas con la pantalla real: elige al azar, abre y cierra paneles con Esc, cambia ajustes, guarda y carga a mitad, repite en modo práctica y, al final, aporrea cada minijuego con clics y teclas al azar. Busca bloqueos, errores del guion y estados imposibles:

```
godot --headless --path . res://pruebas/prueba_aleatoria.tscn -- partidas=20 semilla=1
```

## Qué incluye esta base

| Pieza | Estado |
|---|---|
| Menú principal: Nuevo viaje, Continuar, Ajustes, Cómo jugar, Créditos y Salir | Hecho |
| Menú de pausa (Esc): Reanudar, Guardar, Cargar, Ajustes y Volver al menú | Hecho |
| Secuencia de Cais do Sodré: introducción de Carlos, anuncio de la estación, conversación con Seu Raimundo, tres decisiones con registro distinto (saludo, pasaje mojado, pesca), cuatro minijuegos, despedida que recuerda tus decisiones y tres cierres posibles | Hecho (guion **provisional**) |
| Historia de Alice (noche del día 1 a día 4, rumbo a Alfama): género al presentarse y al describirse, la carta de su madre, adelanto del pretérito, reacciones según el vínculo y tres despedidas | Hecho (guion **provisional**, retratos provisionales) |
| Historia de Jason (tarde del día 2 a tarde del día 4, se baja antes de Alfama): presentarse entre amigos frente al trato formal con Raimundo, presentar a Alice y Jason, formal frente a amigo (memoria), «sou eu» al teléfono (ordenar) y tres despedidas | Hecho (guion **provisional**, sin retratos: usa el color de reserva) |
| Minijuego de ordenar palabras, con arrastre o clic | Hecho |
| Minijuegos arcade: atrapar palabras en orden, lanzar el anzuelo (estilo naves), encajar frases en columnas (estilo bloques) y memoria (parejas de cartas) | Hecho |
| Historial de diálogos (botón, tecla H o rueda hacia arriba): quién habló, narración, tus respuestas y traducciones; se guarda con la partida | Hecho |
| Cuaderno del maquinista con búsqueda | Hecho (sin audio) |
| Vínculos con medidor y recuerdos desbloqueables | Hecho (base) |
| Mapa con las cinco paradas; las que no tienen contenido se marcan «Sin contenido todavía» | Hecho |
| Pantalla de cierre con vínculo, recuerdos y aprendizaje; Repetir (práctica), Repasar, Ver mapa y Volver al menú | Hecho |
| Guardado y carga en 3 ranuras, con respaldo, detección de archivos dañados y confirmación antes de sobrescribir | Hecho |
| Autoguardado (en cada decisión, minijuego y final, al volver al menú y al cerrar la ventana); «Continuar» lo usa si es lo más reciente | Hecho |
| Elegir opciones con las teclas 1 a 9 (cada opción muestra su número) | Hecho |
| Ajustes: resolución, pantalla completa sin bordes, volumen de música y efectos, texto grande, velocidad del texto, traducciones y «Borrar todos los datos» | Hecho |

### Contenido provisional

El guion de `contenido/capitulos/cais_do_sodre.json` es **contenido provisional** escrito solo para demostrar las mecánicas. Lo mismo vale para Seu Raimundo, sus recuerdos y el texto de los créditos. Está marcado con `"provisional": true` y el mapa lo indica como «guion provisional».

## Estructura del proyecto

```
project.godot            Configuración: escena inicial, singletons y ventana base 1280×720
icon.svg                 Icono provisional
nucleo/                  Lógica sin interfaz (singletons autocargados)
  contenido.gd           Contenido: lee y valida los JSON de contenido/
  estado_partida.gd      EstadoPartida: vínculos, vocabulario, recuerdos, marcas y posición
  guardado.gd            Guardado: ranuras en JSON con suma MD5 y copia de respaldo
  preferencias.gd        Preferencias: pantalla, volumen y lectura (user://preferencias.cfg)
  gestor_escenas.gd      GestorEscenas: navegación y acciones entre pantallas
  musica.gd              Musica: música del menú y lista de pistas del viaje, en el bus «Musica»
  sonidos.gd             Sonidos: efectos y ambiente en bucle, en el bus «SFX» (clic de botones automático)
escenas/
  comunes/panel_superpuesto.gd   Base de los paneles que se abren encima (Esc los cierra)
  comunes/panel_desarrollo.gd    Panel de desarrollo (F12): saltar en el guion, ganar minijuegos, rendimiento
  comunes/escenario.tscn         Fondo a pantalla completa por capas (fondo + paisaje tras los vitrales)
  menus/                 Menú principal, pausa, ajustes, ranuras, cómo jugar y créditos
  juego/
    viaje.tscn           Pantalla de juego: barra superior, avisos y paneles
    reproductor_dialogo  Reproduce los capítulos (diálogos, elecciones, minijuegos...)
    minijuegos/          Todos los minijuegos:
                         minijuego_ordenar (armar frases; usa ficha_palabra.gd y zona_palabras.gd)
                         minijuego_arcade, marco común de los arcade, con un modo por tipo
                         (modo_atrapar, modo_disparar, modo_clasificar, modo_memoria), todos hijos de modo_arcade.gd
    mapa, cuaderno, vinculos
contenido/               Todo el texto del juego, editable sin tocar código
  estaciones.json        Las cinco paradas del documento de diseño
  personajes.json        Personajes y descripciones de expresiones
  vocabulario.json       Términos del cuaderno (pt, es, nota)
  recuerdos.json         Recuerdos desbloqueables
  fondos.json            Fondos a pantalla completa y paisajes de cada parada
  capitulos/             Un archivo JSON por parada con contenido
recursos/tema.tres       Tema visual (colores, tamaños de letra y qué imagen de art/ usa cada control)
recursos/buses_audio.tres Buses de audio (Master, Musica, SFX)
audio/musica/            Pistas de música
audio/sfx/               Efectos de sonido (qué es cada uno y su licencia: audio/LEEME.txt)
pruebas/                 Prueba de humo y generador de capturas (capturas/, ignorada)
trabajo/                 Carpeta local ignorada por git y Godot: auditorías, salidas y temporales
art/                     TODO el arte reemplazable: fondos, botones, paneles, retratos, minijuegos (ver art/LEEME.txt)
nucleo/arte.gd           Arte: rutas de art/ para lo que se dibuja desde código (mapa, minijuegos, retratos)
```

Las escenas se pueden abrir y modificar desde el editor. Los scripts acceden a los nodos importantes con nombres únicos (`%Nombre`), así que puedes reordenar o recolocar nodos sin romper la lógica mientras conserves esos nombres.

## Cómo añadir contenido

### Un capítulo nuevo

1. Crea `contenido/capitulos/<id>.json` (copia `cais_do_sodre.json` como plantilla). `<id>` debe ser el mismo `id` de la parada en `estaciones.json` (por ejemplo, `alfama.json`).
2. En `contenido/estaciones.json`, pon `"capitulo": "<id>"` en la parada correspondiente. El mapa la mostrará como disponible. Si el nombre no coincide con el `id` de la parada, Godot lo avisa en la consola.
3. Añade los personajes, el vocabulario y los recuerdos nuevos en sus archivos.

Al cargar un capítulo, Godot muestra en la consola cualquier referencia rota (nodos, personajes, vocabulario o recuerdos que no existen). La prueba de humo también lo comprueba.

### Formato de un capítulo

```json
{
  "id": "alfama",
  "titulo": "Alfama",
  "provisional": true,
  "pasajeros": ["dona_amalia"],
  "inicio": "primer_nodo",
  "nodos": { "primer_nodo": { "tipo": "dialogo", "...": "..." } }
}
```

Cada nodo tiene un `tipo`:

| Tipo | Campos | Qué hace |
|---|---|---|
| `dialogo` | `personaje`, `expresion`, `texto`, `traduccion`, `vocabulario`, `siguiente` | Muestra una línea. `texto` admite BBCode (`[b]`, `[i]`). |
| `eleccion` | `personaje`, `texto`, `opciones` | Cada opción tiene `texto`, `traduccion`, `registro`, `vocabulario`, `efectos` y `siguiente`. |
| `ordenar` | `titulo`, `consigna`, `traduccion`, `palabras`, `respuestas_validas`, `variantes`, `reacciones_error`, `pistas`, `reaccion_exito`, `reaccion_con_ayuda`, `efectos`, `efectos_primer_intento`, `siguiente` | Minijuego de armar la frase. |
| `atrapar` | `titulo`, `consigna`, `traduccion`, `objetivos`, `distractores` y los campos comunes de arcade | Las palabras caen y se atrapan en orden con una bandeja. |
| `disparar` | `titulo`, `consigna`, `objetivos`, `distractores` y los campos comunes de arcade | Una formación de palabras baja; se lanza el anzuelo solo a las que cumplen la consigna. Máximo 12 palabras. |
| `clasificar` | `titulo`, `consigna`, `categorias`, `piezas` y los campos comunes de arcade | Las frases caen como bloques y se guían hasta su columna. |
| `memoria` | `titulo`, `consigna`, `parejas` y los campos comunes de arcade | Cartas boca abajo: se memorizan unos segundos y se juntan por parejas. |
| `efecto` | `efectos`, `siguiente` | Aplica efectos sin mostrar nada. |
| `condicion` | `si`, `entonces`, `sino` | Elige el camino según el estado. |
| `fin` | `titulo`, `texto` | Cierra el capítulo y abre la pantalla de cierre con las consecuencias. |

**Efectos:** `{"conocer": ["id"], "vinculos": {"id": 2}, "vocabulario": ["id"], "recuerdos": ["id"], "marcas": ["id"]}`.
`conocer` presenta a un pasajero con el vínculo inicial (2 de 10). Los vínculos van de 0 a 10.

**Condiciones:** `{"vinculo_minimo": {"id": 4}, "vinculo_maximo": {"id": 1}, "marcas": ["id"], "sin_marcas": ["id"], "recuerdos": ["id"]}`. Deben cumplirse todas.

**Minijuego `ordenar`:**
- `respuestas_validas` es una lista de órdenes aceptados. Cada uno debe usar todas las palabras.
- `variantes` describe órdenes concretos. Con `"valida": true` se aceptan y se muestra una `nota` con el matiz (por ejemplo, «o maquinista novo» también es correcto). Con `"valida": false` el pasajero reacciona y se muestra una `pista`.
- Los errores nunca castigan: hay reacción del personaje, pista y, tras 3 intentos, la opción «Ver solución». Acertar a la primera aplica `efectos_primer_intento`.
- Las reacciones son objetos `{"personaje", "expresion", "texto", "traduccion"}`.

**Minijuegos arcade (`atrapar`, `disparar`, `clasificar`, `memoria`):**
- Campos comunes: `texto` (línea que queda en la caja de diálogo), `reacciones_error`, `pistas`, `reaccion_exito`, `reaccion_con_ayuda`, `nota_final`, `efectos`, `efectos_primer_intento` y `siguiente`.
- `atrapar`: `objetivos` es la lista de palabras de la frase, en orden. `distractores` son `{"texto", "pista", "reaccion"}`.
- `disparar`: `objetivos` son `{"texto", "traduccion"}` (al acertar se muestra la traducción). `distractores` son `{"texto", "pista", "reaccion"}`.
- `clasificar`: `categorias` son `{"id", "titulo"}` (dos o más columnas). Cada pieza es `{"texto", "traduccion", "categorias": [ids], "pista", "nota"}`. Si una pieza vale en varias columnas, se acepta en cualquiera y se muestra su `nota` con el matiz.
- `memoria`: `parejas` son `{"a", "b", "nota"}` (de 2 a 8). Al empezar se ven todas las cartas 3 segundos. Fallar al azar no cuenta: solo es error levantar una carta equivocada cuando la pareja buena ya se había visto.
- `efectos_segun_resultado` (también en `ordenar`): efectos distintos según cómo fue el minijuego, con las claves `excelente` (sin errores, pistas ni ayuda), `bien` (con errores o pistas) y `con_ayuda` (Carlos lo terminó o se vio la solución). Lo habitual es poner una marca y usarla después en nodos `condicion`, como hace el anuncio de Cais do Sodré: Carlos y Raimundo reaccionan distinto y Carlos lo recuerda al cerrar el capítulo.
- Nunca se pierde: un error da una reacción y una pista; tras 3 errores el juego va más despacio y aparece «Que Carlos me ayude», que termina el ejercicio sin bonificación. Sin errores, pistas ni ayuda se aplica `efectos_primer_intento`.
- Se juegan con ← → (o A/D) y Espacio, o con el ratón. Se detienen con la pausa o al abrir el cuaderno, los vínculos o el mapa. Al guardar se conservan errores y pistas; al cargar, la ronda empieza de nuevo.

**Pautas de lenguaje** (del documento de diseño): las opciones pueden ser todas correctas y diferir en registro (educado, seco, de confianza). Una expresión informal correcta, como «E aí, beleza?», no se trata como error: el personaje reacciona según el contexto y se explica el matiz.

### Arte propio (carpeta `art/`)

Todo el arte del juego está en `art/`, con imágenes provisionales y nombres claros: fondos y paisajes, botones (normal, encima, pulsado, desactivado, foco), paneles, caja de diálogo, barras, interruptores, mapa, retratos y piezas de los minijuegos. Para usar arte propio, reemplaza el PNG por otro con el mismo nombre: no hay que tocar código. `art/LEEME.txt` lista cada archivo con su tamaño, su margen y para qué sirve.

- Botones, paneles y menús usan cajas estirables (`StyleBoxTexture`) definidas en `recursos/tema.tres`: las esquinas no se deforman y el centro se estira.
- Los retratos se buscan como `art/retratos/<personaje>.png` y, para una expresión, `<personaje>_<expresión>.png`.
- Lo que se dibuja desde código (mapa, minijuegos, retratos) obtiene sus imágenes con `Arte` (`nucleo/arte.gd`). Si falta un PNG, se dibuja un sustituto sencillo en lugar de fallar.

### Fondos a pantalla completa

El fondo ocupa toda la pantalla, como en una novela visual, y la caja de diálogo es semitransparente para que se vea detrás. Se compone por capas (`escenas/comunes/escenario.tscn`):

1. **Paisaje**: lo que se ve por los vitrales del tren. Cambia según la parada.
2. **Fondo**: la imagen principal. El interior del tren (`tren_interior`) tiene `"vitrales": true`, así que su PNG debe tener los vitrales transparentes para dejar ver el paisaje. Un fondo sin vitrales tapa toda la pantalla.

Los fondos y paisajes se registran en `contenido/fondos.json`, cada uno con la ruta de su `imagen`. Mientras el PNG no exista, se dibuja un marcador provisional con los colores, `ventanas` y `franjas` del JSON. Los PNG están en `art/fondos/` (los paisajes en `art/fondos/paisajes/`); al reemplazarlos, el juego usa el nuevo sin tocar código. Tamaño recomendado: 1920×1080. Detalles en `art/LEEME.txt`.

En un capítulo:

- `"fondo"` y `"paisaje"` en la raíz del capítulo fijan la escena inicial. Si faltan, se usa el tren y el paisaje de la estación (`"paisaje"` en `estaciones.json`).
- Cualquier nodo puede llevar `"fondo"` o `"paisaje"`: la escena cambia con un fundido al llegar a ese nodo y se queda así hasta que otro nodo la cambie. Se guarda con la partida.
- `"sonido": "tv_apagar"` en un nodo reproduce `audio/sfx/tv_apagar.ogg` una vez al llegar a él (no al cargar la partida). Si el archivo no existe, la validación lo avisa.
- En `fondos.json`, `"silencio": true` calla la música mientras se ve ese fondo y `"ambiente"` pone un sonido en bucle (el de un paisaje solo suena tras los vitrales de un fondo con `"vitrales"`).

```json
"llegada": { "tipo": "dialogo", "personaje": "narrador", "paisaje": "cais_do_sodre", "texto": "El tren se detiene junto al río..." }
```

## Datos del jugador

Las partidas y los ajustes se guardan fuera del proyecto, en la carpeta de usuario de Godot:

- Windows: `%APPDATA%\ExpresoSaudade\`
- Linux: `~/.local/share/ExpresoSaudade/`
- macOS: `~/Library/Application Support/ExpresoSaudade/`

Contiene `preferencias.cfg` y `partidas/ranura_N.json` (más `.bak` con la copia anterior). «Borrar todos los datos» elimina solo esos archivos.

## Supuestos y decisiones

- **Godot 4.3+ y renderizador Compatibility**, para que funcione en equipos modestos y facilite llevarlo a web más adelante.
- **JSON propio en lugar de Dialogue Manager**, para no depender de un plugin en esta base. El formato es sencillo de migrar si más adelante se adopta.
- **Ventana base de 1280×720 con estirado `canvas_items` y aspecto `expand`:** en 16:10 aparece más espacio vertical en lugar de deformar la imagen. Los paneles usan anclas y contenedores, y los textos largos se desplazan.
- **Pantalla completa sin bordes** usa el modo `WINDOW_MODE_FULLSCREEN` de Godot (no exclusivo), que toma la resolución nativa del monitor. La resolución elegida se recuerda y se aplica al volver a ventana. Si no cabe en el monitor, la ventana se reduce manteniendo la proporción.
- **Texto grande** sube el tamaño base de letra de 20 a 26 puntos en todo el juego.
- **Tres ranuras manuales y un autoguardado.** «Continuar» carga la partida válida más reciente, sea manual o automática. Guardar encima de una partida pide confirmación y además conserva la versión anterior como respaldo. El autoguardado (`partidas/ranura_0.json`) solo se puede cargar; «Nuevo viaje» avisa antes de reemplazarlo.
- **Al guardar a mitad de capítulo** se recuerda el nodo visible. Los efectos se aplican al elegir o al pasar por nodos de efecto, por eso cargar no los repite.
- **Repetir un capítulo completado es «modo práctica».** Se juega desde el estado que había antes de la primera vez y, al terminar, se recupera el estado real. Así no se acumulan vínculo, recuerdos ni decisiones incompatibles; el vocabulario visto sí se conserva.
- **Al cargar**, el diálogo visible no vuelve a contar sus palabras, y el minijuego se retoma con sus fichas, intentos y pistas (no se puede recuperar la bonificación de primer intento).
- **Guardado seguro:** se escribe un temporal, se verifica, se copia la partida anterior como respaldo y solo entonces se reemplaza. Si falla cualquier paso, se conserva una copia válida y se muestra el motivo.
- **Tema del proyecto:** `recursos/tema.tres` está configurado en Proyecto > Configuración > GUI > Tema, para que también lo usen la pausa (bajo un `CanvasLayer`) y los diálogos.
- **Carlos habla en español con palabras en portugués** y los pasajeros hablan en portugués con traducción de apoyo, siguiendo la idea de «rutas de inmersión».
- **Volumen:** el control ya ajusta el bus principal, aunque esta base aún no tiene sonidos.

## Pendiente

- Gestión completa del tren (componente de *management sim*).
- Voces y audio de pronunciación en el cuaderno.
- Repetición espaciada (pasajeros recurrentes que retoman vocabulario).
- Capítulos de Alfama, Belém, Sintra y Cascais, y guion definitivo de Cais do Sodré.
- Distribución de niveles A1–B2 entre paradas.
- Arte, retratos con expresiones, música y efectos de sonido.
- Finales globales según las acciones del jugador.
- Ideas de la primera prueba (ver la conversación del proyecto): retratos y fondo del vagón, confianza más gradual y reencuentros, tres modos de traducción, palabras vistas frente a dominadas, y velocidad de texto.
- Exportación: al crear un ajuste de exportación, añade `*.json` en **Recursos > Filtros para exportar archivos que no son recursos**, o el contenido no se incluirá.

## Lista de comprobación manual

1. **Arranque:** F5 abre el menú principal sin errores en la consola. «Continuar» está desactivado si no hay partidas.
2. **Navegación:** abre y cierra Ajustes, Cómo jugar y Créditos con el botón y con Esc. Recorre el menú con Tab y flechas.
3. **Capítulo:** Nuevo viaje → introducción de Carlos → saludo a Seu Raimundo. Prueba cada saludo en partidas distintas y comprueba que la reacción y el aviso de vínculo cambian.
4. **Minijuegos arcade:** en el anuncio, atrapa una palabra equivocada (pista sin castigo) y comprueba que tras 3 errores todo va más lento y aparece «Que Carlos me ayude». En la nevera, prueba a lanzar el anzuelo a «poeira» (reacción de Raimundo). En el repaso, deja caer «E aí, beleza?» en la columna del señor (vuelve a subir) y completa una línea. Abre el cuaderno a mitad de un minijuego: debe quedarse quieto.
5. **Minijuego de ordenar:** arrastra fichas, haz clic en ellas y suéltalas sobre otras para reordenar. Prueba un orden incorrecto (reacción y pista), «Sou eu o novo maquinista» (pista específica), «Eu sou o maquinista novo» (aceptada con matiz) y «Ver solución» tras 3 intentos.
6. **Cierre:** termina con los tres finales (amable: formal + perdonar el pasaje + ánimo; cordial: informal sin bonificaciones; frío: seco + «Isso não é problema meu» + «Hum.»). Al despedirse, Raimundo recuerda tu saludo y si le perdonaste el pasaje. El resumen muestra vínculo, recuerdos y palabras.
7. **Cuaderno, vínculos y mapa:** las palabras escuchadas aparecen y se pueden buscar; el medidor y los recuerdos se actualizan; el mapa marca Cais do Sodré como completada y las otras cuatro como «Sin contenido todavía».
8. **Historial:** a mitad del capítulo, gira la rueda del ratón hacia arriba (o pulsa H o el botón «Historial»). Debe abrirse al final, con el nombre de quien habla (también «Carlos (vídeo en la TV)»), la narración sin nombre, «Tu respuesta» en las decisiones y las traducciones si están activadas. Gira la rueda hacia abajo al final para cerrarlo. Guarda, vuelve al menú y continúa: el historial sigue ahí, sin líneas repetidas.
9. **Guardado:** Esc → Guardar en la ranura 1 a mitad del capítulo → Volver al menú → Continuar. Debe retomar en el mismo diálogo.
10. **Archivo dañado:** con el juego cerrado, edita `ranura_1.json` y borra la mitad. Al cargar debe usarse el respaldo (si hay) o mostrarse «dañado» sin cerrarse el juego.
11. **Pantalla:** prueba las cuatro resoluciones y la pantalla completa. Al salir de pantalla completa debe volver la resolución elegida. Activa texto grande y revisa que no haya controles cortados.
12. **Borrar datos:** Ajustes → «Borrar todos los datos» → Cancelar no cambia nada. Repite y confirma: vuelve al menú, sin partidas y con los ajustes iniciales.
