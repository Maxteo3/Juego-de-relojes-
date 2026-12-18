# Prototipo Relojería Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** Un día jugable de la relojería en 3D primera persona (pedir, reponer, fijar precios, vender, cobrar, cerrar y guardar).

**Architecture:** Lógica pura (catálogo, precios, cambio, estado de partida) en scripts sin dependencias de escena, probados headless. El mundo 3D y la UI se construyen por código desde `main.gd` con primitivas, para no depender de escenas `.tscn` editadas a mano.

**Tech Stack:** Godot 4.8, GDScript. Tests con un runner propio: `Godot_v4.8-stable_win64.exe --headless --path game -s res://tests/run_tests.gd`.

**Spec:** `docs/diseno-prototipo.md`

## Global Constraints
- Godot 4.8, GDScript, proyecto en `game/`.
- 6 relojes de marcas inventadas en 3 gamas (económica, moda, lujo).
- Compra: ratio precio/mercado ≤ 1.0 → probabilidad 0.95; ≥ 1.5 → 0.0; lineal entre medias.
- Controles: WASD + ratón, E interactuar, clic izq. colocar, Esc soltar ratón.
- Guardado en `user://partida.json`.
- Nada de nombres, marcas ni recursos de otros juegos o marcas reales.

## Review Focus
- Dinero insuficiente al pedir → el pedido se rechaza, el dinero no baja de 0.
- Colocar un reloj distinto en una vitrina ocupada por otro modelo → no se permite.
- Cambio: dar de más o de menos → la venta no se cierra hasta cuadrar exacto (en céntimos enteros).
- Precio 0 o negativo → se fija como mínimo 1.
- Archivo de guardado ausente o corrupto → partida nueva sin error.

---

### Task 1: Proyecto + lógica pura con tests
**Files:** `game/project.godot`, `game/scripts/core/catalog.gd`, `game/scripts/core/pricing.gd`, `game/scripts/core/game_state.gd` (autoload `GameState`), `game/tests/run_tests.gd`
**Produces:**
- `Catalog.WATCHES: Array[Dictionary]` con `id, name, tier, cost, market, color`; `Catalog.get_watch(id) -> Dictionary`
- `Pricing.buy_probability(price: int, market: int) -> float`; `Pricing.change_due(paid: int, total: int) -> int` (céntimos)
- `GameState`: `money:int` (céntimos), `day:int`, `prices:Dictionary`, `order(id, qty) -> bool`, `set_price(id, cents)`, `record_sale(id, cents)`, `day_stats`, `save_game(path)`, `load_game(path)`, `reset()`; señales `money_changed`, `box_delivered(id, qty)`.
- [ ] Tests: probabilidad (0.95 a ratio 1.0, 0.0 a 1.5, ~0.475 a 1.25), cambio, pedido sin dinero falla, precio mínimo 1, carga de archivo corrupto = partida nueva.
- [ ] Ejecutar runner → todos PASS.

### Task 2: Mundo y jugador
**Files:** `game/scenes/main.tscn`, `game/scripts/main.gd`, `game/scripts/world/store_builder.gd`, `game/scripts/player/player.gd`
- Tienda: suelo, paredes, puerta, 4 vitrinas, ordenador, caja registradora, zona de entrega.
- Jugador CharacterBody3D con raycast; objetos interactuables exponen `interact(player)` y `get_prompt() -> String`.
- [ ] Verificación: arranque headless sin errores (`--quit-after 120`).

### Task 3: Cajas, vitrinas, ordenador
**Files:** `scripts/world/box.gd`, `scripts/world/display_case.gd`, `scripts/world/computer.gd`, `scripts/ui/computer_ui.gd`
- Caja: `watch_id`, `count`; el jugador la lleva; clic coloca 1 reloj en la vitrina mirada.
- Vitrina: `watch_id` (vacío o fijo), `count`, `capacity = 6`, `take_one() -> String`.
- Ordenador: pestañas Pedir y Precios.

### Task 4: Clientes, cobro y fin del día
**Files:** `scripts/world/customer.gd`, `scripts/world/customer_spawner.gd`, `scripts/world/register.gd`, `scripts/ui/checkout_ui.gd`, `scripts/ui/hud.gd`, `scripts/ui/day_summary.gd`
- Cliente: entra, va a una vitrina con stock, decide con `Pricing.buy_probability`, hace cola en caja, se va.
- Caja: muestra total y lo pagado; botones de monedas/billetes; cierra la venta cuando `change_due == entregado`.
- Día: abrir/cerrar con tecla; al cerrar → resumen y `save_game`.
- [ ] Verificación: tests + arranque headless sin errores.
