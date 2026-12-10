extends Node2D

const RenderKit = preload("res://RenderKit.gd")
const HERO_TEX = preload("res://assets/authored/hero.svg")
const GOBLIN_TEX = preload("res://assets/authored/goblin.svg")
const DIE_TEX = preload("res://assets/authored/die.svg")
const DUNGEON_TEX = preload("res://assets/authored/dungeon.svg")

const VIEW_W = 1280.0
const VIEW_H = 720.0

# Palette
const C_BG = Color("#1a1024")
const C_PANEL = Color("#2a1830")
const C_PANEL_LIGHT = Color("#3a2444")
const C_GOLD = Color("#ffcf6a")
const C_GOLD_DARK = Color("#b8862a")
const C_TEXT = Color("#f4e8d0")
const C_TEXT_DIM = Color("#b8a890")
const C_RED = Color("#e8503a")
const C_GREEN = Color("#6fcf6a")
const C_BLUE = Color("#6aa8e8")
const C_PURPLE = Color("#b06ae8")
const C_ORANGE = Color("#ff9a4a")
const C_SKULL = Color("#d8d0e8")

# Face types
const FACE_SWORD = 0
const FACE_SHIELD = 1
const FACE_HEART = 2
const FACE_SKULL = 3
const FACE_BLANK = 4
const FACE_FIRE = 5
const FACE_ICE = 6
const FACE_GOLD = 7

const FACE_NAMES = ["Sword", "Shield", "Heart", "Skull", "Blank", "Fire", "Frost", "Gold"]
const FACE_COLORS = [Color("#e8e0d0"), Color("#6aa8e8"), Color("#e8503a"), Color("#b06ae8"), Color("#5a4a5a"), Color("#ff9a4a"), Color("#8ae8e8"), Color("#ffcf6a")]

# Game states
const ST_TITLE = 0
const ST_COMBAT = 1
const ST_LOOT = 2
const ST_MAP = 3
const ST_SHOP = 4
const ST_REST = 5
const ST_RESULT = 6
const ST_HELP = 7

var state = ST_TITLE
var t = 0.0
var rng = RandomNumberGenerator.new()
var scenario = ""

# Player
var player_hp = 30
var player_max_hp = 30
var player_block = 0
var player_dice = []
var player_kept = []
var player_rerolls = 2
var player_rolling = false
var roll_timer = 0.0
var roll_duration = 0.55

# Enemy
var enemy_hp = 20
var enemy_max_hp = 20
var enemy_block = 0
var enemy_dice = []
var enemy_kept = []
var enemy_rerolls = 2
var enemy_rolling = false
var enemy_roll_timer = 0.0
var enemy_name = "Goblin"
var enemy_tier = 0

# Combat flow
var phase = "player_roll"  # player_roll, player_select, player_resolve, enemy_roll, enemy_resolve, victory, defeat
var phase_timer = 0.0
var log_lines = []
var turn_num = 1
var best_roll = 0
var floor_num = 1
var total_damage_dealt = 0
var equipment = []
var gold = 0
var pending_loot = []
var loot_choices = []
var map_nodes = []
var map_row = 0
var map_col = 1
var map_path = []
var shop_items = []
var rest_heal = 0
var flash_timer = 0.0
var flash_color = Color.WHITE
var shake_timer = 0.0
var floaters = []
var hover_die = -1
var hover_button = ""
var buttons = []
var title_t = 0.0
var result_win = false
var result_floor = 1
var result_best = 0
var result_equip = []
var enemy_attack_anim = 0.0
var player_attack_anim = 0.0
var enemy_hit_flash = 0.0
var player_hit_flash = 0.0
var skull_charge = 0
var enemy_skull_charge = 0

func _ready():
	rng.randomize()
	var args = OS.get_cmdline_user_args()
	for i in range(args.size()):
		if args[i] == "--scenario" and i + 1 < args.size():
			scenario = args[i + 1]
	_setup_scenario(scenario)

func _setup_scenario(sc):
	if sc == "":
		state = ST_TITLE
		return
	rng.seed = 12345
	if sc == "title_flow":
		state = ST_TITLE
	elif sc == "combat":
		_start_run()
		_start_combat(0)
	elif sc == "loot":
		_start_run()
		floor_num = 2
		player_hp = 24
		equipment = ["Flame Edge"]
		_show_loot()
	elif sc == "map":
		_start_run()
		floor_num = 2
		_show_map()
	elif sc == "shop":
		_start_run()
		floor_num = 3
		gold = 40
		_show_shop()
	elif sc == "boss":
		_start_run()
		floor_num = 5
		player_hp = 22
		player_max_hp = 30
		equipment = ["Flame Edge", "Frost Guard"]
		_start_combat(2)
	elif sc == "result":
		_start_run()
		floor_num = 4
		best_roll = 18
		equipment = ["Flame Edge", "Frost Guard", "Lucky Coin"]
		_show_result(false)
	else:
		state = ST_TITLE

func _start_run():
	player_hp = 30
	player_max_hp = 30
	player_block = 0
	player_dice = []
	for i in range(5):
		player_dice.append(_make_standard_die())
	player_kept = [false, false, false, false, false]
	player_rerolls = 2
	enemy_hp = 20
	enemy_max_hp = 20
	enemy_block = 0
	enemy_dice = []
	enemy_kept = [false, false, false, false, false]
	enemy_rerolls = 2
	equipment = []
	gold = 0
	floor_num = 1
	best_roll = 0
	total_damage_dealt = 0
	log_lines = []
	turn_num = 1
	skull_charge = 0
	enemy_skull_charge = 0
	_build_map()

func _make_standard_die():
	return [FACE_SWORD, FACE_SWORD, FACE_SHIELD, FACE_HEART, FACE_SKULL, FACE_BLANK]

func _build_map():
	map_nodes = []
	map_row = 0
	map_col = 1
	for r in range(5):
		var row = []
		var count = 3 if r < 4 else 1
		for c in range(count):
			var kind = "combat"
			if r == 4:
				kind = "boss"
			elif r == 3:
				kind = "rest"
			elif r == 2 and c == 1:
				kind = "shop"
			elif r == 1 and c == 0:
				kind = "elite"
			elif r == 1 and c == 2:
				kind = "elite"
			row.append({"kind": kind, "done": false})
		map_nodes.append(row)

func _start_combat(tier):
	state = ST_COMBAT
	enemy_tier = tier
	enemy_block = 0
	enemy_skull_charge = 0
	skull_charge = 0
	player_block = 0
	turn_num = 1
	log_lines = []
	if tier == 0:
		enemy_name = "Goblin"
		enemy_hp = 20
		enemy_max_hp = 20
		enemy_dice = []
		for i in range(4):
			enemy_dice.append([FACE_SWORD, FACE_SWORD, FACE_SHIELD, FACE_BLANK, FACE_BLANK, FACE_HEART])
	elif tier == 1:
		enemy_name = "Orc Brute"
		enemy_hp = 32
		enemy_max_hp = 32
		enemy_dice = []
		for i in range(5):
			enemy_dice.append([FACE_SWORD, FACE_SWORD, FACE_SWORD, FACE_SHIELD, FACE_SKULL, FACE_BLANK])
	else:
		enemy_name = "Ember Warlock"
		enemy_hp = 55
		enemy_max_hp = 55
		enemy_dice = []
		for i in range(5):
			enemy_dice.append([FACE_FIRE, FACE_FIRE, FACE_SWORD, FACE_SKULL, FACE_SHIELD, FACE_HEART])
	enemy_kept = []
	for i in range(enemy_dice.size()):
		enemy_kept.append(false)
	enemy_rerolls = 2
	player_kept = []
	for i in range(player_dice.size()):
		player_kept.append(false)
	player_rerolls = 2
	_begin_player_roll()

func _begin_player_roll():
	phase = "player_roll"
	player_rolling = true
	roll_timer = 0.0
	player_kept = []
	for i in range(player_dice.size()):
		player_kept.append(false)
	_add_log("Turn %d — Roll your dice!" % turn_num)

func _roll_player_dice():
	for i in range(player_dice.size()):
		if not player_kept[i]:
			var die = player_dice[i]
			player_dice[i] = die[rng.randi() % die.size()]

func _roll_enemy_dice():
	for i in range(enemy_dice.size()):
		if not enemy_kept[i]:
			var die = enemy_dice[i]
			enemy_dice[i] = die[rng.randi() % die.size()]

func _add_log(s):
	log_lines.append(s)
	if log_lines.size() > 6:
		log_lines.pop_front()

func _process(delta):
	t += delta
	title_t += delta
	if flash_timer > 0:
		flash_timer -= delta
	if shake_timer > 0:
		shake_timer -= delta
	if enemy_hit_flash > 0:
		enemy_hit_flash -= delta
	if player_hit_flash > 0:
		player_hit_flash -= delta
	if enemy_attack_anim > 0:
		enemy_attack_anim -= delta
	if player_attack_anim > 0:
		player_attack_anim -= delta
	for f in floaters:
		f.y -= 40 * delta
		f.life -= delta
	floaters = floaters.filter(func(f): return f.life > 0)

	if state == ST_COMBAT:
		_process_combat(delta)
	queue_redraw()

func _process_combat(delta):
	if phase == "player_roll":
		roll_timer += delta
		if roll_timer >= roll_duration:
			player_rolling = false
			phase = "player_select"
			_add_log("Select dice to keep, then reroll or finalize.")
	elif phase == "enemy_roll":
		enemy_roll_timer += delta
		if enemy_roll_timer >= roll_duration:
			enemy_rolling = false
			phase = "enemy_resolve"
			phase_timer = 0.0
	elif phase == "enemy_resolve":
		phase_timer += delta
		if phase_timer > 0.9:
			_resolve_enemy()
	elif phase == "player_resolve":
		phase_timer += delta
		if phase_timer > 0.9:
			_after_player_resolve()
	elif phase == "victory":
		phase_timer += delta
		if phase_timer > 1.2:
			_on_victory()
	elif phase == "defeat":
		phase_timer += delta
		if phase_timer > 1.2:
			_show_result(false)

func _input(event):
	if event is InputEventKey and event.pressed and not event.echo:
		_handle_key(event.keycode)
	elif event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
		_handle_click(event.position)
	elif event is InputEventMouseMotion:
		_handle_hover(event.position)

func _handle_key(kc):
	if state == ST_TITLE:
		if kc == KEY_SPACE or kc == KEY_ENTER:
			_start_run()
			_start_combat(0)
		elif kc == KEY_H:
			state = ST_HELP
	elif state == ST_HELP:
		if kc == KEY_SPACE or kc == KEY_ENTER or kc == KEY_ESCAPE:
			state = ST_TITLE
	elif state == ST_COMBAT:
		if phase == "player_select":
			if kc >= KEY_1 and kc <= KEY_9:
				var idx = kc - KEY_1
				if idx < player_dice.size():
					player_kept[idx] = not player_kept[idx]
			elif kc == KEY_SPACE or kc == KEY_ENTER:
				if player_rerolls > 0 and _any_kept():
					_do_reroll()
				else:
					_finalize_player()
			elif kc == KEY_R:
				if player_rerolls > 0:
					_do_reroll()
			elif kc == KEY_F:
				_finalize_player()
	elif state == ST_LOOT:
		if kc >= KEY_1 and kc <= KEY_3:
			var idx = kc - KEY_1
			if idx < loot_choices.size():
				_pick_loot(idx)
		elif kc == KEY_SPACE or kc == KEY_ENTER:
			if loot_choices.size() > 0:
				_pick_loot(0)
	elif state == ST_MAP:
		if kc == KEY_SPACE or kc == KEY_ENTER:
			_enter_map_node()
	elif state == ST_SHOP:
		if kc >= KEY_1 and kc <= KEY_3:
			var idx = kc - KEY_1
			if idx < shop_items.size():
				_buy_shop(idx)
		elif kc == KEY_SPACE or kc == KEY_ENTER:
			_leave_shop()
	elif state == ST_REST:
		if kc == KEY_SPACE or kc == KEY_ENTER:
			_leave_rest()
	elif state == ST_RESULT:
		if kc == KEY_SPACE or kc == KEY_ENTER:
			state = ST_TITLE

func _handle_click(pos):
	if state == ST_TITLE:
		if Rect2(490, 440, 300, 70).has_point(pos):
			_start_run()
			_start_combat(0)
		elif Rect2(490, 530, 300, 60).has_point(pos):
			state = ST_HELP
	elif state == ST_HELP:
		state = ST_TITLE
	elif state == ST_COMBAT:
		if phase == "player_select":
			for i in range(player_dice.size()):
				var r = _die_rect(i)
				if r.has_point(pos):
					player_kept[i] = not player_kept[i]
					return
			if Rect2(880, 600, 180, 60).has_point(pos):
				if player_rerolls > 0 and _any_kept():
					_do_reroll()
			elif Rect2(1080, 600, 180, 60).has_point(pos):
				_finalize_player()
	elif state == ST_LOOT:
		for i in range(loot_choices.size()):
			var r = Rect2(180 + i * 320, 260, 280, 320)
			if r.has_point(pos):
				_pick_loot(i)
				return
	elif state == ST_MAP:
		for i in range(map_nodes[map_row].size()):
			var r = _map_node_rect(map_row, i)
			if r.has_point(pos):
				map_col = i
				_enter_map_node()
				return
	elif state == ST_SHOP:
		for i in range(shop_items.size()):
			var r = Rect2(180 + i * 320, 260, 280, 320)
			if r.has_point(pos):
				_buy_shop(i)
				return
		if Rect2(490, 620, 300, 60).has_point(pos):
			_leave_shop()
	elif state == ST_REST:
		if Rect2(490, 500, 300, 70).has_point(pos):
			_leave_rest()
	elif state == ST_RESULT:
		if Rect2(490, 600, 300, 70).has_point(pos):
			state = ST_TITLE

func _handle_hover(pos):
	hover_die = -1
	hover_button = ""
	if state == ST_COMBAT and phase == "player_select":
		for i in range(player_dice.size()):
			if _die_rect(i).has_point(pos):
				hover_die = i

func _die_rect(i):
	var n = player_dice.size()
	var total_w = n * 130 + (n - 1) * 20
	var start_x = (VIEW_W - total_w) / 2
	return Rect2(start_x + i * 150, 380, 130, 130)

func _map_node_rect(row, col):
	var count = map_nodes[row].size()
	var total_w = count * 200
	var start_x = (VIEW_W - total_w) / 2 + 100
	return Rect2(start_x + col * 200 - 70, 560 - row * 100, 140, 80)

func _any_kept():
	for k in player_kept:
		if k:
			return true
	return false

func _do_reroll():
	player_rerolls -= 1
	player_rolling = true
	roll_timer = 0.0
	phase = "player_roll"
	_roll_player_dice()
	_add_log("Reroll! (%d left)" % player_rerolls)

func _finalize_player():
	phase = "player_resolve"
	phase_timer = 0.0
	_resolve_player()

func _resolve_player():
	var swords = 0
	var shields = 0
	var hearts = 0
	var skulls = 0
	var fire = 0
	var frost = 0
	var gold_faces = 0
	for i in range(player_dice.size()):
		var f = player_dice[i]
		if f == FACE_SWORD:
			swords += 1
		elif f == FACE_SHIELD:
			shields += 1
		elif f == FACE_HEART:
			hearts += 1
		elif f == FACE_SKULL:
			skulls += 1
		elif f == FACE_FIRE:
			fire += 1
		elif f == FACE_ICE:
			frost += 1
		elif f == FACE_GOLD:
			gold_faces += 1
	var dmg = swords * 3 + fire * 6
	var block = shields * 2 + frost * 3
	var heal = hearts * 3
	player_block += block
	if heal > 0:
		player_hp = min(player_max_hp, player_hp + heal)
		_add_float("+%d HP" % heal, Vector2(300, 300), C_GREEN)
	if skulls > 0:
		skull_charge += skulls
		if skull_charge >= 3:
			skull_charge -= 3
			dmg += 10
			_add_log("SKULL BURST! +10 damage")
			_add_float("SKULL BURST!", Vector2(640, 260), C_PURPLE)
	if gold_faces > 0:
		gold += gold_faces * 2
		_add_float("+%d gold" % (gold_faces * 2), Vector2(400, 300), C_GOLD)
	if dmg > 0:
		var actual = max(0, dmg - enemy_block)
		enemy_block = max(0, enemy_block - dmg)
		enemy_hp -= actual
		total_damage_dealt += actual
		enemy_hit_flash = 0.4
		player_attack_anim = 0.4
		_add_float("-%d" % actual, Vector2(900, 260), C_RED)
		_add_log("You deal %d damage!" % actual)
	if block > 0:
		_add_log("You gain %d block." % block)
	if dmg == 0 and block == 0 and heal == 0 and skulls == 0:
		_add_log("Nothing happens...")
	var roll_total = swords + shields + hearts + skulls + fire + frost + gold_faces
	if roll_total > best_roll:
		best_roll = roll_total
	if enemy_hp <= 0:
		phase = "victory"
		phase_timer = 0.0
		_add_log("%s defeated!" % enemy_name)

func _after_player_resolve():
	if enemy_hp <= 0:
		return
	phase = "enemy_roll"
	enemy_rolling = true
	enemy_roll_timer = 0.0
	enemy_kept = []
	for i in range(enemy_dice.size()):
		enemy_kept.append(false)
	_roll_enemy_dice()
	_add_log("%s rolls..." % enemy_name)

func _resolve_enemy():
	var swords = 0
	var shields = 0
	var hearts = 0
	var skulls = 0
	var fire = 0
	for i in range(enemy_dice.size()):
		var f = enemy_dice[i]
		if f == FACE_SWORD:
			swords += 1
		elif f == FACE_SHIELD:
			shields += 1
		elif f == FACE_HEART:
			hearts += 1
		elif f == FACE_SKULL:
			skulls += 1
		elif f == FACE_FIRE:
			fire += 1
	var dmg = swords * 2 + fire * 4
	var block = shields * 2
	enemy_block += block
	if hearts > 0:
		enemy_hp = min(enemy_max_hp, enemy_hp + hearts * 2)
	if skulls > 0:
		enemy_skull_charge += skulls
		if enemy_skull_charge >= 3:
			enemy_skull_charge -= 3
			dmg += 6
	if dmg > 0:
		var actual = max(0, dmg - player_block)
		player_block = max(0, player_block - dmg)
		player_hp -= actual
		player_hit_flash = 0.4
		enemy_attack_anim = 0.4
		_add_float("-%d" % actual, Vector2(300, 260), C_RED)
		_add_log("%s deals %d damage!" % [enemy_name, actual])
	else:
		_add_log("%s does nothing." % enemy_name)
	if player_hp <= 0:
		phase = "defeat"
		phase_timer = 0.0
		_add_log("You have fallen...")
		return
	turn_num += 1
	player_block = 0
	_begin_player_roll()

func _on_victory():
	var reward = 10 + enemy_tier * 8
	gold += reward
	_add_log("Victory! +%d gold" % reward)
	if enemy_tier == 2:
		_show_result(true)
		return
	floor_num += 1
	_show_loot()

func _show_loot():
	state = ST_LOOT
	loot_choices = []
	var pool = _loot_pool()
	var used = []
	for i in range(3):
		var idx = rng.randi() % pool.size()
		var tries = 0
		while used.has(idx) and tries < 20:
			idx = rng.randi() % pool.size()
			tries += 1
		used.append(idx)
		loot_choices.append(pool[idx])

func _loot_pool():
	return [
		{"name": "Flame Edge", "desc": "Replace a Sword face with Fire (6 dmg).", "apply": "fire"},
		{"name": "Frost Guard", "desc": "Replace a Shield face with Frost (3 block).", "apply": "frost"},
		{"name": "Lucky Coin", "desc": "Replace a Blank face with Gold (+2 gold).", "apply": "gold"},
		{"name": "Heartstone", "desc": "Replace a Blank face with Heart.", "apply": "heart"},
		{"name": "Skull Idol", "desc": "Replace a Blank face with Skull.", "apply": "skull"},
		{"name": "Iron Wall", "desc": "Replace a Blank face with Shield.", "apply": "shield"},
		{"name": "Blade Oil", "desc": "Replace a Blank face with Sword.", "apply": "sword"},
		{"name": "Sixth Die", "desc": "Add a new standard die to your pool.", "apply": "newdie"},
	]

func _pick_loot(idx):
	if idx >= loot_choices.size():
		return
	var choice = loot_choices[idx]
	_apply_equipment(choice)
	equipment.append(choice.name)
	_show_map()

func _apply_equipment(choice):
	var apply = choice.apply
	if apply == "newdie":
		player_dice.append(_make_standard_die())
		player_kept.append(false)
		return
	var target_face = FACE_BLANK
	if apply == "fire":
		target_face = FACE_SWORD
	elif apply == "frost":
		target_face = FACE_SHIELD
	elif apply == "heart":
		target_face = FACE_BLANK
	elif apply == "skull":
		target_face = FACE_BLANK
	elif apply == "shield":
		target_face = FACE_BLANK
	elif apply == "sword":
		target_face = FACE_BLANK
	elif apply == "gold":
		target_face = FACE_BLANK
	var new_face = FACE_BLANK
	if apply == "fire":
		new_face = FACE_FIRE
	elif apply == "frost":
		new_face = FACE_ICE
	elif apply == "heart":
		new_face = FACE_HEART
	elif apply == "skull":
		new_face = FACE_SKULL
	elif apply == "shield":
		new_face = FACE_SHIELD
	elif apply == "sword":
		new_face = FACE_SWORD
	elif apply == "gold":
		new_face = FACE_GOLD
	for i in range(player_dice.size()):
		for j in range(player_dice[i].size()):
			if player_dice[i][j] == target_face:
				player_dice[i][j] = new_face
				return

func _show_map():
	state = ST_MAP
	if map_row >= map_nodes.size():
		map_row = map_nodes.size() - 1

func _enter_map_node():
	if map_row >= map_nodes.size():
		return
	var node = map_nodes[map_row][map_col]
	if node.done:
		return
	node.done = true
	var kind = node.kind
	if kind == "combat":
		_start_combat(0)
	elif kind == "elite":
		_start_combat(1)
	elif kind == "boss":
		_start_combat(2)
	elif kind == "shop":
		_show_shop()
	elif kind == "rest":
		_show_rest()

func _show_shop():
	state = ST_SHOP
	shop_items = []
	var pool = _loot_pool()
	var used = []
	for i in range(3):
		var idx = rng.randi() % pool.size()
		var tries = 0
		while used.has(idx) and tries < 20:
			idx = rng.randi() % pool.size()
			tries += 1
		used.append(idx)
		var item = pool[idx].duplicate()
		item["cost"] = 15 + rng.randi() % 15
		shop_items.append(item)

func _buy_shop(idx):
	if idx >= shop_items.size():
		return
	var item = shop_items[idx]
	if gold < item.cost:
		_add_log("Not enough gold!")
		return
	gold -= item.cost
	_apply_equipment(item)
	equipment.append(item.name)
	shop_items.remove_at(idx)

func _leave_shop():
	map_row += 1
	_show_map()

func _show_rest():
	state = ST_REST
	rest_heal = min(10, player_max_hp - player_hp)
	player_hp += rest_heal

func _leave_rest():
	map_row += 1
	_show_map()

func _show_result(win):
	state = ST_RESULT
	result_win = win
	result_floor = floor_num
	result_best = best_roll
	result_equip = equipment.duplicate()

func _add_float(text, pos, color):
	floaters.append({"text": text, "x": pos.x, "y": pos.y, "life": 1.2, "color": color})

func _draw():
	var font = ThemeDB.fallback_font
	if state == ST_TITLE:
		_draw_title(font)
	elif state == ST_HELP:
		_draw_help(font)
	elif state == ST_COMBAT:
		_draw_combat(font)
	elif state == ST_LOOT:
		_draw_loot(font)
	elif state == ST_MAP:
		_draw_map(font)
	elif state == ST_SHOP:
		_draw_shop(font)
	elif state == ST_REST:
		_draw_rest(font)
	elif state == ST_RESULT:
		_draw_result(font)

func _draw_title(font):
	draw_texture_rect(DUNGEON_TEX, Rect2(0, 0, VIEW_W, VIEW_H), false)
	# Tumbling dice decoration
	for i in range(5):
		var angle = title_t * 0.8 + i * 1.3
		var dx = 640 + cos(angle) * (300 + i * 20)
		var dy = 200 + sin(angle * 1.3) * 80
		var sz = 70 + sin(title_t * 2 + i) * 8
		draw_set_transform(Vector2(dx, dy), angle * 0.5, Vector2.ONE)
		draw_texture_rect(DIE_TEX, Rect2(-sz/2, -sz/2, sz, sz), false)
		draw_set_transform(Vector2.ZERO, 0, Vector2.ONE)
	# Title panel
	RenderKit.draw_panel(self, Rect2(340, 60, 600, 200))
	draw_string(font, Vector2(400, 150), "DICE THRONE", HORIZONTAL_ALIGNMENT_CENTER, 480, 64, C_GOLD)
	draw_string(font, Vector2(400, 210), "Emberdeep", HORIZONTAL_ALIGNMENT_CENTER, 480, 32, C_ORANGE)
	# Hero and goblin
	draw_texture_rect(HERO_TEX, Rect2(180, 300, 180, 220), false)
	draw_texture_rect(GOBLIN_TEX, Rect2(920, 320, 180, 200), false)
	# Buttons
	RenderKit.draw_button(self, Rect2(490, 440, 300, 70), true)
	draw_string(font, Vector2(490, 485), "BEGIN RUN", HORIZONTAL_ALIGNMENT_CENTER, 300, 32, C_TEXT)
	RenderKit.draw_button(self, Rect2(490, 530, 300, 60), true)
	draw_string(font, Vector2(490, 568), "HOW TO PLAY", HORIZONTAL_ALIGNMENT_CENTER, 300, 26, C_TEXT)
	draw_string(font, Vector2(0, 700), "Press SPACE to start  •  H for help", HORIZONTAL_ALIGNMENT_CENTER, VIEW_W, 22, C_TEXT_DIM)

func _draw_help(font):
	draw_texture_rect(DUNGEON_TEX, Rect2(0, 0, VIEW_W, VIEW_H), false)
	RenderKit.draw_panel(self, Rect2(140, 60, 1000, 600))
	draw_string(font, Vector2(140, 130), "HOW TO PLAY", HORIZONTAL_ALIGNMENT_CENTER, 1000, 44, C_GOLD)
	var lines = [
		"Roll 5 dice each turn. Faces: Sword (3 dmg), Shield (2 block),",
		"Heart (3 heal), Skull (charge burst), Blank (nothing).",
		"",
		"Click dice or press 1-5 to KEEP them, then SPACE to reroll",
		"(2 rerolls per turn). Press F or click FINALIZE to resolve.",
		"",
		"Equipment modifies die faces — Fire (6 dmg), Frost (3 block),",
		"Gold (+2 gold). Collect 3 Skulls for a 10-damage burst!",
		"",
		"Defeat enemies, choose loot, and climb to the Ember Warlock.",
	]
	var y = 200
	for line in lines:
		draw_string(font, Vector2(200, y), line, HORIZONTAL_ALIGNMENT_LEFT, 880, 24, C_TEXT)
		y += 36
	draw_string(font, Vector2(0, 700), "Press SPACE to return", HORIZONTAL_ALIGNMENT_CENTER, VIEW_W, 24, C_TEXT_DIM)

func _draw_combat(font):
	draw_texture_rect(DUNGEON_TEX, Rect2(0, 0, VIEW_W, VIEW_H), false)
	var shake = Vector2.ZERO
	if shake_timer > 0:
		shake = Vector2(randf_range(-4, 4), randf_range(-4, 4))
	draw_set_transform(shake, 0, Vector2.ONE)
	# Top bar
	RenderKit.draw_top_bar(self)
	draw_string(font, Vector2(30, 44), "Floor %d" % floor_num, HORIZONTAL_ALIGNMENT_LEFT, 200, 26, C_GOLD)
	draw_string(font, Vector2(540, 44), "Turn %d" % turn_num, HORIZONTAL_ALIGNMENT_CENTER, 200, 26, C_TEXT)
	draw_string(font, Vector2(1050, 44), "Gold: %d" % gold, HORIZONTAL_ALIGNMENT_RIGHT, 200, 26, C_GOLD)
	# Player panel
	RenderKit.draw_panel(self, Rect2(40, 90, 380, 200))
	draw_texture_rect(HERO_TEX, Rect2(60, 100, 100, 120), false)
	draw_string(font, Vector2(180, 130), "You", HORIZONTAL_ALIGNMENT_LEFT, 200, 28, C_GOLD)
	RenderKit.draw_meter(self, Rect2(180, 150, 220, 24), float(player_hp) / player_max_hp, player_hp < player_max_hp * 0.3)
	draw_string(font, Vector2(180, 200), "HP %d/%d" % [player_hp, player_max_hp], HORIZONTAL_ALIGNMENT_LEFT, 200, 22, C_TEXT)
	draw_string(font, Vector2(180, 230), "Block: %d" % player_block, HORIZONTAL_ALIGNMENT_LEFT, 200, 22, C_BLUE)
	draw_string(font, Vector2(180, 260), "Skulls: %d/3" % skull_charge, HORIZONTAL_ALIGNMENT_LEFT, 200, 22, C_PURPLE)
	# Enemy panel
	RenderKit.draw_panel(self, Rect2(860, 90, 380, 200))
	var etex = GOBLIN_TEX
	draw_texture_rect(etex, Rect2(1120, 100, 100, 120), false)
	draw_string(font, Vector2(880, 130), enemy_name, HORIZONTAL_ALIGNMENT_LEFT, 240, 28, C_RED)
	RenderKit.draw_meter(self, Rect2(880, 150, 220, 24), float(enemy_hp) / enemy_max_hp, enemy_hp < enemy_max_hp * 0.3)
	draw_string(font, Vector2(880, 200), "HP %d/%d" % [enemy_hp, enemy_max_hp], HORIZONTAL_ALIGNMENT_LEFT, 200, 22, C_TEXT)
	draw_string(font, Vector2(880, 230), "Block: %d" % enemy_block, HORIZONTAL_ALIGNMENT_LEFT, 200, 22, C_BLUE)
	draw_string(font, Vector2(880, 260), "Skulls: %d/3" % enemy_skull_charge, HORIZONTAL_ALIGNMENT_LEFT, 200, 22, C_PURPLE)
	# Enemy dice
	var en = enemy_dice.size()
	var etw = en * 70 + (en - 1) * 10
	var esx = (VIEW_W - etw) / 2
	for i in range(en):
		var r = Rect2(esx + i * 80, 300, 70, 70)
		_draw_die_face(r, enemy_dice[i], false, false, i)
	# Player dice
	for i in range(player_dice.size()):
		var r = _die_rect(i)
		var kept = player_kept[i] if i < player_kept.size() else false
		var rolling = player_rolling
		_draw_die_face(r, player_dice[i], kept, rolling, i)
	# Buttons
	if phase == "player_select":
		var can_reroll = player_rerolls > 0 and _any_kept()
		RenderKit.draw_button(self, Rect2(880, 600, 180, 60), can_reroll)
		draw_string(font, Vector2(880, 638), "REROLL (%d)" % player_rerolls, HORIZONTAL_ALIGNMENT_CENTER, 180, 24, C_TEXT if can_reroll else C_TEXT_DIM)
		RenderKit.draw_button(self, Rect2(1080, 600, 180, 60), true)
		draw_string(font, Vector2(1080, 638), "FINALIZE", HORIZONTAL_ALIGNMENT_CENTER, 180, 24, C_TEXT)
		draw_string(font, Vector2(40, 600), "Click dice or 1-5 to keep", HORIZONTAL_ALIGNMENT_LEFT, 400, 22, C_TEXT_DIM)
		draw_string(font, Vector2(40, 630), "SPACE reroll  •  F finalize", HORIZONTAL_ALIGNMENT_LEFT, 400, 22, C_TEXT_DIM)
	# Log
	RenderKit.draw_panel(self, Rect2(40, 520, 800, 160))
	var ly = 550
	for line in log_lines:
		draw_string(font, Vector2(60, ly), line, HORIZONTAL_ALIGNMENT_LEFT, 760, 22, C_TEXT)
		ly += 26
	# Floaters
	for f in floaters:
		var alpha = clamp(f.life / 1.2, 0, 1)
		var col = f.color
		col.a = alpha
		draw_string(font, Vector2(f.x - 60, f.y), f.text, HORIZONTAL_ALIGNMENT_CENTER, 120, 32, col)
	draw_set_transform(Vector2.ZERO, 0, Vector2.ONE)
	# Flash overlays
	if enemy_hit_flash > 0:
		draw_rect(Rect2(860, 90, 380, 200), Color(1, 0.3, 0.2, enemy_hit_flash * 0.5))
	if player_hit_flash > 0:
		draw_rect(Rect2(40, 90, 380, 200), Color(1, 0.3, 0.2, player_hit_flash * 0.5))

func _draw_die_face(r, face, kept, rolling, idx):
	var col = FACE_COLORS[face] if face < FACE_COLORS.size() else C_TEXT
	var bg = C_PANEL_LIGHT
	if kept:
		bg = C_GOLD_DARK
	if rolling:
		var jitter = Vector2(randf_range(-3, 3), randf_range(-3, 3))
		r.position += jitter
	# Die body
	draw_rect(r, bg, true)
	draw_rect(r, C_GOLD if kept else C_TEXT_DIM, false, 3)
	# Face icon
	var cx = r.position.x + r.size.x / 2
	var cy = r.position.y + r.size.y / 2
	var s = r.size.x * 0.3
	if face == FACE_SWORD:
		draw_line(Vector2(cx - s, cy + s), Vector2(cx + s, cy - s), col, 6)
		draw_line(Vector2(cx - s * 0.5, cy + s * 0.5), Vector2(cx + s * 0.5, cy - s * 0.5), col, 6)
		draw_line(Vector2(cx - s, cy + s * 0.3), Vector2(cx - s * 0.3, cy + s), col, 5)
	elif face == FACE_SHIELD:
		var pts = PackedVector2Array([Vector2(cx, cy - s), Vector2(cx + s, cy - s * 0.5), Vector2(cx + s * 0.7, cy + s * 0.6), Vector2(cx, cy + s), Vector2(cx - s * 0.7, cy + s * 0.6), Vector2(cx - s, cy - s * 0.5)])
		draw_colored_polygon(pts, col)
	elif face == FACE_HEART:
		draw_circle(Vector2(cx - s * 0.4, cy - s * 0.2), s * 0.5, col)
		draw_circle(Vector2(cx + s * 0.4, cy - s * 0.2), s * 0.5, col)
		draw_colored_polygon(PackedVector2Array([Vector2(cx - s * 0.85, cy), Vector2(cx + s * 0.85, cy), Vector2(cx, cy + s)]), col)
	elif face == FACE_SKULL:
		draw_circle(Vector2(cx, cy - s * 0.2), s * 0.7, col)
		draw_rect(Rect2(cx - s * 0.4, cy + s * 0.3, s * 0.8, s * 0.4), col)
		draw_circle(Vector2(cx - s * 0.25, cy - s * 0.2), s * 0.18, bg)
		draw_circle(Vector2(cx + s * 0.25, cy - s * 0.2), s * 0.18, bg)
	elif face == FACE_FIRE:
		draw_colored_polygon(PackedVector2Array([Vector2(cx, cy - s), Vector2(cx + s * 0.6, cy), Vector2(cx + s * 0.3, cy + s), Vector2(cx - s * 0.3, cy + s), Vector2(cx - s * 0.6, cy)]), col)
		draw_colored_polygon(PackedVector2Array([Vector2(cx, cy - s * 0.3), Vector2(cx + s * 0.3, cy + s * 0.3), Vector2(cx - s * 0.3, cy + s * 0.3)]), C_GOLD)
	elif face == FACE_ICE:
		for a in range(6):
			var ang = a * PI / 3
			draw_line(Vector2(cx, cy), Vector2(cx + cos(ang) * s, cy + sin(ang) * s), col, 5)
	elif face == FACE_GOLD:
		draw_circle(Vector2(cx, cy), s * 0.8, col)
		draw_circle(Vector2(cx, cy), s * 0.5, C_GOLD_DARK)
	elif face == FACE_BLANK:
		draw_circle(Vector2(cx, cy), s * 0.3, C_TEXT_DIM)
	# Label
	draw_string(ThemeDB.fallback_font, Vector2(r.position.x, r.position.y + r.size.y + 22), FACE_NAMES[face], HORIZONTAL_ALIGNMENT_CENTER, r.size.x, 18, col)
	if kept:
		draw_string(ThemeDB.fallback_font, Vector2(r.position.x, r.position.y - 8), "KEPT", HORIZONTAL_ALIGNMENT_CENTER, r.size.x, 18, C_GOLD)

func _draw_loot(font):
	draw_texture_rect(DUNGEON_TEX, Rect2(0, 0, VIEW_W, VIEW_H), false)
	RenderKit.draw_panel(self, Rect2(140, 60, 1000, 600))
	draw_string(font, Vector2(140, 130), "CHOOSE YOUR LOOT", HORIZONTAL_ALIGNMENT_CENTER, 1000, 44, C_GOLD)
	draw_string(font, Vector2(140, 180), "Equipment modifies your dice faces permanently.", HORIZONTAL_ALIGNMENT_CENTER, 1000, 24, C_TEXT_DIM)
	for i in range(loot_choices.size()):
		var r = Rect2(180 + i * 320, 260, 280, 320)
		var active = true
		RenderKit.draw_upgrade_card(self, r, "crate", active)
		var item = loot_choices[i]
		draw_string(font, Vector2(r.position.x, r.position.y + 60), item.name, HORIZONTAL_ALIGNMENT_CENTER, r.size.x, 28, C_GOLD)
		draw_multiline_string(font, Vector2(r.position.x + 20, r.position.y + 120), item.desc, HORIZONTAL_ALIGNMENT_LEFT, r.size.x - 40, 22, 4, C_TEXT)
		draw_string(font, Vector2(r.position.x, r.position.y + 280), "[%d]" % (i + 1), HORIZONTAL_ALIGNMENT_CENTER, r.size.x, 28, C_ORANGE)
	draw_string(font, Vector2(0, 700), "Click a card or press 1-3", HORIZONTAL_ALIGNMENT_CENTER, VIEW_W, 24, C_TEXT_DIM)

func _draw_map(font):
	draw_texture_rect(DUNGEON_TEX, Rect2(0, 0, VIEW_W, VIEW_H), false)
	RenderKit.draw_panel(self, Rect2(140, 40, 1000, 640))
	draw_string(font, Vector2(140, 100), "THE EMBERDEEP", HORIZONTAL_ALIGNMENT_CENTER, 1000, 40, C_GOLD)
	draw_string(font, Vector2(140, 140), "Floor %d  •  Gold: %d  •  HP: %d/%d" % [floor_num, gold, player_hp, player_max_hp], HORIZONTAL_ALIGNMENT_CENTER, 1000, 24, C_TEXT_DIM)
	for row in range(map_nodes.size()):
		for col in range(map_nodes[row].size()):
			var r = _map_node_rect(row, col)
			var node = map_nodes[row][col]
			var kind = node.kind
			var col_c = C_RED
			var label = "FIGHT"
			if kind == "elite":
				col_c = C_PURPLE
				label = "ELITE"
			elif kind == "boss":
				col_c = C_ORANGE
				label = "BOSS"
			elif kind == "shop":
				col_c = C_GOLD
				label = "SHOP"
			elif kind == "rest":
				col_c = C_GREEN
				label = "REST"
			var active = (row == map_row)
			if node.done:
				col_c = C_TEXT_DIM
			draw_rect(r, C_PANEL_LIGHT if active else C_PANEL, true)
			draw_rect(r, col_c, false, 4 if active else 2)
			draw_string(font, Vector2(r.position.x, r.position.y + 32), label, HORIZONTAL_ALIGNMENT_CENTER, r.size.x, 22, col_c)
			if node.done:
				draw_string(font, Vector2(r.position.x, r.position.y + 60), "DONE", HORIZONTAL_ALIGNMENT_CENTER, r.size.x, 18, C_TEXT_DIM)
	draw_string(font, Vector2(0, 700), "Click a node to advance  •  SPACE to enter", HORIZONTAL_ALIGNMENT_CENTER, VIEW_W, 24, C_TEXT_DIM)

func _draw_shop(font):
	draw_texture_rect(DUNGEON_TEX, Rect2(0, 0, VIEW_W, VIEW_H), false)
	RenderKit.draw_panel(self, Rect2(140, 60, 1000, 600))
	draw_string(font, Vector2(140, 130), "THE WANDERING MERCHANT", HORIZONTAL_ALIGNMENT_CENTER, 1000, 40, C_GOLD)
	draw_string(font, Vector2(140, 180), "Gold: %d" % gold, HORIZONTAL_ALIGNMENT_CENTER, 1000, 28, C_GOLD)
	for i in range(shop_items.size()):
		var r = Rect2(180 + i * 320, 240, 280, 320)
		var item = shop_items[i]
		var can_afford = gold >= item.cost
		RenderKit.draw_upgrade_card(self, r, "buoy", can_afford)
		draw_string(font, Vector2(r.position.x, r.position.y + 60), item.name, HORIZONTAL_ALIGNMENT_CENTER, r.size.x, 26, C_GOLD)
		draw_multiline_string(font, Vector2(r.position.x + 20, r.position.y + 120), item.desc, HORIZONTAL_ALIGNMENT_LEFT, r.size.x - 40, 22, 4, C_TEXT)
		draw_string(font, Vector2(r.position.x, r.position.y + 280), "%d gold" % item.cost, HORIZONTAL_ALIGNMENT_CENTER, r.size.x, 26, C_GOLD if can_afford else C_RED)
	RenderKit.draw_button(self, Rect2(490, 620, 300, 60), true)
	draw_string(font, Vector2(490, 658), "LEAVE SHOP", HORIZONTAL_ALIGNMENT_CENTER, 300, 26, C_TEXT)

func _draw_rest(font):
	draw_texture_rect(DUNGEON_TEX, Rect2(0, 0, VIEW_W, VIEW_H), false)
	RenderKit.draw_panel(self, Rect2(340, 160, 600, 400))
	draw_string(font, Vector2(340, 240), "CAMPFIRE", HORIZONTAL_ALIGNMENT_CENTER, 600, 44, C_GOLD)
	draw_string(font, Vector2(340, 320), "You rest and recover %d HP." % rest_heal, HORIZONTAL_ALIGNMENT_CENTER, 600, 28, C_GREEN)
	draw_string(font, Vector2(340, 370), "HP: %d/%d" % [player_hp, player_max_hp], HORIZONTAL_ALIGNMENT_CENTER, 600, 26, C_TEXT)
	RenderKit.draw_button(self, Rect2(490, 500, 300, 70), true)
	draw_string(font, Vector2(490, 545), "CONTINUE", HORIZONTAL_ALIGNMENT_CENTER, 300, 30, C_TEXT)

func _draw_result(font):
	RenderKit.draw_result_backdrop(self, t)
	RenderKit.draw_panel(self, Rect2(240, 80, 800, 560))
	var title = "VICTORY!" if result_win else "YOU FELL"
	var tcol = C_GOLD if result_win else C_RED
	draw_string(font, Vector2(240, 170), title, HORIZONTAL_ALIGNMENT_CENTER, 800, 56, tcol)
	draw_string(font, Vector2(240, 240), "Floor Reached: %d" % result_floor, HORIZONTAL_ALIGNMENT_CENTER, 800, 30, C_TEXT)
	draw_string(font, Vector2(240, 290), "Best Roll: %d" % result_best, HORIZONTAL_ALIGNMENT_CENTER, 800, 30, C_TEXT)
	draw_string(font, Vector2(240, 340), "Equipment Collected:", HORIZONTAL_ALIGNMENT_CENTER, 800, 26, C_GOLD)
	var ey = 380
	if result_equip.size() == 0:
		draw_string(font, Vector2(240, ey), "None", HORIZONTAL_ALIGNMENT_CENTER, 800, 24, C_TEXT_DIM)
	for i in range(min(result_equip.size(), 6)):
		draw_string(font, Vector2(240, ey), "• " + result_equip[i], HORIZONTAL_ALIGNMENT_CENTER, 800, 24, C_TEXT)
		ey += 32
	RenderKit.draw_button(self, Rect2(490, 600, 300, 70), true)
	draw_string(font, Vector2(490, 645), "RETURN TO TITLE", HORIZONTAL_ALIGNMENT_CENTER, 300, 26, C_TEXT)