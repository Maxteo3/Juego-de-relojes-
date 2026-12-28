extends VBoxContainer
## Precio de venta de un modelo respecto al mercado, con lo que opinarán los clientes.
## Se usa en el mayorista y en la ventana de la vitrina.

const Kit = preload("res://scripts/ui/ui_kit.gd")
const Catalog = preload("res://scripts/core/catalog.gd")
const Pricing = preload("res://scripts/core/pricing.gd")
const MIN_PCT := 50
const MAX_PCT := 200

var id := ""
var slider: HSlider
var spin: SpinBox
var _market := 0
var _tolerance := 0.0
var _versus: Label
var _opinion: Label
var _guess: Label
var _margin: Label


## `tolerance`: lo que aguanta de más la vitrina donde está (la decoración ya se cuenta).
func setup(watch_id: String, tolerance := 0.0) -> void:
	id = watch_id
	_tolerance = tolerance
	_market = int(Catalog.get_watch(id)["market"])
	add_theme_constant_override("separation", 4)
	var row := HBoxContainer.new()
	add_child(row)
	Kit.button(row, " −5 % ", _step.bind(-5))
	spin = SpinBox.new()
	spin.min_value = 0.01
	spin.max_value = 99999
	spin.step = 0.01
	spin.suffix = "€"
	spin.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	spin.value_changed.connect(func(v: float): set_cents(roundi(v * 100.0)))
	row.add_child(spin)
	Kit.button(row, " +5 % ", _step.bind(5))
	Kit.button(row, "Mercado", func(): set_cents(_market))
	slider = HSlider.new()
	slider.min_value = MIN_PCT
	slider.max_value = MAX_PCT
	slider.step = 1
	slider.focus_mode = Control.FOCUS_NONE
	slider.custom_minimum_size = Vector2(0, 22)
	slider.value_changed.connect(func(v: float): set_cents(_from_pct(v)))
	add_child(slider)
	_versus = Kit.label(self, "", 13, Color(1, 1, 1, 0.75))
	_opinion = Kit.label(self, "", 16)
	_guess = Kit.label(self, "", 13, Color(1, 1, 1, 0.75))
	_margin = Kit.label(self, "", 13)
	for l: Label in [_versus, _guess, _margin]:
		l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		l.custom_minimum_size = Vector2(290, 0)
	_update()


## Porcentaje del mercado a céntimos, redondeado a 10 céntimos.
func _from_pct(pct: float) -> int:
	return _market if is_equal_approx(pct, 100.0) else maxi(roundi(_market * pct / 1000.0) * 10, 1)


func _step(pct: int) -> void:
	var now := roundi(GameState.get_price(id) * 100.0 / _market)
	set_cents(_from_pct(clampi(snappedi(now + pct, 5), MIN_PCT, MAX_PCT)))


func set_cents(cents: int) -> void:
	GameState.set_price(id, cents)
	_update()


func _update() -> void:
	var p := GameState.get_price(id)
	spin.set_value_no_signal(p / 100.0)
	slider.set_value_no_signal(p * 100.0 / _market)
	_versus.text = "Mercado %s · tu precio: %s" % [Pricing.format_money(_market), Pricing.versus(p, _market)]
	var worth := int(_market * (1.0 + _tolerance + GameState.comfort()))
	var o := Pricing.opinion(p, worth)
	_opinion.text = o[0]
	_opinion.modulate = o[1]
	var buyers := Pricing.buy_probability(p, worth) * 10.0
	var units := Pricing.expected_units(p, worth)
	_guess.text = "De cada 10 clientes compran %s" % ("menos de 1" if buyers < 0.95 else ("casi todos" if buyers > 9.0 else "unos %d" % roundi(buyers)))
	if buyers >= 0.95:
		_guess.text += ", %s relojes cada uno" % ("%.1f" % units).replace(".", ",")
	var gain := p - GameState.box_cost(id) / int(Catalog.get_watch(id)["box"])
	_margin.text = "Ganas %s por reloj · %s cada 10 clientes" % [Pricing.format_money(gain), Pricing.format_money(roundi(gain * buyers * units))]
	_margin.modulate = Color(0.5, 1, 0.5) if gain > 0 else Color(1, 0.5, 0.5)
