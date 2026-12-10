extends Node2D

const RenderKit = preload("res://RenderKit.gd")
const SVG_STARFIELD = preload("res://assets/authored/starfield.svg")
const SVG_STARSHIP = preload("res://assets/authored/starship.svg")
const SVG_ENEMY = preload("res://assets/authored/enemy.svg")
const SVG_CREST = preload("res://assets/authored/crest.svg")

var font: Font
var t: float = 0.0
var state: String = "title"
var scenario: String = ""
var rng: RandomNumberGenerator = RandomNumberGenerator.new()

# Run state
var sector: int = 1
var fuel: int = 12
var scrap: int = 40
var hull: int = 30
var max_hull: int = 30
var crew_count: int = 3
var nodes: Array = []
var current_node: int = -1
var sector_exit: int = -1
var visited: Array = []

# Combat state
var enemy_hull: int = 20
var enemy_max_hull: int = 20
var enemy_shield: int = 0
var enemy_weapon_timer: float = 0.0
var player_weapon_timer: float = 0.0
var paused: bool = false
var combat_log: Array = []
var player_shield: int = 0
var player_shield_max: int = 2
var shield_regen: float = 0.0
var fires: int = 0
var target_room: int = 0
var power_weapons: bool = true
var power_shields: bool = true
var power_engines: bool = true
var power_medbay: bool = false
var crew_rooms: Array = [0, 1, 2]
var selected_crew: int = -1
var combat_result: String = ""
var flagship_phase: int = 0

# Shop state
var shop_items: Array = []
var shop_msg: String = ""

# Event state
var event_text: String = ""
var event_choices: Array = []
var event_result: String = ""

# UI
var buttons: Array = []
var mouse_pos: Vector2 = Vector2.ZERO
var dragging: bool = false
var drag_start: Vector2 = Vector2.ZERO

func _ready() -> void:
	font = ThemeDB.fallback_font
	rng.seed = 12345
	var args = OS.get_cmdline_user_args()
	for i in range(args.size()):
		if args[i] == "--scenario" and i + 1 < args.size():
			scenario = args[i + 1]
	setup_scenario()

func setup_scenario() -> void:
	if scenario == "combat":
		state = "combat"
		enemy_hull = 18
		enemy_max_hull = 18
		enemy_shield = 1
		combat_log = ["Enemy raider detected!", "Target their weapons!"]
	elif scenario == "shop":
		state = "shop"
		gen_shop()
	elif scenario == "event":
		state = "event"
		gen_event()
	elif scenario == "map":
		state = "map"
		gen_sector()
	elif scenario == "flagship":
		state = "combat"
		enemy_hull = 60
		enemy_max_hull = 60
		enemy_shield = 3
		flagship_phase = 1
		combat_log = ["FLAGSHIP ENGAGED", "Phase 1: Break shields!"]
	elif scenario == "victory":
		state = "result"
		combat_result = "victory"
	elif scenario == "defeat":
		state = "result"
		combat_result = "defeat"
	else:
		state = "title"

func gen_sector() -> void:
	nodes.clear()
	visited.clear()
	var count = 6 + sector
	for i in range(count):
		var n = {
			"x": 200 + (i % 4) * 240 + rng.randi_range(-30, 30),
			"y": 200 + (i / 4) * 180 + rng.randi_range(-20, 20),
			"type": "empty",
			"visited": false,
			"links": []
		}
		var r = rng.randi_range(0, 9)
		if r < 3: n.type = "combat"
		elif r < 5: n.type = "shop"
		elif r < 7: n.type = "event"
		elif r < 8: n.type = "asteroid"
		nodes.append(n)
	for i in range(nodes.size()):
		if i + 1 < nodes.size() and rng.randf() < 0.7:
			nodes[i].links.append(i + 1)
		if i + 2 < nodes.size() and rng.randf() < 0.4:
			nodes[i].links.append(i + 2)
	sector_exit = nodes.size() - 1
	nodes[sector_exit].type = "exit"
	current_node = 0
	nodes[0].visited = true
	visited.append(0)

func gen_shop() -> void:
	shop_items = [
		{"name": "Burst Laser", "cost": 25, "desc": "+1 weapon damage", "bought": false},
		{"name": "Shield Booster", "cost": 20, "desc": "+1 max shield", "bought": false},
		{"name": "Fuel Cell", "cost": 10, "desc": "+3 fuel", "bought": false},
		{"name": "Hull Repair", "cost": 15, "desc": "+8 hull", "bought": false},
		{"name": "Recruit Crew", "cost": 30, "desc": "+1 crew", "bought": false}
	]
	shop_msg = "Welcome to the trading post."

func gen_event() -> void:
	event_text = "A derelict ship drifts nearby. Scanners detect a faint distress signal and cargo readings."
	event_choices = [
		{"text": "Board the ship (risky)", "id": "board"},
		{"text": "Salvage from outside (safe)", "id": "salvage"},
		{"text": "Ignore and move on", "id": "ignore"}
	]
	event_result = ""

func _process(delta: float) -> void:
	t += delta
	if state == "combat" and not paused and combat_result == "":
		update_combat(delta)

func update_combat(delta: float) -> void:
	# Shield regen
	if power_shields:
		shield_regen += delta
		if shield_regen >= 3.0 and player_shield < player_shield_max:
			player_shield += 1
			shield_regen = 0.0
	# Player weapon
	if power_weapons:
		player_weapon_timer += delta
		if player_weapon_timer >= 2.5:
			player_weapon_timer = 0.0
			fire_player_weapon()
	# Enemy weapon
	enemy_weapon_timer += delta
	var enemy_rate = 3.5 if flagship_phase == 0 else 2.5
	if enemy_weapon_timer >= enemy_rate:
		enemy_weapon_timer = 0.0
		fire_enemy_weapon()
	# Fires
	if fires > 0 and rng.randf() < delta * 0.3:
		hull -= 1
		combat_log.append("Fire damages hull!")
		if hull <= 0:
			end_combat("defeat")

func fire_player_weapon() -> void:
	var dmg = 3
	if enemy_shield > 0:
		enemy_shield -= 1
		combat_log.append("Weapon hits shield!")
	else:
		enemy_hull -= dmg
		combat_log.append("Weapon hits hull for %d!" % dmg)
		if rng.randf() < 0.2:
			fires += 1
			combat_log.append("Fire breaks out on enemy ship!")
	if enemy_hull <= 0:
		end_combat("victory")
	if len(combat_log) > 5:
		combat_log.pop_front()

func fire_enemy_weapon() -> void:
	if player_shield > 0:
		player_shield -= 1
		combat_log.append("Enemy hits shield!")
	else:
		hull -= 2
		combat_log.append("Enemy hits hull for 2!")
		if rng.randf() < 0.15:
			fires += 1
			combat_log.append("Fire on our ship!")
	if hull <= 0:
		end_combat("defeat")
	if len(combat_log) > 5:
		combat_log.pop_front()

func end_combat(result: String) -> void:
	combat_result = result
	if result == "victory":
		var reward = 15 + sector * 5
		scrap += reward
		combat_log.append("Victory! +%d scrap" % reward)
	else:
		combat_log.append("Ship destroyed...")

func _input(event: InputEvent) -> void:
	if event is InputEventMouseButton:
		mouse_pos = event.position
		if event.button_index == MOUSE_BUTTON_LEFT:
			if event.pressed:
				dragging = true
				drag_start = event.position
				handle_click(event.position)
			else:
				dragging = false
	elif event is InputEventMouseMotion:
		mouse_pos = event.position
	elif event is InputEventKey:
		if event.pressed:
			handle_key(event.keycode)

func handle_key(key: int) -> void:
	if key == KEY_SPACE:
		if state == "combat":
			paused = not paused
		elif state == "result":
			state = "title"
			reset_run()
		elif state == "shop":
			state = "map"
		elif state == "event":
			state = "map"
	elif key == KEY_ESCAPE:
		if state != "title":
			state = "title"
			reset_run()

func reset_run() -> void:
	sector = 1
	fuel = 12
	scrap = 40
	hull = 30
	max_hull = 30
	crew_count = 3
	combat_result = ""
	fires = 0
	player_shield = 0
	enemy_hull = 20
	enemy_max_hull = 20
	enemy_shield = 0
	flagship_phase = 0
	combat_log.clear()

func handle_click(pos: Vector2) -> void:
	if state == "title":
		if Rect2(490, 440, 300, 70).has_point(pos):
			state = "map"
			gen_sector()
	elif state == "map":
		handle_map_click(pos)
	elif state == "combat":
		handle_combat_click(pos)
	elif state == "shop":
		handle_shop_click(pos)
	elif state == "event":
		handle_event_click(pos)
	elif state == "result":
		if Rect2(490, 560, 300, 70).has_point(pos):
			state = "title"
			reset_run()

func handle_map_click(pos: Vector2) -> void:
	for i in range(nodes.size()):
		var n = nodes[i]
		var d = Vector2(n.x, n.y).distance_to(pos)
		if d < 40 and not n.visited:
			if fuel <= 0:
				return
			if current_node >= 0 and not nodes[current_node].links.has(i) and i != current_node + 1:
				pass
			fuel -= 1
			n.visited = true
			visited.append(i)
			current_node = i
			trigger_node(n.type)

func trigger_node(ntype: String) -> void:
	if ntype == "combat" or ntype == "asteroid":
		state = "combat"
		enemy_hull = 15 + sector * 5
		enemy_max_hull = enemy_hull
		enemy_shield = 1 + sector / 2
		enemy_weapon_timer = 0.0
		player_weapon_timer = 0.0
		combat_result = ""
		fires = 0
		player_shield = player_shield_max
		combat_log = ["Enemy ship engaged!"]
	elif ntype == "shop":
		state = "shop"
		gen_shop()
	elif ntype == "event":
		state = "event"
		gen_event()
	elif ntype == "exit":
		if sector >= 3:
			state = "combat"
			enemy_hull = 60
			enemy_max_hull = 60
			enemy_shield = 3
			flagship_phase = 1
			combat_result = ""
			combat_log = ["FLAGSHIP ENGAGED!"]
		else:
			sector += 1
			fuel += 5
			gen_sector()
			state = "map"

func handle_combat_click(pos: Vector2) -> void:
	if combat_result != "":
		if Rect2(490, 560, 300, 70).has_point(pos):
			if combat_result == "victory":
				state = "map"
			else:
				state = "result"
		return
	# Power toggles
	if Rect2(40, 560, 140, 50).has_point(pos):
		power_weapons = not power_weapons
	elif Rect2(190, 560, 140, 50).has_point(pos):
		power_shields = not power_shields
	elif Rect2(340, 560, 140, 50).has_point(pos):
		power_engines = not power_engines
	elif Rect2(490, 560, 140, 50).has_point(pos):
		power_medbay = not power_medbay
	# Target room
	if Rect2(900, 400, 300, 60).has_point(pos):
		target_room = (target_room + 1) % 3
	# Crew drag
	for i in range(crew_rooms.size()):
		var rx = 100 + crew_rooms[i] * 120
		if Rect2(rx, 300, 80, 80).has_point(pos):
			selected_crew = i
	# Drop crew
	if selected_crew >= 0:
		for r in range(4):
			var rx = 100 + r * 120
			if Rect2(rx, 300, 80, 80).has_point(pos):
				crew_rooms[selected_crew] = r
				selected_crew = -1
				break

func handle_shop_click(pos: Vector2) -> void:
	for i in range(shop_items.size()):
		var y = 180 + i * 90
		if Rect2(300, y, 680, 70).has_point(pos):
			var item = shop_items[i]
			if item.bought:
				return
			if scrap >= item.cost:
				scrap -= item.cost
				item.bought = true
				apply_shop_item(item.name)
				shop_msg = "Purchased: " + item.name
			else:
				shop_msg = "Not enough scrap!"

func apply_shop_item(name: String) -> void:
	if name == "Burst Laser":
		pass
	elif name == "Shield Booster":
		player_shield_max += 1
	elif name == "Fuel Cell":
		fuel += 3
	elif name == "Hull Repair":
		hull = min(hull + 8, max_hull)
	elif name == "Recruit Crew":
		crew_count += 1

func handle_event_click(pos: Vector2) -> void:
	if event_result != "":
		if Rect2(490, 560, 300, 70).has_point(pos):
			state = "map"
		return
	for i in range(event_choices.size()):
		var y = 380 + i * 80
		if Rect2(340, y, 600, 60).has_point(pos):
			resolve_event(event_choices[i].id)

func resolve_event(id: String) -> void:
	if id == "board":
		if rng.randf() < 0.6:
			scrap += 30
			event_result = "You found valuable cargo! +30 scrap"
		else:
			hull -= 5
			event_result = "Ambush! You take 5 hull damage."
	elif id == "salvage":
		scrap += 10
		event_result = "You salvage some scrap. +10 scrap"
	else:
		event_result = "You move on."

func _draw() -> void:
	draw_texture_rect(SVG_STARFIELD, Rect2(0, 0, 1280, 720), false)
	if state == "title":
		draw_title()
	elif state == "map":
		draw_map()
	elif state == "combat":
		draw_combat()
	elif state == "shop":
		draw_shop()
	elif state == "event":
		draw_event()
	elif state == "result":
		draw_result()

func draw_title() -> void:
	var f = font
	draw_texture_rect(SVG_STARSHIP, Rect2(340, 120, 600, 340), false)
	draw_string(f, Vector2(400, 80), "FTL VOYAGE", HORIZONTAL_ALIGNMENT_CENTER, 480, 64, Color(1, 0.85, 0.5))
	draw_string(f, Vector2(400, 110), "A Starship Survival Roguelike", HORIZONTAL_ALIGNMENT_CENTER, 480, 24, Color(0.7, 0.8, 0.9))
	RenderKit.draw_button(self, Rect2(490, 440, 300, 70), true)
	draw_string(f, Vector2(490, 485), "START RUN", HORIZONTAL_ALIGNMENT_CENTER, 300, 32, Color(1, 1, 1))
	draw_string(f, Vector2(400, 560), "Click nodes to jump. Manage fuel, scrap, and hull.", HORIZONTAL_ALIGNMENT_CENTER, 480, 22, Color(0.6, 0.7, 0.8))
	draw_string(f, Vector2(400, 590), "SPACE pauses combat. ESC returns to title.", HORIZONTAL_ALIGNMENT_CENTER, 480, 22, Color(0.6, 0.7, 0.8))

func draw_map() -> void:
	var f = font
	RenderKit.draw_top_bar(self)
	draw_string(f, Vector2(20, 40), "SECTOR %d" % sector, HORIZONTAL_ALIGNMENT_LEFT, 200, 28, Color(1, 0.85, 0.5))
	draw_string(f, Vector2(300, 40), "Fuel: %d" % fuel, HORIZONTAL_ALIGNMENT_LEFT, 150, 24, Color(0.8, 0.9, 1))
	draw_string(f, Vector2(480, 40), "Scrap: %d" % scrap, HORIZONTAL_ALIGNMENT_LEFT, 150, 24, Color(0.8, 0.9, 1))
	draw_string(f, Vector2(660, 40), "Hull: %d/%d" % [hull, max_hull], HORIZONTAL_ALIGNMENT_LEFT, 150, 24, Color(0.8, 0.9, 1))
	draw_string(f, Vector2(860, 40), "Crew: %d" % crew_count, HORIZONTAL_ALIGNMENT_LEFT, 150, 24, Color(0.8, 0.9, 1))
	# Draw links
	for i in range(nodes.size()):
		for j in nodes[i].links:
			if j < nodes.size():
				draw_line(Vector2(nodes[i].x, nodes[i].y), Vector2(nodes[j].x, nodes[j].y), Color(0.3, 0.4, 0.5), 3)
	# Draw nodes
	for i in range(nodes.size()):
		var n = nodes[i]
		var col = Color(0.4, 0.5, 0.6)
		if n.type == "combat": col = Color(0.9, 0.3, 0.3)
		elif n.type == "shop": col = Color(0.3, 0.9, 0.4)
		elif n.type == "event": col = Color(0.9, 0.8, 0.3)
		elif n.type == "asteroid": col = Color(0.7, 0.5, 0.3)
		elif n.type == "exit": col = Color(0.5, 0.7, 1.0)
		if n.visited: col = col.darkened(0.5)
		draw_circle(Vector2(n.x, n.y), 28, col)
		draw_circle(Vector2(n.x, n.y), 28, Color(0.1, 0.15, 0.2), false, 3)
		var icon = "?"
		if n.type == "combat": icon = "X"
		elif n.type == "shop": icon = "$"
		elif n.type == "event": icon = "!"
		elif n.type == "asteroid": icon = "O"
		elif n.type == "exit": icon = ">"
		draw_string(f, Vector2(n.x - 20, n.y + 10), icon, HORIZONTAL_ALIGNMENT_CENTER, 40, 28, Color(1, 1, 1))
		if i == current_node:
			draw_circle(Vector2(n.x, n.y), 36, Color(1, 0.85, 0.5), false, 3)
	draw_string(f, Vector2(400, 680), "Click a node to jump (costs 1 fuel)", HORIZONTAL_ALIGNMENT_CENTER, 480, 22, Color(0.6, 0.7, 0.8))

func draw_combat() -> void:
	var f = font
	RenderKit.draw_top_bar(self)
	# Player ship
	draw_texture_rect(SVG_STARSHIP, Rect2(40, 100, 400, 225), false)
	# Enemy ship
	draw_texture_rect(SVG_ENEMY, Rect2(840, 100, 400, 225), false)
	# Hull bars
	RenderKit.draw_meter(self, Rect2(40, 340, 400, 24), float(hull) / max_hull, hull < 10)
	draw_string(f, Vector2(40, 335), "HULL %d/%d" % [hull, max_hull], HORIZONTAL_ALIGNMENT_LEFT, 400, 20, Color(1, 1, 1))
	RenderKit.draw_meter(self, Rect2(840, 340, 400, 24), float(enemy_hull) / enemy_max_hull, false)
	draw_string(f, Vector2(840, 335), "ENEMY HULL %d/%d" % [enemy_hull, enemy_max_hull], HORIZONTAL_ALIGNMENT_LEFT, 400, 20, Color(1, 1, 1))
	# Shields
	draw_string(f, Vector2(40, 390), "Shields: %d/%d" % [player_shield, player_shield_max], HORIZONTAL_ALIGNMENT_LEFT, 300, 22, Color(0.5, 0.8, 1))
	draw_string(f, Vector2(840, 390), "Enemy Shields: %d" % enemy_shield, HORIZONTAL_ALIGNMENT_LEFT, 300, 22, Color(1, 0.5, 0.5))
	# Crew rooms
	draw_string(f, Vector2(40, 440), "CREW STATIONS (drag to move):", HORIZONTAL_ALIGNMENT_LEFT, 400, 20, Color(0.8, 0.9, 1))
	var room_names = ["Weapons", "Shields", "Engines", "Medbay"]
	for r in range(4):
		var rx = 100 + r * 120
		var rc = Color(0.2, 0.3, 0.4)
		if r == 0 and power_weapons: rc = Color(0.3, 0.5, 0.7)
		elif r == 1 and power_shields: rc = Color(0.3, 0.5, 0.7)
		elif r == 2 and power_engines: rc = Color(0.3, 0.5, 0.7)
		elif r == 3 and power_medbay: rc = Color(0.3, 0.5, 0.7)
		draw_rect(Rect2(rx, 300, 80, 80), rc)
		draw_rect(Rect2(rx, 300, 80, 80), Color(0.5, 0.6, 0.7), false, 2)
		draw_string(f, Vector2(rx, 340), room_names[r], HORIZONTAL_ALIGNMENT_CENTER, 80, 16, Color(1, 1, 1))
		for c in range(crew_rooms.size()):
			if crew_rooms[c] == r:
				draw_circle(Vector2(rx + 20 + c * 20, 370), 10, Color(0.9, 0.8, 0.3))
	# Power toggles
	var toggles = [["WPN", power_weapons], ["SHD", power_shields], ["ENG", power_engines], ["MED", power_medbay]]
	for i in range(4):
		var bx = 40 + i * 150
		RenderKit.draw_button(self, Rect2(bx, 560, 140, 50), toggles[i][1])
		draw_string(f, Vector2(bx, 592), toggles[i][0], HORIZONTAL_ALIGNMENT_CENTER, 140, 24, Color(1, 1, 1))
	# Target room
	RenderKit.draw_button(self, Rect2(900, 400, 300, 60), true)
	draw_string(f, Vector2(900, 438), "TARGET: " + room_names[target_room], HORIZONTAL_ALIGNMENT_CENTER, 300, 24, Color(1, 1, 1))
	# Combat log
	RenderKit.draw_panel(self, Rect2(40, 460, 400, 90))
	for i in range(combat_log.size()):
		draw_string(f, Vector2(50, 485 + i * 18), combat_log[i], HORIZONTAL_ALIGNMENT_LEFT, 380, 16, Color(0.8, 0.9, 1))
	# Pause indicator
	if paused:
		draw_string(f, Vector2(540, 500), "PAUSED", HORIZONTAL_ALIGNMENT_CENTER, 200, 36, Color(1, 0.85, 0.5))
	# Result
	if combat_result != "":
		RenderKit.draw_panel(self, Rect2(440, 480, 400, 160))
		var msg = "VICTORY!" if combat_result == "victory" else "DEFEATED"
		var col = Color(0.5, 1, 0.5) if combat_result == "victory" else Color(1, 0.4, 0.4)
		draw_string(f, Vector2(440, 530), msg, HORIZONTAL_ALIGNMENT_CENTER, 400, 40, col)
		RenderKit.draw_button(self, Rect2(490, 560, 300, 70), true)
		draw_string(f, Vector2(490, 605), "CONTINUE", HORIZONTAL_ALIGNMENT_CENTER, 300, 28, Color(1, 1, 1))

func draw_shop() -> void:
	var f = font
	RenderKit.draw_top_bar(self)
	draw_string(f, Vector2(20, 40), "TRADING POST", HORIZONTAL_ALIGNMENT_LEFT, 300, 28, Color(1, 0.85, 0.5))
	draw_string(f, Vector2(900, 40), "Scrap: %d" % scrap, HORIZONTAL_ALIGNMENT_LEFT, 200, 24, Color(0.8, 0.9, 1))
	draw_string(f, Vector2(400, 120), shop_msg, HORIZONTAL_ALIGNMENT_CENTER, 480, 24, Color(0.8, 0.9, 1))
	for i in range(shop_items.size()):
		var item = shop_items[i]
		var y = 180 + i * 90
		var col = Color(0.2, 0.3, 0.4) if not item.bought else Color(0.15, 0.2, 0.25)
		RenderKit.draw_panel(self, Rect2(300, y, 680, 70))
		draw_string(f, Vector2(320, y + 30), item.name, HORIZONTAL_ALIGNMENT_LEFT, 300, 24, Color(1, 1, 1))
		draw_string(f, Vector2(320, y + 55), item.desc, HORIZONTAL_ALIGNMENT_LEFT, 300, 18, Color(0.7, 0.8, 0.9))
		if item.bought:
			draw_string(f, Vector2(800, y + 42), "SOLD", HORIZONTAL_ALIGNMENT_CENTER, 150, 24, Color(0.5, 0.5, 0.5))
		else:
			draw_string(f, Vector2(800, y + 42), "%d scrap" % item.cost, HORIZONTAL_ALIGNMENT_CENTER, 150, 24, Color(1, 0.85, 0.5))
	draw_string(f, Vector2(400, 680), "SPACE to leave", HORIZONTAL_ALIGNMENT_CENTER, 480, 22, Color(0.6, 0.7, 0.8))

func draw_event() -> void:
	var f = font
	RenderKit.draw_top_bar(self)
	draw_string(f, Vector2(20, 40), "DISTRESS SIGNAL", HORIZONTAL_ALIGNMENT_LEFT, 300, 28, Color(1, 0.85, 0.5))
	RenderKit.draw_panel(self, Rect2(200, 120, 880, 200))
	draw_multiline_string(f, Vector2(240, 170), event_text, HORIZONTAL_ALIGNMENT_LEFT, 800, 24, 4, Color(0.9, 0.95, 1))
	if event_result != "":
		RenderKit.draw_panel(self, Rect2(200, 340, 880, 120))
		draw_string(f, Vector2(240, 400), event_result, HORIZONTAL_ALIGNMENT_LEFT, 800, 26, Color(1, 0.85, 0.5))
		RenderKit.draw_button(self, Rect2(490, 560, 300, 70), true)
		draw_string(f, Vector2(490, 605), "CONTINUE", HORIZONTAL_ALIGNMENT_CENTER, 300, 28, Color(1, 1, 1))
	else:
		for i in range(event_choices.size()):
			var y = 380 + i * 80
			RenderKit.draw_button(self, Rect2(340, y, 600, 60), true)
			draw_string(f, Vector2(340, y + 40), event_choices[i].text, HORIZONTAL_ALIGNMENT_CENTER, 600, 24, Color(1, 1, 1))

func draw_result() -> void:
	var f = font
	RenderKit.draw_result_backdrop(self, t)
	draw_texture_rect(SVG_CREST, Rect2(540, 100, 200, 200), false)
	if combat_result == "victory":
		draw_string(f, Vector2(340, 360), "VICTORY!", HORIZONTAL_ALIGNMENT_CENTER, 600, 56, Color(1, 0.85, 0.5))
		draw_string(f, Vector2(340, 420), "You survived the voyage through %d sectors." % sector, HORIZONTAL_ALIGNMENT_CENTER, 600, 26, Color(0.8, 0.9, 1))
		draw_string(f, Vector2(340, 460), "Final scrap: %d" % scrap, HORIZONTAL_ALIGNMENT_CENTER, 600, 26, Color(0.8, 0.9, 1))
	else:
		draw_string(f, Vector2(340, 360), "SHIP DESTROYED", HORIZONTAL_ALIGNMENT_CENTER, 600, 56, Color(1, 0.4, 0.4))
		draw_string(f, Vector2(340, 420), "You reached sector %d." % sector, HORIZONTAL_ALIGNMENT_CENTER, 600, 26, Color(0.8, 0.9, 1))
		draw_string(f, Vector2(340, 460), "Scrap collected: %d" % scrap, HORIZONTAL_ALIGNMENT_CENTER, 600, 26, Color(0.8, 0.9, 1))
	RenderKit.draw_button(self, Rect2(490, 560, 300, 70), true)
	draw_string(f, Vector2(490, 605), "RETURN TO TITLE", HORIZONTAL_ALIGNMENT_CENTER, 300, 28, Color(1, 1, 1))