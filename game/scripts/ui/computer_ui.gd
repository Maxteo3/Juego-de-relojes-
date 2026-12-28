extends "res://scripts/ui/panel_base.gd"
## Ordenador de la tienda: pestañas de pedidos, licencias, empleados, muebles, ampliación y remodelación.

const Pricing = preload("res://scripts/core/pricing.gd")
const OrdersTab = preload("res://scripts/ui/tabs/orders_tab.gd")
const LicensesTab = preload("res://scripts/ui/tabs/licenses_tab.gd")
const FurnitureTab = preload("res://scripts/ui/tabs/furniture_tab.gd")
const JobsTab = preload("res://scripts/ui/tabs/jobs_tab.gd")
const AuctionTab = preload("res://scripts/ui/tabs/auction_tab.gd")
const LevelsTab = preload("res://scripts/ui/tabs/levels_tab.gd")
const ExpansionTab = preload("res://scripts/ui/tabs/expansion_tab.gd")
const StaffTab = preload("res://scripts/ui/tabs/staff_tab.gd")
const RemodelTab = preload("res://scripts/ui/tabs/remodel_tab.gd")

signal message(text: String)
signal buy_furniture(id: String)
signal expansion_bought

var tabs: TabContainer
var orders
var licenses
var furniture
var expansion
var jobs
var levels
var staff
var remodel
var auction
var _header: Label


func _ready() -> void:
	build("Ordenador de la tienda", Vector2(1120, 600))
	_header = label(body, "", 18)
	tabs = TabContainer.new()
	tabs.size_flags_vertical = Control.SIZE_EXPAND_FILL
	tabs.custom_minimum_size = Vector2(0, 470)
	body.add_child(tabs)
	orders = _add_tab(OrdersTab.new(), "Mayorista")
	jobs = _add_tab(JobsTab.new(), "Encargos")
	auction = _add_tab(AuctionTab.new(), "Subastas")
	licenses = _add_tab(LicensesTab.new(), "Licencias")
	staff = _add_tab(StaffTab.new(), "Empleados")
	furniture = _add_tab(FurnitureTab.new(), "Muebles y equipo")
	expansion = _add_tab(ExpansionTab.new(), "Ampliación")
	remodel = _add_tab(RemodelTab.new(), "Remodelar")
	levels = _add_tab(LevelsTab.new(), "Niveles")
	tabs.tab_changed.connect(func(_i): refresh_all())
	furniture.buy_furniture.connect(func(id): buy_furniture.emit(id))
	orders.open_license.connect(func(id):
		tabs.current_tab = licenses.get_index()
		licenses.go(id, "licencia"))
	licenses.go_to_orders.connect(func(id):
		tabs.current_tab = orders.get_index()
		orders.show_item(id))
	expansion.expansion_bought.connect(func(): expansion_bought.emit())
	GameState.money_changed.connect(_on_state_changed.unbind(1))
	GameState.xp_changed.connect(_on_state_changed.unbind(2))


func _add_tab(tab: Control, title: String) -> Control:
	if tab is ScrollContainer or tab is ExpansionTab or tab is OrdersTab or tab is FurnitureTab or tab is LicensesTab or tab is StaffTab or tab is RemodelTab:
		tab.name = title
		tabs.add_child(tab)
	else:  # las listas largas se desplazan
		var sc := ScrollContainer.new()
		sc.name = title
		sc.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
		tabs.add_child(sc)
		tab.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		sc.add_child(tab)
	tab.message.connect(func(t): message.emit(t))
	return tab


func _on_state_changed() -> void:
	if visible:
		refresh_all()


func open_panel() -> void:
	refresh_all()
	super.open_panel()


func refresh_all() -> void:
	_header.text = "Dinero: %s   ·   Nivel %d   ·   %d XP" % [Pricing.format_money(GameState.money), GameState.level(), GameState.xp]
	for t in [orders, jobs, auction, licenses, furniture, expansion, levels, staff, remodel]:
		t.refresh()
