extends Node2D

const HERO_SVG = preload("res://assets/authored/hero.svg")
const ENEMY_SVG = preload("res://assets/authored/enemy.svg")
const SPIRE_SVG = preload("res://assets/authored/spire.svg")
const CARD_SVG = preload("res://assets/authored/card_frame.svg")
const NODE_SVG = preload("res://assets/authored/map_node.svg")

const VIEW_W = 1280.0
const VIEW_H = 720.0

const COL_BG = Color("#0b0a14")
const COL_PANEL = Color("#241a2e")
const COL_PANEL_LIGHT = Color("#3a3040")
const COL_BORDER = Color("#8a7a5a")
const COL_GOLD = Color("#ffb347")
const COL_TEXT = Color("#e8dcc8")
const COL_DIM = Color("#8a7a8a")
const COL_RED = Color("#ff4a3a")
const COL_GREEN = Color("#6ad86a")
const COL_BLUE = Color("#5aa8e8")
const COL_PURPLE = Color("#b06ae8")

enum Screen { TITLE, MAP, COMBAT, REWARD, VICTORY, DEFEAT }

var screen: int = Screen.TITLE
var font: Font
var t: float = 0.0
var rng: RandomNumberGenerator = RandomNumberGenerator.new()

# Run state
var floor_num: int = 0
var max_floor: int = 8
var player_hp: int = 60
var player_max_hp: int = 60
var deck: Array = []
var map_nodes: Array = []
var current_node: int = -1
var reachable: Array = []

# Combat state
var enemy_hp: int = 0
var enemy_max_hp: int = 0
var enemy_name: String = ""
var enemy_intent: String = ""
var enemy_intent_val: int = 0
var enemy_turn: int = 0
var player_block: int = 0
var player_energy: int = 0
var player_max_energy: int = 3
var hand: Array = []
var draw_pile: Array = []
var discard_pile: Array = []
var combat_over: bool = false
var combat_won: bool = false
var enemy_flash: float = 0.0
var player_flash: float = 0.0
var float_texts: Array = []
var reward_cards: Array = []
var hover_card: int = -1
var hover_node: int = -1
var hover_button: String = ""
var log_lines: Array = []

# Card definitions
var card_defs: Dictionary = {
	"strike": {"name": "Strike", "cost": 1, "type": "attack", "val": 6, "desc": "Deal 6 damage.", "color": COL_RED},
	"guard": {"name": "Guard", "cost": 1, "type": "block", "val": 5, "desc": "Gain 5 block.", "color": COL_BLUE},
	"heavy": {"name": "Heavy Blow", "cost": 2, "type": "attack", "val": 14, "desc": "Deal 14 damage.", "color": COL_RED},
	"poison": {"name": "Venom", "cost": 1, "type": "poison", "val": 4, "desc": "Apply 4 poison.", "color": COL_GREEN},
	"burn": {"name": "Ember", "cost": 1, "type": "burn", "val": 3, "desc": "Apply 3 burn.", "color": COL_GOLD},
	"draw": {"name": "Insight", "cost": 0, "type": "draw", "val": 2, "desc": "Draw 2 cards.", "color": COL_PURPLE},
	"bash": {"name": "Bash", "cost": 2, "type": "attack", "val": 8, "desc": "Deal 8, apply 2 weak.", "color": COL_RED},
	"fortify": {"name": "Fortify", "cost": 2, "type": "block", "val": 12, "desc": "Gain 12 block.", "color": COL_BLUE},
	"drain": {"name": "Drain", "cost": 2, "type": "attack", "val": 7, "desc": "Deal 7, heal 3.", "color": COL_PURPLE},
	"frenzy": {"name": "Frenzy", "cost": 1, "type": "attack", "val": 4, "desc": "Deal 4 twice.", "color": COL_RED},
}

var enemy_defs: Array = [
	{"name": "Cinder Wraith", "hp": 32, "moves": ["attack", "attack", "block"]},
	{"name": "Ash Hound", "hp": 38, "moves": ["attack", "buff", "attack"]},
	{"name": "Hollow Knight", "hp": 46, "moves": ["attack", "block", "attack", "heavy"]},
	{"name": "Ember Witch", "hp": 42, "moves": ["poison", "attack", "block"]},
	{"name": "Spire Sentinel", "hp": 55, "moves": ["attack", "heavy", "block", "attack"]},
	{"name": "Ashen Lord", "hp": 90, "moves": ["attack", "heavy", "block", "attack", "buff"]},
]

var enemy_poison: int = 0
var enemy_burn: int = 0
var enemy_weak: int = 0
var enemy_strength: int = 0

func _ready() -> void:
	font = ThemeDB.fallback_font
	rng.seed = 12345
	var args = OS.get_cmdline_user_args()
	var scenario = ""
	for i in range(args.size()):
		if args[i] == "--scenario" and i + 1 < args.size():
			scenario = args[i + 1]
	if scenario != "":
		_setup_scenario(scenario)
	else:
		screen = Screen.TITLE

func _setup_scenario(s: String) -> void:
	match s:
		"combat":
			_start_run()
			_enter_combat(0)
		"map":
			_start_run()
			screen = Screen.MAP
		"reward":
			_start_run()
			_enter_combat(0)
			enemy_hp = 1
			_win_combat()
		"boss":
			_start_run()
			floor_num = max_floor - 1
			_enter_combat(5)
		"victory":
			_start_run()
			screen = Screen.VICTORY
		"defeat":
			_start_run()
			player_hp = 0
			screen = Screen.DEFEAT
		_:
			screen = Screen.TITLE

func _start_run() -> void:
	floor_num = 0
	player_hp = 60
	player_max_hp = 60
	deck = ["strike", "strike", "strike", "strike", "guard", "guard", "guard", "heavy", "poison", "draw"]
	_generate_map()
	screen = Screen.MAP

func _generate_map() -> void:
	map_nodes = []
	reachable = []
	var rows = max_floor
	for r in range(rows):
		var count = 2 if r < rows - 1 else 1
		if r == 0:
			count = 2
		var row_nodes = []
		for c in range(count):
			var node = {
				"row": r,
				"col": c,
				"type": "combat",
				"x": 0.0,
				"y": 0.0,
				"visited": false,
				"connections": [],
			}
			if r == rows - 1:
				node["type"] = "boss"
			elif r > 0 and rng.randf() < 0.25:
				node["type"] = "rest"
			row_nodes.append(node)
		map_nodes.append(row_nodes)
	# connect rows
	for r in range(rows - 1):
		var cur = map_nodes[r]
		var nxt = map_nodes[r + 1]
		for c in range(cur.size()):
			var targets = []
			if nxt.size() == 1:
				targets = [0]
			else:
				targets = [c % nxt.size()]
				if rng.randf() < 0.5:
					targets.append((c + 1) % nxt.size())
			cur[c]["connections"] = targets
	# layout positions
	for r in range(rows):
		var row_nodes = map_nodes[r]
		var count = row_nodes.size()
		for c in range(count):
			var x = VIEW_W * 0.5 + (c - (count - 1) * 0.5) * 220.0
			var y = VIEW_H - 100.0 - r * 75.0
			row_nodes[c]["x"] = x
			row_nodes[c]["y"] = y
	reachable = [0, 1] if map_nodes[0].size() > 1 else [0]

func _enter_combat(enemy_idx: int) -> void:
	screen = Screen.COMBAT
	combat_over = false
	combat_won = false
	player_block = 0
	player_energy = player_max_energy
	enemy_poison = 0
	enemy_burn = 0
	enemy_weak = 0
	enemy_strength = 0
	enemy_turn = 0
	hand = []
	draw_pile = deck.duplicate()
	discard_pile = []
	_shuffle(draw_pile)
	var ed = enemy_defs[enemy_idx]
	enemy_name = ed["name"]
	enemy_max_hp = ed["hp"]
	enemy_hp = enemy_max_hp
	enemy_intent = ""
	_set_enemy_intent()
	_draw_hand(5)
	log_lines = ["A " + enemy_name + " blocks your path!"]

func _shuffle(arr: Array) -> void:
	for i in range(arr.size() - 1, 0, -1):
		var j = rng.randi_range(0, i)
		var tmp = arr[i]
		arr[i] = arr[j]
		arr[j] = tmp

func _draw_hand(n: int) -> void:
	for i in range(n):
		if draw_pile.is_empty():
			if discard_pile.is_empty():
				break
			draw_pile = discard_pile.duplicate()
			discard_pile = []
			_shuffle(draw_pile)
		if not draw_pile.is_empty():
			hand.append(draw_pile.pop_back())

func _set_enemy_intent() -> void:
	var ed = enemy_defs[_current_enemy_idx()]
	var moves = ed["moves"]
	var mv = moves[enemy_turn % moves.size()]
	match mv:
		"attack":
			enemy_intent = "attack"
			enemy_intent_val = 8 + enemy_strength
		"heavy":
			enemy_intent = "heavy"
			enemy_intent_val = 16 + enemy_strength
		"block":
			enemy_intent = "block"
			enemy_intent_val = 8
		"buff":
			enemy_intent = "buff"
			enemy_intent_val = 3
		"poison":
			enemy_intent = "poison"
			enemy_intent_val = 4
		_:
			enemy_intent = "attack"
			enemy_intent_val = 8

func _current_enemy_idx() -> int:
	if floor_num >= max_floor - 1:
		return 5
	return floor_num % 5

func _play_card(idx: int) -> void:
	if idx < 0 or idx >= hand.size():
		return
	var cid = hand[idx]
	var cd = card_defs[cid]
	if player_energy < cd["cost"]:
		return
	player_energy -= cd["cost"]
	hand.remove_at(idx)
	discard_pile.append(cid)
	match cd["type"]:
		"attack":
			_damage_enemy(cd["val"])
			if cid == "bash":
				enemy_weak += 2
			if cid == "drain":
				player_hp = min(player_max_hp, player_hp + 3)
			if cid == "frenzy":
				_damage_enemy(cd["val"])
		"block":
			player_block += cd["val"]
		"poison":
			enemy_poison += cd["val"]
		"burn":
			enemy_burn += cd["val"]
		"draw":
			_draw_hand(cd["val"])
	_check_combat_end()

func _damage_enemy(amount: int) -> void:
	var dmg = amount
	if enemy_weak > 0:
		dmg = int(dmg * 0.75)
	enemy_hp -= dmg
	enemy_flash = 0.3
	_add_float("-" + str(dmg), Vector2(900, 280), COL_RED)

func _add_float(txt: String, pos: Vector2, col: Color) -> void:
	float_texts.append({"text": txt, "pos": pos, "col": col, "life": 1.0})

func _check_combat_end() -> void:
	if enemy_hp <= 0:
		_win_combat()
	elif player_hp <= 0:
		_lose_combat()

func _win_combat() -> void:
	combat_over = true
	combat_won = true
	floor_num += 1
	if floor_num >= max_floor:
		screen = Screen.VICTORY
		return
	_generate_rewards()
	screen = Screen.REWARD

func _lose_combat() -> void:
	combat_over = true
	combat_won = false
	screen = Screen.DEFEAT

func _generate_rewards() -> void:
	reward_cards = []
	var pool = ["strike", "guard", "heavy", "poison", "burn", "draw", "bash", "fortify", "drain", "frenzy"]
	for i in range(3):
		reward_cards.append(pool[rng.randi_range(0, pool.size() - 1)])

func _end_turn() -> void:
	if combat_over:
		return
	# enemy turn
	if enemy_poison > 0:
		enemy_hp -= enemy_poison
		_add_float("-" + str(enemy_poison), Vector2(900, 280), COL_GREEN)
		enemy_poison -= 1
	if enemy_burn > 0:
		enemy_hp -= enemy_burn
		_add_float("-" + str(enemy_burn), Vector2(900, 280), COL_GOLD)
		enemy_burn -= 1
	if enemy_hp <= 0:
		_win_combat()
		return
	match enemy_intent:
		"attack", "heavy":
			var dmg = enemy_intent_val
			if enemy_weak > 0:
				dmg = int(dmg * 0.75)
			var blocked = min(player_block, dmg)
			player_block -= blocked
			var actual = dmg - blocked
			player_hp -= actual
			player_flash = 0.3
			_add_float("-" + str(actual), Vector2(380, 280), COL_RED)
		"block":
			pass
		"buff":
			enemy_strength += enemy_intent_val
		"poison":
			player_hp -= enemy_intent_val
			_add_float("-" + str(enemy_intent_val), Vector2(380, 280), COL_GREEN)
	if enemy_weak > 0:
		enemy_weak -= 1
	enemy_turn += 1
	_set_enemy_intent()
	player_block = 0
	player_energy = player_max_energy
	discard_pile.append_array(hand)
	hand = []
	_draw_hand(5)
	_check_combat_end()

func _select_node(idx: int) -> void:
	if not reachable.has(idx):
		return
	current_node = idx
	var node = map_nodes[floor_num][idx]
	node["visited"] = true
	if node["type"] == "rest":
		player_hp = min(player_max_hp, player_hp + 15)
		floor_num += 1
		if floor_num >= max_floor:
			screen = Screen.VICTORY
			return
		reachable = []
		for c in range(map_nodes[floor_num].size()):
			reachable.append(c)
		screen = Screen.MAP
	else:
		_enter_combat(_current_enemy_idx())

func _input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and not event.echo:
		var kc = event.keycode
		if kc == KEY_ESCAPE:
			if screen == Screen.TITLE:
				pass
			else:
				screen = Screen.TITLE
		elif kc == KEY_ENTER or kc == KEY_SPACE:
			if screen == Screen.TITLE:
				_start_run()
			elif screen == Screen.COMBAT and not combat_over:
				_end_turn()
		elif kc >= KEY_1 and kc <= KEY_9:
			var n = kc - KEY_1
			if screen == Screen.COMBAT:
				_play_card(n)
			elif screen == Screen.REWARD and n < reward_cards.size():
				deck.append(reward_cards[n])
				_after_reward()
			elif screen == Screen.MAP and n < reachable.size():
				_select_node(reachable[n])
		elif kc == KEY_E:
			if screen == Screen.COMBAT and not combat_over:
				_end_turn()
	elif event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
		_handle_click(event.position)
	elif event is InputEventMouseMotion:
		_handle_hover(event.position)

func _handle_hover(pos: Vector2) -> void:
	hover_card = -1
	hover_node = -1
	hover_button = ""
	if screen == Screen.COMBAT:
		for i in range(hand.size()):
			var r = _card_rect(i, hand.size())
			if r.has_point(pos):
				hover_card = i
	elif screen == Screen.MAP:
		for i in range(reachable.size()):
			var idx = reachable[i]
			var node = map_nodes[floor_num][idx]
			var r = Rect2(node["x"] - 50, node["y"] - 50, 100, 100)
			if r.has_point(pos):
				hover_node = idx
	elif screen == Screen.REWARD:
		for i in range(reward_cards.size()):
			var r = Rect2(340 + i * 220, 260, 160, 220)
			if r.has_point(pos):
				hover_card = i

func _handle_click(pos: Vector2) -> void:
	if screen == Screen.TITLE:
		if Rect2(490, 480, 300, 70).has_point(pos):
			_start_run()
	elif screen == Screen.MAP:
		for i in range(reachable.size()):
			var idx = reachable[i]
			var node = map_nodes[floor_num][idx]
			var r = Rect2(node["x"] - 50, node["y"] - 50, 100, 100)
			if r.has_point(pos):
				_select_node(idx)
				return
	elif screen == Screen.COMBAT:
		if combat_over:
			return
		for i in range(hand.size()):
			var r = _card_rect(i, hand.size())
			if r.has_point(pos):
				_play_card(i)
				return
		if Rect2(1080, 600, 180, 60).has_point(pos):
			_end_turn()
	elif screen == Screen.REWARD:
		for i in range(reward_cards.size()):
			var r = Rect2(340 + i * 220, 260, 160, 220)
			if r.has_point(pos):
				deck.append(reward_cards[i])
				_after_reward()
				return
		if Rect2(540, 560, 200, 60).has_point(pos):
			_after_reward()
	elif screen == Screen.VICTORY or screen == Screen.DEFEAT:
		if Rect2(490, 520, 300, 70).has_point(pos):
			screen = Screen.TITLE

func _after_reward() -> void:
	reachable = []
	for c in range(map_nodes[floor_num].size()):
		reachable.append(c)
	screen = Screen.MAP

func _card_rect(i: int, total: int) -> Rect2:
	var cw = 150.0
	var ch = 210.0
	var spacing = 165.0
	var start_x = VIEW_W * 0.5 - (total - 1) * spacing * 0.5 - cw * 0.5
	var x = start_x + i * spacing
	var y = 500.0
	if hover_card == i:
		y -= 30
	return Rect2(x, y, cw, ch)

func _process(delta: float) -> void:
	t += delta
	enemy_flash = max(0.0, enemy_flash - delta)
	player_flash = max(0.0, player_flash - delta)
	for ft in float_texts:
		ft["life"] -= delta
		ft["pos"].y -= 40 * delta
	float_texts = float_texts.filter(func(f): return f["life"] > 0)
	queue_redraw()

func _draw() -> void:
	match screen:
		Screen.TITLE:
			_draw_title()
		Screen.MAP:
			_draw_map()
		Screen.COMBAT:
			_draw_combat()
		Screen.REWARD:
			_draw_reward()
		Screen.VICTORY:
			_draw_result(true)
		Screen.DEFEAT:
			_draw_result(false)

func _draw_panel(r: Rect2, col: Color = COL_PANEL) -> void:
	draw_rect(r, col)
	draw_rect(r, COL_BORDER, false, 3.0)

func _draw_title() -> void:
	draw_texture_rect(SPIRE_SVG, Rect2(0, 0, VIEW_W, VIEW_H), false)
	draw_rect(Rect2(0, 0, VIEW_W, VIEW_H), Color(0, 0, 0, 0.3))
	var title = "ASHEN SPIRE"
	var tw = font.get_string_size(title, HORIZONTAL_ALIGNMENT_LEFT, -1, 72).x
	draw_string(font, Vector2(VIEW_W * 0.5 - tw * 0.5 + 3, 203), title, HORIZONTAL_ALIGNMENT_LEFT, -1, 72, Color(0, 0, 0, 0.7))
	draw_string(font, Vector2(VIEW_W * 0.5 - tw * 0.5, 200), title, HORIZONTAL_ALIGNMENT_LEFT, -1, 72, COL_GOLD)
	var sub = "Climb the cursed tower. Survive the ascent."
	var sw = font.get_string_size(sub, HORIZONTAL_ALIGNMENT_LEFT, -1, 26).x
	draw_string(font, Vector2(VIEW_W * 0.5 - sw * 0.5, 250), sub, HORIZONTAL_ALIGNMENT_LEFT, -1, 26, COL_TEXT)
	var btn = Rect2(490, 480, 300, 70)
	var active = Rect2(490, 480, 300, 70).has_point(get_local_mouse_position())
	_draw_panel(btn, COL_PANEL_LIGHT if active else COL_PANEL)
	var bt = "BEGIN ASCENT"
	var bw = font.get_string_size(bt, HORIZONTAL_ALIGNMENT_LEFT, -1, 30).x
	draw_string(font, Vector2(btn.position.x + btn.size.x * 0.5 - bw * 0.5, btn.position.y + 46), bt, HORIZONTAL_ALIGNMENT_LEFT, -1, 30, COL_GOLD)
	draw_texture_rect(HERO_SVG, Rect2(200, 380, 160, 208), false)
	draw_texture_rect(ENEMY_SVG, Rect2(920, 380, 176, 208), false)
	var hint = "Press ENTER or click to start"
	var hw = font.get_string_size(hint, HORIZONTAL_ALIGNMENT_LEFT, -1, 22).x
	draw_string(font, Vector2(VIEW_W * 0.5 - hw * 0.5, 600), hint, HORIZONTAL_ALIGNMENT_LEFT, -1, 22, COL_DIM)

func _draw_map() -> void:
	draw_rect(Rect2(0, 0, VIEW_W, VIEW_H), COL_BG)
	# background texture
	for i in range(20):
		var x = (i * 137) % 1280
		var y = (i * 89) % 720
		draw_circle(Vector2(x, y), 2, Color(1, 1, 1, 0.05))
	# draw connections
	for r in range(map_nodes.size()):
		for c in range(map_nodes[r].size()):
			var node = map_nodes[r][c]
			for tgt in node["connections"]:
				if r + 1 < map_nodes.size() and tgt < map_nodes[r + 1].size():
					var n2 = map_nodes[r + 1][tgt]
					draw_line(Vector2(node["x"], node["y"]), Vector2(n2["x"], n2["y"]), Color(0.5, 0.45, 0.35, 0.4), 3.0)
	# draw nodes
	for r in range(map_nodes.size()):
		for c in range(map_nodes[r].size()):
			var node = map_nodes[r][c]
			var is_reach = (r == floor_num and reachable.has(c))
			var is_visited = node["visited"]
			var col = COL_DIM
			if is_visited:
				col = Color(0.3, 0.3, 0.3)
			elif is_reach:
				col = COL_GOLD
			var sz = 50.0 if is_reach else 40.0
			draw_texture_rect(NODE_SVG, Rect2(node["x"] - sz, node["y"] - sz, sz * 2, sz * 2), false, col)
			if node["type"] == "boss":
				draw_circle(Vector2(node["x"], node["y"]), 12, COL_RED)
			elif node["type"] == "rest":
				draw_circle(Vector2(node["x"], node["y"]), 10, COL_GREEN)
			if is_reach:
				draw_arc(Vector2(node["x"], node["y"]), sz + 8, 0, TAU, 32, COL_GOLD, 3.0)
	# HUD
	_draw_panel(Rect2(20, 20, 400, 80))
	draw_string(font, Vector2(40, 55), "Floor " + str(floor_num + 1) + " / " + str(max_floor), HORIZONTAL_ALIGNMENT_LEFT, -1, 26, COL_TEXT)
	draw_string(font, Vector2(40, 85), "HP: " + str(player_hp) + "/" + str(player_max_hp), HORIZONTAL_ALIGNMENT_LEFT, -1, 22, COL_RED)
	draw_string(font, Vector2(240, 85), "Deck: " + str(deck.size()), HORIZONTAL_ALIGNMENT_LEFT, -1, 22, COL_BLUE)
	# title
	var title = "THE ASCENT"
	var tw = font.get_string_size(title, HORIZONTAL_ALIGNMENT_LEFT, -1, 36).x
	draw_string(font, Vector2(VIEW_W * 0.5 - tw * 0.5, 60), title, HORIZONTAL_ALIGNMENT_LEFT, -1, 36, COL_GOLD)
	# hint
	var hint = "Click a glowing node to advance"
	var hw = font.get_string_size(hint, HORIZONTAL_ALIGNMENT_LEFT, -1, 22).x
	draw_string(font, Vector2(VIEW_W * 0.5 - hw * 0.5, VIEW_H - 30), hint, HORIZONTAL_ALIGNMENT_LEFT, -1, 22, COL_DIM)

func _draw_combat() -> void:
	draw_rect(Rect2(0, 0, VIEW_W, VIEW_H), COL_BG)
	# floor
	draw_rect(Rect2(0, 420, VIEW_W, 300), Color(0.08, 0.06, 0.1))
	draw_line(Vector2(0, 420), Vector2(VIEW_W, 420), COL_BORDER, 3.0)
	# hero
	var hero_col = Color(1, 1, 1) if player_flash <= 0 else Color(1, 0.4, 0.4)
	draw_texture_rect(HERO_SVG, Rect2(280, 200, 160, 208), false, hero_col)
	# enemy
	var enemy_col = Color(1, 1, 1) if enemy_flash <= 0 else Color(1, 0.4, 0.4)
	draw_texture_rect(ENEMY_SVG, Rect2(840, 180, 176, 208), false, enemy_col)
	# HP bars
	_draw_hp_bar(Rect2(280, 160, 160, 24), player_hp, player_max_hp, COL_GREEN)
	_draw_hp_bar(Rect2(840, 140, 176, 24), enemy_hp, enemy_max_hp, COL_RED)
	# names
	draw_string(font, Vector2(280, 150), "You", HORIZONTAL_ALIGNMENT_LEFT, -1, 22, COL_TEXT)
	draw_string(font, Vector2(840, 130), enemy_name, HORIZONTAL_ALIGNMENT_LEFT, -1, 22, COL_TEXT)
	# block
	if player_block > 0:
		draw_circle(Vector2(300, 220), 22, COL_BLUE)
		var bt = str(player_block)
		var bw = font.get_string_size(bt, HORIZONTAL_ALIGNMENT_LEFT, -1, 22).x
		draw_string(font, Vector2(300 - bw * 0.5, 228), bt, HORIZONTAL_ALIGNMENT_LEFT, -1, 22, Color.WHITE)
	# enemy status
	var sy = 200
	if enemy_poison > 0:
		draw_string(font, Vector2(1030, sy), "Poison " + str(enemy_poison), HORIZONTAL_ALIGNMENT_LEFT, -1, 20, COL_GREEN)
		sy += 26
	if enemy_burn > 0:
		draw_string(font, Vector2(1030, sy), "Burn " + str(enemy_burn), HORIZONTAL_ALIGNMENT_LEFT, -1, 20, COL_GOLD)
		sy += 26
	if enemy_weak > 0:
		draw_string(font, Vector2(1030, sy), "Weak " + str(enemy_weak), HORIZONTAL_ALIGNMENT_LEFT, -1, 20, COL_PURPLE)
		sy += 26
	if enemy_strength > 0:
		draw_string(font, Vector2(1030, sy), "Str +" + str(enemy_strength), HORIZONTAL_ALIGNMENT_LEFT, -1, 20, COL_RED)
	# intent
	var intent_text = ""
	var intent_col = COL_TEXT
	match enemy_intent:
		"attack":
			intent_text = "ATTACK " + str(enemy_intent_val)
			intent_col = COL_RED
		"heavy":
			intent_text = "HEAVY " + str(enemy_intent_val)
			intent_col = COL_RED
		"block":
			intent_text = "DEFEND"
			intent_col = COL_BLUE
		"buff":
			intent_text = "EMPOWER"
			intent_col = COL_PURPLE
		"poison":
			intent_text = "VENOM " + str(enemy_intent_val)
			intent_col = COL_GREEN
	_draw_panel(Rect2(820, 60, 220, 50))
	var iw = font.get_string_size(intent_text, HORIZONTAL_ALIGNMENT_LEFT, -1, 24).x
	draw_string(font, Vector2(820 + 110 - iw * 0.5, 94), intent_text, HORIZONTAL_ALIGNMENT_LEFT, -1, 24, intent_col)
	# energy
	_draw_panel(Rect2(20, 20, 200, 60))
	draw_string(font, Vector2(40, 58), "Energy: " + str(player_energy) + "/" + str(player_max_energy), HORIZONTAL_ALIGNMENT_LEFT, -1, 24, COL_GOLD)
	# draw/discard
	draw_string(font, Vector2(20, 110), "Draw: " + str(draw_pile.size()), HORIZONTAL_ALIGNMENT_LEFT, -1, 20, COL_DIM)
	draw_string(font, Vector2(20, 135), "Discard: " + str(discard_pile.size()), HORIZONTAL_ALIGNMENT_LEFT, -1, 20, COL_DIM)
	# end turn button
	var etb = Rect2(1080, 600, 180, 60)
	var et_active = etb.has_point(get_local_mouse_position())
	_draw_panel(etb, COL_PANEL_LIGHT if et_active else COL_PANEL)
	var ett = "END TURN"
	var etw = font.get_string_size(ett, HORIZONTAL_ALIGNMENT_LEFT, -1, 24).x
	draw_string(font, Vector2(etb.position.x + 90 - etw * 0.5, etb.position.y + 40), ett, HORIZONTAL_ALIGNMENT_LEFT, -1, 24, COL_GOLD)
	# hand
	for i in range(hand.size()):
		_draw_card(i, hand[i], _card_rect(i, hand.size()), hover_card == i)
	# float texts
	for ft in float_texts:
		draw_string(font, ft["pos"], ft["text"], HORIZONTAL_ALIGNMENT_LEFT, -1, 28, ft["col"])
	# log
	if log_lines.size() > 0:
		draw_string(font, Vector2(20, VIEW_H - 20), log_lines[log_lines.size() - 1], HORIZONTAL_ALIGNMENT_LEFT, -1, 20, COL_DIM)

func _draw_hp_bar(r: Rect2, hp: int, maxhp: int, col: Color) -> void:
	draw_rect(r, Color(0.1, 0.1, 0.1))
	var ratio = clamp(float(hp) / float(maxhp), 0.0, 1.0)
	draw_rect(Rect2(r.position.x, r.position.y, r.size.x * ratio, r.size.y), col)
	draw_rect(r, COL_BORDER, false, 2.0)
	var txt = str(hp) + "/" + str(maxhp)
	var tw = font.get_string_size(txt, HORIZONTAL_ALIGNMENT_LEFT, -1, 18).x
	draw_string(font, Vector2(r.position.x + r.size.x * 0.5 - tw * 0.5, r.position.y + 18), txt, HORIZONTAL_ALIGNMENT_LEFT, -1, 18, Color.WHITE)

func _draw_card(i: int, cid: String, r: Rect2, hovered: bool) -> void:
	var cd = card_defs[cid]
	draw_texture_rect(CARD_SVG, r, false)
	# cost
	draw_circle(Vector2(r.position.x + 30, r.position.y + 34), 16, COL_GOLD)
	var ct = str(cd["cost"])
	var cw = font.get_string_size(ct, HORIZONTAL_ALIGNMENT_LEFT, -1, 22).x
	draw_string(font, Vector2(r.position.x + 30 - cw * 0.5, r.position.y + 42), ct, HORIZONTAL_ALIGNMENT_LEFT, -1, 22, Color.BLACK)
	# name
	var nm = cd["name"]
	var nw = font.get_string_size(nm, HORIZONTAL_ALIGNMENT_LEFT, -1, 18).x
	draw_string(font, Vector2(r.position.x + r.size.x * 0.5 - nw * 0.5, r.position.y + 38), nm, HORIZONTAL_ALIGNMENT_LEFT, -1, 18, COL_TEXT)
	# icon
	draw_circle(Vector2(r.position.x + r.size.x * 0.5, r.position.y + 110), 24, cd["color"])
	# desc
	var desc = cd["desc"]
	draw_multiline_string(font, Vector2(r.position.x + 12, r.position.y + 160), desc, HORIZONTAL_ALIGNMENT_LEFT, r.size.x - 24, 16, 3, COL_TEXT)
	if hovered:
		draw_rect(r, COL_GOLD, false, 3.0)

func _draw_reward() -> void:
	draw_rect(Rect2(0, 0, VIEW_W, VIEW_H), COL_BG)
	var title = "VICTORY! Choose a card."
	var tw = font.get_string_size(title, HORIZONTAL_ALIGNMENT_LEFT, -1, 40).x
	draw_string(font, Vector2(VIEW_W * 0.5 - tw * 0.5, 120), title, HORIZONTAL_ALIGNMENT_LEFT, -1, 40, COL_GOLD)
	for i in range(reward_cards.size()):
		var r = Rect2(340 + i * 220, 260, 160, 220)
		_draw_card(i, reward_cards[i], r, hover_card == i)
		var num = str(i + 1)
		draw_circle(Vector2(r.position.x + 80, r.position.y + 250), 18, COL_PANEL_LIGHT)
		var nw = font.get_string_size(num, HORIZONTAL_ALIGNMENT_LEFT, -1, 22).x
		draw_string(font, Vector2(r.position.x + 80 - nw * 0.5, r.position.y + 258), num, HORIZONTAL_ALIGNMENT_LEFT, -1, 22, COL_GOLD)
	var skip = Rect2(540, 560, 200, 60)
	var sk_active = skip.has_point(get_local_mouse_position())
	_draw_panel(skip, COL_PANEL_LIGHT if sk_active else COL_PANEL)
	var st = "SKIP"
	var sw = font.get_string_size(st, HORIZONTAL_ALIGNMENT_LEFT, -1, 26).x
	draw_string(font, Vector2(skip.position.x + 100 - sw * 0.5, skip.position.y + 40), st, HORIZONTAL_ALIGNMENT_LEFT, -1, 26, COL_DIM)
	draw_string(font, Vector2(40, 40), "HP: " + str(player_hp) + "/" + str(player_max_hp), HORIZONTAL_ALIGNMENT_LEFT, -1, 24, COL_RED)
	draw_string(font, Vector2(40, 75), "Deck: " + str(deck.size()), HORIZONTAL_ALIGNMENT_LEFT, -1, 24, COL_BLUE)

func _draw_result(win: bool) -> void:
	draw_texture_rect(SPIRE_SVG, Rect2(0, 0, VIEW_W, VIEW_H), false)
	draw_rect(Rect2(0, 0, VIEW_W, VIEW_H), Color(0, 0, 0, 0.6))
	var title = "THE SPIRE FALLS" if win else "YOU HAVE FALLEN"
	var col = COL_GOLD if win else COL_RED
	var tw = font.get_string_size(title, HORIZONTAL_ALIGNMENT_LEFT, -1, 64).x
	draw_string(font, Vector2(VIEW_W * 0.5 - tw * 0.5 + 3, 253), title, HORIZONTAL_ALIGNMENT_LEFT, -1, 64, Color(0, 0, 0, 0.7))
	draw_string(font, Vector2(VIEW_W * 0.5 - tw * 0.5, 250), title, HORIZONTAL_ALIGNMENT_LEFT, -1, 64, col)
	var sub = ""
	if win:
		sub = "You conquered all " + str(max_floor) + " floors. The tower is silent."
	else:
		sub = "You reached floor " + str(floor_num + 1) + " of " + str(max_floor) + "."
	var sw = font.get_string_size(sub, HORIZONTAL_ALIGNMENT_LEFT, -1, 28).x
	draw_string(font, Vector2(VIEW_W * 0.5 - sw * 0.5, 320), sub, HORIZONTAL_ALIGNMENT_LEFT, -1, 28, COL_TEXT)
	var btn = Rect2(490, 520, 300, 70)
	var active = btn.has_point(get_local_mouse_position())
	_draw_panel(btn, COL_PANEL_LIGHT if active else COL_PANEL)
	var bt = "RETURN TO TITLE"
	var bw = font.get_string_size(bt, HORIZONTAL_ALIGNMENT_LEFT, -1, 28).x
	draw_string(font, Vector2(btn.position.x + 150 - bw * 0.5, btn.position.y + 44), bt, HORIZONTAL_ALIGNMENT_LEFT, -1, 28, COL_GOLD)
	draw_texture_rect(HERO_SVG, Rect2(200, 380, 160, 208), false)
	if not win:
		draw_texture_rect(ENEMY_SVG, Rect2(920, 380, 176, 208), false)
