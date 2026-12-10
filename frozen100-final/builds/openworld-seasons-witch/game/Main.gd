extends Node2D

const WitchArt = preload("res://assets/authored/witch.svg")
const CottageArt = preload("res://assets/authored/cottage.svg")
const TreeArt = preload("res://assets/authored/tree.svg")
const VillagerArt = preload("res://assets/authored/villager.svg")
const WheelArt = preload("res://assets/authored/season_wheel.svg")

const SEASONS = ["Spring", "Summer", "Autumn", "Winter"]
const SEASON_COLORS = [
	Color("#7ec85a"),
	Color("#ffb347"),
	Color("#d98a4a"),
	Color("#a8d8f0"),
]
const SKY_COLORS = [
	Color("#bfe8ff"),
	Color("#ffe9a8"),
	Color("#f0c890"),
	Color("#c8d8e8"),
]
const GROUND_COLORS = [
	Color("#6ab04c"),
	Color("#c8b04a"),
	Color("#a86a3a"),
	Color("#e8eef2"),
]

var state = "title"
var season = 0
var player_pos = Vector2(640, 420)
var player_speed = 260.0
var keys = {}
var wheel_open = false
var wheel_sel = 0
var transition = 0.0
var transition_from = 0
var transition_to = 0
var reputation = 0
var quests_done = 0
var potions = 0
var ingredients = {"flower": 0, "berry": 0, "mushroom": 0, "ice": 0}
var recipes_found = {}
var message = ""
var message_timer = 0.0
var time = 0.0
var mountain_open = false
var final_done = false
var quests = [
	{"id": "farmer", "name": "Farmer Bram", "desc": "Spring rain, then summer sun", "stage": 0, "pos": Vector2(360, 300), "color": Color("#d98a4a")},
	{"id": "builder", "name": "Builder Osk", "desc": "Frozen lake for stone", "stage": 0, "pos": Vector2(920, 300), "color": Color("#8a6a4a")},
	{"id": "healer", "name": "Healer Mira", "desc": "Autumn mushrooms", "stage": 0, "pos": Vector2(640, 220), "color": Color("#a86ab0")},
]
var near_quest = -1
var near_cottage = false
var near_mountain = false
var near_ingredient = -1
var ingredient_nodes = []
var particles = []
var rng = RandomNumberGenerator.new()

func _ready():
	rng.seed = 12345
	_setup_ingredients()
	var args = OS.get_cmdline_user_args()
	for i in range(args.size()):
		if args[i] == "--scenario" and i + 1 < args.size():
			_load_scenario(args[i + 1])
	queue_redraw()

func _setup_ingredients():
	ingredient_nodes = [
		{"kind": "flower", "pos": Vector2(200, 500), "season": 0},
		{"kind": "flower", "pos": Vector2(280, 560), "season": 0},
		{"kind": "berry", "pos": Vector2(1050, 500), "season": 1},
		{"kind": "berry", "pos": Vector2(1120, 560), "season": 1},
		{"kind": "mushroom", "pos": Vector2(480, 560), "season": 2},
		{"kind": "mushroom", "pos": Vector2(560, 600), "season": 2},
		{"kind": "ice", "pos": Vector2(800, 560), "season": 3},
		{"kind": "ice", "pos": Vector2(880, 600), "season": 3},
	]

func _load_scenario(id):
	if id == "play":
		state = "play"
	elif id == "winter":
		state = "play"
		season = 3
	elif id == "quests":
		state = "play"
		reputation = 2
		quests[0]["stage"] = 1
	elif id == "mountain":
		state = "play"
		reputation = 3
		mountain_open = true
	elif id == "final":
		state = "play"
		reputation = 3
		mountain_open = true
		player_pos = Vector2(640, 160)
	elif id == "wheel":
		state = "play"
		wheel_open = true

func _input(event):
	if event is InputEventKey and event.pressed and not event.echo:
		var kc = event.keycode
		if kc == KEY_ESCAPE:
			if wheel_open:
				wheel_open = false
			elif state == "play":
				state = "title"
			elif state == "result":
				state = "title"
			queue_redraw()
			return
		if state == "title":
			if kc == KEY_ENTER or kc == KEY_SPACE:
				state = "play"
				message = "Welcome to Willowmere Valley!"
				message_timer = 3.0
				queue_redraw()
			return
		if state == "result":
			if kc == KEY_ENTER or kc == KEY_SPACE:
				state = "title"
				queue_redraw()
			return
		if state == "play":
			if kc == KEY_Q or kc == KEY_TAB:
				wheel_open = not wheel_open
				wheel_sel = season
				queue_redraw()
				return
			if wheel_open:
				if kc == KEY_1:
					_cast_season(0)
				elif kc == KEY_2:
					_cast_season(1)
				elif kc == KEY_3:
					_cast_season(2)
				elif kc == KEY_4:
					_cast_season(3)
				elif kc == KEY_LEFT:
					wheel_sel = (wheel_sel + 3) % 4
				elif kc == KEY_RIGHT:
					wheel_sel = (wheel_sel + 1) % 4
				elif kc == KEY_ENTER or kc == KEY_SPACE:
					_cast_season(wheel_sel)
				queue_redraw()
				return
			if kc == KEY_E:
				_interact()
			elif kc == KEY_1:
				_cast_season(0)
			elif kc == KEY_2:
				_cast_season(1)
			elif kc == KEY_3:
				_cast_season(2)
			elif kc == KEY_4:
				_cast_season(3)
			elif kc == KEY_B:
				_brew()
			queue_redraw()
	if event is InputEventMouseButton and event.pressed:
		if state == "title":
			var r = Rect2(540, 480, 200, 70)
			if r.has_point(event.position):
				state = "play"
				message = "Welcome to Willowmere Valley!"
				message_timer = 3.0
				queue_redraw()
		elif state == "play" and wheel_open:
			var center = Vector2(640, 360)
			var d = event.position - center
			if d.length() < 160 and d.length() > 40:
				var ang = d.angle()
				var idx = int(round((ang + PI / 4) / (PI / 2))) % 4
				_cast_season(idx)
			elif d.length() <= 40:
				wheel_open = false
			queue_redraw()

func _cast_season(idx):
	if idx == season:
		wheel_open = false
		return
	transition_from = season
	transition_to = idx
	transition = 1.0
	season = idx
	wheel_open = false
	message = "Season shifted to " + SEASONS[idx] + "!"
	message_timer = 2.0
	_spawn_particles(player_pos, SEASON_COLORS[idx], 20)
	queue_redraw()

func _spawn_particles(pos, color, count):
	for i in range(count):
		particles.append({
			"pos": pos,
			"vel": Vector2(rng.randf_range(-200, 200), rng.randf_range(-200, 200)),
			"life": 1.0,
			"color": color,
		})

func _interact():
	if near_quest >= 0:
		_advance_quest(near_quest)
	elif near_cottage:
		_brew()
	elif near_ingredient >= 0:
		_gather(near_ingredient)
	elif near_mountain:
		if mountain_open:
			state = "result"
			final_done = true
			queue_redraw()
		else:
			message = "The mountain pass is sealed. Help more villagers!"
			message_timer = 2.5

func _advance_quest(idx):
	var q = quests[idx]
	if q["id"] == "farmer":
		if q["stage"] == 0 and season == 0:
			q["stage"] = 1
			message = "Bram: Rain! Now bring summer sun."
			message_timer = 2.5
		elif q["stage"] == 1 and season == 1:
			q["stage"] = 2
			reputation += 1
			quests_done += 1
			message = "Bram's crops flourish! +1 Reputation"
			message_timer = 2.5
			_check_mountain()
		else:
			message = "Bram: " + ("Bring spring rain first." if q["stage"] == 0 else "Now I need summer sun.")
			message_timer = 2.0
	elif q["id"] == "builder":
		if season == 3:
			q["stage"] = 2
			reputation += 1
			quests_done += 1
			message = "Osk crosses the frozen lake! +1 Reputation"
			message_timer = 2.5
			_check_mountain()
		else:
			message = "Osk: I need the lake frozen solid."
			message_timer = 2.0
	elif q["id"] == "healer":
		if season == 2 and ingredients["mushroom"] > 0:
			ingredients["mushroom"] -= 1
			q["stage"] = 2
			reputation += 1
			quests_done += 1
			message = "Mira brews a remedy! +1 Reputation"
			message_timer = 2.5
			_check_mountain()
		elif season == 2:
			message = "Mira: Gather autumn mushrooms first."
			message_timer = 2.0
		else:
			message = "Mira: Mushrooms grow in autumn."
			message_timer = 2.0

func _check_mountain():
	if reputation >= 3 and not mountain_open:
		mountain_open = true
		message = "The mountain pass opens!"
		message_timer = 3.0

func _gather(idx):
	var node = ingredient_nodes[idx]
	if node["season"] != season:
		message = "This " + node["kind"] + " only grows in " + SEASONS[node["season"]] + "."
		message_timer = 2.0
		return
	ingredients[node["kind"]] += 1
	message = "Gathered " + node["kind"] + "!"
	message_timer = 1.5
	_spawn_particles(node["pos"], SEASON_COLORS[season], 8)

func _brew():
	var combos = [
		{"req": {"flower": 1, "berry": 1}, "name": "Speed Draught"},
		{"req": {"mushroom": 1, "ice": 1}, "name": "Barrier Shield"},
		{"req": {"flower": 1, "mushroom": 1}, "name": "Creature Charm"},
	]
	for c in combos:
		var ok = true
		for k in c["req"]:
			if ingredients[k] < c["req"][k]:
				ok = false
		if ok:
			for k in c["req"]:
				ingredients[k] -= c["req"][k]
			potions += 1
			recipes_found[c["name"]] = true
			message = "Brewed " + c["name"] + "!"
			message_timer = 2.5
			_spawn_particles(player_pos, Color("#ffd166"), 15)
			return
	message = "Not enough ingredients for any recipe."
	message_timer = 2.0

func _process(delta):
	time += delta
	if message_timer > 0:
		message_timer -= delta
	if transition > 0:
		transition -= delta * 2.0
		if transition < 0:
			transition = 0
	if state == "play":
		var move = Vector2.ZERO
		if Input.is_key_pressed(KEY_A) or Input.is_key_pressed(KEY_LEFT):
			move.x -= 1
		if Input.is_key_pressed(KEY_D) or Input.is_key_pressed(KEY_RIGHT):
			move.x += 1
		if Input.is_key_pressed(KEY_W) or Input.is_key_pressed(KEY_UP):
			move.y -= 1
		if Input.is_key_pressed(KEY_S) or Input.is_key_pressed(KEY_DOWN):
			move.y += 1
		if move.length() > 0:
			move = move.normalized()
			player_pos += move * player_speed * delta
			player_pos.x = clamp(player_pos.x, 60, 1220)
			player_pos.y = clamp(player_pos.y, 140, 660)
		_update_near()
	for p in particles:
		p["pos"] += p["vel"] * delta
		p["vel"] *= 0.95
		p["life"] -= delta
	particles = particles.filter(func(p): return p["life"] > 0)
	queue_redraw()

func _update_near():
	near_quest = -1
	near_cottage = false
	near_mountain = false
	near_ingredient = -1
	for i in range(quests.size()):
		if quests[i]["stage"] < 2 and player_pos.distance_to(quests[i]["pos"]) < 70:
			near_quest = i
	if player_pos.distance_to(Vector2(640, 620)) < 80:
		near_cottage = true
	if player_pos.distance_to(Vector2(640, 160)) < 80:
		near_mountain = true
	for i in range(ingredient_nodes.size()):
		if player_pos.distance_to(ingredient_nodes[i]["pos"]) < 50:
			near_ingredient = i

func _draw():
	var font = ThemeDB.fallback_font
	if state == "title":
		_draw_title(font)
	elif state == "play":
		_draw_play(font)
	elif state == "result":
		_draw_result(font)

func _draw_title(font):
	draw_rect(Rect2(0, 0, 1280, 720), Color("#1a1028"))
	var panel_w = 280
	for i in range(4):
		var x = 40 + i * 300
		var y = 60
		var r = Rect2(x, y, panel_w, 340)
		draw_rect(r, SKY_COLORS[i])
		draw_rect(Rect2(x, y + 240, panel_w, 100), GROUND_COLORS[i])
		draw_circle(Vector2(x + 140, y + 100), 40, SEASON_COLORS[i])
		draw_rect(Rect2(x + 20, y + 260, 60, 60), Color("#5a3a22"))
		draw_rect(Rect2(x + 200, y + 260, 60, 60), Color("#5a3a22"))
		draw_rect(Rect2(x, y, panel_w, 340), Color("#ffd166"), false, 4)
		draw_string(font, Vector2(x + 90, y + 330), SEASONS[i], HORIZONTAL_ALIGNMENT_LEFT, -1, 28, Color("#1a1028"))
	draw_string(font, Vector2(0, 460), "Seasons of Willowmere", HORIZONTAL_ALIGNMENT_CENTER, 1280, 64, Color("#ffd166"))
	draw_string(font, Vector2(0, 510), "A Witch's Tale of Four Seasons", HORIZONTAL_ALIGNMENT_CENTER, 1280, 26, Color("#c8b8e0"))
	var btn = Rect2(540, 540, 200, 70)
	draw_rect(btn, Color("#7a4fb5"))
	draw_rect(btn, Color("#ffd166"), false, 4)
	draw_string(font, Vector2(540, 585), "PLAY", HORIZONTAL_ALIGNMENT_CENTER, 200, 36, Color("#fff8e0"))
	draw_string(font, Vector2(0, 660), "WASD/Arrows to move  |  1-4 to cast seasons  |  E to interact  |  Q for season wheel  |  B to brew", HORIZONTAL_ALIGNMENT_CENTER, 1280, 22, Color("#a898c0"))

func _draw_play(font):
	var sky = SKY_COLORS[season]
	var ground = GROUND_COLORS[season]
	draw_rect(Rect2(0, 0, 1280, 720), sky)
	draw_rect(Rect2(0, 140, 1280, 580), ground)
	# Lake
	var lake_col = Color("#4a90c8") if season != 3 else Color("#c8e8f8")
	draw_circle(Vector2(640, 480), 120, lake_col)
	draw_circle(Vector2(640, 480), 120, Color("#2a5a88"), false, 4)
	if season == 3:
		draw_string(font, Vector2(600, 490), "ICE", HORIZONTAL_ALIGNMENT_LEFT, -1, 24, Color("#2a5a88"))
	# Mountain
	draw_colored_polygon(PackedVector2Array([Vector2(540, 140), Vector2(640, 40), Vector2(740, 140)]), Color("#8a8a9a"))
	draw_colored_polygon(PackedVector2Array([Vector2(600, 90), Vector2(640, 40), Vector2(680, 90)]), Color("#e8eef2"))
	if mountain_open:
		draw_rect(Rect2(620, 100, 40, 40), Color("#ffd166"))
		draw_string(font, Vector2(600, 130), "OPEN", HORIZONTAL_ALIGNMENT_LEFT, -1, 20, Color("#1a1028"))
	else:
		draw_rect(Rect2(620, 100, 40, 40), Color("#5a3a22"))
	# Cottage
	draw_texture_rect(CottageArt, Rect2(560, 560, 160, 130), false)
	# Trees
	for i in range(6):
		var tx = 100 + i * 200
		var ty = 200 + (i % 2) * 40
		if season == 3:
			draw_rect(Rect2(tx + 50, ty + 80, 20, 60), Color("#6b4a2a"))
			draw_circle(Vector2(tx + 60, ty + 60), 40, Color("#e8eef2"))
		elif season == 2:
			draw_rect(Rect2(tx + 50, ty + 80, 20, 60), Color("#6b4a2a"))
			draw_circle(Vector2(tx + 60, ty + 60), 40, Color("#d98a4a"))
		else:
			draw_texture_rect(TreeArt, Rect2(tx, ty, 120, 150), false)
	# Ingredients
	for i in range(ingredient_nodes.size()):
		var n = ingredient_nodes[i]
		var active = n["season"] == season
		var col = SEASON_COLORS[n["season"]]
		if active:
			draw_circle(n["pos"], 18, col)
			draw_circle(n["pos"], 18, Color("#fff8e0"), false, 3)
		else:
			draw_circle(n["pos"], 12, Color("#88888888"))
	# Quests
	for i in range(quests.size()):
		var q = quests[i]
		if q["stage"] >= 2:
			continue
		draw_texture_rect(VillagerArt, Rect2(q["pos"].x - 30, q["pos"].y - 45, 60, 90), false)
		draw_circle(Vector2(q["pos"].x, q["pos"].y - 60), 14, Color("#ffd166"))
		draw_string(font, Vector2(q["pos"].x - 10, q["pos"].y - 52), "!", HORIZONTAL_ALIGNMENT_LEFT, -1, 24, Color("#1a1028"))
	# Player
	draw_texture_rect(WitchArt, Rect2(player_pos.x - 40, player_pos.y - 60, 80, 104), false)
	# Particles
	for p in particles:
		var c = p["color"]
		c.a = p["life"]
		draw_circle(p["pos"], 6, c)
	# Transition overlay
	if transition > 0:
		var c = SEASON_COLORS[transition_to]
		c.a = transition * 0.5
		draw_rect(Rect2(0, 0, 1280, 720), c)
	# HUD
	_draw_hud(font)
	# Wheel
	if wheel_open:
		_draw_wheel(font)
	# Interaction prompt
	if near_quest >= 0:
		_draw_prompt(font, "Press E to talk to " + quests[near_quest]["name"])
	elif near_cottage:
		_draw_prompt(font, "Press E to brew potions")
	elif near_ingredient >= 0:
		_draw_prompt(font, "Press E to gather " + ingredient_nodes[near_ingredient]["kind"])
	elif near_mountain:
		_draw_prompt(font, "Press E to enter the mountain pass" if mountain_open else "Mountain pass sealed")
	# Message
	if message_timer > 0:
		var alpha = min(1.0, message_timer)
		var mc = Color("#1a1028")
		mc.a = alpha
		draw_rect(Rect2(340, 640, 600, 50), Color(0.1, 0.06, 0.16, alpha * 0.9))
		draw_rect(Rect2(340, 640, 600, 50), Color("#ffd166"), false, 3)
		var tc = Color("#fff8e0")
		tc.a = alpha
		draw_string(font, Vector2(340, 675), message, HORIZONTAL_ALIGNMENT_CENTER, 600, 24, tc)

func _draw_hud(font):
	draw_rect(Rect2(0, 0, 1280, 60), Color(0.1, 0.06, 0.16, 0.85))
	draw_rect(Rect2(0, 60, 1280, 4), Color("#ffd166"))
	draw_string(font, Vector2(20, 40), "Season: " + SEASONS[season], HORIZONTAL_ALIGNMENT_LEFT, -1, 26, SEASON_COLORS[season])
	draw_string(font, Vector2(320, 40), "Reputation: " + str(reputation), HORIZONTAL_ALIGNMENT_LEFT, -1, 26, Color("#ffd166"))
	draw_string(font, Vector2(560, 40), "Quests: " + str(quests_done) + "/3", HORIZONTAL_ALIGNMENT_LEFT, -1, 26, Color("#c8b8e0"))
	draw_string(font, Vector2(760, 40), "Potions: " + str(potions), HORIZONTAL_ALIGNMENT_LEFT, -1, 26, Color("#a8e88a"))
	var ing_str = "F:" + str(ingredients["flower"]) + " B:" + str(ingredients["berry"]) + " M:" + str(ingredients["mushroom"]) + " I:" + str(ingredients["ice"])
	draw_string(font, Vector2(960, 40), ing_str, HORIZONTAL_ALIGNMENT_LEFT, -1, 22, Color("#e8d5b0"))

func _draw_wheel(font):
	draw_rect(Rect2(0, 0, 1280, 720), Color(0, 0, 0, 0.5))
	draw_texture_rect(WheelArt, Rect2(480, 200, 320, 320), false)
	for i in range(4):
		var ang = -PI / 2 + i * PI / 2
		var pos = Vector2(640, 360) + Vector2(cos(ang), sin(ang)) * 100
		var col = SEASON_COLORS[i]
		if i == wheel_sel:
			draw_circle(pos, 30, Color("#fff8e0"))
		draw_string(font, pos + Vector2(-40, 8), SEASONS[i], HORIZONTAL_ALIGNMENT_CENTER, 80, 22, Color("#1a1028"))
	draw_string(font, Vector2(0, 560), "Select a season (1-4 or arrows + Enter)", HORIZONTAL_ALIGNMENT_CENTER, 1280, 26, Color("#fff8e0"))

func _draw_prompt(font, text):
	draw_rect(Rect2(390, 580, 500, 44), Color(0.1, 0.06, 0.16, 0.9))
	draw_rect(Rect2(390, 580, 500, 44), Color("#ffd166"), false, 3)
	draw_string(font, Vector2(390, 610), text, HORIZONTAL_ALIGNMENT_CENTER, 500, 24, Color("#fff8e0"))

func _draw_result(font):
	draw_rect(Rect2(0, 0, 1280, 720), Color("#1a1028"))
	for i in range(4):
		draw_circle(Vector2(200 + i * 300, 200), 80, SEASON_COLORS[i])
	draw_string(font, Vector2(0, 360), "The Mountain Pass Opens!", HORIZONTAL_ALIGNMENT_CENTER, 1280, 56, Color("#ffd166"))
	draw_string(font, Vector2(0, 430), "You mastered all four seasons and helped the valley.", HORIZONTAL_ALIGNMENT_CENTER, 1280, 28, Color("#c8b8e0"))
	draw_string(font, Vector2(0, 480), "Quests: " + str(quests_done) + "/3   Reputation: " + str(reputation) + "   Potions: " + str(potions), HORIZONTAL_ALIGNMENT_CENTER, 1280, 26, Color("#a8e88a"))
	draw_string(font, Vector2(0, 560), "Press ENTER to return to title", HORIZONTAL_ALIGNMENT_CENTER, 1280, 24, Color("#fff8e0"))