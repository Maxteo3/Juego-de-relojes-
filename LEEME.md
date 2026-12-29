# Tic Tac Store: prototipo

Simulador de relojería en primera persona, hecho con Godot 4.8.

## Jugar
- **Abrir el proyecto en el editor:** abre `Godot_v4.8-stable_win64.exe`, pulsa **Importar**, elige la carpeta `game` y luego pulsa **F5**.
- **Jugar directamente** (desde PowerShell, en esta carpeta):
  `.\Godot_v4.8-stable_win64.exe --path game`

## Cómo se juega un día
1. Pulsa **Tab** para sacar la **tablet**. En su escritorio hay nueve apps (Esc vuelve al escritorio, Tab la guarda):
   - **Mayorista:** pide cajas de las marcas con licencia, ajusta precios y compra lotes de relojes usados.
   - **Encargos:** los relojes que te dejaron para arreglar, con su plazo.
   - **Subastas:** relojes usados y ediciones especiales, día por medio.
   - **Licencias:** un navegador. Cada marca tiene su propia página web y ahí se paga su licencia con el
     dinero de la tienda. Las marcas caras piden más nivel. En la barra puedes escribir el nombre de la marca.
   - **Muebles y equipo:** vitrinas, banco de relojero, puesto de autenticidad, decoración y herramientas.
     Todo se desbloquea por nivel y los muebles se compran **tantas veces como quieras**.
   - **Ampliación:** maqueta 3D para agrandar el local y abrir el almacén y la oficina (piden nivel).
   - **Empleados:** contrata gente (ver más abajo).
   - **Remodelar:** paredes, pisos, luz, fachada, letrero y nombre de la tienda.
   - **Niveles:** qué trae cada nivel y cuánto falta.
2. Un **camión** trae las cajas por la calle y las deja en la **zona amarilla de la acera**, fuera de la tienda.
3. Coge una caja con E, mira una vitrina y haz clic para colocar cada reloj (un solo modelo por vitrina).
4. Pulsa E en el **cartel rojo** de la puerta para abrir la tienda.
5. Los clientes llegan por la acera, miran las vitrinas y hacen cola en la **CAJA**. Pulsa E:
   - Si pagan en efectivo, haz clic en su dinero para cogerlo y prepara el cambio exacto en el cajón. Si pagan con tarjeta,
     escribe el importe en el **posnet** (con el ratón o el teclado; las dos últimas cifras son los céntimos) y pulsa OK.
6. A las 21:00 la tienda cierra. Verás el resumen del día y la partida se guarda.

La luz sigue el reloj de la tienda: atardece desde las 17:30, a las 19:30 ya es de noche (farolas, vidriera, ventanas y
estrellas) y a la mañana siguiente vuelve el sol. Las horas y colores están en `game/scripts/world/day_light.gd`.

Controles: WASD, ratón, E usar, clic colocar o **agarrar un reloj**, **M mover mueble**, **B guardarlo en una caja**, **X devolverlo** (si está en su caja), G guardar el reloj o soltar la caja (busca sitio si hay una pared o un mueble delante), Esc menú o ratón.

En pantalla no hay lista de controles: al apuntar a algo que se puede usar, el punto de mira se abre
en un aro y debajo aparece, en chiquito, la tecla y lo que hace. En el banco, una ficha junto al
cursor muestra solo lo que hay que arreglar en esa pieza.

## Precios
Pulsa E sobre una vitrina con relojes (o entra en Mayorista) y sube o baja el precio respecto al **mercado**.
La ventana te dice qué opinarán los clientes, cuántos comprarán y cuánto ganarías.
- **Barato:** compran casi todos y se llevan varios (hasta 4), pero ganas poco con cada reloj.
- **A precio de mercado:** compran casi todos y alguno se lleva dos.
- **Caro:** se van muchos. Con un 50 % más ya no compra casi nadie.

De los relojes de lujo se llevan menos de una vez. El resumen del día dice cuántos se fueron por el precio.
Las tablas están en `game/scripts/core/pricing.gd` (`APPEAL` y `MORE`).

## Empleados
En la tablet (o en el ordenador de la oficina), app **Empleados** (la web TicTalento), contratas gente. Cada persona tiene de 1 a 5
estrellas en cada puesto, y puedes ponerla en cualquiera de los tres:
- **Cajero:** cobra la cola. Con pocas estrellas tarda y a veces da vuelto de más. Si alguien trae un reloj
  para vender o arreglar, te avisa: eso lo decides tú.
- **Repositor:** lleva las cajas de la calle a las vitrinas. Con más estrellas va más rápido.
- **Reparador:** arregla en el banco los encargos y tus relojes usados (los materiales los pagas tú). Con 1
  estrella limpia y pule, con 2 lubrica, con 3 cambia piezas y con 4 ajusta la marcha y pone originales.

Puedes tener 1 empleado desde el nivel 3, 2 desde el nivel 8 y 3 desde el nivel 12, uno por puesto (dos cajeros si tienes la segunda caja). (Las plazas son `SEATS`.) El primer día se
paga al contratar y los demás, cada mañana; quien no cobra se va. Los mejores piden una tienda de más nivel.
La gente, los sueldos y las reglas están en `game/scripts/core/staff.gd`; los uniformes los dibuja
`game/tools/crear_uniformes.gd` (con ventana).

## Cajas de reparto
Cada caja va impresa como la web de su marca (colores, letras, lema y reloj). Los dibujos están en
`game/assets/textures/cajas` y los crea `game/tools/crear_cajas.gd` (con ventana) a partir de `brand_sites.gd`.

## Las tres partes de la tienda
- **Salón:** donde entran los clientes, con las vitrinas y la caja. Empieza chico (90 m²) y crece con las ampliaciones.
  Detrás del mostrador hay un **cajón** (E) con los relojes usados que compras: caben 8.
  Quien trae un reloj, para venderlo o arreglarlo, espera **a un costado del mostrador** (la alfombra azul) y no frena
  la fila: míralo y pulsa E.
- **Segunda caja** (Muebles, nivel 5, 600 €): otro mostrador con su fila, su cajón y su posnet. La gente va a la fila más
  corta. La atiendes tú o un segundo cajero; con un solo cajero, él va a la que tenga gente (`second_register.gd`).
- **Almacén** (puerta azul, nivel 10, 900 €): 27 huecos en las estanterías para guardar cajas **con sus relojes
  dentro** (E con la caja en brazos), y suelo libre. Las cajas se guardan donde las dejes. El repositor lleva ahí
  lo que sobra y lo trae cuando falta en las vitrinas.
- **Oficina** (puerta marrón, nivel 22, 3000 €): la **caja fuerte**, donde los relojes usados están a salvo de los
  ladrones. Ábrela con E para verlos, pasarlos al cajón o a una vitrina de ocasión, o mejorarla.
  También está el **ordenador**, solo con Subastas, Licencias y Empleados (`OFFICE_APPS` en `computer_ui.gd`).

Las puertas del almacén y la oficina aparecen, **clausuradas**, con la **segunda ampliación**: se pagan con E en la
puerta o desde la tablet (`ROOMS` y `ROOMS_FROM` en `game/scripts/core/furniture_catalog.gd`). Se abren hacia
donde caminas y la hoja es sólida (`swing_door.gd`). Con el cajón y la caja fuerte llenos no puedes comprar más usados.
En los dos caben el banco, el puesto de autenticidad y la decoración, pero no las vitrinas. Todo se arma en
`game/scripts/world/back_rooms.gd` y `store_shell.gd`; el cajón, en `watch_drawer.gd`.

| Ampliación | Nivel | Precio | Salón |
|---|---|---|---|
| 1 | 3 | 800 € | 14 × 10 m (140 m²) |
| 2 (aparecen las puertas) | 5 | 2500 € | 16 × 15 m (240 m²) |
| 3 | 11 | 8000 € | 18 × 20 m (360 m²) |

Cada una suma fondo y un metro a cada lado (`BACK_Z` y `HALF_WIDTH` en `furniture_catalog.gd`). La caja y los
muebles que estaban contra las paredes de los lados se corren con ellas.

En la pantalla **Ampliación** hay una maqueta 3D de tu tienda, con tus muebles: se gira arrastrando, se elige una
parte con un clic y se ve cómo quedaría antes de pagar (`game/scripts/ui/store_model.gd`). La sala de **Subastas**
está en `game/scripts/ui/auction_room.gd`. Las partidas anteriores conservan su salón y ganan el ancho nuevo.

| Caja fuerte | Nivel | Relojes | Precio |
|---|---|---|---|
| Pequeña | 8 | 6 | viene con la oficina |
| De oficina | 9 | 12 | 400 € |
| De joyería | 11 | 20 | 1500 € |
| Blindada | 14 | 32 | 4500 € |
| Cámara acorazada | 17 | 48 | 12 000 € |

## Robos
Desde el nivel 3, cada noche hay un 12 % de posibilidades de que entren a robar (después de un robo, 3 días de
calma). Se llevan una o dos cosas: entre el 8 y el 20 % del dinero, hasta 3 relojes de una vitrina, uno del cajón
o una caja que quedó en la vereda. La caja fuerte y el almacén están a salvo. Se ajusta en
`game/scripts/world/robbery.gd`.

## Remodelar
En la tablet, app **Remodelar**, eliges paredes, pisos, luz, fachada y letrero. Al pulsar un estilo lo
ves en la maqueta antes de pagar. Cada uno pide un nivel y se paga una vez: después lo cambias gratis. El color
de las letras y el **nombre de la tienda** (hasta 22 letras) son gratis; el nombre sale en el letrero, la
tablet, el posnet, los tickets y las licencias. Los estilos y precios están en `game/scripts/core/decor.gd`, los
letreros en `store_sign.gd` y las texturas las dibuja `game/tools/crear_decorado.gd`.

## Niveles
Vender, comprar a particulares, descubrir réplicas y encontrar defectos da **experiencia (XP)**.
Al subir de nivel se desbloquean muebles, equipo, licencias y ampliaciones (luego hay que pagarlos).

Hay 85 niveles. Los relojes nuevos llegan en los niveles 1, 1, 3, 6, 10 y
desde ahí cada 5; en los del medio se desbloquea lo demás, con diez relojes extra. Además hay dos por cada una de las 8 rarezas, en el nivel donde esa rareza aparece por primera vez. Los primeros salen en minutos y cada uno pide más experiencia que el anterior; también
llega más gente y con menos paciencia. La lista completa está en la tablet, app **Niveles**.

| Nivel | Se desbloquea |
|---|---|
| 1 | Licencia Kronel Basic, Licencia Vantor Sport, Licencia Tibrel Uno, Licencia Juncal Eco, Vitrina pequeña, Remodelar: Verde salvia, Celeste, Tablas claras |
| 2 | Encargos: clientes que te dejan su reloj para arreglar, Licencia Nimbo Pop, Banco de relojero, Planta, Candidato: Abel Quiroga (reparador, 2 de 5 estrellas), Remodelar: Terracota, Tablas de nogal, Tenue y dorada, Verde inglés, Tabla de madera |
| 3 | Vendedores que traen relojes usados, robos de noche, 1 empleado, Ampliación 1, Licencia Brisal Mini, Vitrina de ocasión, Puesto de autenticidad, Remodelar: Papel a rayas, Cemento alisado, Burdeos |
| 4 | Licencia Bauro Cuadro, Banco para clientes, Cronocomparador, Remodelar: Azul noche |
| 5 | Segunda caja, Candidato: Bautista Roldán (repositor, 4 de 5 estrellas), Remodelar: Damero |
| 6 | Licencia Lumea Rose, Licencia Florvena Brisa, Licencia Cuprano Bronce, Remodelar: Blanca de joyería, Letras con volumen |
| 7 | Vitrina mediana, Remodelar: Ladrillo visto |
| 8 | Encargos con 2 pedidos a la vez, Licencia Casteline Perla, 2 empleados, Remodelar: Cartel luminoso |
| 9 | Ampliación 2, Candidato: Ramón Ibarra (cajero, 4 de 5 estrellas), Remodelar: Turquesa |
| 10 | Licencia Telmaro Reserva, Almacén |
| 11 | Kit de autenticidad |
| 12 | 3 empleados, Candidato: Evaristo Pons (reparador, 4 de 5 estrellas), Remodelar: Parqué en espiga |
| 13 | Encargos de limpieza completa: pagan más |
| 14 | Remodelar: Papel de engranajes |
| 15 | Licencia Atria Chrono |
| 16 | Vitrina de pared |
| 17 | Licencia Perlisse Brillo, Lámpara de pie, Remodelar: Fría y moderna |
| 18 | Subastas de relojes, día por medio |
| 19 | Remodelar: Blanca, Neón |
| 20 | Licencia Norvaltis Rumbo, Licencia Argentel Plata, Licencia Krevast Polar |
| 21 | Candidato: Gael Medrano (repositor, 5 de 5 estrellas) |
| 22 | Oficina con caja fuerte |
| 23 | Hasta 3 encargos a la vez |
| 24 | Remodelar: Paneles de nogal, Alfombra burdeos |
| 25 | Licencia Corvane Aero |
| 26 | Publicidad en el barrio, Caja fuerte de oficina |
| 27 | Licencia Malkor Octa, Remodelar: Verde bosque |
| 28 | Remodelar: Marquesina de teatro |
| 29 | Remodelar: Tablas grises |
| 30 | Licencia Ilvane Luna |
| 31 | Encargos con 3 pedidos a la vez |
| 32 | Remodelar: Negra y dorada |
| 33 | Candidato: Octavio Serra (cajero, 5 de 5 estrellas) |
| 34 | Caja fuerte de joyería, Remodelar: Papel a rayas azul |
| 35 | Licencia Solenne Classic |
| 36 | Reloj de pie |
| 37 | Licencia Edevane Salto, Ampliación 3 |
| 38 | Remodelar: Papel art déco |
| 39 | Remodelar: Mostaza |
| 40 | Licencia Quorvex Esqueleto |
| 41 | Candidato: Lorenzo Arce (reparador, 5 de 5 estrellas) |
| 42 | Licencia Grivald Regata, Caja fuerte blindada |
| 43 | Remodelar: Mármol |
| 44 | Subastas con 4 lotes |
| 45 | Licencia Ondara Deep |
| 46 | Isla de lujo |
| 47 | Remodelar: Lavanda |
| 48 | Remodelar: Ladrillo blanco |
| 49 | Remodelar: Damero verde |
| 50 | Licencia Drakmor Flyback, Licencia Volcaris Lava, Licencia Numantis Regulador |
| 51 | Sofá de cuero |
| 52 | Analizador de calibre |
| 53 | Remodelar: Atardecer |
| 54 | Remodelar: Rosa antiguo |
| 55 | Licencia Velquist Hora Mundial |
| 56 | Hasta 4 encargos a la vez |
| 57 | Licencia Auremont Abanico, Remodelar: Paneles de roble claro |
| 58 | Remodelar: Parqué oscuro en espiga |
| 59 | Remodelar: Chocolate |
| 60 | Licencia Maréva Tourbillon |
| 61 | Acuerdo mayorista |
| 62 | Cámara acorazada |
| 63 | Encargos con 4 pedidos a la vez |
| 64 | Remodelar: Papel de engranajes azul |
| 65 | Licencia Sovrane Perpetuo |
| 66 | Subastas con 5 lotes |
| 67 | Licencia Zephirel Órbita, Remodelar: Alfombra azul real |
| 68 | Remodelar: Galería de arte |
| 69 | Remodelar: Esmeralda y oro |
| 70 | Licencia Haldric Regent |
| 71 | Diploma de maestro relojero |
| 72 | Remodelar: Papel a rayas rosa |
| 73 | Remodelar: Mármol rosado |
| 74 | Remodelar: Granate y plata |
| 75 | Licencia Orsavel Sonata, Licencia Regalune Corona, Licencia Thaloren Abismo |
| 76 | Publicidad en toda la ciudad |
| 77 | Licencia Draquelion Escama, Licencia Fenixor Brasa, Remodelar: Paneles de caoba |
| 78 | Remodelar: Luz de luna |
| 79 | Remodelar: Mármol negro |
| 80 | Licencia Astrelle Noir |
| 81 | Hasta 5 encargos a la vez, Licencia Meteoryx Hierro, Licencia Iridelle Ópalo |
| 82 | Licencia Zarkeron Doble, Acuerdo mayorista de oro |
| 83 | Remodelar: Art déco esmeralda |
| 84 | Remodelar: Azul real y oro |
| 85 | Licencia Obrion Grand, Licencia Umbrakar Eclipse, Licencia Aeternyx Infinito |

Cada tipo de decoración distinto hace que los clientes acepten un 1 % más de precio.
La experiencia de cada nivel y las etapas están en `game/scripts/core/levels.gd`. Las partidas de cuando había
20 niveles se convierten solas: quedan en la misma etapa, con todo lo que ya tenían desbloqueado.

## Relojes y rareza
Hay **49 relojes** (46 con licencia y 3 usados) en **8 rarezas**. Cuanto más raro, menos sale en las subastas y con los vendedores,
más experiencia da al venderlo y más pagan los encargos. Si está con todas sus piezas originales, además vale más.

| Rareza | Sale | Experiencia y encargos | Valor si es original | Relojes |
|---|---|---|---|---|
| Común | 40 | ×1 | igual | Kronel, Nimbo, Vantor, Brisal, Bauro, Tibrel, Juncal |
| Poco común | 30 | ×1,1 | +5 % | Lumea, Casteline, Telmaro, Atria, Perlisse, Corvane, Vellmont, Marlowe, Florvena, Cuprano |
| Raro | 17 | ×1,2 | +10 % | Norvaltis, Ilvane, Solenne, Quorvex, Ondara, Malkor, Edevane, Grivald, Nautel, Argentel, Krevast |
| Épico | 9 | ×1,35 | +20 % | Drakmor, Velquist, Maréva, Sovrane, Haldric, Auremont, Zephirel, Volcaris, Numantis |
| Legendario | 4 | ×1,5 | +35 % | Orsavel, Astrelle, Zarkeron, Obrion, Regalune, Thaloren |
| Mítico | 2 | ×1,7 | +45 % | Draquelion, Fenixor |
| Exótico | 1 | ×1,9 | +60 % | Meteoryx, Iridelle |
| Secreto | 0,5 | ×2,2 | +80 % | Umbrakar, Aeternyx |

Al darlos vuelta en el banco, el **rotor sale lanzado**, se frena solo y queda con el contrapeso hacia abajo.

Los 46 con licencia se **desarman enteros**, de 22 a 34 piezas: las tres agujas, esfera, cristal, bisel, corona, tija, minutería,
cada rueda, barrilete, muelle real, escape, volante, puentes y tornillos por separado. Cuanto más raro, más piezas: el áncora sale
aparte desde los raros, la espiral desde los épicos, el cuello de cisne en los legendarios, la fuerza constante en los míticos y el
aro del calibre en los exóticos.

Veinticinco tienen una función que se prueba con **G** en el banco:
Telmaro (reserva de marcha), Norvaltis (segundo huso), Ilvane (fases de la luna), Quorvex (esqueleto), Drakmor
(cronógrafo con fecha grande), Velquist (hora mundial), Sovrane (calendario perpetuo), Orsavel (toca la hora), Edevane (hora saltante),
Grivald (cuenta atrás de regata), Auremont (fecha en abanico), Zephirel (planetario), Zarkeron (dos tourbillons), Argentel (reserva), Krevast (segundo huso), Volcaris (esqueleto), Numantis (regulador),
Regalune (salida y puesta del sol), Thaloren (mareas), Draquelion (dragón autómata), Fenixor (carrusel), Meteoryx (cielo sidéreo),
Iridelle (ecuación del tiempo), Umbrakar (días hasta el próximo eclipse) y Aeternyx (calendario secular).
El sol, la marea, la ecuación del tiempo y los eclipses se calculan con la fecha del ordenador.

- Rareza: `game/scripts/core/rarity.gd`. Funciones: `game/workshop/complications.gd`. Interior: `calibre_builder.gd` (y `quartz_builder.gd` en los de pila).
- Emblemas: `brand_logo.gd` (en 3D) y `scripts/ui/brand_mark.gd` (en pantalla).
- Las piezas y los modelos los genera `game/tools/crear_relojes.gd`.

## El mecanismo
En el banco nada es una animación: `game/workshop/gear_train.gd` simula el reloj. El muelle empuja el barrilete, los dientes pasan
la fuerza de rueda en rueda (velocidad y sentido salen de contar dientes), el áncora suelta medio diente por golpe del volante y las
agujas van enganchadas a ese tren. Si falta una pieza importante, se para, y abajo a la derecha dice por qué.

- **K** (mantener): dar cuerda · **J / L**: poner en hora (con Mayús, más rápido) · **Z**: ver el mecanismo ×1, ×10 o ×60.
- **Arrastrar** una pieza con el clic: la agarras, la llevas y la sueltas. La **rueda** del ratón la gira. Cada una tiene su peso:
  rebota, empuja a las demás y, si la sueltas encima de su sitio, se monta (`loose_parts.gd`).
- Si sacas el áncora con cuerda puesta, el muelle se vacía de golpe.
- Aproximado: las ruedas de los módulos de función son un dibujo (la aguja sí marca lo real) y los relojes de las vitrinas
  siguen la hora del ordenador con las mismas proporciones, sin simular el escape.

## Modos del banco
Con **M** en el banco. Usan relojes de práctica: no se venden y trabajar en ellos no cuesta nada.

| Modo | Qué es |
|---|---|
| Construcción libre | Eliges un calibre y lo armas desde cero, con caja, esfera, agujas, correa, corona y rotor de cualquiera de tus relojes. Guarda hasta 12 creaciones con nombre. |
| Reparación | Un reloj parado con fallas escondidas, de la rareza que quieras. Los encargos de clientes son aparte, y pagan. |
| Desmontaje | Sacar todas las piezas de una muestra y volver a armarla. Guarda tus tiempos. |
| Desafíos | Uno por rareza, contra el reloj. Dinero y experiencia la primera vez. |
| Colección | Los 49 relojes por rareza. Entran con su licencia o cuando pasa uno usado por tus manos. Completar una rareza da experiencia. |

Las reglas están en `game/workshop/modes.gd` y la ventana en `game/ui/modes_panel.gd`.

## Encargos
Con el banco comprado, algunos clientes te dejan **su** reloj para que lo arregles. En el mostrador ves qué
piden, el plazo y lo que pagan. Aparece en el banco (**C**, elegir reloj), donde una línea dice qué falta.
Al terminar, entrégalo ahí mismo o en la tablet, app **Encargos**. Si se pasa el plazo, el cliente
se lo lleva sin pagar y pierdes experiencia.

## Subastas
Desde el nivel 18, día por medio, en la tablet o en el ordenador de la oficina. Antes de empezar puedes **revisar** un lote (dos con el kit
de autenticidad, tres con el analizador): dice si es réplica y si tiene algo roto. Después se subastan uno por uno:
- **Espacio** puja; la **puja fuerte** sube cuatro pasos de golpe y puede asustar a los rivales prudentes.
- Cada rival tiene su carácter y un límite secreto. Mira su ánimo: "Duda mucho" quiere decir que está por irse.
- Las ediciones especiales (primera serie, numerada, prototipo) solo salen aquí y valen de 1,6 a 4 veces más.

Las reglas y los rivales están en `game/scripts/core/auction.gd`.

## Ajustar la marcha (minijuego)
Con el **cronocomparador** (nivel 4), pulsa **T** en el banco con un reloj que ande. El papel dibuja el tic-tac:
- Líneas torcidas = adelanta o atrasa: enderézalas con **A / D**.
- Líneas separadas = tic-tac descentrado: júntalas con **Q / E**.

**Espacio** fija el ajuste. Cuanto más rectas y juntas, más vale el reloj (hasta un 15 %).
Si cambias el movimiento, hay que ajustarlo otra vez.

## Clientes
Hay **20 personas distintas** (10 mujeres y 10 hombres), cada una con su propio modelo. Salen al azar y
nadie se repite hasta que pasaron otras 12. La lista y la altura de cada una están en
`game/scripts/world/person_look.gd`.

Para agregar o cambiar una persona: deja su modelo en `modelos_ia/` como `persona_<nombre>.glb`, conviértelo con
`tools/preparar_modelos.ps1 -Triangulos 30000`, añádela a la lista y prepárale el esqueleto con
`Godot --headless --path game -s res://tests/bake_people.gd -- <desde> <hasta>` (unos 10 s por persona; queda en
`game/assets/people/`). Si una mano sale mal separada, los retoques a mano están en `TUNE`, en `person_bake.gd`.

Los **empleados** usan otros dos cuerpos (`persona_cliente.res` y `persona_vendedor.res`, ya preparados), que
`staff_look.gd` tiñe con el pelo, la piel y el uniforme de cada uno.

## Créditos que hay que poner al publicar
Los modelos 3D hechos con el plan gratis de Triverse llevan licencia **CC BY 4.0**: se pueden vender dentro del
juego, pero hay que nombrar a Triverse y la licencia en los créditos.

## Colocar muebles
Al comprar un mueble aparece una silueta: **verde** = cabe, **roja** = no cabe.
**Clic** coloca y paga, **R** gira y **Esc** o clic derecho cancelan.
Se paga al comprarlo. Si no lo colocas (Esc o clic derecho), queda en una **caja con su imagen** en cada cara: se lleva,
se apila y se guarda en el almacén como las demás. Con la caja en brazos, el **clic** lo coloca. Mirando un mueble ya
puesto, **B** lo guarda (los relojes nuevos de la vitrina quedan en otra caja; los usados, en el cajón o la caja fuerte).
Mirando una caja o con ella en brazos, **X** lo devuelve: todo el dinero si no lo usaste, el 70 % si ya estuvo puesto
(`USED_REFUND` en `furniture_box.gd`). Las imágenes las crea `game/tools/crear_cajas_muebles.gd` (con ventana): si
agregas un mueble, vuelve a ejecutarlo.

Para mover uno que ya tienes, míralo y pulsa **M** (es gratis). Delante de cada vitrina tiene que quedar sitio para los clientes.

## Vendedores y réplicas
Desde el nivel 3, a veces entra alguien a **venderte un reloj**. En el mostrador puedes:
- **Mirarlo con la lupa:** solo pilla las réplicas burdas.
- **Llevarlo al puesto de autenticidad**, si lo tienes: el vendedor espera mientras le haces pruebas.
- **Contraofertar** (3 intentos), **comprar** o **rechazar**.

### Puesto de autenticidad
Se compra en el nivel 3 (Muebles y equipo, Taller). Cada prueba enseña una medida al lado de la **ficha del
original**: el juego no te dice si está bien, lo comparas tú. Un original siempre cuadra con su ficha.

| Prueba | Hace falta | Delata |
|---|---|---|
| Lupa, escuchar | el puesto | copias burdas |
| Balanza | el puesto | burdas y buenas |
| N.º de serie, luz negra | Kit de autenticidad (nivel 11) | burdas y buenas |
| Calibre | Analizador de calibre (nivel 52) | todas |

Luego das tu veredicto. Si aciertas que es copia, ganas experiencia y el vendedor baja el precio. Si acusas a un
original, el vendedor se ofende y se va. Si das por buena una copia, nadie te avisa. Pulsando E en el puesto
examinas los relojes usados que tienes guardados. Las fichas están en `game/data/runtime/auth_tests.gd`.

Pon los relojes usados en una **vitrina de ocasión** (E sobre ella) con el precio que quieras.
Si vendes una réplica como si fuera original, el cliente puede volver al día siguiente a
**reclamar**: le devuelves el dinero y pierdes experiencia.

## Llevar relojes en la mano

- **Clic** sobre un reloj de una vitrina (nueva o de ocasión) o del banco: lo agarras. Del cajón o
  de la caja fuerte, con el botón «Llevar en la mano».
- En el banco, **E** lo apoya y lo abre; **clic** solo lo deja encima. Hay sitio para uno: el que
  estuviera se guarda en el cajón o en la caja fuerte. También se puede llevar al puesto de autenticidad.
- Se deja con **clic** en una vitrina, con **E** en el cajón o en la caja fuerte, o con **G**, que lo devuelve a la
  vitrina de donde salió (o al cajón si ya no cabe).
- Todos los modelos de la tienda se pueden abrir: todos tienen el mecanismo
  que gira mientras el reloj anda. Kronel Basic, Brisal Mini, Nimbo Pop, Bauro Cuadro y Tibrel Uno
  son de cuarzo: pila, motor paso a paso y circuito en vez de muelle, escape y volante. Un reloj nuevo
  vuelve a su vitrina solo si está montado e impecable; si no, se vende en la de ocasión.
- Con un reloj en la mano no se cargan cajas. Si guardas la partida así, aparece en el cajón o en la caja fuerte.

Está en `game/scripts/world/watch_carry.gd`; las fichas salen de `game/tools/crear_relojes.gd`.

## Banco de relojero (restaurar relojes)
Cómpralo en la tablet (nivel 2), colócalo y pulsa E sobre él. También puedes abrir
`game/workshop/workbench.tscn` en el editor y pulsar **F6** para probar solo el banco.

- Las **herramientas están sobre la mesa**: haz clic en una para cogerla (o teclas 1–6). La verás en tu mano.
- **Clic izquierdo** en una pieza: la desmonta (va a la bandeja). Clic en una pieza de la bandeja: la monta. **Arrastrar**: agarrarla.
- Cada pieza pide su herramienta y un **orden**. El panel derecho te dice qué falta.
- **Lupa (6):** inspecciona una pieza y descubre **defectos ocultos**.
- **Destornillador (0):** abre el interior de los relojes con fondo de cristal (rotor, puentes, volante, barrilete…).
  Esas piezas van a su propia bandeja azul, y las más chicas (agujas, tornillos, muelles) a la de casillas. **G:** probar la función del reloj.
- **WASD:** moverte por la mesa · **V:** cambiar de vista (libre, cenital, frontal, lateral, bandeja, herramientas)
- **Clic derecho + arrastrar:** girar · **Rueda:** zoom · **Doble clic:** enfocar · **F:** centrar
- **C:** elegir otro reloj de tu almacén · **Autenticidad:** botón del panel izquierdo (solo la lupa)

### Restaurar piezas
Sobre la mesa hay tres máquinas. Haz clic en una (o pulsa 7, 8 o 9) y luego en una pieza **desmontada**.
La caja, que no se desmonta, se puede trabajar siempre.

| Máquina | Qué hace | Coste por uso |
|---|---|---|
| 7 Limpiador ultrasónico | Quita toda la suciedad (y da brillo a las piezas que no van a la pulidora) | 2 € |
| 8 Pulidora | Quita los arañazos (la pieza tiene que estar limpia) | 3 € |
| 9 Aceitera | Lubrica el movimiento y la corona (limpios) | 4 € |

- Las piezas chicas sueltas van juntas en el canasto: un solo lavado las limpia a todas.
- Un **movimiento seco** (poca lubricación) no anda: lubricarlo hace que el reloj funcione y valga más.
- Las piezas **rotas** no se arreglan: pasa el ratón por encima de una pieza desmontada y pulsa **B** para comprar un recambio.
  El **original** cuesta lo que vale la pieza nueva. El **genérico** cuesta un 35 %, pero baja la originalidad (y el valor).
- Cada restauración da un poco de experiencia.
- **R:** dar la vuelta al reloj · **X:** vista explosionada · **Esc:** volver a la tienda

Hay tres modelos usados: Nautel Abyss 300 (buceo), Vellmont Classique (vestir) y Marlowe Field (aviador).

Los datos están en `game/data/` (piezas y modelos `.tres`, que se editan en el inspector de Godot).
Muebles, equipo y ampliaciones están en `game/scripts/core/furniture_catalog.gd`, y las marcas en `catalog.gd`.
Las webs de las marcas (colores, textos, dirección) están en `game/scripts/core/brand_sites.gd`.
Los modelos del equipo (cronocomparador, maletín, microscopio...) se dibujan en `game/scripts/world/equipment_models.gd`
y el posnet en `card_terminal.gd`.

## Modelos 3D realistas

El juego trae modelos hechos con código. Cualquier objeto se puede cambiar por un modelo realista
(por ejemplo, generado con una IA de modelos 3D) sin tocar el código:

1. Guarda el `.glb` en la carpeta `modelos_ia` con el **nombre exacto** de la tabla.
2. Ejecuta, desde la carpeta "Juego de relojes":
   `powershell -ExecutionPolicy Bypass -File tools\preparar_modelos.ps1`
   (descomprime el modelo, lo deja en 60 000 triángulos y comprime sus texturas a 2048 px).
3. Abre el juego: ese objeto ya usa el modelo nuevo, a la escala correcta.

Si falta un modelo, el juego usa el de siempre. Necesita Node (ya instalado).

| Archivo | Objeto | Estado |
|---|---|---|
| `reloj_diver_1968.glb` | Nautel Abyss 300 entero | ya no se usa: el del juego tiene agujas y letras de verdad |
| `reloj_dress_1975.glb`, `reloj_field_1962.glb` | Vellmont y Marlowe enteros | opcional (el juego ya los dibuja) |
| `reloj_kronel_basic.glb`, `reloj_vantor_sport.glb`, `reloj_lumea_rose.glb`, `reloj_atria_chrono.glb`, `reloj_solenne_classic.glb`, `reloj_mareva_tourbillon.glb` | Relojes nuevos de las vitrinas | opcional (el juego ya los dibuja) |
| `reloj_rotor_<marca>.glb` (8), `reloj_bisel_sovrane.glb`, `reloj_bisel_orsavel.glb`, `reloj_jaula.glb`, `reloj_volante.glb`, `reloj_barrilete.glb` | Piezas de los 8 relojes desarmables (las coloca `ai_part.gd`; 10 000 triángulos y textura de 512, biseles 1024) | ✔ hecho |
| `mueble_case_small.glb`, `mueble_case_used.glb`, `mueble_case_medium.glb`, `mueble_case_wall.glb`, `mueble_case_island.glb` | Vitrinas | ✔ hecho |
| `mueble_workbench.glb`, `mueble_plant.glb`, `mueble_customer_bench.glb` | Banco de relojero, planta, banco de clientes | ✔ hecho |
| `mueble_sofa.glb`, `mueble_floor_lamp.glb`, `mueble_floor_clock.glb` | Sofá, lámpara y reloj de pie | ✔ hecho (con `game/tools/crear_muebles.gd`) |
| `herramienta_caseback_wrench.glb`, `herramienta_bezel_knife.glb`, `herramienta_crystal_press.glb`, `herramienta_hand_levers.glb`, `herramienta_loupe.glb` | Herramientas del banco | falta |
| `herramienta_cleaner.glb`, `herramienta_polisher.glb`, `herramienta_oiler.glb` | Limpiador, pulidora, aceitera | falta |
| `camion.glb`, `caja_pedido.glb` | Camión de reparto y caja de pedido | ✔ hecho |
| `mostrador_caja.glb`, `escritorio_pc.glb` | Mostrador de la caja y mesa del ordenador | ✔ hecho |
| `persona_mujer_01…10.glb`, `persona_hombre_01…10.glb` | Clientes y vendedores (con esqueleto: caminan) | ✔ hecho |
| `pieza_<id>.glb` (p. ej. `pieza_diver_bezel.glb`) | Una pieza suelta del banco, para desmontar | falta |

Los muebles se estiran para llenar justo su hueco; las vitrinas dejan arriba la urna de vidrio
(alturas de los estantes en `display_case.gd`). Cada modelo, como lo entrega la IA, mira a +Z.

El sofá, la lámpara y el reloj de pie los modela `game/tools/crear_muebles.gd`, y los billetes los dibuja
`game/tools/crear_billetes.gd` y las monedas `game/tools/crear_monedas.gd` (con ventana; después hay que importar el proyecto). El reloj de pie
lleva sueltos `Pendulo`, `AgujaHoras` y `AgujaMinutos` para que se muevan.
`tests/cash_shots.gd -- <carpeta>` (con ventana) fotografía el cobro en efectivo.

Consejos para generarlos: un objeto por modelo, sin suelo ni fondo, de pie y mirando al frente.
Los relojes, tumbados con la esfera hacia arriba y la correa estirada.
Para las piezas del banco, cada pieza por separado (los ids están en `game/data/parts`).
No uses nombres ni logos de marcas reales.

## Animaciones

Los modelos de la IA vienen sin esqueleto; se calcula mirando la forma de cada malla:

- **Personas** (`person_bake.gd` lo prepara una sola vez; `person_rig.gd` las mueve): 20 huesos (caderas,
  cintura, pecho, cuello, cabeza, clavículas, brazos, piernas, pies y dedos, y pecho que respira).
  Al caminar, cada pie se queda clavado en el suelo (talón, planta y punta) mientras el cuerpo
  pasa por encima; la cadera gira con la pierna y el pecho y los hombros giran al revés;
  quietas respiran, cambian el peso de pierna y miran alrededor; ante una vitrina bajan la vista; sostienen el reloj en la
  mano (el vendedor también) y estiran el brazo para pagar.
  La IA pega brazos y manos al cuerpo a trozos: se separan por el borde más corto (mirando la forma, los
  pliegues y el color de la piel) y el hueco de cada lado se rellena con el color de su tela.
- **Gestos**: alargan la mano y cogen el reloj de la vitrina, piensan con la mano en la
  barbilla, niegan y encogen los hombros si es caro, asienten al pagar, se despiden con la mano
  y, si esperan mucho, golpean el suelo con el pie. Miran al cajero y a quien les pasa cerca.
- **Vitrinas** (`case_base.gd`): la urna se levanta (la de pared, corre el cristal) al poner o
  sacar un reloj; el reloj vuela de la caja al cojín y del cojín a la mano. Los expositores
  oscilan despacio y se vuelven hacia quien los mira.
- **Muebles, cartel, planta y jugador**: el mueble cae y se asienta al colocarlo; el cartel da la
  vuelta entre CERRADO y ABIERTO; la planta se agita si pasas al lado; la vista y la caja que
  llevas se mecen al andar.
- **Taller**: las piezas viajan en arco, el reloj se levanta para darse la vuelta, la herramienta
  avanza al usarla y las máquinas vibran.
- **Cómo andan** (`customer.gd`): giran poco a poco (en una esquina cerrada frenan y giran casi
  en el sitio), se vuelven hacia la vitrina o el mostrador al llegar, esquivan a los demás (y si
  alguien parado les tapa el paso, esperan un momento) y en la acera y la puerta los que entran
  van por un carril y los que salen por otro.
- **Camión** (`truck_rig.gd`): la malla se parte en carrocería, dos ejes y las dos hojas de la
  puerta trasera. Las ruedas giran con la velocidad, la carrocería se hunde al frenar, se levanta
  al acelerar y vibra con el motor. Para con la puerta trasera junto a la zona de entrega, abre las
  hojas hasta los costados, las cajas salen por detrás en arco y la cierra antes de irse.
- **Cajas**: caen en arco y rebotan al tocar el suelo (también al soltarlas con G).
- **Caja registradora** (`register.gd`): el cajón del dinero salta hacia el cajero al atender a
  un cliente o a un vendedor y se cierra al terminar.
- **Relojes** (`watch_hands.gd`): los relojes de las vitrinas marcan la hora del ordenador
  con segundero de barrido (y la jaula del tourbillon gira). En el banco, las agujas andan cuando
  el reloj funciona. Las piezas las dibuja `part_builder.gd` (aspecto de cada marca en `LOOKS`) y
  `watch_display.gd` las junta en el reloj expuesto, sobre su cojín.
- **Planta** (`plant_rig.gd`): el tallo y la copa se mecen despacio.
- **Puerta de la tienda** (`auto_door.gd`): de cristal, se abre sola al acercarse el jugador o
  un cliente. No tiene colisión, así que nunca corta el paso.

- **Calle** (`street_life.gd`): cada tanto pasa un auto por el carril de enfrente (frena si estás
  delante) y las copas de los árboles se mecen.

El juego usa el modo gráfico **Compatibilidad** (`gl_compatibility` en `project.godot`), mucho más fluido en
placas modestas; `tests/fps_test.gd` (con ventana) mide los cuadros por segundo.
**Calle y local.** Casas, negocios, árboles, faroles, autos y la tienda se construyen con código
(`neighborhood.gd`, `street_life.gd`, `store_shell.gd`, `building_parts.gd`): `mesh_kit.gd` junta las piezas
de cada objeto en una sola malla. Las texturas las dibuja `node tools/crear_texturas.js`.
`tests/street_shots.gd` (con ventana) los fotografía en `fotos_modelos/calle`.

`tests/hud_shots.gd` (con ventana) captura lo que se ve al apuntar a cada cosa en `fotos_modelos/pantalla`.
`tests/anim_studio.gd` (con ventana) fotografía todo esto en `fotos_modelos/animacion`.
`tests/clientes_shots.gd` (con ventana) fotografía a los clientes.
`tests/walk_sheet.gd` (con ventana) hace hojas del paso en `fotos_modelos/andar` y mide si patinan
los pies; `tests/watch_studio.gd` fotografía los nueve relojes en `fotos_modelos`.
`tests/watch_closeup.gd -- <carpeta> [zoom x z]` hace primeros planos de la esfera y el fondo de los ocho desarmables;
con `simples` al final, de los otros quince (esfera, fondo y mecanismo sin puentes).
`tests/playtest.gd -- tienda` prueba en medio minuto solo vitrinas, muebles, cartel y taller.
`tests/playtest.gd` (con ventana) juega unos 5 minutos de partida de verdad (camión, clientes,
vendedor, caja, cajas) y guarda tiras de fotogramas seguidos en `fotos_modelos/partida`; al final
dice cuántos giros bruscos hubo y cuánto rato estuvieron dos personas una dentro de otra.

**Taller e interior por código** (`shape_kit.gd`: cantos biselados, torneados, chapas, varillas y veta de
madera): herramientas en `workshop/tool_props.gd`, mesa y lámpara en `workshop/bench_props.gd`, cartel en
`open_sign.gd`, puerta en `auto_door.gd`, vidrios en `case_base.gd` y pantalla del ordenador en `pc_screen.gd`.
Para ver láminas de todo: `tests/object_studio.gd -- herramientas`, `-- interior` o `-- banco`
(quedan en `fotos_modelos/objetos_*.png`).

## Gráficos

Con **Esc** (sin otra ventana abierta) se elige calidad **Baja, Media o Alta** (Media de fábrica); el desenfoque y los días de lluvia van aparte. Cada
efecto pregunta en `scripts/core/graphics.gd` si le toca, y `scripts/world/visuals.gd` los maneja.

| Paso | Desde | Cómo está hecho |
|---|---|---|
| Instanciado (pasto y hojas) | Media | Real: `MultiMesh` |
| Texturas PBR | Media | Real: mapas de rugosidad |
| Reflejos planares (piso y calle mojada) | Alta | Real: segunda cámara en espejo |
| Bloom | Alta | Real |
| Luz volumétrica | Media | Aproximada: láminas de luz, no niebla |
| Corrección de color | Alta | Real |
| Lluvia, charcos y ondas | Media (ondas) | Real, por shader |
| Desenfoque de movimiento | Aparte | Solo al girar la cámara |
| Oclusión ambiental | Alta (Media: manchas de contacto) | Real en Alta, aproximada en Media |

`tests/look_fps.gd` mide cada efecto y `tests/look_shots.gd` lo fotografía (los dos con ventana);
`tests/graphics_test.gd` lo prueba. En una GT 730: Baja 88-98 cuadros por segundo, Media 68-77, Alta 46-47.

El sol no hace sombras (costaban un tercio de los cuadros), así que no ilumina las paredes de dentro ni el
banco: cada uno tiene sus lámparas. La penumbra de los rincones son franjas (`_corners` en `store_shell.gd`).

`tests/pick_test.gd` comprueba que cada pieza, hasta los tornillos, se pueda señalar, desmontar y restaurar.

## Pruebas
```
.\Godot_v4.8-stable_win64.exe --headless --path game -s res://tests/run_tests.gd
.\Godot_v4.8-stable_win64.exe --headless --path game -s res://tests/progression_test.gd
.\Godot_v4.8-stable_win64.exe --headless --path game -s res://tests/test_watch.gd
.\Godot_v4.8-stable_win64.exe --headless --path game -s res://tests/restore_test.gd
.\Godot_v4.8-stable_win64.exe --headless --path game -s res://tests/full_watch_test.gd
.\Godot_v4.8-stable_win64.exe --headless --path game -s res://tests/gear_test.gd
.\Godot_v4.8-stable_win64.exe --headless --path game -s res://tests/modes_test.gd
.\Godot_v4.8-stable_win64.exe --headless --path game -s res://tests/smoke_test.gd
.\Godot_v4.8-stable_win64.exe --headless --path game -s res://tests/web_test.gd
.\Godot_v4.8-stable_win64.exe --headless --path game -s res://tests/card_test.gd
.\Godot_v4.8-stable_win64.exe --headless --path game -s res://tests/price_test.gd
.\Godot_v4.8-stable_win64.exe --headless --fixed-fps 30 --path game -s res://tests/staff_test.gd
.\Godot_v4.8-stable_win64.exe --headless --path game -s res://tests/auth_test.gd
.\Godot_v4.8-stable_win64.exe --headless --path game -s res://tests/box_test.gd
.\Godot_v4.8-stable_win64.exe --headless --fixed-fps 60 --path game -s res://tests/rooms_test.gd
.\Godot_v4.8-stable_win64.exe --headless --fixed-fps 60 --path game -s res://tests/carry_test.gd
.\Godot_v4.8-stable_win64.exe --headless --path game -s res://tests/remodel_test.gd
.\Godot_v4.8-stable_win64.exe --headless --path game -s res://tests/door_test.gd
.\Godot_v4.8-stable_win64.exe --headless --fixed-fps 30 --path game -s res://tests/crowd_test.gd
.\Godot_v4.8-stable_win64.exe --path game -s res://tests/bench_test.gd
.\Godot_v4.8-stable_win64.exe --path game -s res://tests/screenshot.gd
.\Godot_v4.8-stable_win64.exe --path game -s res://tests/anim_studio.gd
.\Godot_v4.8-stable_win64.exe --path game -s res://tests/playtest.gd
```
Las capturas se guardan en `%APPDATA%\Godot\app_userdata\Tic Tac Store\`.

## Siguientes fases (no incluidas aún)
Arte 3D final, sonido y música,
menú principal, y Steam (cuenta de Steamworks + plugin GodotSteam).

## Arranque y memoria

- El juego abre con una pantalla de carga (`scenes/boot.tscn`) que lee la tienda en segundo plano.
- Los relojes expuestos, el camión y la planta van ya calculados en `assets/prebaked`. Si cambias
  `part_builder.gd`, `calibre_builder.gd`, `watch_display.gd`, `truck_rig.gd`, `auto_rig.gd`, `data/` o esos modelos, el
  juego los calcula en el momento (abre más lento y avisa) hasta que los rehagas:

```
.\Godot_v4.8-stable_win64.exe --headless --path game -s res://tests/bake_props.gd
```

- `tests/prebaked_test.gd` avisa si se quedaron viejos; `tests/startup_test.gd` (con ventana) mide el
  arranque, la memoria de vídeo y lo que tarda cada pestaña del ordenador.
- Solo hay sitio para 2 sondas de reflejos (`reflection_count` en `project.godot`; cada una gasta
  4 MB de vídeo). Si añades más `ReflectionProbe`, súbelo.
