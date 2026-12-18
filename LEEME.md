# Tic Tac Store: prototipo

Simulador de relojería en primera persona, hecho con Godot 4.8.

## Jugar
- **Abrir el proyecto en el editor:** abre `Godot_v4.8-stable_win64.exe`, pulsa **Importar**, elige la carpeta `game` y luego pulsa **F5**.
- **Jugar directamente** (desde PowerShell, en esta carpeta):
  `.\Godot_v4.8-stable_win64.exe --path game`

## Cómo se juega un día
1. Ve al **ORDENADOR** (a la derecha) y pulsa E. Tiene cuatro pantallas:
   - **Pedidos y precios:** pide cajas de las marcas con licencia, ajusta precios y compra lotes de relojes usados.
   - **Licencias:** cada marca de reloj necesita su licencia. Las marcas caras piden más nivel.
   - **Muebles y equipo:** vitrinas, banco de relojero, decoración y herramientas de autenticidad.
     Todo se desbloquea por nivel y los muebles se compran **tantas veces como quieras**.
   - **Ampliación:** amplía el local 5 m hacia el fondo (pide nivel).
2. Un **camión** trae las cajas por la calle y las deja en la **zona amarilla de la acera**, fuera de la tienda.
3. Coge una caja con E, mira una vitrina y haz clic para colocar cada reloj (un solo modelo por vitrina).
4. Pulsa E en el **cartel rojo** de la puerta para abrir la tienda.
5. Los clientes llegan por la acera, miran las vitrinas y hacen cola en la **CAJA**. Pulsa E:
   - Si pagan en efectivo, da el cambio exacto. Si pagan con tarjeta, teclea el importe.
6. A las 21:00 la tienda cierra. Verás el resumen del día y la partida se guarda.

Controles: WASD, ratón, E usar, clic colocar, **M mover mueble**, G soltar caja, Esc menú o ratón.

## Niveles
Vender, comprar a particulares, descubrir réplicas y encontrar defectos da **experiencia (XP)**.
Al subir de nivel se desbloquean muebles, equipo, licencias y ampliaciones (luego hay que pagarlos).

| Nivel | Se desbloquea |
|---|---|
| 1 | Vitrina pequeña (4 relojes), licencias de Kronel y Vantor |
| 2 | Banco de relojero, planta |
| 3 | Vitrina de ocasión, vitrina mediana (8), licencia de Lumea, **llegan vendedores** |
| 4 | Ampliación 1, banco para clientes, licencia de Atria |
| 5 | Vitrina de pared (12), kit de autenticidad |
| 6 | Licencia de Solenne |
| 7 | Isla de lujo (los clientes pagan un 15 % más), ampliación 2 |
| 8 | Analizador de calibre, licencia de Maréva |

## Colocar muebles
Al comprar un mueble aparece una silueta: **verde** = cabe, **roja** = no cabe.
**Clic** coloca y paga, **R** gira y **Esc** o clic derecho cancelan.
Para mover uno que ya tienes, míralo y pulsa **M** (es gratis). Delante de cada vitrina tiene que quedar sitio para los clientes.

## Vendedores y réplicas
Desde el nivel 3, a veces entra alguien a **venderte un reloj**. En el mostrador puedes:
- **Comprobar la autenticidad** con tu mejor herramienta: la lupa solo pilla réplicas burdas,
  el kit también las buenas y el analizador hasta las casi perfectas.
- **Contraofertar** (3 intentos), **comprar** o **rechazar**.

Pon los relojes usados en una **vitrina de ocasión** (E sobre ella) con el precio que quieras.
Si vendes una réplica como si fuera original, el cliente puede volver al día siguiente a
**reclamar**: le devuelves el dinero y pierdes experiencia.

## Banco de relojero (restaurar relojes)
Cómpralo en el ordenador (nivel 2), colócalo y pulsa E sobre él. También puedes abrir
`game/workshop/workbench.tscn` en el editor y pulsar **F6** para probar solo el banco.

- Las **herramientas están sobre la mesa**: haz clic en una para cogerla (o teclas 1–6). La verás en tu mano.
- **Clic izquierdo** en una pieza: la desmonta (va a la bandeja). Clic en una pieza de la bandeja: la monta.
- Cada pieza pide su herramienta y un **orden**. El panel derecho te dice qué falta.
- **Lupa (6):** inspecciona una pieza y descubre **defectos ocultos**.
- **WASD:** moverte por la mesa · **V:** cambiar de vista (libre, cenital, frontal, lateral, bandeja, herramientas)
- **Clic derecho + arrastrar:** girar · **Rueda:** zoom · **Doble clic:** enfocar · **F:** centrar
- **C:** elegir otro reloj de tu almacén · **Comprobar autenticidad:** botón del panel izquierdo

### Restaurar piezas
Sobre la mesa hay tres máquinas. Haz clic en una (o pulsa 7, 8 o 9) y luego en una pieza **desmontada**.
La caja, que no se desmonta, se puede trabajar siempre.

| Máquina | Qué hace | Coste por uso |
|---|---|---|
| 7 Limpiador ultrasónico | Quita toda la suciedad | 2 € |
| 8 Pulidora | Quita los arañazos (la pieza tiene que estar limpia) | 3 € |
| 9 Aceitera | Lubrica el movimiento y la corona (limpios) | 4 € |

- Un **movimiento seco** (poca lubricación) no anda: lubricarlo hace que el reloj funcione y valga más.
- Las piezas **rotas** no se arreglan: pasa el ratón por encima de una pieza desmontada y pulsa **B** para comprar un recambio.
  El **original** cuesta lo que vale la pieza nueva. El **genérico** cuesta un 35 %, pero baja la originalidad (y el valor).
- Cada restauración da un poco de experiencia.
- **R:** dar la vuelta al reloj · **X:** vista explosionada · **Esc:** volver a la tienda

Hay tres modelos usados: Nautel Abyss 300 (buceo), Vellmont Classique (vestir) y Marlowe Field (aviador).

Los datos están en `game/data/` (piezas y modelos `.tres`, que se editan en el inspector de Godot).
Muebles, equipo y ampliaciones están en `game/scripts/core/furniture_catalog.gd`, y las marcas en `catalog.gd`.

## Pruebas
```
.\Godot_v4.8-stable_win64.exe --headless --path game -s res://tests/run_tests.gd
.\Godot_v4.8-stable_win64.exe --headless --path game -s res://tests/progression_test.gd
.\Godot_v4.8-stable_win64.exe --headless --path game -s res://tests/test_watch.gd
.\Godot_v4.8-stable_win64.exe --headless --path game -s res://tests/restore_test.gd
.\Godot_v4.8-stable_win64.exe --headless --path game -s res://tests/smoke_test.gd
.\Godot_v4.8-stable_win64.exe --headless --path game -s res://tests/door_test.gd
.\Godot_v4.8-stable_win64.exe --path game -s res://tests/bench_test.gd
.\Godot_v4.8-stable_win64.exe --path game -s res://tests/screenshot.gd
```
Las capturas se guardan en `%APPDATA%\Godot\app_userdata\Tic Tac Store\`.

## Siguientes fases (no incluidas aún)
Arte 3D final, sonido y música,
menú principal, y Steam (cuenta de Steamworks + plugin GodotSteam).
