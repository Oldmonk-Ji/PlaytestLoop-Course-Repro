extends Node2D

const FONT_SIZE = 24
const TITLE_SIZE = 64
const BIG_SIZE = 40

const BANDIT_SVG = preload("res://assets/authored/bandit.svg")
const GUARD_SVG = preload("res://assets/authored/guard.svg")
const CONDUCTOR_SVG = preload("res://assets/authored/conductor.svg")
const TRAIN_SVG = preload("res://assets/authored/train_silhouette.svg")
const CAR_ICONS_SVG = preload("res://assets/authored/car_icons.svg")

const COL_BG = Color("#1a1220")
const COL_PANEL = Color("#2a1a2e")
const COL_PANEL_LIGHT = Color("#3a2a44")
const COL_GOLD = Color("#f4c46a")
const COL_GOLD_DARK = Color("#a07a2a")
const COL_RED = Color("#e04a4a")
const COL_GREEN = Color("#4ae08a")
const COL_BLUE = Color("#4ac8e0")
const COL_TEXT = Color("#f4e8d0")
const COL_DIM = Color("#8a7a8a")

enum State { TITLE, MAP, ENCOUNTER, MARKET, BOSS, RESULT }

var state = State.TITLE
var rng = RandomNumberGenerator.new()
var seed_val = 12345

var train_cars = []
var current_car = 0
var turns_left = 20
var max_turns = 20
var health = 10
var max_health = 10
var ammo = 6
var max_ammo = 6
var loot = 0
var cars_cleared = 0
var has_disguise = false
var weapon_level = 1

var encounter = {}
var encounter_log = []
var encounter_phase = "player"
var encounter_anim = 0.0
var flash_timer = 0.0
var flash_color = COL_GOLD

var market_items = []
var market_selected = 0

var result_win = false
var result_reason = ""
var result_cars = 0
var result_loot = 0
var result_turns = 0

var time = 0.0
var title_anim = 0.0
var message = ""
var message_timer = 0.0

var font = null

func _ready():
	font = ThemeDB.fallback_font
	var args = OS.get_cmdline_user_args()
	var scenario = ""
	for i in range(args.size()):
		if args[i] == "--scenario" and i + 1 < args.size():
			scenario = args[i + 1]
	if scenario == "":
		state = State.TITLE
	elif scenario == "guard_car":
		seed_val = 777
		start_run()
		# jump to a guard car
		for i in range(train_cars.size()):
			if train_cars[i].type == "guard":
				current_car = i
				break
		enter_encounter()
	elif scenario == "market":
		seed_val = 555
		start_run()
		for i in range(train_cars.size()):
			if train_cars[i].type == "market":
				current_car = i
				break
		enter_market()
	elif scenario == "boss":
		seed_val = 999
		start_run()
		current_car = train_cars.size() - 1
		enter_boss()
	elif scenario == "near_victory":
		seed_val = 333
		start_run()
		current_car = train_cars.size() - 1
		enter_boss()
		health = 8
		ammo = 5
		loot = 120
	elif scenario == "title_flow":
		state = State.TITLE
	else:
		state = State.TITLE

func start_run():
	rng.seed = seed_val
	train_cars.clear()
	var length = rng.randi_range(6, 9)
	var types = ["passenger", "guard", "cargo", "dining", "mail"]
	for i in range(length):
		var t = types[rng.randi_range(0, types.size() - 1)]
		train_cars.append({"type": t, "cleared": false, "hidden": false})
	# insert market mid-train
	var mid = length / 2
	train_cars.insert(mid, {"type": "market", "cleared": false, "hidden": false})
	# engine at end
	train_cars.append({"type": "engine", "cleared": false, "hidden": false})
	# hide some cars
	for i in range(1, train_cars.size() - 1):
		if rng.randf() < 0.3:
			train_cars[i].hidden = true
	current_car = 0
	turns_left = 18 + length
	max_turns = turns_left
	health = 10
	max_health = 10
	ammo = 6
	max_ammo = 6
	loot = 0
	cars_cleared = 0
	has_disguise = false
	weapon_level = 1
	state = State.MAP
	message = "Board the caboose. Push forward!"
	message_timer = 2.5

func enter_encounter():
	var car = train_cars[current_car]
	encounter = {}
	encounter_log.clear()
	encounter_phase = "player"
	encounter_anim = 0.0
	var t = car.type
	if t == "passenger":
		encounter = {"kind": "passenger", "civilians": 3, "robbed": false, "searched": false}
		encounter_log.append("Passenger car. Civilians cower.")
	elif t == "guard":
		var n = rng.randi_range(2, 3)
		var guards = []
		for i in range(n):
			guards.append({"hp": 2 + weapon_level, "cover": rng.randi_range(0, 1), "alive": true})
		encounter = {"kind": "guard", "guards": guards, "player_cover": false}
		encounter_log.append("Guard car! %d armed defenders." % n)
	elif t == "cargo":
		encounter = {"kind": "cargo", "safes": 2, "cracked": 0}
		encounter_log.append("Cargo car. Two locked safes.")
	elif t == "dining":
		var n = rng.randi_range(2, 3)
		var guards = []
		for i in range(n):
			guards.append({"hp": 2 + weapon_level, "cover": rng.randi_range(0, 1), "alive": true})
		encounter = {"kind": "dining", "guards": guards, "player_cover": true}
		encounter_log.append("Dining car. Tables for cover.")
	elif t == "mail":
		encounter = {"kind": "mail", "vaults": 2, "opened": 0, "timer": 3}
		encounter_log.append("Mail car. Time-locked vaults.")
	state = State.ENCOUNTER

func enter_market():
	state = State.MARKET
	market_selected = 0
	market_items = [
		{"name": "Health Kit", "cost": 30, "desc": "+4 HP", "bought": false},
		{"name": "Ammo Box", "cost": 25, "desc": "+4 Ammo", "bought": false},
		{"name": "Better Gun", "cost": 60, "desc": "+1 dmg", "bought": false},
		{"name": "Disguise", "cost": 50, "desc": "Skip 1 guard", "bought": false},
	]
	encounter_log.clear()
	encounter_log.append("Black market. Spend your loot.")

func enter_boss():
	state = State.BOSS
	encounter = {"kind": "boss", "hp": 8 + weapon_level * 2, "max_hp": 8 + weapon_level * 2, "cover": true}
	encounter_log.clear()
	encounter_log.append("The Conductor blocks the engine!")
	encounter_phase = "player"
	encounter_anim = 0.0

func _input(event):
	if event is InputEventKey and event.pressed and not event.echo:
		var k = event.keycode
		if state == State.TITLE:
			if k == KEY_ENTER or k == KEY_SPACE:
				start_run()
		elif state == State.MAP:
			if k == KEY_SPACE or k == KEY_ENTER:
				advance_car()
		elif state == State.ENCOUNTER:
			handle_encounter_key(k)
		elif state == State.MARKET:
			handle_market_key(k)
		elif state == State.BOSS:
			handle_boss_key(k)
		elif state == State.RESULT:
			if k == KEY_ENTER or k == KEY_SPACE:
				state = State.TITLE
	if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
		handle_click(event.position)

func handle_click(pos):
	if state == State.TITLE:
		start_run()
	elif state == State.MAP:
		advance_car()
	elif state == State.RESULT:
		state = State.TITLE

func advance_car():
	if current_car >= train_cars.size() - 1:
		enter_boss()
		return
	current_car += 1
	var car = train_cars[current_car]
	if car.type == "market":
		enter_market()
	elif car.type == "engine":
		enter_boss()
	else:
		enter_encounter()

func handle_encounter_key(k):
	var kind = encounter.get("kind", "")
	if kind == "passenger":
		if k == KEY_1:
			# intimidate
			var cash = rng.randi_range(15, 25)
			loot += cash
			encounter_log.append("Intimidated! +%d loot." % cash)
			finish_encounter()
		elif k == KEY_2:
			# search
			var cash = rng.randi_range(30, 50)
			loot += cash
			turns_left -= 1
			encounter_log.append("Searched thoroughly. +%d loot, -1 turn." % cash)
			finish_encounter()
	elif kind == "guard" or kind == "dining":
		if encounter_phase == "player":
			if k == KEY_1:
				# shoot
				if ammo <= 0:
					encounter_log.append("Out of ammo!")
					return
				ammo -= 1
				var target = -1
				for i in range(encounter.guards.size()):
					if encounter.guards[i].alive:
						target = i
						break
				if target >= 0:
					var dmg = weapon_level + rng.randi_range(0, 1)
					encounter.guards[target].hp -= dmg
					flash_timer = 0.3
					flash_color = COL_RED
					if encounter.guards[target].hp <= 0:
						encounter.guards[target].alive = false
						var drop = rng.randi_range(1, 2)
						ammo = min(ammo + drop, max_ammo + 2)
						loot += rng.randi_range(5, 12)
						encounter_log.append("Guard down! +%d ammo." % drop)
					else:
						encounter_log.append("Hit guard for %d." % dmg)
				encounter_phase = "enemy"
				encounter_anim = 0.0
			elif k == KEY_2:
				# take cover
				encounter.player_cover = true
				encounter_log.append("Took cover.")
				encounter_phase = "enemy"
				encounter_anim = 0.0
			elif k == KEY_3:
				# flee
				turns_left -= 2
				encounter_log.append("Fled! -2 turns.")
				finish_encounter()
	elif kind == "cargo":
		if k == KEY_1:
			var cash = rng.randi_range(20, 35)
			loot += cash
			encounter.cracked += 1
			encounter_log.append("Cracked safe. +%d loot." % cash)
			if encounter.cracked >= encounter.safes:
				finish_encounter()
		elif k == KEY_2:
			finish_encounter()
	elif kind == "mail":
		if k == KEY_1:
			var cash = rng.randi_range(25, 45)
			loot += cash
			encounter.opened += 1
			encounter_log.append("Vault opened. +%d loot." % cash)
			if encounter.opened >= encounter.vaults:
				finish_encounter()
		elif k == KEY_2:
			finish_encounter()

func handle_boss_key(k):
	if encounter_phase == "player":
		if k == KEY_1:
			if ammo <= 0:
				encounter_log.append("Out of ammo!")
				return
			ammo -= 1
			var dmg = weapon_level + rng.randi_range(0, 1)
			encounter.hp -= dmg
			flash_timer = 0.3
			flash_color = COL_RED
			encounter_log.append("Hit Conductor for %d!" % dmg)
			if encounter.hp <= 0:
				win_game()
				return
			encounter_phase = "enemy"
			encounter_anim = 0.0
		elif k == KEY_2:
			encounter.player_cover = true
			encounter_log.append("Took cover.")
			encounter_phase = "enemy"
			encounter_anim = 0.0

func handle_market_key(k):
	if k == KEY_UP:
		market_selected = max(0, market_selected - 1)
	elif k == KEY_DOWN:
		market_selected = min(market_items.size() - 1, market_selected + 1)
	elif k == KEY_1 or k == KEY_2 or k == KEY_3 or k == KEY_4:
		var idx = k - KEY_1
		if idx < market_items.size():
			buy_item(idx)
	elif k == KEY_SPACE or k == KEY_ENTER:
		finish_market()

func buy_item(idx):
	var item = market_items[idx]
	if item.bought:
		return
	if loot < item.cost:
		encounter_log.append("Not enough loot!")
		return
	loot -= item.cost
	item.bought = true
	if item.name == "Health Kit":
		health = min(health + 4, max_health)
	elif item.name == "Ammo Box":
		ammo = min(ammo + 4, max_ammo + 2)
	elif item.name == "Better Gun":
		weapon_level += 1
	elif item.name == "Disguise":
		has_disguise = true
	encounter_log.append("Bought %s." % item.name)

func finish_market():
	train_cars[current_car].cleared = true
	cars_cleared += 1
	advance_car()

func finish_encounter():
	train_cars[current_car].cleared = true
	cars_cleared += 1
	turns_left -= 1
	if turns_left <= 0:
		lose_game("The train reached the station.")
		return
	state = State.MAP
	message = "Car cleared! Push forward."
	message_timer = 2.0

func win_game():
	result_win = true
	result_reason = "You reached the engine!"
	result_cars = cars_cleared
	result_loot = loot
	result_turns = turns_left
	state = State.RESULT

func lose_game(reason):
	result_win = false
	result_reason = reason
	result_cars = cars_cleared
	result_loot = loot
	result_turns = turns_left
	state = State.RESULT

func _process(delta):
	time += delta
	title_anim += delta
	if flash_timer > 0:
		flash_timer -= delta
	if message_timer > 0:
		message_timer -= delta
	if state == State.ENCOUNTER and encounter_phase == "enemy":
		encounter_anim += delta
		if encounter_anim > 0.8:
			enemy_turn()
	elif state == State.BOSS and encounter_phase == "enemy":
		encounter_anim += delta
		if encounter_anim > 0.8:
			boss_turn()

func enemy_turn():
	var kind = encounter.get("kind", "")
	if kind == "guard" or kind == "dining":
		var alive = 0
		for g in encounter.guards:
			if g.alive:
				alive += 1
		if alive == 0:
			finish_encounter()
			return
		var dmg = 0
		for g in encounter.guards:
			if g.alive:
				if rng.randf() < 0.6:
					dmg += 1
		if encounter.player_cover:
			dmg = max(0, dmg - 1)
			encounter.player_cover = false
		if dmg > 0:
			health -= dmg
			flash_timer = 0.3
			flash_color = COL_RED
			encounter_log.append("Took %d damage!" % dmg)
		else:
			encounter_log.append("Guards missed.")
		if health <= 0:
			lose_game("You were gunned down.")
			return
		encounter_phase = "player"
		encounter_anim = 0.0

func boss_turn():
	var dmg = rng.randi_range(1, 2)
	if encounter.player_cover:
		dmg = max(0, dmg - 1)
		encounter.player_cover = false
	if dmg > 0:
		health -= dmg
		flash_timer = 0.3
		flash_color = COL_RED
		encounter_log.append("Conductor hits for %d!" % dmg)
	else:
		encounter_log.append("Conductor missed.")
	if health <= 0:
		lose_game("The Conductor bested you.")
		return
	encounter_phase = "player"
	encounter_anim = 0.0

func _draw():
	draw_rect(Rect2(0, 0, 1280, 720), COL_BG)
	if state == State.TITLE:
		draw_title()
	elif state == State.MAP:
		draw_map()
	elif state == State.ENCOUNTER:
		draw_encounter()
	elif state == State.MARKET:
		draw_market()
	elif state == State.BOSS:
		draw_boss()
	elif state == State.RESULT:
		draw_result()
	if flash_timer > 0:
		var a = flash_timer / 0.3 * 0.25
		draw_rect(Rect2(0, 0, 1280, 720), Color(flash_color.r, flash_color.g, flash_color.b, a))

func draw_title():
	draw_texture_rect(TRAIN_SVG, Rect2(0, 0, 1280, 720), false)
	var bob = sin(title_anim * 1.5) * 6
	draw_string(font, Vector2(0, 200 + bob), "TRAIN HEIST", HORIZONTAL_ALIGNMENT_CENTER, 1280, TITLE_SIZE, COL_GOLD)
	draw_string(font, Vector2(0, 260 + bob), "A car-by-car roguelike", HORIZONTAL_ALIGNMENT_CENTER, 1280, 28, COL_TEXT)
	draw_texture_rect(BANDIT_SVG, Rect2(560, 320 + bob, 160, 208), false)
	var pulse = 0.6 + 0.4 * sin(title_anim * 3.0)
	draw_string(font, Vector2(0, 600), "Press ENTER or SPACE to board", HORIZONTAL_ALIGNMENT_CENTER, 1280, 30, Color(COL_GOLD.r, COL_GOLD.g, COL_GOLD.b, pulse))
	draw_string(font, Vector2(0, 680), "Reach the engine before the train arrives", HORIZONTAL_ALIGNMENT_CENTER, 1280, 22, COL_DIM)

func draw_map():
	draw_string(font, Vector2(40, 60), "THE TRAIN", HORIZONTAL_ALIGNMENT_LEFT, -1, BIG_SIZE, COL_GOLD)
	draw_string(font, Vector2(40, 100), "Car %d of %d" % [current_car + 1, train_cars.size()], HORIZONTAL_ALIGNMENT_LEFT, -1, FONT_SIZE, COL_TEXT)
	# HUD
	draw_hud()
	# train cars
	var n = train_cars.size()
	var start_x = 80
	var car_w = min(140, (1120 - (n - 1) * 10) / n)
	var gap = 10
	var total_w = n * car_w + (n - 1) * gap
	start_x = (1280 - total_w) / 2
	for i in range(n):
		var x = start_x + i * (car_w + gap)
		var y = 280
		var car = train_cars[i]
		var col = COL_PANEL_LIGHT
		var border = COL_DIM
		if i == current_car:
			border = COL_GOLD
			col = COL_PANEL
		elif car.cleared:
			border = COL_GREEN
		if car.hidden and i > current_car:
			draw_rect(Rect2(x, y, car_w, 120), COL_PANEL)
			draw_rect(Rect2(x, y, car_w, 120), border, false, 3)
			draw_string(font, Vector2(x, y + 70), "?", HORIZONTAL_ALIGNMENT_CENTER, car_w, 48, COL_DIM)
		else:
			draw_rect(Rect2(x, y, car_w, 120), col)
			draw_rect(Rect2(x, y, car_w, 120), border, false, 3)
			var label = car.type.to_upper()
			var tcol = COL_TEXT
			if car.type == "guard": tcol = COL_RED
			elif car.type == "cargo": tcol = COL_BLUE
			elif car.type == "mail": tcol = Color("#a04ae0")
			elif car.type == "market": tcol = COL_GOLD
			elif car.type == "engine": tcol = COL_GOLD
			draw_string(font, Vector2(x, y + 50), label, HORIZONTAL_ALIGNMENT_CENTER, car_w, 20, tcol)
			if car.cleared:
				draw_string(font, Vector2(x, y + 90), "CLEARED", HORIZONTAL_ALIGNMENT_CENTER, car_w, 18, COL_GREEN)
		# wheels
		draw_circle(Vector2(x + car_w * 0.25, y + 130), 12, COL_BG)
		draw_circle(Vector2(x + car_w * 0.75, y + 130), 12, COL_BG)
	# progress bar
	var pb_x = 80
	var pb_y = 480
	var pb_w = 1120
	draw_rect(Rect2(pb_x, pb_y, pb_w, 24), COL_PANEL)
	var prog = float(current_car) / float(max(1, train_cars.size() - 1))
	draw_rect(Rect2(pb_x, pb_y, pb_w * prog, 24), COL_GOLD)
	draw_rect(Rect2(pb_x, pb_y, pb_w, 24), COL_GOLD_DARK, false, 2)
	draw_string(font, Vector2(pb_x, pb_y - 10), "PROGRESS", HORIZONTAL_ALIGNMENT_LEFT, -1, 20, COL_DIM)
	# turns
	var turn_col = COL_TEXT
	if turns_left <= 5: turn_col = COL_RED
	draw_string(font, Vector2(0, 560), "Turns remaining: %d / %d" % [turns_left, max_turns], HORIZONTAL_ALIGNMENT_CENTER, 1280, 28, turn_col)
	# prompt
	var pulse = 0.6 + 0.4 * sin(time * 3.0)
	draw_string(font, Vector2(0, 640), "Press SPACE to advance to the next car", HORIZONTAL_ALIGNMENT_CENTER, 1280, 26, Color(COL_GOLD.r, COL_GOLD.g, COL_GOLD.b, pulse))
	if message_timer > 0:
		draw_string(font, Vector2(0, 200), message, HORIZONTAL_ALIGNMENT_CENTER, 1280, 28, COL_GOLD)

func draw_hud():
	draw_rect(Rect2(0, 0, 1280, 120), COL_PANEL)
	draw_rect(Rect2(0, 118, 1280, 4), COL_GOLD_DARK)
	# health
	draw_string(font, Vector2(40, 40), "HP", HORIZONTAL_ALIGNMENT_LEFT, -1, 22, COL_DIM)
	for i in range(max_health):
		var c = COL_RED if i < health else COL_PANEL_LIGHT
		draw_rect(Rect2(40 + i * 26, 50, 22, 22), c)
	# ammo
	draw_string(font, Vector2(400, 40), "AMMO", HORIZONTAL_ALIGNMENT_LEFT, -1, 22, COL_DIM)
	for i in range(max_ammo + 2):
		var c = COL_GOLD if i < ammo else COL_PANEL_LIGHT
		draw_rect(Rect2(400 + i * 26, 50, 22, 22), c)
	# loot
	draw_string(font, Vector2(800, 40), "LOOT", HORIZONTAL_ALIGNMENT_LEFT, -1, 22, COL_DIM)
	draw_string(font, Vector2(800, 80), "$%d" % loot, HORIZONTAL_ALIGNMENT_LEFT, -1, 32, COL_GOLD)
	# weapon
	draw_string(font, Vector2(1000, 40), "GUN LVL", HORIZONTAL_ALIGNMENT_LEFT, -1, 22, COL_DIM)
	draw_string(font, Vector2(1000, 80), "%d" % weapon_level, HORIZONTAL_ALIGNMENT_LEFT, -1, 32, COL_TEXT)

func draw_encounter():
	draw_hud()
	var kind = encounter.get("kind", "")
	draw_string(font, Vector2(0, 170), kind.to_upper() + " CAR", HORIZONTAL_ALIGNMENT_CENTER, 1280, BIG_SIZE, COL_GOLD)
	# scene area
	draw_rect(Rect2(80, 200, 1120, 280), COL_PANEL)
	draw_rect(Rect2(80, 200, 1120, 280), COL_GOLD_DARK, false, 3)
	# bandit
	draw_texture_rect(BANDIT_SVG, Rect2(160, 240, 120, 156), false)
	if kind == "passenger":
		for i in range(encounter.civilians):
			var cx = 500 + i * 160
			draw_circle(Vector2(cx, 320), 30, Color("#c8a080"))
			draw_rect(Rect2(cx - 25, 350, 50, 80), Color("#6a5a4a"))
			draw_string(font, Vector2(cx - 40, 460), "!", HORIZONTAL_ALIGNMENT_CENTER, 80, 32, COL_RED)
	elif kind == "guard" or kind == "dining":
		for i in range(encounter.guards.size()):
			var g = encounter.guards[i]
			var gx = 500 + i * 180
			if g.alive:
				draw_texture_rect(GUARD_SVG, Rect2(gx, 240, 120, 156), false)
				if g.cover:
					draw_rect(Rect2(gx - 10, 380, 140, 40), Color("#5a4a3a"))
					draw_rect(Rect2(gx - 10, 380, 140, 40), COL_GOLD_DARK, false, 2)
				# hp bar
				draw_rect(Rect2(gx, 220, 120, 12), COL_PANEL_LIGHT)
				draw_rect(Rect2(gx, 220, 120 * float(g.hp) / float(2 + weapon_level), 12), COL_RED)
			else:
				draw_string(font, Vector2(gx, 340), "X", HORIZONTAL_ALIGNMENT_CENTER, 120, 48, COL_DIM)
	elif kind == "cargo":
		for i in range(encounter.safes):
			var sx = 500 + i * 220
			var cracked = i < encounter.cracked
			draw_rect(Rect2(sx, 280, 140, 140), Color("#4a3a2a") if not cracked else COL_PANEL_LIGHT)
			draw_rect(Rect2(sx, 280, 140, 140), COL_GOLD if not cracked else COL_GREEN, false, 3)
			draw_circle(Vector2(sx + 70, 350), 20, COL_GOLD if not cracked else COL_DIM)
			if cracked:
				draw_string(font, Vector2(sx, 360), "OPEN", HORIZONTAL_ALIGNMENT_CENTER, 140, 24, COL_GREEN)
	elif kind == "mail":
		for i in range(encounter.vaults):
			var vx = 500 + i * 220
			var opened = i < encounter.opened
			draw_rect(Rect2(vx, 280, 140, 140), Color("#3a2a4a") if not opened else COL_PANEL_LIGHT)
			draw_rect(Rect2(vx, 280, 140, 140), Color("#a04ae0") if not opened else COL_GREEN, false, 3)
			draw_string(font, Vector2(vx, 360), "VAULT", HORIZONTAL_ALIGNMENT_CENTER, 140, 22, COL_TEXT)
			if opened:
				draw_string(font, Vector2(vx, 390), "OPEN", HORIZONTAL_ALIGNMENT_CENTER, 140, 20, COL_GREEN)
	# log
	draw_log(80, 500, 1120, 100)
	# actions
	draw_actions()

func draw_log(x, y, w, h):
	draw_rect(Rect2(x, y, w, h), COL_PANEL)
	draw_rect(Rect2(x, y, w, h), COL_GOLD_DARK, false, 2)
	var lines = encounter_log.slice(max(0, encounter_log.size() - 3))
	for i in range(lines.size()):
		draw_string(font, Vector2(x + 16, y + 30 + i * 26), lines[i], HORIZONTAL_ALIGNMENT_LEFT, w - 32, 22, COL_TEXT)

func draw_actions():
	var kind = encounter.get("kind", "")
	var y = 630
	if kind == "passenger":
		draw_action_button(80, y, 340, "1: Intimidate (quick cash)", COL_GOLD)
		draw_action_button(460, y, 340, "2: Search (+loot, -1 turn)", COL_BLUE)
	elif kind == "guard" or kind == "dining":
		if encounter_phase == "player":
			draw_action_button(80, y, 340, "1: Shoot (1 ammo)", COL_RED)
			draw_action_button(460, y, 340, "2: Take Cover", COL_BLUE)
			draw_action_button(840, y, 340, "3: Flee (-2 turns)", COL_DIM)
		else:
			draw_string(font, Vector2(0, y + 30), "Enemies are firing...", HORIZONTAL_ALIGNMENT_CENTER, 1280, 28, COL_RED)
	elif kind == "cargo":
		draw_action_button(80, y, 340, "1: Crack safe", COL_GOLD)
		draw_action_button(460, y, 340, "2: Leave", COL_DIM)
	elif kind == "mail":
		draw_action_button(80, y, 340, "1: Open vault", Color("#a04ae0"))
		draw_action_button(460, y, 340, "2: Leave", COL_DIM)

func draw_action_button(x, y, w, label, col):
	draw_rect(Rect2(x, y, w, 56), COL_PANEL_LIGHT)
	draw_rect(Rect2(x, y, w, 56), col, false, 3)
	draw_string(font, Vector2(x, y + 36), label, HORIZONTAL_ALIGNMENT_CENTER, w, 22, col)

func draw_market():
	draw_hud()
	draw_string(font, Vector2(0, 170), "BLACK MARKET", HORIZONTAL_ALIGNMENT_CENTER, 1280, BIG_SIZE, COL_GOLD)
	draw_string(font, Vector2(0, 210), "Spend your loot wisely", HORIZONTAL_ALIGNMENT_CENTER, 1280, 24, COL_DIM)
	for i in range(market_items.size()):
		var item = market_items[i]
		var y = 250 + i * 90
		var col = COL_GOLD if i == market_selected else COL_PANEL_LIGHT
		draw_rect(Rect2(240, y, 800, 76), COL_PANEL)
		draw_rect(Rect2(240, y, 800, 76), col, false, 3)
		draw_string(font, Vector2(270, y + 34), "%d: %s" % [i + 1, item.name], HORIZONTAL_ALIGNMENT_LEFT, -1, 26, COL_TEXT)
		draw_string(font, Vector2(270, y + 62), item.desc, HORIZONTAL_ALIGNMENT_LEFT, -1, 20, COL_DIM)
		if item.bought:
			draw_string(font, Vector2(900, y + 46), "BOUGHT", HORIZONTAL_ALIGNMENT_LEFT, -1, 24, COL_GREEN)
		else:
			draw_string(font, Vector2(900, y + 46), "$%d" % item.cost, HORIZONTAL_ALIGNMENT_LEFT, -1, 26, COL_GOLD)
	draw_log(240, 620, 800, 60)
	draw_string(font, Vector2(0, 700), "Press SPACE to leave the market", HORIZONTAL_ALIGNMENT_CENTER, 1280, 22, COL_DIM)

func draw_boss():
	draw_hud()
	draw_string(font, Vector2(0, 170), "THE ENGINE", HORIZONTAL_ALIGNMENT_CENTER, 1280, BIG_SIZE, COL_GOLD)
	draw_rect(Rect2(80, 200, 1120, 280), COL_PANEL)
	draw_rect(Rect2(80, 200, 1120, 280), COL_RED, false, 3)
	draw_texture_rect(BANDIT_SVG, Rect2(160, 240, 120, 156), false)
	draw_texture_rect(CONDUCTOR_SVG, Rect2(900, 220, 160, 200), false)
	# boss hp
	var ratio = float(encounter.hp) / float(encounter.max_hp)
	draw_rect(Rect2(880, 200, 200, 16), COL_PANEL_LIGHT)
	draw_rect(Rect2(880, 200, 200 * ratio, 16), COL_RED)
	draw_string(font, Vector2(880, 195), "CONDUCTOR", HORIZONTAL_ALIGNMENT_LEFT, -1, 20, COL_RED)
	draw_log(80, 500, 1120, 100)
	if encounter_phase == "player":
		draw_action_button(80, 630, 340, "1: Shoot (1 ammo)", COL_RED)
		draw_action_button(460, 630, 340, "2: Take Cover", COL_BLUE)
	else:
		draw_string(font, Vector2(0, 660), "The Conductor attacks...", HORIZONTAL_ALIGNMENT_CENTER, 1280, 28, COL_RED)

func draw_result():
	draw_rect(Rect2(0, 0, 1280, 720), COL_BG)
	var col = COL_GOLD if result_win else COL_RED
	draw_string(font, Vector2(0, 160), "HEIST SUCCESSFUL" if result_win else "HEIST FAILED", HORIZONTAL_ALIGNMENT_CENTER, 1280, TITLE_SIZE, col)
	draw_string(font, Vector2(0, 220), result_reason, HORIZONTAL_ALIGNMENT_CENTER, 1280, 28, COL_TEXT)
	draw_texture_rect(BANDIT_SVG if result_win else GUARD_SVG, Rect2(560, 260, 160, 208), false)
	draw_string(font, Vector2(0, 520), "Cars cleared: %d" % result_cars, HORIZONTAL_ALIGNMENT_CENTER, 1280, 30, COL_TEXT)
	draw_string(font, Vector2(0, 560), "Total loot: $%d" % result_loot, HORIZONTAL_ALIGNMENT_CENTER, 1280, 30, COL_GOLD)
	draw_string(font, Vector2(0, 600), "Turns remaining: %d" % result_turns, HORIZONTAL_ALIGNMENT_CENTER, 1280, 30, COL_TEXT)
	var pulse = 0.6 + 0.4 * sin(time * 3.0)
	draw_string(font, Vector2(0, 680), "Press ENTER to return to title", HORIZONTAL_ALIGNMENT_CENTER, 1280, 24, Color(COL_GOLD.r, COL_GOLD.g, COL_GOLD.b, pulse))