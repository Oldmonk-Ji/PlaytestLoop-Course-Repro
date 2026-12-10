extends Node2D

const RenderKit = preload("res://RenderKit.gd")
const TITLE_BANNER = preload("res://assets/authored/title_banner.svg")
const PORT_ISLAND = preload("res://assets/authored/port_island.svg")
const SHIP_ICON = preload("res://assets/authored/ship_icon.svg")
const TAVERN_ICON = preload("res://assets/authored/tavern_icon.svg")

const SCREEN_W = 1280
const SCREEN_H = 720
const GRID_COLS = 6
const GRID_ROWS = 4
const CELL = 96
const GRID_ORIGIN = Vector2(120, 200)

const BUILD_TYPES = [
	{"id": "dock", "name": "Dock", "cost": 60, "rep": 2, "not": 0, "desc": "Berths ships. +2 rep."},
	{"id": "tavern", "name": "Tavern", "cost": 80, "rep": 4, "not": 1, "desc": "Attracts crews. +4 rep."},
	{"id": "warehouse", "name": "Warehouse", "cost": 100, "rep": 1, "not": 0, "desc": "Stores plunder. +gold cap."},
	{"id": "wall", "name": "Wall", "cost": 50, "rep": 0, "not": 0, "desc": "Defense +2."},
	{"id": "cannon", "name": "Cannon", "cost": 90, "rep": 0, "not": 1, "desc": "Defense +4."},
	{"id": "watchtower", "name": "Watchtower", "cost": 120, "rep": 1, "not": 0, "desc": "Defense +3, +1 rep."},
]

const RAID_TARGETS = [
	{"name": "Fishing Skiff", "gold": 40, "not": 3, "risk": 0.1},
	{"name": "Merchant Cog", "gold": 90, "not": 8, "risk": 0.25},
	{"name": "Spice Galleon", "gold": 160, "not": 15, "risk": 0.4},
	{"name": "Royal Treasure Ship", "gold": 260, "not": 25, "risk": 0.55},
]

const CREW_NAMES = ["Redbeard", "Salt Mary", "One-Eye Jack", "Cutlass Kate", "Blackfin", "Grim Tessa"]
const SHIP_TYPES = ["Sloop", "Brigantine", "Frigate", "Galleon"]

var screen = "title"
var gold = 200
var reputation = 0
var notoriety = 0
var defense = 0
var raids_done = 0
var navy_waves_survived = 0
var prosperity = 0
var selected_build = 0
var grid = []
var crews = []
var log_lines = []
var t = 0.0
var rng = RandomNumberGenerator.new()
var raid_active = false
var raid_timer = 0.0
var raid_target_idx = 0
var raid_result_text = ""
var raid_result_good = false
var navy_active = false
var navy_timer = 0.0
var navy_hp = 0
var navy_max_hp = 0
var navy_ships = []
var navy_result_text = ""
var navy_result_good = false
var message = ""
var message_timer = 0.0
var hover_cell = Vector2i(-1, -1)
var buttons = []
var scenario = ""

func _ready() -> void:
	rng.seed = 12345
	var args = OS.get_cmdline_user_args()
	for i in range(args.size()):
		if args[i] == "--scenario" and i + 1 < args.size():
			scenario = args[i + 1]
	_init_grid()
	_init_crews()
	if scenario == "raid_ready":
		_setup_raid_ready()
	elif scenario == "navy_siege":
		_setup_navy_siege()
	elif scenario == "prosperity":
		_setup_prosperity()
	else:
		screen = "title"

func _init_grid() -> void:
	grid = []
	for y in range(GRID_ROWS):
		var row = []
		for x in range(GRID_COLS):
			row.append("")
		grid.append(row)

func _init_crews() -> void:
	crews = []
	for i in range(2):
		crews.append(_make_crew(i))

func _make_crew(idx: int) -> Dictionary:
	var ship = SHIP_TYPES[rng.randi_range(0, 1)]
	var strength = rng.randi_range(3, 6)
	return {
		"name": CREW_NAMES[idx % CREW_NAMES.size()],
		"ship": ship,
		"strength": strength,
		"upkeep": 5 + strength * 2,
		"morale": 70,
	}

func _setup_raid_ready() -> void:
	screen = "play"
	gold = 400
	reputation = 12
	notoriety = 20
	grid[1][1] = "dock"
	grid[1][2] = "tavern"
	grid[2][1] = "warehouse"
	grid[2][2] = "cannon"
	grid[0][3] = "wall"
	_recalc_defense()
	crews = []
	for i in range(3):
		crews.append(_make_crew(i))
	_add_log("Port established. Crews await orders.")

func _setup_navy_siege() -> void:
	screen = "play"
	gold = 300
	reputation = 20
	notoriety = 60
	grid[1][1] = "dock"
	grid[1][2] = "tavern"
	grid[2][1] = "warehouse"
	grid[2][2] = "cannon"
	grid[0][3] = "wall"
	grid[0][4] = "cannon"
	grid[3][2] = "watchtower"
	_recalc_defense()
	crews = []
	for i in range(3):
		crews.append(_make_crew(i))
	_add_log("Notoriety high! Navy approaching.")
	_start_navy_raid()

func _setup_prosperity() -> void:
	screen = "play"
	gold = 1200
	reputation = 45
	notoriety = 30
	raids_done = 8
	prosperity = 85
	grid[1][1] = "dock"
	grid[1][2] = "tavern"
	grid[2][1] = "warehouse"
	grid[2][2] = "cannon"
	grid[0][3] = "wall"
	grid[0][4] = "cannon"
	grid[3][2] = "watchtower"
	grid[2][3] = "tavern"
	_recalc_defense()
	crews = []
	for i in range(4):
		crews.append(_make_crew(i))
	_add_log("Prosperous port! Keep raiding.")

func _recalc_defense() -> void:
	defense = 0
	for y in range(GRID_ROWS):
		for x in range(GRID_COLS):
			var b = grid[y][x]
			if b == "wall":
				defense += 2
			elif b == "cannon":
				defense += 4
			elif b == "watchtower":
				defense += 3

func _add_log(s: String) -> void:
	log_lines.append(s)
	if log_lines.size() > 5:
		log_lines.pop_front()

func _process(delta: float) -> void:
	t += delta
	if message_timer > 0:
		message_timer -= delta
		if message_timer <= 0:
			message = ""
	if raid_active:
		raid_timer -= delta
		if raid_timer <= 0:
			_resolve_raid()
	if navy_active:
		navy_timer -= delta
		_update_navy_ships(delta)
		if navy_timer <= 0:
			_resolve_navy()
	queue_redraw()

func _update_navy_ships(delta: float) -> void:
	for s in navy_ships:
		s["x"] -= s["speed"] * delta
		if s["x"] < 200 and not s["fired"]:
			s["fired"] = true
			navy_hp -= 1
			if navy_hp < 0:
				navy_hp = 0

func _start_raid(idx: int) -> void:
	if crews.size() == 0:
		_show_message("No crews available!")
		return
	raid_active = true
	raid_timer = 2.5
	raid_target_idx = idx
	var target = RAID_TARGETS[idx]
	var crew = crews[0]
	var success_chance = 0.5 + crew["strength"] * 0.05 - target["risk"]
	if rng.randf() < success_chance:
		raid_result_good = true
		var reward = target["gold"] + rng.randi_range(-10, 20)
		gold += reward
		notoriety += target["not"]
		raids_done += 1
		prosperity += 5
		raid_result_text = "%s raided %s! +%d gold, +%d notoriety" % [crew["name"], target["name"], reward, target["not"]]
		crew["morale"] = min(100, crew["morale"] + 10)
	else:
		raid_result_good = false
		notoriety += int(target["not"] * 0.5)
		raid_result_text = "%s failed against %s! +%d notoriety" % [crew["name"], target["name"], int(target["not"] * 0.5)]
		crew["morale"] = max(0, crew["morale"] - 15)
	_add_log(raid_result_text)
	if notoriety >= 50 and not navy_active:
		_start_navy_raid()

func _resolve_raid() -> void:
	raid_active = false
	_show_message(raid_result_text)

func _start_navy_raid() -> void:
	navy_active = true
	navy_timer = 8.0
	navy_max_hp = 3 + int(notoriety / 20)
	navy_hp = navy_max_hp
	navy_ships = []
	for i in range(navy_max_hp):
		navy_ships.append({
			"x": 1100.0 + i * 120.0,
			"y": 300.0 + (i % 2) * 80.0,
			"speed": 40.0 + i * 5.0,
			"fired": false,
		})
	_add_log("NAVY RAID! %d warships incoming!" % navy_max_hp)

func _resolve_navy() -> void:
	navy_active = false
	if navy_hp <= 0:
		navy_result_good = true
		navy_result_text = "The navy retreats! Port defended!"
		notoriety = max(0, notoriety - 15)
		navy_waves_survived += 1
		prosperity += 10
		gold += 50
	else:
		navy_result_good = false
		navy_result_text = "The navy broke through! Lost a building."
		notoriety = max(0, notoriety - 5)
		_destroy_random_building()
	_add_log(navy_result_text)
	_show_message(navy_result_text)

func _destroy_random_building() -> void:
	var candidates = []
	for y in range(GRID_ROWS):
		for x in range(GRID_COLS):
			if grid[y][x] != "":
				candidates.append(Vector2i(x, y))
	if candidates.size() > 0:
		var c = candidates[rng.randi_range(0, candidates.size() - 1)]
		grid[c.y][c.x] = ""
		_recalc_defense()

func _show_message(s: String) -> void:
	message = s
	message_timer = 3.0

func _input(event: InputEvent) -> void:
	if event is InputEventMouseMotion:
		var m = event.position
		hover_cell = _cell_at(m)
	elif event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
		_handle_click(event.position)
	elif event is InputEventKey and event.pressed and not event.echo:
		_handle_key(event.keycode)

func _handle_key(kc: int) -> void:
	if screen == "title":
		if kc == KEY_ENTER or kc == KEY_SPACE:
			_start_game()
	elif screen == "result":
		if kc == KEY_ENTER or kc == KEY_SPACE:
			_start_game()
	elif screen == "play":
		if kc >= KEY_1 and kc <= KEY_6:
			selected_build = kc - KEY_1
		elif kc == KEY_R:
			_open_raid_menu()
		elif kc == KEY_ESCAPE:
			screen = "title"

func _cell_at(pos: Vector2) -> Vector2i:
	var local = pos - GRID_ORIGIN
	if local.x < 0 or local.y < 0:
		return Vector2i(-1, -1)
	var cx = int(local.x / CELL)
	var cy = int(local.y / CELL)
	if cx >= 0 and cx < GRID_COLS and cy >= 0 and cy < GRID_ROWS:
		return Vector2i(cx, cy)
	return Vector2i(-1, -1)

func _handle_click(pos: Vector2) -> void:
	if screen == "title":
		if Rect2(490, 440, 300, 70).has_point(pos):
			_start_game()
		return
	if screen == "result":
		if Rect2(490, 560, 300, 70).has_point(pos):
			_start_game()
		return
	if screen == "play":
		_handle_play_click(pos)

func _handle_play_click(pos: Vector2) -> void:
	if raid_active or navy_active:
		return
	for i in range(BUILD_TYPES.size()):
		var r = Rect2(20, 200 + i * 62, 90, 56)
		if r.has_point(pos):
			selected_build = i
			return
	if Rect2(1080, 620, 180, 60).has_point(pos):
		_open_raid_menu()
		return
	if Rect2(1080, 540, 180, 60).has_point(pos):
		_hire_crew()
		return
	var cell = _cell_at(pos)
	if cell.x >= 0:
		_place_building(cell)
		return

func _place_building(cell: Vector2i) -> void:
	if grid[cell.y][cell.x] != "":
		_show_message("Cell occupied!")
		return
	var bt = BUILD_TYPES[selected_build]
	if gold < bt["cost"]:
		_show_message("Not enough gold!")
		return
	gold -= bt["cost"]
	grid[cell.y][cell.x] = bt["id"]
	reputation += bt["rep"]
	notoriety += bt["not"]
	_recalc_defense()
	_show_message("Built %s!" % bt["name"])
	_add_log("Built %s at (%d,%d)" % [bt["name"], cell.x, cell.y])
	if notoriety >= 50 and not navy_active:
		_start_navy_raid()

func _hire_crew() -> void:
	if crews.size() >= 6:
		_show_message("Fleet full!")
		return
	var cost = 50 + crews.size() * 30
	if gold < cost:
		_show_message("Need %d gold to hire!" % cost)
		return
	gold -= cost
	crews.append(_make_crew(crews.size()))
	reputation += 2
	_show_message("New crew hired!")
	_add_log("Hired crew for %d gold" % cost)

func _open_raid_menu() -> void:
	screen = "raid_menu"

func _start_game() -> void:
	gold = 200
	reputation = 0
	notoriety = 0
	defense = 0
	raids_done = 0
	navy_waves_survived = 0
	prosperity = 0
	selected_build = 0
	_init_grid()
	_init_crews()
	log_lines = []
	raid_active = false
	navy_active = false
	message = ""
	_add_log("Welcome to Pirate Port!")
	screen = "play"

func _draw() -> void:
	if screen == "title":
		_draw_title()
	elif screen == "play":
		_draw_play()
	elif screen == "raid_menu":
		_draw_raid_menu()
	elif screen == "result":
		_draw_result()

func _draw_title() -> void:
	RenderKit.draw_title(self, t)
	draw_texture_rect(TITLE_BANNER, Rect2(190, 60, 900, 260), false)
	var font = ThemeDB.fallback_font
	draw_string(font, Vector2(490, 400), "PIRATE PORT", HORIZONTAL_ALIGNMENT_LEFT, -1, 64, Color(0.95, 0.85, 0.6))
	draw_string(font, Vector2(490, 440), "Build a haven. Raid the seas.", HORIZONTAL_ALIGNMENT_LEFT, -1, 24, Color(0.8, 0.75, 0.65))
	var btn = Rect2(490, 470, 300, 70)
	RenderKit.draw_button(self, btn, true)
	draw_string(font, Vector2(560, 515), "SET SAIL", HORIZONTAL_ALIGNMENT_LEFT, -1, 32, Color(0.95, 0.85, 0.6))
	draw_string(font, Vector2(490, 600), "ENTER or click to begin", HORIZONTAL_ALIGNMENT_LEFT, -1, 22, Color(0.7, 0.65, 0.55))

func _draw_play() -> void:
	RenderKit.draw_map(self, t)
	RenderKit.draw_top_bar(self)
	var font = ThemeDB.fallback_font
	draw_string(font, Vector2(30, 40), "GOLD: %d" % gold, HORIZONTAL_ALIGNMENT_LEFT, -1, 26, Color(0.95, 0.85, 0.5))
	draw_string(font, Vector2(280, 40), "REP: %d" % reputation, HORIZONTAL_ALIGNMENT_LEFT, -1, 26, Color(0.6, 0.9, 0.6))
	draw_string(font, Vector2(480, 40), "NOTORIETY: %d" % notoriety, HORIZONTAL_ALIGNMENT_LEFT, -1, 26, Color(0.95, 0.5, 0.4))
	draw_string(font, Vector2(760, 40), "DEFENSE: %d" % defense, HORIZONTAL_ALIGNMENT_LEFT, -1, 26, Color(0.6, 0.8, 0.95))
	draw_string(font, Vector2(1000, 40), "RAIDS: %d" % raids_done, HORIZONTAL_ALIGNMENT_LEFT, -1, 26, Color(0.9, 0.8, 0.6))
	RenderKit.draw_meter(self, Rect2(30, 60, 400, 20), clampf(notoriety / 100.0, 0.0, 1.0), notoriety >= 50)
	draw_string(font, Vector2(440, 78), "Navy threat", HORIZONTAL_ALIGNMENT_LEFT, -1, 18, Color(0.8, 0.7, 0.6))
	_draw_build_panel()
	_draw_grid()
	_draw_crews_panel()
	_draw_log_panel()
	_draw_action_buttons()
	if message != "":
		RenderKit.draw_panel(self, Rect2(340, 620, 600, 60))
		draw_string(font, Vector2(360, 658), message, HORIZONTAL_ALIGNMENT_LEFT, -1, 24, Color(0.95, 0.85, 0.6))
	if raid_active:
		_draw_raid_overlay()
	if navy_active:
		_draw_navy_overlay()

func _draw_build_panel() -> void:
	RenderKit.draw_panel(self, Rect2(10, 180, 110, 400))
	var font = ThemeDB.fallback_font
	draw_string(font, Vector2(20, 200), "BUILD", HORIZONTAL_ALIGNMENT_LEFT, -1, 20, Color(0.95, 0.85, 0.6))
	for i in range(BUILD_TYPES.size()):
		var bt = BUILD_TYPES[i]
		var r = Rect2(20, 210 + i * 62, 90, 56)
		var active = i == selected_build
		RenderKit.draw_button(self, r, active)
		draw_string(font, Vector2(28, 232 + i * 62), bt["name"], HORIZONTAL_ALIGNMENT_LEFT, -1, 18, Color(0.95, 0.85, 0.6) if active else Color(0.7, 0.65, 0.55))
		draw_string(font, Vector2(28, 252 + i * 62), "%dg" % bt["cost"], HORIZONTAL_ALIGNMENT_LEFT, -1, 16, Color(0.9, 0.8, 0.5))

func _draw_grid() -> void:
	RenderKit.draw_grid_panel(self, GRID_ORIGIN, CELL, GRID_COLS, GRID_ROWS)
	var font = ThemeDB.fallback_font
	for y in range(GRID_ROWS):
		for x in range(GRID_COLS):
			var pos = GRID_ORIGIN + Vector2(x * CELL, y * CELL)
			var b = grid[y][x]
			if b != "":
				_draw_building(pos, b)
			if hover_cell.x == x and hover_cell.y == y and b == "":
				draw_rect(Rect2(pos + Vector2(4, 4), Vector2(CELL - 8, CELL - 8)), Color(0.95, 0.85, 0.6, 0.3), false, 3)

func _draw_building(pos: Vector2, b: String) -> void:
	var center = pos + Vector2(CELL / 2, CELL / 2)
	if b == "dock":
		draw_rect(Rect2(pos + Vector2(10, 30), Vector2(76, 40)), Color(0.55, 0.35, 0.2))
		draw_rect(Rect2(pos + Vector2(10, 30), Vector2(76, 8)), Color(0.7, 0.5, 0.3))
		draw_texture_rect(SHIP_ICON, Rect2(pos + Vector2(20, 10), Vector2(56, 56)), false)
	elif b == "tavern":
		draw_texture_rect(TAVERN_ICON, Rect2(pos + Vector2(10, 10), Vector2(76, 76)), false)
	elif b == "warehouse":
		draw_rect(Rect2(pos + Vector2(10, 20), Vector2(76, 60)), Color(0.5, 0.35, 0.2))
		draw_rect(Rect2(pos + Vector2(10, 20), Vector2(76, 10)), Color(0.7, 0.5, 0.3))
		draw_rect(Rect2(pos + Vector2(30, 40), Vector2(36, 40)), Color(0.35, 0.25, 0.15))
	elif b == "wall":
		draw_rect(Rect2(pos + Vector2(8, 30), Vector2(80, 50)), Color(0.55, 0.55, 0.6))
		for i in range(4):
			draw_rect(Rect2(pos + Vector2(8 + i * 20, 20), Vector2(16, 20)), Color(0.6, 0.6, 0.65))
	elif b == "cannon":
		draw_circle(center, 30, Color(0.3, 0.3, 0.35))
		draw_rect(Rect2(pos + Vector2(30, 40), Vector2(36, 16)), Color(0.2, 0.2, 0.25))
		draw_circle(center + Vector2(0, -10), 12, Color(0.15, 0.15, 0.2))
	elif b == "watchtower":
		draw_rect(Rect2(pos + Vector2(30, 20), Vector2(36, 60)), Color(0.5, 0.4, 0.3))
		draw_rect(Rect2(pos + Vector2(20, 10), Vector2(56, 20)), Color(0.6, 0.5, 0.35))
		draw_circle(center + Vector2(0, -20), 8, Color(0.95, 0.85, 0.5))

func _draw_crews_panel() -> void:
	RenderKit.draw_panel(self, Rect2(720, 180, 260, 300))
	var font = ThemeDB.fallback_font
	draw_string(font, Vector2(735, 205), "FLEET (%d)" % crews.size(), HORIZONTAL_ALIGNMENT_LEFT, -1, 20, Color(0.95, 0.85, 0.6))
	for i in range(crews.size()):
		var c = crews[i]
		var y = 230 + i * 42
		draw_string(font, Vector2(735, y), c["name"], HORIZONTAL_ALIGNMENT_LEFT, -1, 18, Color(0.9, 0.85, 0.7))
		draw_string(font, Vector2(735, y + 18), "%s  STR:%d  MOR:%d" % [c["ship"], c["strength"], c["morale"]], HORIZONTAL_ALIGNMENT_LEFT, -1, 14, Color(0.7, 0.65, 0.55))

func _draw_log_panel() -> void:
	RenderKit.draw_panel(self, Rect2(720, 490, 260, 130))
	var font = ThemeDB.fallback_font
	draw_string(font, Vector2(735, 512), "LOG", HORIZONTAL_ALIGNMENT_LEFT, -1, 18, Color(0.95, 0.85, 0.6))
	for i in range(log_lines.size()):
		draw_string(font, Vector2(735, 535 + i * 18), log_lines[i], HORIZONTAL_ALIGNMENT_LEFT, 240, 13, Color(0.75, 0.7, 0.6))

func _draw_action_buttons() -> void:
	var font = ThemeDB.fallback_font
	var raid_btn = Rect2(1080, 620, 180, 60)
	RenderKit.draw_button(self, raid_btn, true)
	draw_string(font, Vector2(1110, 658), "RAID (R)", HORIZONTAL_ALIGNMENT_LEFT, -1, 24, Color(0.95, 0.85, 0.6))
	var hire_btn = Rect2(1080, 540, 180, 60)
	RenderKit.draw_button(self, hire_btn, true)
	draw_string(font, Vector2(1100, 578), "HIRE CREW", HORIZONTAL_ALIGNMENT_LEFT, -1, 22, Color(0.95, 0.85, 0.6))

func _draw_raid_overlay() -> void:
	draw_rect(Rect2(0, 0, SCREEN_W, SCREEN_H), Color(0, 0, 0, 0.5))
	RenderKit.draw_panel(self, Rect2(340, 200, 600, 320))
	var font = ThemeDB.fallback_font
	draw_string(font, Vector2(380, 250), "RAID IN PROGRESS...", HORIZONTAL_ALIGNMENT_LEFT, -1, 32, Color(0.95, 0.85, 0.6))
	var target = RAID_TARGETS[raid_target_idx]
	draw_string(font, Vector2(380, 300), "Target: %s" % target["name"], HORIZONTAL_ALIGNMENT_LEFT, -1, 24, Color(0.9, 0.8, 0.6))
	var progress = 1.0 - raid_timer / 2.5
	RenderKit.draw_meter(self, Rect2(380, 340, 520, 30), progress, false)
	draw_string(font, Vector2(380, 420), "Crew: %s" % crews[0]["name"], HORIZONTAL_ALIGNMENT_LEFT, -1, 22, Color(0.8, 0.75, 0.65))

func _draw_navy_overlay() -> void:
	draw_rect(Rect2(0, 0, SCREEN_W, SCREEN_H), Color(0.3, 0.05, 0.05, 0.4))
	var font = ThemeDB.fallback_font
	draw_string(font, Vector2(400, 120), "NAVY RAID!", HORIZONTAL_ALIGNMENT_LEFT, -1, 48, Color(0.95, 0.4, 0.3))
	draw_string(font, Vector2(400, 160), "Port HP: %d / %d" % [navy_hp, navy_max_hp], HORIZONTAL_ALIGNMENT_LEFT, -1, 28, Color(0.95, 0.85, 0.6))
	RenderKit.draw_meter(self, Rect2(400, 175, 400, 20), float(navy_hp) / float(max(1, navy_max_hp)), navy_hp <= 1)
	for s in navy_ships:
		RenderKit.draw_boat(self, Vector2(s["x"], s["y"]), PI, t)
	draw_string(font, Vector2(400, 220), "Defense: %d  Time: %.1f" % [defense, navy_timer], HORIZONTAL_ALIGNMENT_LEFT, -1, 22, Color(0.8, 0.75, 0.65))

func _draw_raid_menu() -> void:
	RenderKit.draw_map(self, t)
	draw_rect(Rect2(0, 0, SCREEN_W, SCREEN_H), Color(0, 0, 0, 0.6))
	RenderKit.draw_panel(self, Rect2(240, 100, 800, 520))
	var font = ThemeDB.fallback_font
	draw_string(font, Vector2(280, 150), "CHOOSE A RAID TARGET", HORIZONTAL_ALIGNMENT_LEFT, -1, 36, Color(0.95, 0.85, 0.6))
	for i in range(RAID_TARGETS.size()):
		var target = RAID_TARGETS[i]
		var r = Rect2(280, 180 + i * 100, 720, 85)
		RenderKit.draw_button(self, r, true)
		draw_string(font, Vector2(300, 215 + i * 100), target["name"], HORIZONTAL_ALIGNMENT_LEFT, -1, 28, Color(0.95, 0.85, 0.6))
		draw_string(font, Vector2(300, 245 + i * 100), "+%d gold  +%d notoriety  risk: %d%%" % [target["gold"], target["not"], int(target["risk"] * 100)], HORIZONTAL_ALIGNMENT_LEFT, -1, 20, Color(0.8, 0.75, 0.65))
	draw_string(font, Vector2(280, 600), "Press 1-4 to select, ESC to cancel", HORIZONTAL_ALIGNMENT_LEFT, -1, 22, Color(0.7, 0.65, 0.55))

func _draw_result() -> void:
	RenderKit.draw_result_backdrop(self, t)
	RenderKit.draw_panel(self, Rect2(340, 100, 600, 520))
	var font = ThemeDB.fallback_font
	draw_string(font, Vector2(400, 170), "PORT REPORT", HORIZONTAL_ALIGNMENT_LEFT, -1, 48, Color(0.95, 0.85, 0.6))
	draw_string(font, Vector2(400, 240), "Gold: %d" % gold, HORIZONTAL_ALIGNMENT_LEFT, -1, 28, Color(0.95, 0.85, 0.5))
	draw_string(font, Vector2(400, 280), "Reputation: %d" % reputation, HORIZONTAL_ALIGNMENT_LEFT, -1, 28, Color(0.6, 0.9, 0.6))
	draw_string(font, Vector2(400, 320), "Raids Completed: %d" % raids_done, HORIZONTAL_ALIGNMENT_LEFT, -1, 28, Color(0.9, 0.8, 0.6))
	draw_string(font, Vector2(400, 360), "Navy Waves Survived: %d" % navy_waves_survived, HORIZONTAL_ALIGNMENT_LEFT, -1, 28, Color(0.6, 0.8, 0.95))
	draw_string(font, Vector2(400, 400), "Fleet Size: %d" % crews.size(), HORIZONTAL_ALIGNMENT_LEFT, -1, 28, Color(0.8, 0.75, 0.65))
	draw_string(font, Vector2(400, 440), "Prosperity: %d" % prosperity, HORIZONTAL_ALIGNMENT_LEFT, -1, 28, Color(0.95, 0.7, 0.4))
	var btn = Rect2(490, 560, 300, 70)
	RenderKit.draw_button(self, btn, true)
	draw_string(font, Vector2(560, 605), "NEW PORT", HORIZONTAL_ALIGNMENT_LEFT, -1, 32, Color(0.95, 0.85, 0.6))
