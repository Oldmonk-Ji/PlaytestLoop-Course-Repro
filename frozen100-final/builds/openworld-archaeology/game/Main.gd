extends Node2D

const FONT_SIZE = 24
const TITLE_FONT_SIZE = 64
const HUD_FONT_SIZE = 22

const COLOR_BG = Color("#1a0f2e")
const COLOR_SAND = Color("#c98a4b")
const COLOR_STONE = Color("#8a6a4a")
const COLOR_GOLD = Color("#ffd27a")
const COLOR_TORCH = Color("#ff8a3a")
const COLOR_TEXT = Color("#f0e0c0")
const COLOR_DIM = Color("#a89070")
const COLOR_DANGER = Color("#e04040")
const COLOR_SAFE = Color("#60c060")
const COLOR_PANEL = Color("#2a1a10")
const COLOR_PANEL_BORDER = Color("#8a6a4a")

const TITLE_TEMPLE = preload("res://assets/authored/title_temple.svg")
const ARCHAEOLOGIST = preload("res://assets/authored/archaeologist.svg")
const ARTIFACT_IDOL = preload("res://assets/authored/artifact_idol.svg")
const DIG_SITE = preload("res://assets/authored/dig_site.svg")
const MUSEUM_TENT = preload("res://assets/authored/museum_tent.svg")

enum GameState { TITLE, OVERWORLD, EXCAVATION, PUZZLE, MUSEUM, RESULT }

const BIOMES = [
	{"name": "Desert Temple", "color": Color("#c98a4b"), "hazard": "Sandstorm", "hazard_rate": 0.8},
	{"name": "Jungle Ruins", "color": Color("#4a8a3a"), "hazard": "Collapse", "hazard_rate": 1.2},
	{"name": "Sunken Pillars", "color": Color("#3a8a9a"), "hazard": "Oxygen", "hazard_rate": 1.5},
	{"name": "Mountain Tomb", "color": Color("#8a9ab0"), "hazard": "Avalanche", "hazard_rate": 1.0},
]

const TOOLS = [
	{"name": "Brush", "speed": 0.6, "risk": 0.05, "color": Color("#e0d0a0")},
	{"name": "Trowel", "speed": 1.0, "risk": 0.15, "color": Color("#a0a0a0")},
	{"name": "Pickaxe", "speed": 1.8, "risk": 0.35, "color": Color("#8a6a4a")},
]

const ARTIFACTS = [
	{"name": "Clay Shard", "rarity": 0, "desc": "A fragment of everyday pottery.", "value": 10},
	{"name": "Bronze Coin", "rarity": 0, "desc": "Currency of a forgotten market.", "value": 15},
	{"name": "Stone Tablet", "rarity": 1, "desc": "Inscribed with ritual prayers.", "value": 40},
	{"name": "Jade Bead", "rarity": 1, "desc": "Worn by temple dancers.", "value": 50},
	{"name": "Golden Idol", "rarity": 2, "desc": "A deity of sun and harvest.", "value": 120},
	{"name": "Obsidian Mask", "rarity": 2, "desc": "Worn by the high priest.", "value": 150},
]

var state = GameState.TITLE
var t = 0.0
var rng = RandomNumberGenerator.new()

var current_biome = 0
var player_pos = Vector2(640, 400)
var player_target = Vector2(640, 400)
var dig_sites = []
var selected_site = -1

var excavation_layer = 0.0
var excavation_depth = 0.0
var excavation_artifact = -1
var excavation_revealed = false
var current_tool = 0
var safety = 100.0
var safety_max = 100.0
var hazard_active = false
var hazard_timer = 0.0

var puzzle_symbols = []
var puzzle_target = []
var puzzle_selected = 0
var puzzle_solved = false

var museum_artifacts = []
var research_points = 0
var total_finds = 0

var message = ""
var message_timer = 0.0

var title_buttons = []
var tool_buttons = []
var museum_slots = []

func _ready():
	rng.seed = 12345
	_setup_buttons()
	_parse_scenario()
	queue_redraw()

func _parse_scenario():
	var args = OS.get_cmdline_user_args()
	var scenario = ""
	for i in range(args.size()):
		if args[i] == "--scenario" and i + 1 < args.size():
			scenario = args[i + 1]
	if scenario == "museum":
		state = GameState.MUSEUM
		museum_artifacts = [0, 1, 2, 3, 4]
		research_points = 235
		total_finds = 5
		current_biome = 1
	elif scenario == "hazard":
		state = GameState.EXCAVATION
		current_biome = 2
		safety = 45.0
		excavation_depth = 0.3
		excavation_artifact = 4
		excavation_layer = 0.4
		hazard_active = true
		hazard_timer = 3.0
	elif scenario == "puzzle":
		state = GameState.PUZZLE
		current_biome = 0
		_setup_puzzle()
	elif scenario == "overworld":
		state = GameState.OVERWORLD
		_setup_overworld()

func _setup_buttons():
	title_buttons = [
		{"rect": Rect2(490, 420, 300, 60), "text": "Begin Expedition", "action": "start"},
		{"rect": Rect2(490, 500, 300, 60), "text": "Quit", "action": "quit"},
	]
	tool_buttons = [
		{"rect": Rect2(40, 620, 160, 60), "text": "1: Brush", "index": 0},
		{"rect": Rect2(220, 620, 160, 60), "text": "2: Trowel", "index": 1},
		{"rect": Rect2(400, 620, 160, 60), "text": "3: Pickaxe", "index": 2},
	]

func _setup_overworld():
	dig_sites = []
	for i in range(4):
		var x = 200 + i * 280
		var y = 300 + (i % 2) * 120
		dig_sites.append({"pos": Vector2(x, y), "biome": i, "discovered": true, "completed": false})
	player_pos = Vector2(640, 500)
	player_target = player_pos

func _setup_puzzle():
	puzzle_symbols = [0, 1, 2, 3]
	puzzle_target = [2, 0, 3, 1]
	puzzle_selected = 0
	puzzle_solved = false

func _input(event):
	if event is InputEventKey and event.pressed and not event.echo:
		_handle_key(event.keycode)
	elif event is InputEventMouseButton and event.pressed:
		_handle_click(event.position, event.button_index)
	elif event is InputEventMouseMotion and state == GameState.EXCAVATION:
		if Input.is_mouse_button_pressed(MOUSE_BUTTON_LEFT):
			_excavate_at(event.position)

func _handle_key(keycode):
	if state == GameState.TITLE:
		if keycode == KEY_ENTER or keycode == KEY_SPACE:
			_start_expedition()
	elif state == GameState.OVERWORLD:
		if keycode == KEY_LEFT or keycode == KEY_A:
			player_target.x -= 60
		elif keycode == KEY_RIGHT or keycode == KEY_D:
			player_target.x += 60
		elif keycode == KEY_UP or keycode == KEY_W:
			player_target.y -= 60
		elif keycode == KEY_DOWN or keycode == KEY_S:
			player_target.y += 60
		elif keycode == KEY_ENTER or keycode == KEY_SPACE:
			_try_enter_site()
		elif keycode == KEY_TAB:
			state = GameState.MUSEUM
	elif state == GameState.EXCAVATION:
		if keycode == KEY_1:
			current_tool = 0
		elif keycode == KEY_2:
			current_tool = 1
		elif keycode == KEY_3:
			current_tool = 2
		elif keycode == KEY_ESCAPE:
			_retreat()
		elif keycode == KEY_TAB:
			state = GameState.MUSEUM
	elif state == GameState.PUZZLE:
		if keycode == KEY_SPACE:
			_rotate_symbol()
		elif keycode == KEY_ESCAPE:
			state = GameState.OVERWORLD
	elif state == GameState.MUSEUM:
		if keycode == KEY_TAB or keycode == KEY_ESCAPE:
			if total_finds > 0:
				state = GameState.OVERWORLD
				_setup_overworld()
			else:
				state = GameState.TITLE
		elif keycode == KEY_ENTER:
			state = GameState.OVERWORLD
			_setup_overworld()
	elif state == GameState.RESULT:
		if keycode == KEY_ENTER or keycode == KEY_SPACE:
			state = GameState.OVERWORLD
			_setup_overworld()

func _handle_click(pos, button):
	if state == GameState.TITLE:
		for b in title_buttons:
			if b.rect.has_point(pos):
				if b.action == "start":
					_start_expedition()
				elif b.action == "quit":
					get_tree().quit()
	elif state == GameState.EXCAVATION:
		for b in tool_buttons:
			if b.rect.has_point(pos):
				current_tool = b.index
				return
		if button == MOUSE_BUTTON_LEFT:
			_excavate_at(pos)
	elif state == GameState.OVERWORLD:
		for i in range(dig_sites.size()):
			var site = dig_sites[i]
			if site.pos.distance_to(pos) < 60:
				selected_site = i
				_enter_site(i)
				return
	elif state == GameState.PUZZLE:
		_rotate_symbol()

func _start_expedition():
	state = GameState.OVERWORLD
	_setup_overworld()
	message = "Choose a dig site. Walk with WASD, ENTER to dig."
	message_timer = 4.0

func _try_enter_site():
	for i in range(dig_sites.size()):
		if dig_sites[i].pos.distance_to(player_pos) < 80:
			_enter_site(i)
			return
	message = "Move closer to a dig site."
	message_timer = 2.0

func _enter_site(index):
	selected_site = index
	current_biome = dig_sites[index].biome
	state = GameState.EXCAVATION
	excavation_layer = 0.0
	excavation_depth = 0.0
	excavation_revealed = false
	safety = safety_max
	hazard_active = false
	hazard_timer = 0.0
	var roll = rng.randi_range(0, 5)
	excavation_artifact = roll
	message = "Excavating " + BIOMES[current_biome].name
	message_timer = 3.0

func _excavate_at(pos):
	if excavation_revealed:
		return
	var center = Vector2(640, 400)
	if pos.distance_to(center) > 200:
		return
	var tool = TOOLS[current_tool]
	excavation_layer += tool.speed * 0.08
	excavation_depth += tool.speed * 0.05
	if rng.randf() < tool.risk * 0.3:
		safety -= 8.0
		message = "Careful! The ground shifts."
		message_timer = 1.5
	if excavation_layer >= 1.0:
		excavation_revealed = true
		message = "Artifact revealed!"
		message_timer = 2.0
	if excavation_depth > 0.5 and not hazard_active:
		hazard_active = true
		hazard_timer = 5.0

func _retreat():
	if excavation_revealed:
		_collect_artifact()
	else:
		state = GameState.OVERWORLD
		message = "You retreat to camp."
		message_timer = 2.0

func _collect_artifact():
	var art = ARTIFACTS[excavation_artifact]
	museum_artifacts.append(excavation_artifact)
	research_points += art.value
	total_finds += 1
	state = GameState.RESULT
	message = "Found: " + art.name

func _rotate_symbol():
	if puzzle_solved:
		return
	puzzle_symbols[puzzle_selected] = (puzzle_symbols[puzzle_selected] + 1) % 4
	puzzle_selected = (puzzle_selected + 1) % 4
	if puzzle_symbols == puzzle_target:
		puzzle_solved = true
		message = "The seal breaks! A hidden chamber opens."
		message_timer = 3.0
		research_points += 100
		museum_artifacts.append(4)
		total_finds += 1

func _process(delta):
	t += delta
	if message_timer > 0:
		message_timer -= delta
	if state == GameState.OVERWORLD:
		player_pos = player_pos.lerp(player_target, delta * 8.0)
		player_pos.x = clamp(player_pos.x, 60, 1220)
		player_pos.y = clamp(player_pos.y, 200, 620)
	elif state == GameState.EXCAVATION:
		if hazard_active:
			hazard_timer -= delta
			safety -= BIOMES[current_biome].hazard_rate * delta * 3.0
			if safety <= 0:
				safety = 0
				state = GameState.OVERWORLD
				message = "You escaped just in time!"
				message_timer = 3.0
		if excavation_revealed and message_timer <= 0:
			message = "Press ESC to collect the artifact."
			message_timer = 0.5
	queue_redraw()

func _draw():
	var font = ThemeDB.fallback_font
	match state:
		GameState.TITLE:
			_draw_title(font)
		GameState.OVERWORLD:
			_draw_overworld(font)
		GameState.EXCAVATION:
			_draw_excavation(font)
		GameState.PUZZLE:
			_draw_puzzle(font)
		GameState.MUSEUM:
			_draw_museum(font)
		GameState.RESULT:
			_draw_result(font)
	_draw_message(font)

func _draw_title(font):
	draw_texture_rect(TITLE_TEMPLE, Rect2(0, 0, 1280, 720), false)
	draw_rect(Rect2(0, 0, 1280, 720), Color(0, 0, 0, 0.3))
	var title = "RELIC HORIZON"
	var tw = font.get_string_size(title, HORIZONTAL_ALIGNMENT_LEFT, -1, TITLE_FONT_SIZE).x
	draw_string(font, Vector2(640 - tw / 2 + 3, 203), title, HORIZONTAL_ALIGNMENT_LEFT, -1, TITLE_FONT_SIZE, Color(0, 0, 0, 0.6))
	draw_string(font, Vector2(640 - tw / 2, 200), title, HORIZONTAL_ALIGNMENT_LEFT, -1, TITLE_FONT_SIZE, COLOR_GOLD)
	var sub = "The Sunken Archive"
	var sw = font.get_string_size(sub, HORIZONTAL_ALIGNMENT_LEFT, -1, 32).x
	draw_string(font, Vector2(640 - sw / 2, 250), sub, HORIZONTAL_ALIGNMENT_LEFT, -1, 32, COLOR_TEXT)
	for b in title_buttons:
		_draw_button(font, b.rect, b.text, true)
	var hint = "ENTER to begin  |  WASD to move  |  1-3 tools  |  TAB museum"
	var hw = font.get_string_size(hint, HORIZONTAL_ALIGNMENT_LEFT, -1, 20).x
	draw_string(font, Vector2(640 - hw / 2, 680), hint, HORIZONTAL_ALIGNMENT_LEFT, -1, 20, COLOR_DIM)

func _draw_overworld(font):
	draw_rect(Rect2(0, 0, 1280, 720), COLOR_BG)
	var biome = BIOMES[current_biome]
	draw_rect(Rect2(0, 0, 1280, 720), biome.color.darkened(0.7))
	for i in range(4):
		var bx = i * 320
		var bc = BIOMES[i].color
		draw_rect(Rect2(bx, 0, 320, 720), bc.darkened(0.75))
		draw_rect(Rect2(bx, 0, 320, 4), bc)
		var bw = font.get_string_size(BIOMES[i].name, HORIZONTAL_ALIGNMENT_LEFT, -1, 18).x
		draw_string(font, Vector2(bx + 160 - bw / 2, 40), BIOMES[i].name, HORIZONTAL_ALIGNMENT_LEFT, -1, 18, bc.lightened(0.3))
	for i in range(dig_sites.size()):
		var site = dig_sites[i]
		var pulse = 1.0 + sin(t * 2.0 + i) * 0.1
		draw_circle(site.pos, 50 * pulse, Color(0, 0, 0, 0.3))
		draw_circle(site.pos, 40, BIOMES[site.biome].color.darkened(0.3))
		draw_circle(site.pos, 30, BIOMES[site.biome].color)
		draw_texture_rect(DIG_SITE, Rect2(site.pos.x - 30, site.pos.y - 30, 60, 45), false)
		var label = "Site " + str(i + 1)
		var lw = font.get_string_size(label, HORIZONTAL_ALIGNMENT_LEFT, -1, 20).x
		draw_string(font, Vector2(site.pos.x - lw / 2, site.pos.y + 70), label, HORIZONTAL_ALIGNMENT_LEFT, -1, 20, COLOR_TEXT)
	draw_texture_rect(ARCHAEOLOGIST, Rect2(player_pos.x - 30, player_pos.y - 40, 60, 80), false)
	_draw_panel(Rect2(20, 20, 300, 100))
	draw_string(font, Vector2(40, 55), "Research: " + str(research_points), HORIZONTAL_ALIGNMENT_LEFT, -1, HUD_FONT_SIZE, COLOR_GOLD)
	draw_string(font, Vector2(40, 90), "Finds: " + str(total_finds), HORIZONTAL_ALIGNMENT_LEFT, -1, HUD_FONT_SIZE, COLOR_TEXT)
	_draw_panel(Rect2(960, 20, 300, 100))
	draw_string(font, Vector2(980, 55), "Biome: " + BIOMES[current_biome].name, HORIZONTAL_ALIGNMENT_LEFT, -1, 20, COLOR_TEXT)
	draw_string(font, Vector2(980, 90), "Hazard: " + BIOMES[current_biome].hazard, HORIZONTAL_ALIGNMENT_LEFT, -1, 20, COLOR_DANGER)

func _draw_excavation(font):
	var biome = BIOMES[current_biome]
	draw_rect(Rect2(0, 0, 1280, 720), biome.color.darkened(0.8))
	draw_texture_rect(DIG_SITE, Rect2(340, 100, 600, 450), false)
	var center = Vector2(640, 400)
	var layer_ratio = clamp(excavation_layer, 0.0, 1.0)
	var earth_color = Color("#7a5030").lerp(Color("#3a2410"), layer_ratio)
	draw_circle(center, 180, earth_color)
	draw_circle(center, 160, earth_color.lightened(0.1))
	draw_circle(center, 140, earth_color.lightened(0.2))
	if excavation_revealed:
		var glow = 0.5 + sin(t * 4.0) * 0.3
		draw_circle(center, 100, Color(1, 0.9, 0.5, glow * 0.4))
		draw_texture_rect(ARTIFACT_IDOL, Rect2(center.x - 60, center.y - 70, 120, 140), false)
	else:
		var dig_r = 40 + layer_ratio * 100
		draw_circle(center, dig_r, earth_color.darkened(0.3))
		draw_circle(center, dig_r * 0.7, earth_color.darkened(0.5))
	_draw_panel(Rect2(20, 20, 400, 120))
	draw_string(font, Vector2(40, 55), "Depth: " + str(int(excavation_depth * 100)) + "%", HORIZONTAL_ALIGNMENT_LEFT, -1, HUD_FONT_SIZE, COLOR_TEXT)
	draw_string(font, Vector2(40, 90), "Layer: " + str(int(layer_ratio * 100)) + "%", HORIZONTAL_ALIGNMENT_LEFT, -1, HUD_FONT_SIZE, COLOR_TEXT)
	draw_string(font, Vector2(40, 120), "Tool: " + TOOLS[current_tool].name, HORIZONTAL_ALIGNMENT_LEFT, -1, 20, TOOLS[current_tool].color)
	_draw_panel(Rect2(860, 20, 400, 120))
	draw_string(font, Vector2(880, 55), "Safety", HORIZONTAL_ALIGNMENT_LEFT, -1, HUD_FONT_SIZE, COLOR_TEXT)
	var safety_ratio = safety / safety_max
	var safety_color = COLOR_SAFE if safety_ratio > 0.5 else (COLOR_GOLD if safety_ratio > 0.25 else COLOR_DANGER)
	draw_rect(Rect2(880, 70, 360, 30), Color(0, 0, 0, 0.5))
	draw_rect(Rect2(880, 70, 360 * safety_ratio, 30), safety_color)
	draw_string(font, Vector2(880, 125), BIOMES[current_biome].hazard + " active", HORIZONTAL_ALIGNMENT_LEFT, -1, 20, COLOR_DANGER if hazard_active else COLOR_DIM)
	for b in tool_buttons:
		var active = b.index == current_tool
		_draw_button(font, b.rect, b.text, active)
	if excavation_revealed:
		_draw_button(font, Rect2(540, 560, 200, 50), "ESC: Collect", true)

func _draw_puzzle(font):
	draw_rect(Rect2(0, 0, 1280, 720), Color("#1a0f2e"))
	draw_rect(Rect2(0, 0, 1280, 720), Color(0.3, 0.15, 0.1, 0.5))
	_draw_panel(Rect2(240, 100, 800, 520))
	var title = "Inscription Lock"
	var tw = font.get_string_size(title, HORIZONTAL_ALIGNMENT_LEFT, -1, 40).x
	draw_string(font, Vector2(640 - tw / 2, 160), title, HORIZONTAL_ALIGNMENT_LEFT, -1, 40, COLOR_GOLD)
	var sub = "Rotate symbols to match the ancient pattern"
	var sw = font.get_string_size(sub, HORIZONTAL_ALIGNMENT_LEFT, -1, 22).x
	draw_string(font, Vector2(640 - sw / 2, 200), sub, HORIZONTAL_ALIGNMENT_LEFT, -1, 22, COLOR_DIM)
	for i in range(4):
		var x = 340 + i * 160
		var y = 320
		var is_sel = i == puzzle_selected
		var sym_color = COLOR_GOLD if is_sel else COLOR_STONE
		draw_circle(Vector2(x, y), 55, Color(0, 0, 0, 0.4))
		draw_circle(Vector2(x, y), 50, sym_color.darkened(0.3))
		draw_circle(Vector2(x, y), 40, sym_color)
		_draw_symbol(font, Vector2(x, y), puzzle_symbols[i])
		var tx = 340 + i * 160
		draw_string(font, Vector2(tx - 20, 420), "Target:", HORIZONTAL_ALIGNMENT_LEFT, -1, 18, COLOR_DIM)
		_draw_symbol(font, Vector2(tx, 460), puzzle_target[i])
	if puzzle_solved:
		var solved = "SOLVED!"
		var sw2 = font.get_string_size(solved, HORIZONTAL_ALIGNMENT_LEFT, -1, 48).x
		draw_string(font, Vector2(640 - sw2 / 2, 560), solved, HORIZONTAL_ALIGNMENT_LEFT, -1, 48, COLOR_SAFE)
	else:
		var hint = "SPACE: rotate  |  ESC: leave"
		var hw = font.get_string_size(hint, HORIZONTAL_ALIGNMENT_LEFT, -1, 22).x
		draw_string(font, Vector2(640 - hw / 2, 560), hint, HORIZONTAL_ALIGNMENT_LEFT, -1, 22, COLOR_DIM)

func _draw_symbol(font, pos, sym):
	var symbols = ["I", "II", "III", "IV"]
	var s = symbols[sym % 4]
	var w = font.get_string_size(s, HORIZONTAL_ALIGNMENT_LEFT, -1, 32).x
	draw_string(font, Vector2(pos.x - w / 2, pos.y + 12), s, HORIZONTAL_ALIGNMENT_LEFT, -1, 32, Color("#1a0f2e"))

func _draw_museum(font):
	draw_rect(Rect2(0, 0, 1280, 720), Color("#1a1a2e"))
	draw_texture_rect(MUSEUM_TENT, Rect2(0, 0, 1280, 720), false)
	draw_rect(Rect2(0, 0, 1280, 720), Color(0, 0, 0, 0.4))
	_draw_panel(Rect2(100, 60, 1080, 600))
	var title = "Museum Gallery"
	var tw = font.get_string_size(title, HORIZONTAL_ALIGNMENT_LEFT, -1, 40).x
	draw_string(font, Vector2(640 - tw / 2, 120), title, HORIZONTAL_ALIGNMENT_LEFT, -1, 40, COLOR_GOLD)
	draw_string(font, Vector2(140, 170), "Research Points: " + str(research_points), HORIZONTAL_ALIGNMENT_LEFT, -1, HUD_FONT_SIZE, COLOR_TEXT)
	draw_string(font, Vector2(140, 205), "Total Finds: " + str(total_finds), HORIZONTAL_ALIGNMENT_LEFT, -1, HUD_FONT_SIZE, COLOR_TEXT)
	for i in range(6):
		var col = i % 3
		var row = i / 3
		var x = 160 + col * 340
		var y = 260 + row * 180
		var slot_rect = Rect2(x, y, 280, 150)
		draw_rect(slot_rect, Color(0, 0, 0, 0.4))
		draw_rect(slot_rect, COLOR_PANEL_BORDER, false, 2)
		if i < museum_artifacts.size():
			var art_idx = museum_artifacts[i]
			var art = ARTIFACTS[art_idx]
			draw_texture_rect(ARTIFACT_IDOL, Rect2(x + 90, y + 10, 100, 100), false)
			draw_string(font, Vector2(x + 10, y + 130), art.name, HORIZONTAL_ALIGNMENT_LEFT, -1, 20, COLOR_GOLD)
			var rarity_names = ["Common", "Rare", "Legendary"]
			var rarity_colors = [COLOR_DIM, Color("#60a0e0"), COLOR_GOLD]
			draw_string(font, Vector2(x + 180, y + 130), rarity_names[art.rarity], HORIZONTAL_ALIGNMENT_LEFT, -1, 18, rarity_colors[art.rarity])
		else:
			var empty = "Empty"
			var ew = font.get_string_size(empty, HORIZONTAL_ALIGNMENT_LEFT, -1, 22).x
			draw_string(font, Vector2(x + 140 - ew / 2, y + 85), empty, HORIZONTAL_ALIGNMENT_LEFT, -1, 22, COLOR_DIM)
	var hint = "TAB/ESC: return to map  |  ENTER: continue"
	var hw = font.get_string_size(hint, HORIZONTAL_ALIGNMENT_LEFT, -1, 20).x
	draw_string(font, Vector2(640 - hw / 2, 640), hint, HORIZONTAL_ALIGNMENT_LEFT, -1, 20, COLOR_DIM)

func _draw_result(font):
	draw_rect(Rect2(0, 0, 1280, 720), Color("#1a0f2e"))
	draw_rect(Rect2(0, 0, 1280, 720), Color(0.3, 0.2, 0.1, 0.5))
	_draw_panel(Rect2(340, 140, 600, 440))
	var art = ARTIFACTS[excavation_artifact]
	var title = "Artifact Found!"
	var tw = font.get_string_size(title, HORIZONTAL_ALIGNMENT_LEFT, -1, 40).x
	draw_string(font, Vector2(640 - tw / 2, 200), title, HORIZONTAL_ALIGNMENT_LEFT, -1, 40, COLOR_GOLD)
	var glow = 0.5 + sin(t * 3.0) * 0.3
	draw_circle(Vector2(640, 320), 90, Color(1, 0.9, 0.5, glow * 0.3))
	draw_texture_rect(ARTIFACT_IDOL, Rect2(580, 250, 120, 140), false)
	var nw = font.get_string_size(art.name, HORIZONTAL_ALIGNMENT_LEFT, -1, 32).x
	draw_string(font, Vector2(640 - nw / 2, 430), art.name, HORIZONTAL_ALIGNMENT_LEFT, -1, 32, COLOR_TEXT)
	var dw = font.get_string_size(art.desc, HORIZONTAL_ALIGNMENT_LEFT, -1, 22).x
	draw_string(font, Vector2(640 - dw / 2, 470), art.desc, HORIZONTAL_ALIGNMENT_LEFT, -1, 22, COLOR_DIM)
	var rarity_names = ["Common", "Rare", "Legendary"]
	var rarity_colors = [COLOR_DIM, Color("#60a0e0"), COLOR_GOLD]
	var rw = font.get_string_size(rarity_names[art.rarity], HORIZONTAL_ALIGNMENT_LEFT, -1, 24).x
	draw_string(font, Vector2(640 - rw / 2, 510), rarity_names[art.rarity], HORIZONTAL_ALIGNMENT_LEFT, -1, 24, rarity_colors[art.rarity])
	var vw = font.get_string_size("+" + str(art.value) + " Research", HORIZONTAL_ALIGNMENT_LEFT, -1, 24).x
	draw_string(font, Vector2(640 - vw / 2, 545), "+" + str(art.value) + " Research", HORIZONTAL_ALIGNMENT_LEFT, -1, 24, COLOR_SAFE)
	var hint = "ENTER: continue"
	var hw = font.get_string_size(hint, HORIZONTAL_ALIGNMENT_LEFT, -1, 22).x
	draw_string(font, Vector2(640 - hw / 2, 620), hint, HORIZONTAL_ALIGNMENT_LEFT, -1, 22, COLOR_DIM)

func _draw_panel(rect):
	draw_rect(rect, Color(0.1, 0.06, 0.04, 0.85))
	draw_rect(rect, COLOR_PANEL_BORDER, false, 3)
	draw_rect(Rect2(rect.position.x + 4, rect.position.y + 4, rect.size.x - 8, 3), COLOR_PANEL_BORDER.darkened(0.3))

func _draw_button(font, rect, text, active):
	var bg = Color("#4a3020") if active else Color("#2a1a10")
	draw_rect(rect, bg)
	draw_rect(rect, COLOR_PANEL_BORDER if active else COLOR_PANEL_BORDER.darkened(0.4), false, 3)
	var tw = font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, 24).x
	var col = COLOR_GOLD if active else COLOR_DIM
	draw_string(font, Vector2(rect.position.x + rect.size.x / 2 - tw / 2, rect.position.y + rect.size.y / 2 + 8), text, HORIZONTAL_ALIGNMENT_LEFT, -1, 24, col)

func _draw_message(font):
	if message_timer > 0 and message != "":
		var alpha = clamp(message_timer, 0.0, 1.0)
		var mw = font.get_string_size(message, HORIZONTAL_ALIGNMENT_LEFT, -1, 24).x
		var mx = 640 - mw / 2
		draw_rect(Rect2(mx - 20, 660, mw + 40, 40), Color(0, 0, 0, 0.7 * alpha))
		draw_string(font, Vector2(mx, 688), message, HORIZONTAL_ALIGNMENT_LEFT, -1, 24, Color(COLOR_TEXT, alpha))