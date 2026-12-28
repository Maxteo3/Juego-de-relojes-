extends RefCounted
## Las páginas web de las marcas (pestaña Licencias). Marcas, direcciones y textos inventados.
##   url: dirección · layout: "partida", "centro" o "cartel" · motif: dibujo animado del fondo
##   bg / panel / ink / accent: colores de la página · font: tipo de letra de los títulos
##   points: tres virtudes [título, texto] · quote: [frase, quién la dice]

const HOME := "registro.tic"

const FONTS := {
	"clasica": ["Georgia", "Times New Roman", "serif"],
	"fina": ["Segoe UI Light", "Segoe UI", "Helvetica Neue", "sans-serif"],
	"fuerte": ["Arial Black", "Impact", "Arial", "sans-serif"],
	"tecnica": ["Consolas", "Courier New", "monospace"],
	"redonda": ["Trebuchet MS", "Verdana", "sans-serif"],
	"elegante": ["Palatino Linotype", "Book Antiqua", "Georgia", "serif"],
}

const SITES := {
	"kronel_basic": {"url": "www.kronel.tic", "layout": "partida", "motif": "rejilla", "font": "redonda",
		"bg": "#eef0f3", "panel": "#ffffff", "ink": "#23272f", "accent": "#d8402f",
		"motto": "La hora. Y punto.", "lead": "Un reloj honesto que se vende solo. Sin sorpresas, sin letra pequeña.",
		"points": [["Barato de reponer", "Cajas de seis para que nunca te falten."], ["Aguanta todo", "Acero cepillado y cristal mineral."], ["Pila de 5 años", "Tus clientes volverán por otro, no a quejarse."]],
		"quote": ["Llevo tres. Uno por cada vez que perdí el anterior.", "Ramiro, cartero"]},
	"vantor_sport": {"url": "www.vantor.tic", "layout": "cartel", "motif": "rayas", "font": "fuerte",
		"bg": "#0d1b36", "panel": "#15284d", "ink": "#f2f6ff", "accent": "#3d8bff",
		"motto": "MÁS RÁPIDO QUE AYER", "lead": "Relojes para los que cuentan los segundos en vez de las horas.",
		"points": [["100 m de agua", "De la piscina a la oficina sin quitártelo."], ["42 gramos", "Olvidas que lo llevas puesto."], ["Correa de carrera", "Transpira tanto como tú."]],
		"quote": ["Bajé dos segundos. El reloj dice que fueron tres.", "Club Atlético del Barrio"]},
	"brisal_mini": {"url": "www.brisal.tic", "layout": "centro", "motif": "burbujas", "font": "redonda",
		"bg": "#dff5f1", "panel": "#ffffff", "ink": "#17413b", "accent": "#1f9c88",
		"motto": "Chiquito y fresco", "lead": "Un reloj liviano como la brisa, en colores que alegran la vitrina.",
		"points": [["28 mm", "Para muñecas finas y bolsillos pequeños."], ["Colores de mar", "Combinan con todo menos con el mal humor."], ["El regalo fácil", "Se vende doble en cumpleaños."]],
		"quote": ["Mi hija no se lo quita ni para dormir.", "Elena, clienta"]},
	"lumea_rose": {"url": "www.lumea.tic", "layout": "centro", "motif": "petalos", "font": "elegante",
		"bg": "#fbeef0", "panel": "#ffffff", "ink": "#5b2b38", "accent": "#c75d78",
		"motto": "Tiempo en flor", "lead": "Una joya que además da la hora. Oro rosa, líneas suaves y luz propia.",
		"points": [["Oro rosa", "Un baño que no pierde el tono."], ["Esfera nacarada", "Cambia con la luz del día."], ["Edición de moda", "Portada tres temporadas seguidas."]],
		"quote": ["Me preguntan la hora solo para mirarlo.", "Clara, florista"]},
	"atria_chrono": {"url": "www.atria.tic", "layout": "partida", "motif": "rejilla", "font": "tecnica",
		"bg": "#17181b", "panel": "#222429", "ink": "#ececec", "accent": "#ffb000",
		"motto": "medir > adivinar", "lead": "Cronógrafo de tres registros con diseño de cabina. Precisión que se ve.",
		"points": [["1/10 de segundo", "Tres contadores, cero dudas."], ["Taquímetro", "Mide velocidades en el bisel."], ["Negro total", "Tratamiento contra rayones."]],
		"quote": ["Lo uso para los fideos. Salen perfectos.", "Un ingeniero"]},
	"corvane_aero": {"url": "www.corvane.tic", "layout": "cartel", "motif": "nubes", "font": "fuerte",
		"bg": "#3c4a2c", "panel": "#4a5a37", "ink": "#f4f0dc", "accent": "#f0a030",
		"motto": "NACIDO EN LA PISTA", "lead": "Relojes de vuelo que se leen de noche, con turbulencia y con guantes.",
		"points": [["Se lee a oscuras", "Números cargados de luz."], ["Resiste imanes", "La cabina no lo desajusta."], ["Doble huso", "La hora de aquí y la de allí."]],
		"quote": ["Aterricé sin instrumentos. Con reloj, por suerte.", "Capitán Ferro"]},
	"solenne_classic": {"url": "www.solenne.tic", "layout": "partida", "motif": "rombos", "font": "clasica",
		"bg": "#1f1a12", "panel": "#2c2519", "ink": "#f5ead0", "accent": "#d4af37",
		"motto": "La elegancia no tiene prisa", "lead": "Oro, silencio y una esfera limpia. Para los momentos que se recuerdan.",
		"points": [["Caja dorada", "Pulida a mano durante seis horas."], ["Movimiento fino", "Desaparece bajo el puño."], ["Se hereda", "Garantía de dos generaciones."]],
		"quote": ["Mi abuelo me dejó el reloj. Y la costumbre de llegar tarde.", "Don Aurelio"]},
	"ondara_deep": {"url": "www.ondara.tic", "layout": "cartel", "motif": "olas", "font": "fuerte",
		"bg": "#05283a", "panel": "#0b3b52", "ink": "#e9fbff", "accent": "#ff8a2a",
		"motto": "DONDE NO LLEGA EL SOL", "lead": "Buceo profesional. Probado a 600 metros, presumido a cero.",
		"points": [["600 metros", "Con válvula de helio."], ["Bisel seguro", "Gira solo hacia donde no hay peligro."], ["Naranja visible", "Se distingue en agua turbia."]],
		"quote": ["El pulpo intentó quitármelo. Dos veces.", "Buzo anónimo"]},
	"mareva_tourbillon": {"url": "www.mareva.tic", "layout": "centro", "motif": "estrellas", "font": "fina",
		"bg": "#f4f4f8", "panel": "#ffffff", "ink": "#2a2a3a", "accent": "#6a6a9a",
		"motto": "El corazón a la vista", "lead": "Un tourbillon que gira una vez por minuto, para no tener que explicar el precio.",
		"points": [["Tourbillon volante", "Compensa la gravedad, dicen."], ["72 horas", "De reserva de marcha."], ["Un solo relojero", "Firma cada pieza por dentro."]],
		"quote": ["Llevo una hora mirándolo. No sé qué hora es.", "Coleccionista"]},
	"haldric_regent": {"url": "www.haldric.tic", "layout": "partida", "motif": "rombos", "font": "clasica",
		"bg": "#3a0f1a", "panel": "#4d1826", "ink": "#f8e9e2", "accent": "#e0b872",
		"motto": "Por encargo de nadie", "lead": "Manufactura independiente. No seguimos modas; las esperamos sentados.",
		"points": [["Esmalte al fuego", "Ocho hornadas por esfera."], ["Guilloché a mano", "En un torno de hace un siglo."], ["Numerado", "Tu tienda figura en el libro de la casa."]],
		"quote": ["Tardaron dos años. Valió cada carta de disculpa.", "Una condesa"]},
	"astrelle_noir": {"url": "www.astrelle.tic", "layout": "cartel", "motif": "estrellas", "font": "fina",
		"bg": "#0a0c18", "panel": "#14182b", "ink": "#e8ebff", "accent": "#8f9dff",
		"motto": "la noche, en hora", "lead": "Un cielo estrellado en la muñeca, con la fase de la luna de esta noche.",
		"points": [["Cielo de aventurina", "No hay dos iguales."], ["Fase lunar", "Exacta durante 122 años."], ["Oscuro por dentro", "Hasta los tornillos son negros."]],
		"quote": ["Apagué la luz para verlo mejor.", "Astrónoma"]},
	"telmaro_reserva": {"url": "www.telmaro.tic", "layout": "partida", "motif": "rayos", "font": "clasica",
		"bg": "#0f2f22", "panel": "#174232", "ink": "#f3efdc", "accent": "#d9bd7a",
		"motto": "Te avisa antes de pararse", "lead": "Un verde profundo y una aguja que cuenta cuánta cuerda queda.",
		"points": [["72 horas", "Lo dejas el viernes y el lunes sigue andando."], ["Aguja de reserva", "En rojo, toca darle cuerda."], ["Fondo de cristal", "Se ve el rotor dorado con nuestro emblema."]],
		"quote": ["Es lo único en casa que avisa antes de quedarse sin energía.", "Marta, madre de tres"]},
	"norvaltis_gmt": {"url": "www.norvaltis.tic", "layout": "cartel", "motif": "nubes", "font": "fuerte",
		"bg": "#0c2330", "panel": "#143444", "ink": "#eef7fa", "accent": "#f07a24",
		"motto": "DOS HORAS A LA VEZ", "lead": "La hora de donde estás y la de donde te esperan.",
		"points": [["Cuarta aguja", "Da una vuelta cada 24 horas."], ["Bisel de día y noche", "Azul la noche, naranja el día."], ["Hecho para viajar", "Se ajusta sin parar el reloj."]],
		"quote": ["Llamé a mi hija a la hora justa. Por primera vez.", "Piloto de carga"]},
	"ilvane_luna": {"url": "www.ilvane.tic", "layout": "centro", "motif": "estrellas", "font": "elegante",
		"bg": "#0b1234", "panel": "#141d47", "ink": "#f6ece6", "accent": "#e0a287",
		"motto": "La luna, donde la dejaste", "lead": "La luna de la esfera es la misma que hay esta noche en tu ventana.",
		"points": [["Luna de verdad", "Crece y mengua cada noche."], ["Cielo pintado", "Más de cien estrellas doradas."], ["Oro rosa", "Cálido como la primera luz."]],
		"quote": ["Salí a comprobarlo. Tenía razón el reloj.", "Inés, astrónoma"]},
	"quorvex_abierto": {"url": "www.quorvex.tic", "layout": "partida", "motif": "rejilla", "font": "tecnica",
		"bg": "#15171a", "panel": "#1f2226", "ink": "#eceef0", "accent": "#f5762a",
		"motto": "nada que esconder", "lead": "Le quitamos la esfera para que se vea lo que importa.",
		"points": [["Esqueleto", "Las ruedas giran delante de tus ojos."], ["Se ve por los dos lados", "Y por detrás, el rotor calado."], ["Puntas naranjas", "Para no perder la hora entre tanta rueda."]],
		"quote": ["Entiendo cómo funciona. Sigo sin saber qué hora es.", "Hugo, estudiante"]},
	"drakmor_flyback": {"url": "www.drakmor.tic", "layout": "cartel", "motif": "rayas", "font": "fuerte",
		"bg": "#1a0c0e", "panel": "#2a1215", "ink": "#fbeeee", "accent": "#e2423f",
		"motto": "VUELVE A CERO DE GOLPE", "lead": "Cerámica negra, esfera roja y un cronógrafo que no espera.",
		"points": [["Flyback", "Reinicia sin frenar, en un solo botón."], ["Fecha grande", "Dos ventanas: se lee de reojo."], ["Cerámica", "No se raya ni con las llaves."]],
		"quote": ["Lo apreté una vez y ya no pude parar.", "Bruno, piloto de karting"]},
	"velquist_mundi": {"url": "www.velquist.tic", "layout": "centro", "motif": "rejilla", "font": "fina",
		"bg": "#e8f0f6", "panel": "#ffffff", "ink": "#16314c", "accent": "#2f6ea3",
		"motto": "El mundo en hora", "lead": "Veinticuatro ciudades y un aro que dice dónde es de día.",
		"points": [["24 ciudades", "De Londres a las Azores, de un vistazo."], ["Día y noche", "El aro gira con el sol."], ["Guilloché azul", "Grabado con ondas que nacen del centro."]],
		"quote": ["Sé qué hora es en Tokio. No sé para qué, pero lo sé.", "Coleccionista"]},
	"sovrane_perpetuo": {"url": "www.sovrane.tic", "layout": "partida", "motif": "rombos", "font": "elegante",
		"bg": "#2a2110", "panel": "#3a2e18", "ink": "#fbf3dc", "accent": "#e6c25f",
		"motto": "Corona de los calendarios", "lead": "Día, fecha, mes y luna. Y ya sabe que dentro de poco viene un bisiesto.",
		"points": [["Perpetuo", "No hay que corregirlo en cien años."], ["1461 días", "Una rueda que recuerda cuatro años enteros."], ["Oro y marfil", "Agujas azuladas al fuego."]],
		"quote": ["Me recordó mi aniversario. Le debo la casa.", "Don Aurelio"]},
	"orsavel_sonata": {"url": "www.orsavel.tic", "layout": "centro", "motif": "rayos", "font": "clasica",
		"bg": "#0a1026", "panel": "#121a38", "ink": "#f4ecd8", "accent": "#e3bd66",
		"motto": "Escucha la hora", "lead": "Una palanca, dos martillos y el silencio de toda la sala.",
		"points": [["Repetición de minutos", "Toca horas, cuartos y minutos."], ["Tourbillon", "El volante da una vuelta por minuto."], ["Todo a la vista", "Timbres y martillos, sin esfera que los tape."]],
		"quote": ["Lo hice sonar en el teatro. Me aplaudieron a mí.", "Un barítono"]},
	"obrion_grand": {"url": "www.obrion.tic", "layout": "centro", "motif": "rayos", "font": "elegante",
		"bg": "#14100a", "panel": "#221b10", "ink": "#fbf0d6", "accent": "#f0d9a0",
		"motto": "Grande, sin disculpas", "lead": "La cima. Una caja, un reloj, un cliente que no pregunta el precio.",
		"points": [["Gran complicación", "Más de 700 piezas."], ["Oro macizo", "Pesa como una buena decisión."], ["Solo 20 tiendas", "Y una puede ser la tuya."]],
		"quote": ["No es un reloj. Bueno, sí, pero no.", "Crítico de relojes"]},
}


static func site(id: String) -> Dictionary:
	return SITES.get(id, {})


static func font(kind: String, bold := false) -> SystemFont:
	var f := SystemFont.new()
	f.font_names = PackedStringArray(FONTS.get(kind, FONTS["redonda"]))
	f.font_weight = 700 if bold else 400
	return f


## Marca a la que lleva lo escrito en la barra ("vantor", "www.vantor.tic/licencia"...). "" si ninguna.
static func find(text: String) -> String:
	var q := text.to_lower().strip_edges().trim_prefix("https://").trim_prefix("www.").get_slice("/", 0).trim_suffix(".tic")
	if q.length() < 2:
		return ""
	for id: String in SITES:
		if String(SITES[id]["url"]).trim_prefix("www.").trim_suffix(".tic").begins_with(q):
			return id
	return ""
