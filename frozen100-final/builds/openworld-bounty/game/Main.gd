extends Node2D

const HUNTER_TEX = preload("res://assets/authored/hunter.svg")
const BANDIT_TEX = preload("res://assets/authored/bandit.svg")
const BOARD_TEX = preload("res://assets/authored/board.svg")
const TITLE_TEX = preload("res://assets/authored/title_bg.svg")
const REGION_TEX = preload("res://assets/authored/region.svg")

const FONT_SIZE = 24
const TITLE_SIZE = 64
const SUB_SIZE = 30

const PAL = {
	"bg": Color("#1a0d12"),
	"panel": Color("#3a2418"),
	"panel_light": Color("#5a3a22"),
	"border": Color("#c9a24a"),
	"text": Color("#f0e0c0"),
	"dim": Color("#a89070"),
	"gold": Color("#ffd24a"),
	"danger": Color("#e85a3a"),
	"good": Color("#7ac96a"),
	"accent": Color("#e8a24a"),
}

enum State { TITLE, TOWN, HUNT, COMBAT, RESULT, GAMEOVER }

var state: int = State.TITLE
var font: Font
var t: float = 0.0
var frame: int = 0

var gold: int = 40
var hp: int = 100
var max_hp: int = 100
var potions: int = 1
var weapon_lvl: int = 1
var armor_lvl: int = 0

var bounties: Array = []
var selected_bounty: int = 0
var active_bounty: Dictionary = {}
var board_scroll: int = 0

var hunt_progress: float = 0.0
var hunt_distance: float = 100.0
var hunt_region: String = ""
var hunt_encounter: bool = false
var hunt_ambush_timer: float = 0.0

var enemy_hp: int = 0
var enemy_max_hp: int = 0
var enemy_name: String = ""
var enemy_type: String = ""
var enemy_attack_timer: float = 0.0
var enemy_attack_interval: float = 1.6
var enemy_telegraph: float = 0.0
var player_attack_cd: float = 0.0
var combat_log: Array = []
var combat_flash: float = 0.0
var enemy_flash: float = 0.0
var player_flash: float = 0.0
var combat_result: String = ""
var result_timer: float = 0.0
var result_gold: int = 0
var result_msg: String = ""

var rng: RandomNumberGenerator = RandomNumberGenerator.new()

var buttons: Array = []

func _ready() -> void:
	font = ThemeDB.fallback_font
	rng.seed = 1337
	_setup_bounties()
	_parse_scenario()

func _parse_scenario() -> void:
	var args = OS.get_cmdline_user_args()
	var scen = ""
	for i in range(args.size()):
		if args[i] == "--scenario" and i + 1 < args.size():
			scen = args[i + 1]
	if scen == "":
		return
	if scen == "town":
		state = State.TOWN
	elif scen == "hunt":
		state = State.TOWN
		_start_hunt(0)
	elif scen == "combat":
		state = State.TOWN
		_start_hunt(0)
		hunt_progress = hunt_distance
		_begin_combat()
	elif scen == "result":
		state = State.TOWN
		_start_hunt(0)
		hunt_progress = hunt_distance
		_begin_combat()
		enemy_hp = 0
		_win_combat()
	elif scen == "title_flow":
		state = State.TITLE

func _setup_bounties() -> void:
	bounties = [
		{"name": "Rattlesnake Rhea", "type": "fast", "diff": 1, "reward": 60, "region": "Dustwood Thicket", "hp": 60, "desc": "Quick on her feet. Strikes twice before you blink."},
		{"name": "Ironjaw Mordecai", "type": "armored", "diff": 2, "reward": 110, "region": "Cinder Canyon", "hp": 120, "desc": "Plated brute. Slow but punishing. Bring armor."},
		{"name": "The Pale Widow", "type": "evasive", "diff": 3, "reward": 180, "region": "Ashen Hollow", "hp": 90, "desc": "Vanishes mid-fight. Hits hard when she reappears."},
		{"name": "Bloodmoon Cass", "type": "fast", "diff": 3, "reward": 200, "region": "Red Mesa", "hp": 110, "desc": "Rides with a gang. Fast and relentless."},
		{"name": "The Hollow Sheriff", "type": "armored", "diff": 4, "reward": 320, "region": "Dead Man's Gulch", "hp": 180, "desc": "Corrupted lawman. Armored and brutal."},
	]

func _process(delta: float) -> void:
	t += delta
	frame += 1
	if state == State.HUNT:
		_update_hunt(delta)
	elif state == State.COMBAT:
		_update_combat(delta)
	elif state == State.RESULT:
		result_timer -= delta
		if result_timer <= 0:
			state = State.TOWN
	queue_redraw()

func _update_hunt(delta: float) -> void:
	hunt_progress += delta * 22.0
	hunt_ambush_timer -= delta
	if hunt_ambush_timer <= 0 and hunt_progress < hunt_distance - 10:
		hunt_ambush_timer = 3.0 + rng.randf() * 2.0
		if rng.randf() < 0.35:
			hp = max(1, hp - 6)
			combat_log.append("Ambush! -6 HP")
			if combat_log.size() > 4:
				combat_log.pop_front()
	if hunt_progress >= hunt_distance:
		hunt_progress = hunt_distance
		_begin_combat()

func _update_combat(delta: float) -> void:
	player_attack_cd = max(0.0, player_attack_cd - delta)
	combat_flash = max(0.0, combat_flash - delta)
	enemy_flash = max(0.0, enemy_flash - delta)
	player_flash = max(0.0, player_flash - delta)
	enemy_attack_timer -= delta
	if enemy_attack_timer <= 0.6 and enemy_telegraph <= 0:
		enemy_telegraph = 0.6
	if enemy_attack_timer <= 0:
		enemy_telegraph = 0
		enemy_attack_timer = enemy_attack_interval
		_enemy_attack()
	if enemy_hp <= 0:
		_win_combat()
	elif hp <= 0:
		_lose_combat()

func _enemy_attack() -> void:
	var dmg = 8 + active_bounty.get("diff", 1) * 4
	if enemy_type == "armored":
		dmg += 4
	if enemy_type == "fast":
		dmg -= 2
	dmg = max(4, dmg - armor_lvl * 3)
	hp -= dmg
	player_flash = 0.3
	combat_log.append("%s hits for %d" % [enemy_name, dmg])
	if combat_log.size() > 4:
		combat_log.pop_front()

func _begin_combat() -> void:
	state = State.COMBAT
	enemy_name = active_bounty.get("name", "Mark")
	enemy_type = active_bounty.get("type", "fast")
	enemy_max_hp = active_bounty.get("hp", 60)
	enemy_hp = enemy_max_hp
	enemy_attack_timer = 1.8
	enemy_telegraph = 0
	player_attack_cd = 0
	combat_log = ["You found %s!" % enemy_name]
	if enemy_type == "fast":
		enemy_attack_interval = 1.2
	elif enemy_type == "armored":
		enemy_attack_interval = 2.2
	else:
		enemy_attack_interval = 1.6

func _win_combat() -> void:
	state = State.RESULT
	combat_result = "win"
	result_gold = active_bounty.get("reward", 50)
	gold += result_gold
	result_msg = "Bounty claimed: %s" % enemy_name
	result_timer = 3.5
	# remove bounty
	for i in range(bounties.size()):
		if bounties[i].get("name", "") == enemy_name:
			bounties.remove_at(i)
			break
	hp = min(max_hp, hp + 20)

func _lose_combat() -> void:
	state = State.RESULT
	combat_result = "lose"
	result_gold = 0
	result_msg = "You were driven off by %s" % enemy_name
	result_timer = 3.5
	hp = max(1, max_hp / 2)

func _start_hunt(idx: int) -> void:
	if idx < 0 or idx >= bounties.size():
		return
	active_bounty = bounties[idx]
	hunt_progress = 0.0
	hunt_distance = 100.0 + active_bounty.get("diff", 1) * 30.0
	hunt_region = active_bounty.get("region", "Wilds")
	hunt_ambush_timer = 2.5
	combat_log = []
	state = State.HUNT

func _input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and not event.echo:
		_handle_key(event.keycode)
	elif event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
		_handle_click(event.position)

func _handle_key(kc: int) -> void:
	if state == State.TITLE:
		if kc == KEY_ENTER or kc == KEY_SPACE:
			state = State.TOWN
	elif state == State.TOWN:
		if kc == KEY_UP:
			selected_bounty = max(0, selected_bounty - 1)
		elif kc == KEY_DOWN:
			selected_bounty = min(bounties.size() - 1, selected_bounty + 1)
		elif kc == KEY_ENTER or kc == KEY_SPACE:
			if bounties.size() > 0:
				_start_hunt(selected_bounty)
		elif kc == KEY_H:
			if gold >= 30 and hp < max_hp:
				gold -= 30
				hp = max_hp
		elif kc == KEY_P:
			if gold >= 20 and potions < 3:
				gold -= 20
				potions += 1
		elif kc == KEY_W:
			if gold >= 50:
				gold -= 50
				weapon_lvl += 1
		elif kc == KEY_A:
			if gold >= 50:
				gold -= 50
				armor_lvl += 1
	elif state == State.COMBAT:
		if kc == KEY_1 or kc == KEY_SPACE:
			_attack(1)
		elif kc == KEY_2:
			_attack(2)
		elif kc == KEY_3:
			_use_potion()
		elif kc == KEY_ESCAPE:
			_flee()
	elif state == State.RESULT:
		if kc == KEY_ENTER or kc == KEY_SPACE:
			state = State.TOWN

func _handle_click(pos: Vector2) -> void:
	if state == State.TITLE:
		state = State.TOWN
	elif state == State.TOWN:
		# bounty cards
		for i in range(bounties.size()):
			var r = Rect2(60, 200 + i * 90, 700, 80)
			if r.has_point(pos):
				selected_bounty = i
				_start_hunt(i)
				return
		# heal button
		if Rect2(820, 200, 380, 60).has_point(pos):
			if gold >= 30 and hp < max_hp:
				gold -= 30
				hp = max_hp
		elif Rect2(820, 280, 380, 60).has_point(pos):
			if gold >= 20 and potions < 3:
				gold -= 20
				potions += 1
		elif Rect2(820, 360, 380, 60).has_point(pos):
			if gold >= 50:
				gold -= 50
				weapon_lvl += 1
		elif Rect2(820, 440, 380, 60).has_point(pos):
			if gold >= 50:
				gold -= 50
				armor_lvl += 1
	elif state == State.COMBAT:
		if Rect2(200, 560, 260, 80).has_point(pos):
			_attack(1)
		elif Rect2(500, 560, 260, 80).has_point(pos):
			_attack(2)
		elif Rect2(800, 560, 260, 80).has_point(pos):
			_use_potion()
		elif Rect2(1100, 560, 140, 80).has_point(pos):
			_flee()
	elif state == State.RESULT:
		state = State.TOWN

func _attack(kind: int) -> void:
	if player_attack_cd > 0:
		return
	var dmg = 0
	if kind == 1:
		dmg = 10 + weapon_lvl * 4
		player_attack_cd = 0.5
		combat_log.append("Quick strike: %d" % dmg)
	else:
		dmg = 18 + weapon_lvl * 6
		player_attack_cd = 1.0
		combat_log.append("Heavy blow: %d" % dmg)
	if enemy_type == "armored":
		dmg = int(dmg * 0.7)
	if enemy_type == "evasive" and rng.randf() < 0.3:
		combat_log.append("She dodged!")
		dmg = 0
	enemy_hp -= dmg
	enemy_flash = 0.25
	combat_flash = 0.15
	if combat_log.size() > 4:
		combat_log.pop_front()

func _use_potion() -> void:
	if potions > 0 and hp < max_hp:
		potions -= 1
		hp = min(max_hp, hp + 40)
		combat_log.append("Potion: +40 HP")
		if combat_log.size() > 4:
			combat_log.pop_front()

func _flee() -> void:
	state = State.TOWN
	hp = max(1, hp - 15)
	combat_log = []

func _draw() -> void:
	if state == State.TITLE:
		_draw_title()
	elif state == State.TOWN:
		_draw_town()
	elif state == State.HUNT:
		_draw_hunt()
	elif state == State.COMBAT:
		_draw_combat()
	elif state == State.RESULT:
		_draw_result()

func _draw_title() -> void:
	draw_texture_rect(TITLE_TEX, Rect2(0, 0, 1280, 720), false)
	# dark vignette
	draw_rect(Rect2(0, 0, 1280, 720), Color(0, 0, 0, 0.35))
	# title panel
	var pr = Rect2(240, 180, 800, 360)
	draw_rect(pr, Color(0.1, 0.05, 0.06, 0.85))
	draw_rect(pr, PAL.border, false, 4)
	draw_string(font, Vector2(280, 280), "DUSTBOUND", HORIZONTAL_ALIGNMENT_LEFT, -1, TITLE_SIZE, PAL.gold)
	draw_string(font, Vector2(280, 330), "Bounty of the Broken Frontier", HORIZONTAL_ALIGNMENT_LEFT, -1, SUB_SIZE, PAL.text)
	draw_string(font, Vector2(280, 400), "A lone hunter. A lawless land.", HORIZONTAL_ALIGNMENT_LEFT, -1, FONT_SIZE, PAL.dim)
	draw_string(font, Vector2(280, 440), "Pick contracts. Track marks. Survive.", HORIZONTAL_ALIGNMENT_LEFT, -1, FONT_SIZE, PAL.dim)
	var pulse = 0.6 + 0.4 * sin(t * 3.0)
	draw_string(font, Vector2(280, 510), "Press ENTER or click to begin", HORIZONTAL_ALIGNMENT_LEFT, -1, SUB_SIZE, Color(PAL.gold.r, PAL.gold.g, PAL.gold.b, pulse))
	# hunter silhouette
	draw_texture_rect(HUNTER_TEX, Rect2(880, 380, 120, 160), false)

func _draw_town() -> void:
	draw_rect(Rect2(0, 0, 1280, 720), PAL.bg)
	# ground
	draw_rect(Rect2(0, 140, 1280, 580), Color("#2a1a12"))
	# header
	draw_rect(Rect2(0, 0, 1280, 120), PAL.panel)
	draw_rect(Rect2(0, 116, 1280, 4), PAL.border)
	draw_string(font, Vector2(40, 50), "DUSTBOUND", HORIZONTAL_ALIGNMENT_LEFT, -1, 36, PAL.gold)
	draw_string(font, Vector2(40, 90), "Frontier Town — The Rusty Spur", HORIZONTAL_ALIGNMENT_LEFT, -1, FONT_SIZE, PAL.dim)
	# stats
	draw_string(font, Vector2(700, 50), "Gold: %d" % gold, HORIZONTAL_ALIGNMENT_LEFT, -1, FONT_SIZE, PAL.gold)
	draw_string(font, Vector2(700, 90), "HP: %d/%d  Potions: %d" % [hp, max_hp, potions], HORIZONTAL_ALIGNMENT_LEFT, -1, FONT_SIZE, PAL.text)
	draw_string(font, Vector2(1000, 50), "Wpn Lv%d  Arm Lv%d" % [weapon_lvl, armor_lvl], HORIZONTAL_ALIGNMENT_LEFT, -1, FONT_SIZE, PAL.text)
	# board
	draw_texture_rect(BOARD_TEX, Rect2(40, 150, 200, 160), false)
	draw_string(font, Vector2(60, 340), "BOUNTY BOARD", HORIZONTAL_ALIGNMENT_LEFT, -1, 28, PAL.gold)
	# bounty cards
	if bounties.size() == 0:
		draw_string(font, Vector2(60, 400), "No bounties remain. The frontier is quiet.", HORIZONTAL_ALIGNMENT_LEFT, -1, FONT_SIZE, PAL.dim)
	for i in range(bounties.size()):
		var b = bounties[i]
		var r = Rect2(60, 360 + i * 70, 700, 60)
		var sel = (i == selected_bounty)
		draw_rect(r, PAL.panel_light if sel else PAL.panel)
		draw_rect(r, PAL.border if sel else Color("#6a4a2a"), false, 3 if sel else 2)
		draw_string(font, Vector2(80, 398 + i * 70), b.get("name", ""), HORIZONTAL_ALIGNMENT_LEFT, -1, FONT_SIZE, PAL.text)
		var stars = ""
		for s in range(b.get("diff", 1)):
			stars += "*"
		draw_string(font, Vector2(420, 398 + i * 70), stars, HORIZONTAL_ALIGNMENT_LEFT, -1, FONT_SIZE, PAL.danger)
		draw_string(font, Vector2(560, 398 + i * 70), "%d g" % b.get("reward", 0), HORIZONTAL_ALIGNMENT_LEFT, -1, FONT_SIZE, PAL.gold)
	# side panel
	draw_rect(Rect2(800, 150, 440, 540), PAL.panel)
	draw_rect(Rect2(800, 150, 440, 540), PAL.border, false, 3)
	draw_string(font, Vector2(820, 190), "SUPPLIES & SERVICES", HORIZONTAL_ALIGNMENT_LEFT, -1, 26, PAL.gold)
	var services = [
		["H — Heal (30g)", 200],
		["P — Buy Potion (20g)", 280],
		["W — Upgrade Weapon (50g)", 360],
		["A — Upgrade Armor (50g)", 440],
	]
	for s in services:
		var r = Rect2(820, s[1], 380, 60)
		draw_rect(r, PAL.panel_light)
		draw_rect(r, PAL.border, false, 2)
		draw_string(font, Vector2(840, s[1] + 40), s[0], HORIZONTAL_ALIGNMENT_LEFT, -1, FONT_SIZE, PAL.text)
	draw_string(font, Vector2(820, 560), "Select a bounty with UP/DOWN", HORIZONTAL_ALIGNMENT_LEFT, -1, 22, PAL.dim)
	draw_string(font, Vector2(820, 590), "ENTER to accept the hunt", HORIZONTAL_ALIGNMENT_LEFT, -1, 22, PAL.dim)
	draw_string(font, Vector2(820, 640), "HP: %d/%d" % [hp, max_hp], HORIZONTAL_ALIGNMENT_LEFT, -1, FONT_SIZE, PAL.text)
	# hp bar
	var hp_ratio = float(hp) / float(max_hp)
	draw_rect(Rect2(820, 650, 380, 20), Color("#1a0d12"))
	draw_rect(Rect2(820, 650, 380 * hp_ratio, 20), PAL.good if hp_ratio > 0.4 else PAL.danger)

func _draw_hunt() -> void:
	draw_texture_rect(REGION_TEX, Rect2(0, 0, 1280, 720), false)
	draw_rect(Rect2(0, 0, 1280, 720), Color(0, 0, 0, 0.25))
	# header
	draw_rect(Rect2(0, 0, 1280, 100), Color(0.1, 0.05, 0.06, 0.9))
	draw_rect(Rect2(0, 96, 1280, 4), PAL.border)
	draw_string(font, Vector2(40, 45), "HUNTING: %s" % active_bounty.get("name", ""), HORIZONTAL_ALIGNMENT_LEFT, -1, 32, PAL.gold)
	draw_string(font, Vector2(40, 82), "Region: %s" % hunt_region, HORIZONTAL_ALIGNMENT_LEFT, -1, FONT_SIZE, PAL.dim)
	draw_string(font, Vector2(900, 45), "HP: %d/%d" % [hp, max_hp], HORIZONTAL_ALIGNMENT_LEFT, -1, FONT_SIZE, PAL.text)
	# compass
	var cx = 640.0
	var cy = 360.0
	draw_circle(Vector2(cx, cy), 120, Color(0.1, 0.05, 0.06, 0.8))
	draw_arc(Vector2(cx, cy), 120, 0, TAU, 48, PAL.border, 4)
	draw_arc(Vector2(cx, cy), 100, 0, TAU, 48, Color("#6a4a2a"), 2)
	# needle
	var angle = -PI / 2 + sin(t * 0.8) * 0.3
	var tip = Vector2(cx, cy) + Vector2(cos(angle), sin(angle)) * 90
	draw_line(Vector2(cx, cy), tip, PAL.danger, 6)
	draw_circle(tip, 10, PAL.danger)
	draw_circle(Vector2(cx, cy), 8, PAL.gold)
	# progress
	var pr = Rect2(340, 560, 600, 40)
	draw_rect(pr, Color(0.1, 0.05, 0.06, 0.9))
	draw_rect(pr, PAL.border, false, 3)
	var ratio = hunt_progress / hunt_distance
	draw_rect(Rect2(340, 560, 600 * ratio, 40), PAL.accent)
	draw_string(font, Vector2(360, 590), "Tracking... %d%%" % int(ratio * 100), HORIZONTAL_ALIGNMENT_LEFT, -1, FONT_SIZE, PAL.text)
	# hunter marker
	var hx = 340 + 600 * ratio
	draw_texture_rect(HUNTER_TEX, Rect2(hx - 30, 500, 60, 80), false)
	# log
	for i in range(combat_log.size()):
		draw_string(font, Vector2(40, 640 + i * 24), combat_log[i], HORIZONTAL_ALIGNMENT_LEFT, -1, 20, PAL.dim)

func _draw_combat() -> void:
	draw_texture_rect(REGION_TEX, Rect2(0, 0, 1280, 720), false)
	draw_rect(Rect2(0, 0, 1280, 720), Color(0, 0, 0, 0.4))
	if combat_flash > 0:
		draw_rect(Rect2(0, 0, 1280, 720), Color(1, 0.9, 0.6, combat_flash * 0.5))
	# header
	draw_rect(Rect2(0, 0, 1280, 100), Color(0.1, 0.05, 0.06, 0.9))
	draw_rect(Rect2(0, 96, 1280, 4), PAL.border)
	draw_string(font, Vector2(40, 45), "CONFRONTATION", HORIZONTAL_ALIGNMENT_LEFT, -1, 32, PAL.danger)
	draw_string(font, Vector2(40, 82), enemy_name, HORIZONTAL_ALIGNMENT_LEFT, -1, FONT_SIZE, PAL.text)
	# enemy
	var ex = 900.0
	var ey = 320.0
	var ecol = Color.WHITE
	if enemy_flash > 0:
		ecol = Color(1, 0.5, 0.5)
	draw_texture_rect(BANDIT_TEX, Rect2(ex - 60, ey - 80, 120, 160), false, ecol)
	# enemy hp bar
	draw_rect(Rect2(760, 420, 280, 24), Color("#1a0d12"))
	var ehp_ratio = float(enemy_hp) / float(enemy_max_hp)
	draw_rect(Rect2(760, 420, 280 * ehp_ratio, 24), PAL.danger)
	draw_rect(Rect2(760, 420, 280, 24), PAL.border, false, 2)
	draw_string(font, Vector2(760, 470), "%s  %d/%d" % [enemy_name, enemy_hp, enemy_max_hp], HORIZONTAL_ALIGNMENT_LEFT, -1, 22, PAL.text)
	# telegraph
	if enemy_telegraph > 0:
		var pulse = 0.5 + 0.5 * sin(t * 20)
		draw_string(font, Vector2(760, 510), "! INCOMING ATTACK !", HORIZONTAL_ALIGNMENT_LEFT, -1, 26, Color(1, 0.3, 0.2, pulse))
	# player
	var px = 340.0
	var py = 320.0
	var pcol = Color.WHITE
	if player_flash > 0:
		pcol = Color(1, 0.5, 0.5)
	draw_texture_rect(HUNTER_TEX, Rect2(px - 60, py - 80, 120, 160), false, pcol)
	# player hp
	draw_rect(Rect2(200, 420, 280, 24), Color("#1a0d12"))
	var php_ratio = float(hp) / float(max_hp)
	draw_rect(Rect2(200, 420, 280 * php_ratio, 24), PAL.good if php_ratio > 0.4 else PAL.danger)
	draw_rect(Rect2(200, 420, 280, 24), PAL.border, false, 2)
	draw_string(font, Vector2(200, 470), "Hunter  %d/%d" % [hp, max_hp], HORIZONTAL_ALIGNMENT_LEFT, -1, 22, PAL.text)
	# combat log
	draw_rect(Rect2(40, 100, 500, 140), Color(0.1, 0.05, 0.06, 0.8))
	draw_rect(Rect2(40, 100, 500, 140), PAL.border, false, 2)
	for i in range(combat_log.size()):
		draw_string(font, Vector2(60, 135 + i * 28), combat_log[i], HORIZONTAL_ALIGNMENT_LEFT, -1, 20, PAL.text)
	# action buttons
	var actions = [
		["1 — Quick Strike", 200, PAL.panel_light],
		["2 — Heavy Blow", 500, PAL.panel_light],
		["3 — Potion (%d)" % potions, 800, PAL.panel_light],
		["ESC — Flee", 1100, Color("#5a2a2a")],
	]
	for a in actions:
		var r = Rect2(a[1], 560, 260 if a[1] < 1100 else 140, 80)
		draw_rect(r, a[2])
		draw_rect(r, PAL.border, false, 3)
		draw_string(font, Vector2(a[1] + 20, 610), a[0], HORIZONTAL_ALIGNMENT_LEFT, -1, 22, PAL.text)
	# cooldown
	if player_attack_cd > 0:
		draw_string(font, Vector2(200, 540), "Recovering...", HORIZONTAL_ALIGNMENT_LEFT, -1, 20, PAL.dim)

func _draw_result() -> void:
	draw_texture_rect(TITLE_TEX, Rect2(0, 0, 1280, 720), false)
	draw_rect(Rect2(0, 0, 1280, 720), Color(0, 0, 0, 0.6))
	var pr = Rect2(340, 200, 600, 320)
	draw_rect(pr, Color(0.1, 0.05, 0.06, 0.95))
	draw_rect(pr, PAL.border, false, 4)
	if combat_result == "win":
		draw_string(font, Vector2(380, 280), "BOUNTY CLAIMED", HORIZONTAL_ALIGNMENT_LEFT, -1, 44, PAL.gold)
		draw_string(font, Vector2(380, 340), result_msg, HORIZONTAL_ALIGNMENT_LEFT, -1, FONT_SIZE, PAL.text)
		draw_string(font, Vector2(380, 400), "+%d Gold" % result_gold, HORIZONTAL_ALIGNMENT_LEFT, -1, 36, PAL.gold)
	else:
		draw_string(font, Vector2(380, 280), "HUNT FAILED", HORIZONTAL_ALIGNMENT_LEFT, -1, 44, PAL.danger)
		draw_string(font, Vector2(380, 340), result_msg, HORIZONTAL_ALIGNMENT_LEFT, -1, FONT_SIZE, PAL.text)
		draw_string(font, Vector2(380, 400), "You limp back to town.", HORIZONTAL_ALIGNMENT_LEFT, -1, FONT_SIZE, PAL.dim)
	draw_string(font, Vector2(380, 480), "Press ENTER to return to town", HORIZONTAL_ALIGNMENT_LEFT, -1, 22, PAL.dim)