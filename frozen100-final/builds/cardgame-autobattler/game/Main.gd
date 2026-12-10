extends Node2D

const FONT_SIZE = 24
const TITLE_FONT = 64
const BIG_FONT = 40

const TRIBES = ["Beast", "Undead", "Mech", "Dragon", "Elemental"]
const TRIBE_COLORS = {
	"Beast": Color(0.55, 0.85, 0.45),
	"Undead": Color(0.75, 0.65, 0.95),
	"Mech": Color(0.6, 0.75, 0.9),
	"Dragon": Color(0.95, 0.5, 0.35),
	"Elemental": Color(0.45, 0.85, 0.95),
}

const CREATURE_DEFS = [
	{"name": "Wolf Pup", "tribe": "Beast", "atk": 3, "hp": 4, "cost": 1, "tier": 1, "ranged": false},
	{"name": "Boar", "tribe": "Beast", "atk": 4, "hp": 6, "cost": 2, "tier": 1, "ranged": false},
	{"name": "Dire Wolf", "tribe": "Beast", "atk": 6, "hp": 7, "cost": 3, "tier": 2, "ranged": false},
	{"name": "Skeleton", "tribe": "Undead", "atk": 2, "hp": 5, "cost": 1, "tier": 1, "ranged": false},
	{"name": "Ghoul", "tribe": "Undead", "atk": 4, "hp": 5, "cost": 2, "tier": 1, "ranged": false},
	{"name": "Lich", "tribe": "Undead", "atk": 5, "hp": 6, "cost": 3, "tier": 2, "ranged": true},
	{"name": "Scrap Bot", "tribe": "Mech", "atk": 3, "hp": 4, "cost": 1, "tier": 1, "ranged": false},
	{"name": "Turret", "tribe": "Mech", "atk": 5, "hp": 4, "cost": 2, "tier": 1, "ranged": true},
	{"name": "War Frame", "tribe": "Mech", "atk": 7, "hp": 8, "cost": 3, "tier": 2, "ranged": false},
	{"name": "Whelp", "tribe": "Dragon", "atk": 4, "hp": 4, "cost": 2, "tier": 1, "ranged": false},
	{"name": "Wyvern", "tribe": "Dragon", "atk": 6, "hp": 6, "cost": 3, "tier": 2, "ranged": false},
	{"name": "Emberling", "tribe": "Elemental", "atk": 3, "hp": 3, "cost": 1, "tier": 1, "ranged": true},
	{"name": "Tide Sprite", "tribe": "Elemental", "atk": 4, "hp": 5, "cost": 2, "tier": 1, "ranged": true},
	{"name": "Storm Caller", "tribe": "Elemental", "atk": 6, "hp": 6, "cost": 3, "tier": 2, "ranged": true},
]

const TRIBE_ICONS = {
	"Beast": "creature_beast",
	"Undead": "creature_undead",
	"Mech": "creature_mech",
	"Dragon": "creature_dragon",
	"Elemental": "creature_elemental",
}

var tavern_tex: Texture2D
var tribe_tex: Dictionary = {}

var state = "title"
var rng = RandomNumberGenerator.new()
var round_num = 1
var gold = 10
var health = 30
var level = 1
var xp = 0
var streak = 0
var shop: Array = []
var bench: Array = []
var board: Array = []
var enemy_board: Array = []
var shop_timer = 30.0
var battle_timer = 0.0
var battle_log: Array = []
var battle_events: Array = []
var battle_event_idx = 0
var battle_done = false
var battle_won = false
var alive_players = 8
var placement = 8
var selected_shop_idx = -1
var selected_bench_idx = -1
var drag_from = ""
var drag_idx = -1
var drag_pos = Vector2.ZERO
var dragging = false
var message = ""
var message_timer = 0.0
var hover_shop = -1
var hover_bench = -1
var hover_board = -1
var hover_enemy = -1
var anim_time = 0.0
var battle_anim = {}
var shop_rects: Array = []
var bench_rects: Array = []
var board_rects: Array = []
var enemy_rects: Array = []
var buy_btn_rect = Rect2()
var reroll_btn_rect = Rect2()
var level_btn_rect = Rect2()
var fight_btn_rect = Rect2()
var title_btn_rect = Rect2()
var continue_btn_rect = Rect2()
var synergy_panel_rect = Rect2()

func _ready():
	rng.randomize()
	tavern_tex = preload("res://assets/authored/tavern_bg.svg")
	for t in TRIBES:
		tribe_tex[t] = {"creature_beast": preload("res://assets/authored/creature_beast.svg"), "creature_undead": preload("res://assets/authored/creature_undead.svg"), "creature_mech": preload("res://assets/authored/creature_mech.svg"), "creature_dragon": preload("res://assets/authored/creature_dragon.svg"), "creature_elemental": preload("res://assets/authored/creature_elemental.svg")}[TRIBE_ICONS[t]]
	_parse_scenario()
	_layout_rects()
	if state == "title":
		pass
	elif state == "shop":
		_start_shop()
	elif state == "battle":
		_start_battle()
	elif state == "result":
		pass

func _parse_scenario():
	var args = OS.get_cmdline_user_args()
	var scen = ""
	for i in range(args.size()):
		if args[i] == "--scenario" and i + 1 < args.size():
			scen = args[i + 1]
	if scen == "":
		return
	rng.seed = 12345
	if scen == "battle":
		state = "shop"
		round_num = 3
		gold = 12
		health = 28
		level = 2
		_setup_demo_team()
		_start_shop()
		_start_battle()
	elif scen == "late_game":
		state = "shop"
		round_num = 8
		gold = 20
		health = 18
		level = 3
		alive_players = 3
		_setup_demo_team()
		_start_shop()
	elif scen == "result":
		state = "result"
		placement = 1
		health = 12
		round_num = 10

func _setup_demo_team():
	board.clear()
	bench.clear()
	var picks = [0, 3, 6, 9, 11]
	for i in range(picks.size()):
		var c = _make_creature(picks[i])
		c["row"] = 0 if i < 3 else 1
		c["slot"] = i % 3
		board.append(c)

func _make_creature(def_idx):
	var d = CREATURE_DEFS[def_idx]
	return {
		"name": d["name"], "tribe": d["tribe"], "atk": d["atk"], "hp": d["hp"],
		"max_hp": d["hp"], "cost": d["cost"], "tier": d["tier"], "ranged": d["ranged"],
		"def_idx": def_idx, "row": 0, "slot": 0, "alive": true, "resurrected": false,
		"attack_cd": 0.0, "flash": 0.0, "pos": Vector2.ZERO, "target_pos": Vector2.ZERO,
	}

func _layout_rects():
	shop_rects.clear()
	for i in range(5):
		shop_rects.append(Rect2(60 + i * 240, 90, 210, 200))
	bench_rects.clear()
	for i in range(8):
		bench_rects.append(Rect2(60 + i * 150, 560, 130, 130))
	board_rects.clear()
	for r in range(2):
		for s in range(3):
			board_rects.append(Rect2(340 + s * 200, 320 + r * 110, 180, 100))
	enemy_rects.clear()
	for r in range(2):
		for s in range(3):
			enemy_rects.append(Rect2(340 + s * 200, 60 + r * 110, 180, 100))
	buy_btn_rect = Rect2(60, 310, 200, 50)
	reroll_btn_rect = Rect2(280, 310, 200, 50)
	level_btn_rect = Rect2(500, 310, 200, 50)
	fight_btn_rect = Rect2(1000, 640, 240, 60)
	title_btn_rect = Rect2(490, 440, 300, 80)
	continue_btn_rect = Rect2(490, 560, 300, 70)
	synergy_panel_rect = Rect2(1000, 90, 240, 400)

func _start_shop():
	state = "shop"
	shop_timer = 30.0
	_roll_shop()
	message = "Round %d — Draft your team!" % round_num
	message_timer = 2.0

func _roll_shop():
	shop.clear()
	var pool = []
	for i in range(CREATURE_DEFS.size()):
		if CREATURE_DEFS[i]["tier"] <= level:
			pool.append(i)
	for i in range(5):
		var idx = pool[rng.randi() % pool.size()]
		shop.append(_make_creature(idx))

func _start_battle():
	state = "battle"
	battle_timer = 0.0
	battle_log.clear()
	battle_events.clear()
	battle_event_idx = 0
	battle_done = false
	_generate_enemy()
	_apply_synergies()
	_apply_synergies_enemy()
	_simulate_battle()

func _generate_enemy():
	enemy_board.clear()
	var count = mini(2 + round_num, 6)
	var pool = []
	for i in range(CREATURE_DEFS.size()):
		if CREATURE_DEFS[i]["tier"] <= mini(level + 1, 3):
			pool.append(i)
	for i in range(count):
		var idx = pool[rng.randi() % pool.size()]
		var c = _make_creature(idx)
		c["row"] = 0 if i < 3 else 1
		c["slot"] = i % 3
		enemy_board.append(c)

func _apply_synergies():
	var counts = {}
	for c in board:
		counts[c["tribe"]] = counts.get(c["tribe"], 0) + 1
	for c in board:
		var n = counts.get(c["tribe"], 0)
		if c["tribe"] == "Beast" and n >= 2:
			c["atk"] += 2 if n < 4 else 4
		if c["tribe"] == "Mech" and n >= 2:
			c["max_hp"] += 2 if n < 4 else 4
			c["hp"] = c["max_hp"]
		if c["tribe"] == "Dragon" and n >= 2:
			c["atk"] += 1 if n < 4 else 3
		if c["tribe"] == "Elemental" and n >= 2:
			c["atk"] += 1 if n < 4 else 2
		if c["tribe"] == "Undead" and n >= 2:
			c["resurrected"] = false

func _apply_synergies_enemy():
	var counts = {}
	for c in enemy_board:
		counts[c["tribe"]] = counts.get(c["tribe"], 0) + 1
	for c in enemy_board:
		var n = counts.get(c["tribe"], 0)
		if c["tribe"] == "Beast" and n >= 2:
			c["atk"] += 2
		if c["tribe"] == "Mech" and n >= 2:
			c["max_hp"] += 2
			c["hp"] = c["max_hp"]

func _simulate_battle():
	var p_team = []
	var e_team = []
	for c in board:
		var cc = c.duplicate()
		cc["alive"] = true
		cc["hp"] = cc["max_hp"]
		cc["side"] = "player"
		p_team.append(cc)
	for c in enemy_board:
		var cc = c.duplicate()
		cc["alive"] = true
		cc["hp"] = cc["max_hp"]
		cc["side"] = "enemy"
		e_team.append(cc)
	var t = 0.0
	var max_t = 30.0
	var step = 0.5
	while t < max_t:
		var p_alive = p_team.filter(func(x): return x["alive"])
		var e_alive = e_team.filter(func(x): return x["alive"])
		if p_alive.is_empty() or e_alive.is_empty():
			break
		for c in p_team:
			if not c["alive"]:
				continue
			if c["attack_cd"] <= 0:
				var target = _pick_target(c, e_team)
				if target != null:
					var dmg = c["atk"]
					target["hp"] -= dmg
					target["flash"] = 0.3
					battle_events.append({"t": t, "type": "attack", "attacker": c["name"], "target": target["name"], "dmg": dmg, "side": "player"})
					if target["hp"] <= 0:
						target["alive"] = false
						battle_events.append({"t": t, "type": "death", "name": target["name"], "side": "enemy"})
				c["attack_cd"] = 1.0
			else:
				c["attack_cd"] -= step
		for c in e_team:
			if not c["alive"]:
				continue
			if c["attack_cd"] <= 0:
				var target = _pick_target(c, p_team)
				if target != null:
					var dmg = c["atk"]
					target["hp"] -= dmg
					target["flash"] = 0.3
					battle_events.append({"t": t, "type": "attack", "attacker": c["name"], "target": target["name"], "dmg": dmg, "side": "enemy"})
					if target["hp"] <= 0:
						target["alive"] = false
						battle_events.append({"t": t, "type": "death", "name": target["name"], "side": "player"})
				c["attack_cd"] = 1.0
			else:
				c["attack_cd"] -= step
		t += step
	var p_final = p_team.filter(func(x): return x["alive"])
	var e_final = e_team.filter(func(x): return x["alive"])
	battle_won = p_final.size() > 0 and e_final.size() == 0
	if p_final.size() == 0 and e_final.size() > 0:
		battle_won = false
	elif p_final.size() > 0 and e_final.size() > 0:
		battle_won = p_final.size() >= e_final.size()
	battle_anim = {"p_team": p_team, "e_team": e_team, "duration": t}

func _pick_target(attacker, team):
	var alive = team.filter(func(x): return x["alive"])
	if alive.is_empty():
		return null
	var best = alive[0]
	var best_d = 9999
	for c in alive:
		var d = abs(c["row"] - attacker["row"]) * 10 + abs(c["slot"] - attacker["slot"])
		if d < best_d:
			best_d = d
			best = c
	return best

func _process(delta):
	anim_time += delta
	if message_timer > 0:
		message_timer -= delta
	if state == "shop":
		shop_timer -= delta
		if shop_timer <= 0:
			_start_battle()
	elif state == "battle":
		battle_timer += delta
		if battle_timer > 1.5 and not battle_done:
			battle_done = true
			_resolve_battle()
	queue_redraw()

func _resolve_battle():
	if battle_won:
		streak = maxi(streak + 1, 1)
		message = "Victory! Streak: %d" % streak
	else:
		streak = mini(streak - 1, -1)
		var dmg = 0
		for c in battle_anim.get("e_team", []):
			if c["alive"]:
				dmg += 2
		health -= maxi(dmg, 2)
		message = "Defeat! -%d HP" % maxi(dmg, 2)
	message_timer = 3.0
	if health <= 0:
		state = "result"
		placement = alive_players
		return
	alive_players = maxi(alive_players - (1 if rng.randf() < 0.3 else 0), 2)
	if alive_players <= 1:
		state = "result"
		placement = 1
		return
	round_num += 1
	var income = 5 + mini(round_num, 5) + mini(streak, 3) + (gold / 10)
	gold += income
	_start_shop()

func _input(event):
	if event is InputEventMouseMotion:
		_update_hover(event.position)
		if dragging:
			drag_pos = event.position
	elif event is InputEventMouseButton:
		if event.button_index == MOUSE_BUTTON_LEFT:
			if event.pressed:
				_handle_press(event.position)
			else:
				_handle_release(event.position)
	elif event is InputEventKey:
		if event.pressed and not event.echo:
			_handle_key(event.keycode)

func _handle_key(key):
	if state == "title":
		if key == KEY_ENTER or key == KEY_SPACE:
			_start_shop()
	elif state == "shop":
		if key == KEY_SPACE:
			_start_battle()
		elif key == KEY_R:
			_reroll()
		elif key == KEY_L:
			_level_up()
	elif state == "result":
		if key == KEY_ENTER or key == KEY_SPACE:
			_reset_game()

func _reset_game():
	round_num = 1
	gold = 10
	health = 30
	level = 1
	xp = 0
	streak = 0
	board.clear()
	bench.clear()
	alive_players = 8
	placement = 8
	state = "title"

func _update_hover(pos):
	hover_shop = -1
	hover_bench = -1
	hover_board = -1
	hover_enemy = -1
	if state == "shop":
		for i in range(shop_rects.size()):
			if shop_rects[i].has_point(pos):
				hover_shop = i
		for i in range(bench_rects.size()):
			if bench_rects[i].has_point(pos):
				hover_bench = i
		for i in range(board_rects.size()):
			if board_rects[i].has_point(pos):
				hover_board = i

func _handle_press(pos):
	if state == "title":
		if title_btn_rect.has_point(pos):
			_start_shop()
	elif state == "shop":
		if buy_btn_rect.has_point(pos):
			_buy_selected()
		elif reroll_btn_rect.has_point(pos):
			_reroll()
		elif level_btn_rect.has_point(pos):
			_level_up()
		elif fight_btn_rect.has_point(pos):
			_start_battle()
		else:
			for i in range(shop_rects.size()):
				if shop_rects[i].has_point(pos) and i < shop.size():
					selected_shop_idx = i
					dragging = true
					drag_from = "shop"
					drag_idx = i
					drag_pos = pos
					return
			for i in range(bench_rects.size()):
				if bench_rects[i].has_point(pos) and i < bench.size():
					selected_bench_idx = i
					dragging = true
					drag_from = "bench"
					drag_idx = i
					drag_pos = pos
					return
			for i in range(board_rects.size()):
				if board_rects[i].has_point(pos):
					for j in range(board.size()):
						if board[j]["row"] == i / 3 and board[j]["slot"] == i % 3:
							dragging = true
							drag_from = "board"
							drag_idx = j
							drag_pos = pos
							return
	elif state == "battle":
		if battle_done and continue_btn_rect.has_point(pos):
			pass
	elif state == "result":
		if continue_btn_rect.has_point(pos):
			_reset_game()

func _handle_release(pos):
	if not dragging:
		return
	dragging = false
	if state != "shop":
		return
	var target_board = -1
	var target_bench = -1
	for i in range(board_rects.size()):
		if board_rects[i].has_point(pos):
			target_board = i
	for i in range(bench_rects.size()):
		if bench_rects[i].has_point(pos):
			target_bench = i
	if drag_from == "shop":
		if target_board >= 0:
			_place_from_shop(drag_idx, target_board)
		elif target_bench >= 0:
			_place_from_shop_bench(drag_idx, target_bench)
	elif drag_from == "bench":
		if target_board >= 0:
			_move_bench_to_board(drag_idx, target_board)
		elif target_bench >= 0:
			_swap_bench(drag_idx, target_bench)
	elif drag_from == "board":
		if target_board >= 0:
			_move_board(drag_idx, target_board)
		elif target_bench >= 0:
			_move_board_to_bench(drag_idx, target_bench)

func _place_from_shop(shop_idx, board_idx):
	if shop_idx >= shop.size():
		return
	var c = shop[shop_idx]
	if gold < c["cost"]:
		message = "Not enough gold!"
		message_timer = 1.5
		return
	var max_slots = 3 + level
	if board.size() >= max_slots:
		message = "Board full!"
		message_timer = 1.5
		return
	gold -= c["cost"]
	c["row"] = board_idx / 3
	c["slot"] = board_idx % 3
	board.append(c)
	shop.remove_at(shop_idx)
	message = "Recruited %s" % c["name"]
	message_timer = 1.5

func _place_from_shop_bench(shop_idx, bench_idx):
	if shop_idx >= shop.size():
		return
	var c = shop[shop_idx]
	if gold < c["cost"]:
		message = "Not enough gold!"
		message_timer = 1.5
		return
	if bench.size() >= 8:
		message = "Bench full!"
		message_timer = 1.5
		return
	gold -= c["cost"]
	bench.append(c)
	shop.remove_at(shop_idx)
	message = "Benched %s" % c["name"]
	message_timer = 1.5

func _move_bench_to_board(bench_idx, board_idx):
	if bench_idx >= bench.size():
		return
	var max_slots = 3 + level
	if board.size() >= max_slots:
		message = "Board full!"
		message_timer = 1.5
		return
	var c = bench[bench_idx]
	c["row"] = board_idx / 3
	c["slot"] = board_idx % 3
	board.append(c)
	bench.remove_at(bench_idx)

func _move_board_to_bench(board_idx, bench_idx):
	if board_idx >= board.size():
		return
	if bench.size() >= 8:
		return
	var c = board[board_idx]
	bench.append(c)
	board.remove_at(board_idx)

func _move_board(from_idx, to_idx):
	if from_idx >= board.size():
		return
	board[from_idx]["row"] = to_idx / 3
	board[from_idx]["slot"] = to_idx % 3

func _swap_bench(a, b):
	if a >= bench.size() or b >= bench.size():
		return
	var tmp = bench[a]
	bench[a] = bench[b]
	bench[b] = tmp

func _buy_selected():
	if selected_shop_idx < 0 or selected_shop_idx >= shop.size():
		return
	_place_from_shop_bench(selected_shop_idx, bench.size())

func _reroll():
	if gold < 2:
		message = "Need 2 gold to reroll"
		message_timer = 1.5
		return
	gold -= 2
	_roll_shop()
	message = "Rerolled!"
	message_timer = 1.0

func _level_up():
	var cost = 4 + level * 2
	if gold < cost:
		message = "Need %d gold to level" % cost
		message_timer = 1.5
		return
	gold -= cost
	level += 1
	message = "Level %d! Board size: %d" % [level, 3 + level]
	message_timer = 2.0

func _draw():
	var font = ThemeDB.fallback_font
	if state == "title":
		_draw_title(font)
	elif state == "shop":
		_draw_shop(font)
	elif state == "battle":
		_draw_battle(font)
	elif state == "result":
		_draw_result(font)

func _draw_title(font):
	draw_texture_rect(tavern_tex, Rect2(0, 0, 1280, 720), false)
	draw_rect(Rect2(0, 0, 1280, 720), Color(0, 0, 0, 0.3))
	var sign_rect = Rect2(340, 100, 600, 140)
	draw_rect(sign_rect, Color(0.35, 0.2, 0.1))
	draw_rect(sign_rect, Color(0.7, 0.5, 0.2), false, 6)
	draw_string(font, Vector2(400, 180), "TAVERN OF BEASTS", HORIZONTAL_ALIGNMENT_CENTER, 480, TITLE_FONT, Color(1, 0.85, 0.5))
	draw_string(font, Vector2(400, 220), "A Cardgame Autobattler", HORIZONTAL_ALIGNMENT_CENTER, 480, 28, Color(0.9, 0.8, 0.6))
	var btn = title_btn_rect
	draw_rect(btn, Color(0.5, 0.3, 0.15))
	draw_rect(btn, Color(0.85, 0.65, 0.3), false, 5)
	draw_string(font, Vector2(btn.position.x, btn.position.y + 52), "FIND MATCH", HORIZONTAL_ALIGNMENT_CENTER, btn.size.x, BIG_FONT, Color(1, 0.9, 0.6))
	draw_string(font, Vector2(0, 680), "Click FIND MATCH or press ENTER to begin", HORIZONTAL_ALIGNMENT_CENTER, 1280, 24, Color(0.8, 0.7, 0.5))

func _draw_shop(font):
	draw_rect(Rect2(0, 0, 1280, 720), Color(0.12, 0.08, 0.05))
	draw_rect(Rect2(0, 0, 1280, 70), Color(0.25, 0.15, 0.08))
	draw_string(font, Vector2(20, 45), "Round %d" % round_num, HORIZONTAL_ALIGNMENT_LEFT, 200, 32, Color(1, 0.85, 0.5))
	draw_string(font, Vector2(220, 45), "Gold: %d" % gold, HORIZONTAL_ALIGNMENT_LEFT, 200, 32, Color(1, 0.9, 0.3))
	draw_string(font, Vector2(440, 45), "HP: %d" % health, HORIZONTAL_ALIGNMENT_LEFT, 200, 32, Color(0.9, 0.4, 0.4))
	draw_string(font, Vector2(640, 45), "Lvl %d" % level, HORIZONTAL_ALIGNMENT_LEFT, 200, 32, Color(0.6, 0.8, 1))
	draw_string(font, Vector2(840, 45), "Alive: %d" % alive_players, HORIZONTAL_ALIGNMENT_LEFT, 200, 32, Color(0.8, 0.8, 0.8))
	draw_string(font, Vector2(1060, 45), "Timer: %d" % int(shop_timer), HORIZONTAL_ALIGNMENT_LEFT, 200, 32, Color(1, 0.6, 0.3))
	for i in range(shop_rects.size()):
		var r = shop_rects[i]
		var hovered = (i == hover_shop)
		draw_rect(r, Color(0.2, 0.14, 0.08) if not hovered else Color(0.3, 0.2, 0.12))
		draw_rect(r, Color(0.6, 0.45, 0.2), false, 3)
		if i < shop.size():
			var c = shop[i]
			var tc = TRIBE_COLORS[c["tribe"]]
			draw_rect(Rect2(r.position.x, r.position.y, r.size.x, 8), tc)
			draw_texture_rect(tribe_tex[c["tribe"]], Rect2(r.position.x + 55, r.position.y + 20, 100, 100), false)
			draw_string(font, Vector2(r.position.x + 10, r.position.y + 140), c["name"], HORIZONTAL_ALIGNMENT_LEFT, r.size.x - 20, 22, Color(1, 0.9, 0.7))
			draw_string(font, Vector2(r.position.x + 10, r.position.y + 168), "%s  ATK:%d HP:%d" % [c["tribe"], c["atk"], c["hp"]], HORIZONTAL_ALIGNMENT_LEFT, r.size.x - 20, 18, tc)
			draw_string(font, Vector2(r.position.x + 10, r.position.y + 192), "Cost: %d" % c["cost"], HORIZONTAL_ALIGNMENT_LEFT, r.size.x - 20, 20, Color(1, 0.85, 0.3))
	_draw_button(font, buy_btn_rect, "Buy (B)", gold >= 1)
	_draw_button(font, reroll_btn_rect, "Reroll (R) 2g", gold >= 2)
	_draw_button(font, level_btn_rect, "Level Up (L) %dg" % (4 + level * 2), gold >= 4 + level * 2)
	_draw_button(font, fight_btn_rect, "FIGHT! (SPACE)", true)
	draw_string(font, Vector2(60, 400), "YOUR BOARD (front row top):", HORIZONTAL_ALIGNMENT_LEFT, 400, 22, Color(0.8, 0.7, 0.5))
	for i in range(board_rects.size()):
		var r = board_rects[i]
		draw_rect(r, Color(0.18, 0.12, 0.07))
		draw_rect(r, Color(0.4, 0.3, 0.15), false, 2)
		for c in board:
			if c["row"] == i / 3 and c["slot"] == i % 3:
				_draw_creature_card(font, r, c)
	draw_string(font, Vector2(60, 540), "BENCH:", HORIZONTAL_ALIGNMENT_LEFT, 400, 22, Color(0.8, 0.7, 0.5))
	for i in range(bench_rects.size()):
		var r = bench_rects[i]
		draw_rect(r, Color(0.15, 0.1, 0.06))
		draw_rect(r, Color(0.35, 0.25, 0.12), false, 2)
		if i < bench.size():
			_draw_creature_card(font, r, bench[i])
	_draw_synergy_panel(font)
	if message_timer > 0:
		draw_rect(Rect2(340, 680, 600, 36), Color(0.2, 0.1, 0.05, 0.9))
		draw_string(font, Vector2(340, 706), message, HORIZONTAL_ALIGNMENT_CENTER, 600, 22, Color(1, 0.9, 0.6))
	if dragging and drag_idx >= 0:
		var c = null
		if drag_from == "shop" and drag_idx < shop.size():
			c = shop[drag_idx]
		elif drag_from == "bench" and drag_idx < bench.size():
			c = bench[drag_idx]
		elif drag_from == "board" and drag_idx < board.size():
			c = board[drag_idx]
		if c != null:
			draw_rect(Rect2(drag_pos.x - 60, drag_pos.y - 60, 120, 120), Color(0.3, 0.2, 0.1, 0.8))
			draw_texture_rect(tribe_tex[c["tribe"]], Rect2(drag_pos.x - 50, drag_pos.y - 50, 100, 100), false)

func _draw_creature_card(font, r, c):
	var tc = TRIBE_COLORS[c["tribe"]]
	draw_rect(Rect2(r.position.x, r.position.y, r.size.x, 6), tc)
	draw_texture_rect(tribe_tex[c["tribe"]], Rect2(r.position.x + r.size.x / 2 - 30, r.position.y + 10, 60, 60), false)
	draw_string(font, Vector2(r.position.x + 4, r.position.y + 82), c["name"], HORIZONTAL_ALIGNMENT_LEFT, r.size.x - 8, 16, Color(1, 0.9, 0.7))
	draw_string(font, Vector2(r.position.x + 4, r.position.y + 96), "A%d H%d" % [c["atk"], c["hp"]], HORIZONTAL_ALIGNMENT_LEFT, r.size.x - 8, 14, tc)

func _draw_synergy_panel(font):
	var r = synergy_panel_rect
	draw_rect(r, Color(0.15, 0.1, 0.06))
	draw_rect(r, Color(0.6, 0.45, 0.2), false, 3)
	draw_string(font, Vector2(r.position.x + 10, r.position.y + 30), "SYNERGIES", HORIZONTAL_ALIGNMENT_LEFT, r.size.x - 20, 24, Color(1, 0.85, 0.5))
	var counts = {}
	for c in board:
		counts[c["tribe"]] = counts.get(c["tribe"], 0) + 1
	var y = r.position.y + 60
	for t in TRIBES:
		var n = counts.get(t, 0)
		var tc = TRIBE_COLORS[t]
		draw_texture_rect(tribe_tex[t], Rect2(r.position.x + 10, y - 20, 32, 32), false)
		draw_string(font, Vector2(r.position.x + 50, y), "%s: %d" % [t, n], HORIZONTAL_ALIGNMENT_LEFT, 120, 20, tc)
		var tier = 0
		if n >= 6:
			tier = 3
		elif n >= 4:
			tier = 2
		elif n >= 2:
			tier = 1
		var bonus_text = ""
		if t == "Beast":
			bonus_text = ["", "+2 ATK", "+4 ATK", "+6 ATK"][tier]
		elif t == "Undead":
			bonus_text = ["", "Resurrect", "Resurrect+", "Resurrect++"][tier]
		elif t == "Mech":
			bonus_text = ["", "+2 HP", "+4 HP", "+6 HP"][tier]
		elif t == "Dragon":
			bonus_text = ["", "+1 ATK", "+3 ATK", "+5 ATK"][tier]
		elif t == "Elemental":
			bonus_text = ["", "+1 ATK", "+2 ATK", "+3 ATK"][tier]
		draw_string(font, Vector2(r.position.x + 170, y), bonus_text, HORIZONTAL_ALIGNMENT_LEFT, 70, 16, Color(0.8, 0.8, 0.6))
		y += 40

func _draw_button(font, r, text, active):
	draw_rect(r, Color(0.35, 0.22, 0.1) if active else Color(0.2, 0.15, 0.1))
	draw_rect(r, Color(0.7, 0.5, 0.2) if active else Color(0.4, 0.3, 0.15), false, 3)
	draw_string(font, Vector2(r.position.x, r.position.y + r.size.y / 2 + 8), text, HORIZONTAL_ALIGNMENT_CENTER, r.size.x, 22, Color(1, 0.9, 0.6) if active else Color(0.5, 0.45, 0.4))

func _draw_battle(font):
	draw_rect(Rect2(0, 0, 1280, 720), Color(0.08, 0.06, 0.04))
	draw_rect(Rect2(0, 0, 1280, 60), Color(0.25, 0.15, 0.08))
	draw_string(font, Vector2(20, 40), "BATTLE — Round %d" % round_num, HORIZONTAL_ALIGNMENT_LEFT, 400, 32, Color(1, 0.85, 0.5))
	draw_string(font, Vector2(500, 40), "HP: %d" % health, HORIZONTAL_ALIGNMENT_LEFT, 200, 32, Color(0.9, 0.4, 0.4))
	draw_string(font, Vector2(700, 40), "Alive: %d" % alive_players, HORIZONTAL_ALIGNMENT_LEFT, 200, 32, Color(0.8, 0.8, 0.8))
	draw_string(font, Vector2(900, 40), "Streak: %d" % streak, HORIZONTAL_ALIGNMENT_LEFT, 200, 32, Color(1, 0.7, 0.3))
	draw_string(font, Vector2(340, 90), "ENEMY", HORIZONTAL_ALIGNMENT_CENTER, 600, 28, Color(0.9, 0.4, 0.4))
	draw_string(font, Vector2(340, 310), "YOUR TEAM", HORIZONTAL_ALIGNMENT_CENTER, 600, 28, Color(0.4, 0.9, 0.5))
	var p_team = battle_anim.get("p_team", [])
	var e_team = battle_anim.get("e_team", [])
	for i in range(enemy_rects.size()):
		var r = enemy_rects[i]
		draw_rect(r, Color(0.15, 0.08, 0.08))
		draw_rect(r, Color(0.5, 0.2, 0.2), false, 2)
		for c in e_team:
			if c["row"] == i / 3 and c["slot"] == i % 3:
				_draw_battle_creature(font, r, c, false)
	for i in range(board_rects.size()):
		var r = board_rects[i]
		draw_rect(r, Color(0.08, 0.15, 0.08))
		draw_rect(r, Color(0.2, 0.5, 0.2), false, 2)
		for c in p_team:
			if c["row"] == i / 3 and c["slot"] == i % 3:
				_draw_battle_creature(font, r, c, true)
	if battle_done:
		var result_text = "VICTORY!" if battle_won else "DEFEAT"
		var result_color = Color(0.4, 1, 0.4) if battle_won else Color(1, 0.3, 0.3)
		draw_rect(Rect2(340, 440, 600, 100), Color(0.1, 0.05, 0.02, 0.9))
		draw_rect(Rect2(340, 440, 600, 100), result_color, false, 4)
		draw_string(font, Vector2(340, 510), result_text, HORIZONTAL_ALIGNMENT_CENTER, 600, 56, result_color)
		_draw_button(font, continue_btn_rect, "CONTINUE", true)

func _draw_battle_creature(font, r, c, is_player):
	if not c["alive"]:
		draw_rect(r, Color(0.1, 0.05, 0.05, 0.5))
		draw_string(font, Vector2(r.position.x, r.position.y + 50), "DEFEATED", HORIZONTAL_ALIGNMENT_CENTER, r.size.x, 18, Color(0.5, 0.3, 0.3))
		return
	var tc = TRIBE_COLORS[c["tribe"]]
	draw_texture_rect(tribe_tex[c["tribe"]], Rect2(r.position.x + r.size.x / 2 - 30, r.position.y + 5, 60, 60), false)
	draw_string(font, Vector2(r.position.x + 4, r.position.y + 80), c["name"], HORIZONTAL_ALIGNMENT_LEFT, r.size.x - 8, 16, Color(1, 0.9, 0.7))
	var hp_ratio = float(c["hp"]) / float(c["max_hp"])
	draw_rect(Rect2(r.position.x + 4, r.position.y + 86, r.size.x - 8, 10), Color(0.2, 0.1, 0.1))
	draw_rect(Rect2(r.position.x + 4, r.position.y + 86, (r.size.x - 8) * hp_ratio, 10), Color(0.3, 0.9, 0.3) if is_player else Color(0.9, 0.3, 0.3))
	draw_string(font, Vector2(r.position.x + 4, r.position.y + 96), "A%d H%d" % [c["atk"], c["hp"]], HORIZONTAL_ALIGNMENT_LEFT, r.size.x - 8, 14, tc)

func _draw_result(font):
	draw_rect(Rect2(0, 0, 1280, 720), Color(0.08, 0.05, 0.03))
	draw_rect(Rect2(0, 0, 1280, 720), Color(0.3, 0.15, 0.05, 0.3))
	var title = "VICTORY!" if placement == 1 else "ELIMINATED"
	var col = Color(1, 0.85, 0.3) if placement == 1 else Color(0.9, 0.4, 0.4)
	draw_string(font, Vector2(0, 200), title, HORIZONTAL_ALIGNMENT_CENTER, 1280, 72, col)
	draw_string(font, Vector2(0, 300), "Placement: #%d of 8" % placement, HORIZONTAL_ALIGNMENT_CENTER, 1280, 40, Color(0.9, 0.8, 0.6))
	draw_string(font, Vector2(0, 360), "Rounds survived: %d" % round_num, HORIZONTAL_ALIGNMENT_CENTER, 1280, 32, Color(0.8, 0.7, 0.5))
	draw_string(font, Vector2(0, 410), "Final HP: %d" % maxi(health, 0), HORIZONTAL_ALIGNMENT_CENTER, 1280, 32, Color(0.8, 0.7, 0.5))
	_draw_button(font, continue_btn_rect, "PLAY AGAIN", true)
