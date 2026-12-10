extends Node2D

const CARD_FRAME = preload("res://assets/authored/card_frame.svg")
const TABLE_BG = preload("res://assets/authored/table.svg")
const CANDLE = preload("res://assets/authored/candle.svg")
const SHADOW = preload("res://assets/authored/shadow.svg")
const SCALE = preload("res://assets/authored/scale.svg")

const LANES = 4
const LANE_W = 150
const LANE_GAP = 20
const BOARD_X = 340
const PLAYER_ROW_Y = 430
const ENEMY_ROW_Y = 250
const CARD_W = 130
const CARD_H = 170
const HAND_Y = 620
const HAND_CARD_W = 110
const HAND_CARD_H = 150

const SIGILS = ["Airborne", "Bifurcated", "Mighty Leap", "Stinky", "Unkillable", "Fledgling", "Touch of Death", "Many Lives"]

var state = "title"
var t = 0.0
var rng = RandomNumberGenerator.new()

var player_board = []
var enemy_board = []
var hand = []
var deck = []
var selected_hand = -1
var sacrifice_mode = false
var sacrifice_needed = 0
var sacrifice_target = -1
var sacrifice_picks = []

var player_damage = 0
var enemy_damage = 0
var turn = 0
var message = ""
var message_timer = 0.0
var battle_over = false
var battle_won = false

var map_nodes = []
var current_node = 0
var player_hp = 5
var sigil_inventory = []

var card_pool = [
	{"name": "Wretch", "atk": 0, "hp": 1, "cost": 0, "sigils": []},
	{"name": "Bone Pup", "atk": 1, "hp": 1, "cost": 0, "sigils": []},
	{"name": "Crow", "atk": 1, "hp": 1, "cost": 1, "sigils": ["Airborne"]},
	{"name": "Grave Hound", "atk": 2, "hp": 2, "cost": 1, "sigils": []},
	{"name": "Moth", "atk": 1, "hp": 2, "cost": 1, "sigils": ["Fledgling"]},
	{"name": "Thorn Beast", "atk": 2, "hp": 3, "cost": 2, "sigils": ["Stinky"]},
	{"name": "Twin Wraith", "atk": 2, "hp": 2, "cost": 2, "sigils": ["Bifurcated"]},
	{"name": "Stone Golem", "atk": 3, "hp": 4, "cost": 2, "sigils": ["Mighty Leap"]},
	{"name": "Revenant", "atk": 3, "hp": 2, "cost": 2, "sigils": ["Unkillable"]},
	{"name": "Plague Rat", "atk": 1, "hp": 1, "cost": 1, "sigils": ["Touch of Death"]},
	{"name": "Nine Lives", "atk": 2, "hp": 2, "cost": 2, "sigils": ["Many Lives"]},
	{"name": "Elder Horror", "atk": 4, "hp": 5, "cost": 3, "sigils": ["Airborne", "Touch of Death"]},
]

var enemy_pool = [
	{"name": "Shade", "atk": 1, "hp": 2, "cost": 0, "sigils": []},
	{"name": "Wisp", "atk": 1, "hp": 1, "cost": 0, "sigils": ["Airborne"]},
	{"name": "Husk", "atk": 2, "hp": 2, "cost": 1, "sigils": []},
	{"name": "Banshee", "atk": 2, "hp": 3, "cost": 2, "sigils": ["Stinky"]},
	{"name": "Dread Knight", "atk": 3, "hp": 4, "cost": 2, "sigils": ["Mighty Leap"]},
	{"name": "Void Spawn", "atk": 3, "hp": 3, "cost": 2, "sigils": ["Bifurcated"]},
]

func _ready():
	rng.seed = 12345
	var args = OS.get_cmdline_user_args()
	var scenario = ""
	for i in range(args.size()):
		if args[i] == "--scenario" and i + 1 < args.size():
			scenario = args[i + 1]
	if scenario == "battle":
		start_battle()
	elif scenario == "map":
		state = "map"
		build_map()
	elif scenario == "title_flow":
		state = "title"
	else:
		state = "title"

func build_map():
	map_nodes = []
	var types = ["battle", "campfire", "battle", "totem", "battle", "trader", "battle"]
	for i in range(types.size()):
		map_nodes.append({"type": types[i], "x": 200 + i * 140, "y": 360 + (i % 2) * 60 - 30, "done": false})
	current_node = 0

func start_battle():
	state = "battle"
	player_board = [null, null, null, null]
	enemy_board = [null, null, null, null]
	hand = []
	deck = []
	player_damage = 0
	enemy_damage = 0
	turn = 0
	battle_over = false
	battle_won = false
	selected_hand = -1
	sacrifice_mode = false
	message = "Sacrifice blood to summon. Click a card, then pick fodder."
	message_timer = 4.0
	for i in range(5):
		var c = card_pool[rng.randi() % card_pool.size()].duplicate()
		c["hp_max"] = c["hp"]
		c["lives"] = 3 if "Many Lives" in c["sigils"] else 0
		c["age"] = 0
		hand.append(c)
	for i in range(3):
		var e = enemy_pool[rng.randi() % enemy_pool.size()].duplicate()
		e["hp_max"] = e["hp"]
		e["lives"] = 0
		e["age"] = 0
		enemy_board[i] = e

func _process(delta):
	t += delta
	if message_timer > 0:
		message_timer -= delta
	queue_redraw()

func _input(event):
	if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
		handle_click(event.position)
	elif event is InputEventKey and event.pressed and not event.echo:
		handle_key(event.keycode)

func handle_key(k):
	if k == KEY_ESCAPE:
		if state == "battle":
			state = "map"
			build_map()
		elif state == "map":
			state = "title"
		elif state == "result":
			state = "title"
	elif k == KEY_SPACE:
		if state == "battle" and not battle_over:
			end_turn()
	elif k == KEY_ENTER:
		if state == "title":
			state = "map"
			build_map()
		elif state == "result":
			state = "title"

func handle_click(pos):
	if state == "title":
		if Rect2(540, 480, 200, 70).has_point(pos):
			state = "map"
			build_map()
	elif state == "map":
		for i in range(map_nodes.size()):
			var n = map_nodes[i]
			if Vector2(n.x, n.y).distance_to(pos) < 50 and not n.done:
				n.done = true
				if n.type == "battle":
					start_battle()
				elif n.type == "campfire":
					message = "Campfire: two cards merged. +1 HP restored."
					player_hp += 1
					if hand.size() >= 2:
						var a = hand.pop_back()
						var b = hand.pop_back()
						var merged = a.duplicate()
						merged["atk"] = a["atk"] + b["atk"]
						merged["hp"] = a["hp"] + b["hp"]
						merged["hp_max"] = merged["hp"]
						merged["name"] = a["name"] + "+" + b["name"]
						hand.append(merged)
				elif n.type == "totem":
					message = "Totem: a sigil is inscribed on your first card."
					if hand.size() > 0:
						var s = SIGILS[rng.randi() % SIGILS.size()]
						if not s in hand[0]["sigils"]:
							hand[0]["sigils"].append(s)
				elif n.type == "trader":
					message = "Trader: a new card joins your hand."
					var c = card_pool[rng.randi() % card_pool.size()].duplicate()
					c["hp_max"] = c["hp"]
					c["lives"] = 3 if "Many Lives" in c["sigils"] else 0
					c["age"] = 0
					hand.append(c)
				message_timer = 3.0
				break
	elif state == "battle":
		handle_battle_click(pos)
	elif state == "result":
		if Rect2(540, 520, 200, 70).has_point(pos):
			state = "title"

func handle_battle_click(pos):
	if battle_over:
		return
	for i in range(hand.size()):
		var hx = 200 + i * (HAND_CARD_W + 12)
		if Rect2(hx, HAND_Y, HAND_CARD_W, HAND_CARD_H).has_point(pos):
			if sacrifice_mode:
				return
			selected_hand = i
			var c = hand[i]
			if c["cost"] > 0:
				sacrifice_mode = true
				sacrifice_needed = c["cost"]
				sacrifice_picks = []
				message = "Sacrifice %d creature(s) to summon %s." % [c["cost"], c["name"]]
				message_timer = 3.0
			return
	for lane in range(LANES):
		var lx = BOARD_X + lane * (LANE_W + LANE_GAP)
		if Rect2(lx, PLAYER_ROW_Y, LANE_W, CARD_H).has_point(pos):
			if sacrifice_mode:
				if player_board[lane] != null and not (lane in sacrifice_picks):
					sacrifice_picks.append(lane)
					if sacrifice_picks.size() >= sacrifice_needed:
						do_sacrifice_and_play(lane)
				return
			if selected_hand >= 0 and player_board[lane] == null:
				var c = hand[selected_hand]
				if c["cost"] == 0:
					play_card(selected_hand, lane)
				else:
					message = "This card needs %d blood. Sacrifice first." % c["cost"]
					message_timer = 2.0
				return

func do_sacrifice_and_play(target_lane):
	for lane in sacrifice_picks:
		if player_board[lane] != null:
			player_board[lane] = null
	if selected_hand >= 0 and selected_hand < hand.size():
		play_card(selected_hand, target_lane)
	sacrifice_mode = false
	sacrifice_picks = []
	selected_hand = -1

func play_card(idx, lane):
	if idx < 0 or idx >= hand.size():
		return
	var c = hand[idx]
	hand.remove_at(idx)
	c["age"] = 0
	player_board[lane] = c
	selected_hand = -1
	message = "%s summoned to lane %d." % [c["name"], lane + 1]
	message_timer = 2.0

func end_turn():
	turn += 1
	for lane in range(LANES):
		var p = player_board[lane]
		var e = enemy_board[lane]
		if p != null and e != null:
			var p_atk = p["atk"]
			var e_atk = e["atk"]
			if "Stinky" in p["sigils"]:
				e_atk = max(0, e_atk - 1)
			if "Stinky" in e["sigils"]:
				p_atk = max(0, p_atk - 1)
			if "Touch of Death" in p["sigils"] and p_atk > 0:
				e["hp"] = 0
			if "Touch of Death" in e["sigils"] and e_atk > 0:
				p["hp"] = 0
			e["hp"] -= p_atk
			p["hp"] -= e_atk
			if "Bifurcated" in p["sigils"]:
				for adj in [lane - 1, lane + 1]:
					if adj >= 0 and adj < LANES and enemy_board[adj] != null:
						enemy_board[adj]["hp"] -= p_atk
			if "Bifurcated" in e["sigils"]:
				for adj in [lane - 1, lane + 1]:
					if adj >= 0 and adj < LANES and player_board[adj] != null:
						player_board[adj]["hp"] -= e_atk
		elif p != null and e == null:
			if "Airborne" in p["sigils"]:
				enemy_damage += p["atk"]
			else:
				enemy_damage += p["atk"]
		elif e != null and p == null:
			if "Airborne" in e["sigils"]:
				player_damage += e["atk"]
			else:
				player_damage += e["atk"]
	for lane in range(LANES):
		var p = player_board[lane]
		if p != null and p["hp"] <= 0:
			if "Unkillable" in p["sigils"]:
				p["hp"] = p["hp_max"]
				hand.append(p)
				player_board[lane] = null
			elif p["lives"] > 0:
				p["lives"] -= 1
				p["hp"] = p["hp_max"]
			else:
				player_board[lane] = null
		var e = enemy_board[lane]
		if e != null and e["hp"] <= 0:
			enemy_board[lane] = null
	for lane in range(LANES):
		var p = player_board[lane]
		if p != null:
			p["age"] += 1
			if "Fledgling" in p["sigils"] and p["age"] >= 1:
				p["atk"] += 1
				p["hp"] += 1
				p["hp_max"] += 1
				p["sigils"].erase("Fledgling")
				p["name"] = "Evolved " + p["name"]
	if enemy_damage >= 5:
		battle_over = true
		battle_won = true
		state = "result"
	elif player_damage >= 5:
		battle_over = true
		battle_won = false
		state = "result"
	else:
		enemy_turn()

func enemy_turn():
	for lane in range(LANES):
		if enemy_board[lane] == null and rng.randf() < 0.4:
			var e = enemy_pool[rng.randi() % enemy_pool.size()].duplicate()
			e["hp_max"] = e["hp"]
			e["lives"] = 0
			e["age"] = 0
			enemy_board[lane] = e
	if hand.size() < 5 and rng.randf() < 0.5:
		var c = card_pool[rng.randi() % card_pool.size()].duplicate()
		c["hp_max"] = c["hp"]
		c["lives"] = 3 if "Many Lives" in c["sigils"] else 0
		c["age"] = 0
		hand.append(c)

func _draw():
	var font = ThemeDB.fallback_font
	if state == "title":
		draw_title(font)
	elif state == "map":
		draw_map(font)
	elif state == "battle":
		draw_battle(font)
	elif state == "result":
		draw_result(font)

func draw_title(font):
	draw_texture_rect(TABLE_BG, Rect2(0, 0, 1280, 720), false)
	var flick = 0.85 + 0.15 * sin(t * 8.0)
	draw_texture_rect(CANDLE, Rect2(1000, 380, 160, 260), false, Color(1, 1, 1, flick))
	draw_texture_rect(SHADOW, Rect2(880, 120, 300, 360), false, Color(1, 1, 1, 0.6))
	draw_string(font, Vector2(340, 200), "INSCRIPTION", HORIZONTAL_ALIGNMENT_LEFT, -1, 72, Color(0.85, 0.75, 0.55))
	draw_string(font, Vector2(340, 280), "DARK", HORIZONTAL_ALIGNMENT_LEFT, -1, 72, Color(0.7, 0.2, 0.15))
	draw_string(font, Vector2(340, 340), "A card battle of blood and sigils", HORIZONTAL_ALIGNMENT_LEFT, -1, 26, Color(0.6, 0.5, 0.4))
	var btn = Rect2(540, 480, 200, 70)
	draw_rect(btn, Color(0.15, 0.1, 0.06))
	draw_rect(btn, Color(0.6, 0.45, 0.25), false, 3)
	draw_string(font, Vector2(590, 525), "Begin", HORIZONTAL_ALIGNMENT_LEFT, -1, 32, Color(0.9, 0.8, 0.6))
	draw_string(font, Vector2(340, 620), "Click Begin or press ENTER", HORIZONTAL_ALIGNMENT_LEFT, -1, 22, Color(0.5, 0.4, 0.3))

func draw_map(font):
	draw_texture_rect(TABLE_BG, Rect2(0, 0, 1280, 720), false)
	draw_string(font, Vector2(40, 60), "The Long Road", HORIZONTAL_ALIGNMENT_LEFT, -1, 40, Color(0.85, 0.75, 0.55))
	draw_string(font, Vector2(40, 100), "HP: %d   Sigils: %d" % [player_hp, sigil_inventory.size()], HORIZONTAL_ALIGNMENT_LEFT, -1, 24, Color(0.6, 0.5, 0.4))
	for i in range(map_nodes.size()):
		var n = map_nodes[i]
		var col = Color(0.3, 0.25, 0.2) if n.done else Color(0.6, 0.45, 0.25)
		draw_circle(Vector2(n.x, n.y), 40, col)
		draw_circle(Vector2(n.x, n.y), 40, Color(0.1, 0.07, 0.05), false, 3)
		var label = n.type.capitalize()
		draw_string(font, Vector2(n.x - 40, n.y + 8), label, HORIZONTAL_ALIGNMENT_LEFT, -1, 20, Color(0.9, 0.8, 0.6))
		if i < map_nodes.size() - 1:
			draw_line(Vector2(n.x + 40, n.y), Vector2(map_nodes[i + 1].x - 40, map_nodes[i + 1].y), Color(0.4, 0.3, 0.2), 4)
	if message_timer > 0:
		draw_string(font, Vector2(40, 680), message, HORIZONTAL_ALIGNMENT_LEFT, -1, 24, Color(0.9, 0.7, 0.4))

func draw_battle(font):
	draw_texture_rect(TABLE_BG, Rect2(0, 0, 1280, 720), false)
	draw_texture_rect(SHADOW, Rect2(1050, 60, 200, 240), false, Color(1, 1, 1, 0.5))
	draw_string(font, Vector2(40, 50), "Turn %d" % (turn + 1), HORIZONTAL_ALIGNMENT_LEFT, -1, 28, Color(0.8, 0.7, 0.5))
	draw_string(font, Vector2(40, 90), "You: %d/5" % player_damage, HORIZONTAL_ALIGNMENT_LEFT, -1, 24, Color(0.9, 0.4, 0.3))
	draw_string(font, Vector2(40, 120), "Foe: %d/5" % enemy_damage, HORIZONTAL_ALIGNMENT_LEFT, -1, 24, Color(0.5, 0.6, 0.9))
	var tilt = clamp((enemy_damage - player_damage) * 0.1, -0.4, 0.4)
	draw_set_transform(Vector2(1150, 120), tilt, Vector2.ONE)
	draw_texture_rect(SCALE, Rect2(-120, -100, 240, 200), false)
	draw_set_transform(Vector2.ZERO, 0, Vector2.ONE)
	for lane in range(LANES):
		var lx = BOARD_X + lane * (LANE_W + LANE_GAP)
		draw_rect(Rect2(lx, ENEMY_ROW_Y, LANE_W, CARD_H), Color(0.12, 0.08, 0.06, 0.6))
		draw_rect(Rect2(lx, ENEMY_ROW_Y, LANE_W, CARD_H), Color(0.3, 0.2, 0.15), false, 2)
		draw_rect(Rect2(lx, PLAYER_ROW_Y, LANE_W, CARD_H), Color(0.12, 0.08, 0.06, 0.6))
		draw_rect(Rect2(lx, PLAYER_ROW_Y, LANE_W, CARD_H), Color(0.3, 0.2, 0.15), false, 2)
		if sacrifice_mode and lane in sacrifice_picks:
			draw_rect(Rect2(lx, PLAYER_ROW_Y, LANE_W, CARD_H), Color(0.8, 0.2, 0.1, 0.4))
		if enemy_board[lane] != null:
			draw_card(font, enemy_board[lane], Vector2(lx, ENEMY_ROW_Y), false)
		if player_board[lane] != null:
			draw_card(font, player_board[lane], Vector2(lx, PLAYER_ROW_Y), true)
	for i in range(hand.size()):
		var hx = 200 + i * (HAND_CARD_W + 12)
		var sel = (i == selected_hand)
		draw_hand_card(font, hand[i], Vector2(hx, HAND_Y), sel)
	if message_timer > 0:
		draw_string(font, Vector2(340, 200), message, HORIZONTAL_ALIGNMENT_LEFT, -1, 24, Color(0.9, 0.7, 0.4))
	draw_string(font, Vector2(40, 700), "SPACE: End Turn   ESC: Map", HORIZONTAL_ALIGNMENT_LEFT, -1, 22, Color(0.5, 0.4, 0.3))

func draw_card(font, c, pos, is_player):
	draw_texture_rect(CARD_FRAME, Rect2(pos.x, pos.y, CARD_W, CARD_H), false)
	draw_string(font, Vector2(pos.x + 10, pos.y + 30), c["name"], HORIZONTAL_ALIGNMENT_LEFT, CARD_W - 20, 18, Color(0.15, 0.1, 0.05))
	draw_string(font, Vector2(pos.x + 10, pos.y + 60), "ATK %d" % c["atk"], HORIZONTAL_ALIGNMENT_LEFT, -1, 20, Color(0.5, 0.1, 0.05))
	draw_string(font, Vector2(pos.x + 10, pos.y + 85), "HP %d" % c["hp"], HORIZONTAL_ALIGNMENT_LEFT, -1, 20, Color(0.1, 0.4, 0.1))
	var sy = pos.y + 110
	for s in c["sigils"]:
		draw_string(font, Vector2(pos.x + 10, sy), s, HORIZONTAL_ALIGNMENT_LEFT, CARD_W - 20, 14, Color(0.3, 0.2, 0.1))
		sy += 18

func draw_hand_card(font, c, pos, selected):
	var col = Color(1, 1, 1) if not selected else Color(1.2, 1.1, 0.8)
	draw_texture_rect(CARD_FRAME, Rect2(pos.x, pos.y, HAND_CARD_W, HAND_CARD_H), false, col)
	draw_string(font, Vector2(pos.x + 6, pos.y + 24), c["name"], HORIZONTAL_ALIGNMENT_LEFT, HAND_CARD_W - 12, 14, Color(0.15, 0.1, 0.05))
	draw_string(font, Vector2(pos.x + 6, pos.y + 48), "A%d H%d" % [c["atk"], c["hp"]], HORIZONTAL_ALIGNMENT_LEFT, -1, 16, Color(0.4, 0.1, 0.05))
	draw_string(font, Vector2(pos.x + 6, pos.y + 70), "Cost %d" % c["cost"], HORIZONTAL_ALIGNMENT_LEFT, -1, 14, Color(0.5, 0.2, 0.1))
	var sy = pos.y + 92
	for s in c["sigils"]:
		draw_string(font, Vector2(pos.x + 6, sy), s, HORIZONTAL_ALIGNMENT_LEFT, HAND_CARD_W - 12, 12, Color(0.3, 0.2, 0.1))
		sy += 16

func draw_result(font):
	draw_texture_rect(TABLE_BG, Rect2(0, 0, 1280, 720), false)
	var title = "VICTORY" if battle_won else "DEFEAT"
	var col = Color(0.8, 0.7, 0.3) if battle_won else Color(0.7, 0.2, 0.15)
	draw_string(font, Vector2(440, 280), title, HORIZONTAL_ALIGNMENT_LEFT, -1, 72, col)
	draw_string(font, Vector2(400, 360), "You dealt %d damage, took %d." % [enemy_damage, player_damage], HORIZONTAL_ALIGNMENT_LEFT, -1, 26, Color(0.7, 0.6, 0.5))
	var btn = Rect2(540, 520, 200, 70)
	draw_rect(btn, Color(0.15, 0.1, 0.06))
	draw_rect(btn, Color(0.6, 0.45, 0.25), false, 3)
	draw_string(font, Vector2(590, 565), "Return", HORIZONTAL_ALIGNMENT_LEFT, -1, 32, Color(0.9, 0.8, 0.6))