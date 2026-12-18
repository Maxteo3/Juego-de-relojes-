# Juego de relojes: diseño del prototipo (2026-12-17)

## Qué es y para qué
Un simulador de tienda en primera persona: llevas una relojería. Es un juego
original del mismo género que los simuladores de supermercado. Se hace en Godot 4.8
con la meta de publicarlo en Steam. Nombre de trabajo: **Tic Tac Store**.

## Objetivo de este prototipo
Un día completo que se pueda jugar, hecho con formas simples (sin arte final):
1. Pides relojes en el ordenador de la tienda; se cobra de tu dinero.
2. Las cajas aparecen en la puerta. Las coges, te acercas a una vitrina y colocas los relojes.
3. Pones el precio de cada modelo en el ordenador.
4. Abres la tienda: entran clientes, miran las vitrinas, cogen un reloj si el precio
   les parece bien y van a la caja.
5. Cobras en la caja: el cliente paga en efectivo y tú das el cambio correcto.
6. Cierras la tienda y ves el resumen del día (ventas, ganancia). Se guarda la partida.

## Fuera de este prototipo (siguientes fases)
Taller de reparación, ampliar el local, niveles y desbloqueos, perfiles de
cliente avanzados, arte final, sonido, integración con Steam (GodotSteam).

## Decisiones (mías, se pueden cambiar)
- Godot 4.8 con GDScript. Todo está en la carpeta del proyecto.
- Tienda y objetos hechos con primitivas 3D (cajas, cilindros) y colores sencillos.
- Catálogo inicial: 6 relojes de marcas inventadas en 3 gamas
  (económica, moda, lujo). Cada uno tiene un precio de mercado.
- Probabilidad de compra = depende de precio / precio de mercado
  (≤1.0 casi seguro; 1.5 casi nunca).
- Cobro: el cliente paga con billetes; el jugador pulsa botones de cambio
  (monedas/billetes) hasta cuadrar. Variante simple: o pago con tarjeta
  tecleando el importe.
- Controles: WASD + ratón, E interactuar, clic izquierdo colocar, Esc menú.
- Guardado en `user://partida.json`.

## Enfoques considerados
- **3D primera persona (elegido):** es lo que el género espera en Steam.
- 2D cenital: más fácil de hacer, pero se aleja de la referencia del género.
- Lo que deja al constructor: la distribución de la tienda, el ritmo de los clientes
  y los valores concretos.
