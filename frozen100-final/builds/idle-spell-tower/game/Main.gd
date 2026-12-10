extends Node2D

const TOWER_SVG = preload("res://assets/authored/tower.svg")
const CRYSTAL_SVG = preload("res://assets/authored/crystal.svg")
const MONSTER_SVG = preload("res://assets/authored/monster.svg")
const SPELLBOOK_SVG = preload("res://assets/authored/spellbook.svg")

const VIEW_W = 1280.0
const VIEW_H = 720.0

const COL_BG = Color(0.04, 0.04, 0.14)
const COL_PANEL = Color(0.10, 0.08, 0.22)
const COL_PANEL_LIGHT = Color(0.16, 0.13, 0.32)
const COL_BORDER = Color(0.45, 0.30, 0.75)
const COL_GOLD = Color(0.95, 0.80, 0.35)
const COL_MANA = Color(0.45, 0.85, 1.0)
const COL_TEXT = Color(0.92, 0.90, 1.0)
const COL_DIM = Color(0.60, 0.58, 0.75)
const COL_GREEN = Color(0.40, 0.90, 0.55)
const COL_RED = Color(0.95, 0.35, 0.40)
const COL_PURPLE = Color(0.70, 0.45, 1.0)

const FLOOR_TYPES = ["Mana Well", "Crystal Vault", "Spell Lab", "Auto-Caster", "Arcane Amplifier"]
const FLOOR_COLORS = [Color(0.30, 0.70, 1.0), Color(0.60, 0.40, 1.0), Color(0.90, 0.50, 0.90), Color(0.95, 0.40, 0.40), Color(0.95, 0.80, 0.35)]
const FLOOR_BASE_COST = [10.0, 25.0, 60.0, 120.0, 250.0]
const FLOOR_MANA_RATE = [1.0, 0.0, 0.0, 0.0, 0.0]
const MAX_FLOORS = 12

const SPELLS = [
	{"name": "Spark Bolt", "cost": 15.0, "time": 3.0, "dmg": 8.0, "tier": 0},
	{"name": "Frost Lance", "cost": 40.0, "time": 5.0, "dmg": 18.0, "tier": 0},
	{"name": "Flame Wave", "cost": 90.0, "time": 7.0, "dmg": 35.0, "tier": 1},
	{"name": "Void Rift", "cost": 200.0, "time": 10.0, "dmg": 70.0, "tier": 1},
	{"name": "Star Fall", "cost": 450.0, "time": 14.0, "dmg": 150.0, "tier": 2},
]

var state = "title"
var mana = 0.0
var mana_rate = 1.0
var total_mana_earned = 0.0
var floors = []
var monsters = []
var projectiles = []
var particles = []
var floaters = []
var researched = []
var research_progress = {}
var active_research = -1
var prestige_count = 0
var prestige_mult = 1.0
var time_acc = 0.0
var spawn_timer = 3.0
var monster_id = 0
var crystal_pulse = 0.0
var tower_glow = 0.0
var message = ""
var message_timer = 0.0
var rng = RandomNumberGenerator.new()
var font = null
var title_btn_rect = Rect2(490, 440, 300, 70)
var build_btn_rect = Rect2(1010, 620, 250, 70)
var research_btn_rect = Rect2(1010, 540, 250, 70)
var prestige_btn_rect = Rect2(1010, 460, 250, 70)
var crystal_rect = Rect2(560, 560, 160, 160)
var floor_rects = []
var spell_rects = []
var hover_floor = -1
var hover_spell = -1
var hover_crystal = false
var hover_build = false
var hover_research = false
var hover_prestige = false
var hover_title_btn = false
var screen_shake = 0.0
var flash = 0.0

func _ready():
	rng.seed = 12345
	font = ThemeDB.fallback_font
	var args = OS.get_cmdline_user_args()
	var scenario = ""
	for i in range(args.size()):
		if args[i] == "--scenario" and i + 1 < args.size():
			scenario = args[i + 1]
	if scenario == "midgame":
		_setup_midgame()
	elif scenario == "prestige_ready":
		_setup_prestige_ready()
	else:
		state = "title"
	_setup_floor_rects()

func _setup_midgame():
	state = "play"
	mana = 500.0
	prestige_count = 1
	prestige_mult = 1.5
	mana_rate = 3.0
	for i in range(5):
		_add_floor(i % 5)
	researched = [0, 1]
	active_research = -1
	spawn_timer = 2.0

func _setup_prestige_ready():
	state = "play"
	mana = 5000.0
	prestige_count = 2
	prestige_mult = 2.0
	mana_rate = 8.0
	for i in range(MAX_FLOORS):
		_add_floor(i % 5)
	researched = [0, 1, 2, 3]
	active_research = -1
	spawn_timer = 1.5

func _add_floor(ftype):
	if floors.size() >= MAX_FLOORS:
		return
	floors.append({"type": ftype, "level": 1, "cast_timer": 0.0, "spell": -1})
	_recalc_rate()

func _recalc_rate():
	var base = 0.0
	for f in floors:
		if f.type == 0:
			base += FLOOR_MANA_RATE[0] * f.level
		elif f.type == 4:
			base += 0.5 * f.level
	mana_rate = (1.0 + base) * prestige_mult

func _setup_floor_rects():
	floor_rects.clear()
	var n = floors.size()
	for i in range(n):
		var y = 560.0 - (i + 1) * 42.0
		floor_rects.append(Rect2(80, y, 340, 38))

func _process(delta):
	time_acc += delta
	crystal_pulse += delta * 2.0
	tower_glow += delta
	if message_timer > 0:
		message_timer -= delta
	if screen_shake > 0:
		screen_shake -= delta * 3.0
	if flash > 0:
		flash -= delta * 2.0
	if state == "play":
		_update_play(delta)
	_update_particles(delta)
	queue_redraw()

func _update_play(delta):
	mana += mana_rate * delta
	total_mana_earned += mana_rate * delta
	if active_research >= 0:
		var key = str(active_research)
		research_progress[key] = research_progress.get(key, 0.0) + delta
		if research_progress[key] >= SPELLS[active_research].time:
			researched.append(active_research)
			active_research = -1
			_show_message("Spell researched!")
			flash = 1.0
	spawn_timer -= delta
	if spawn_timer <= 0:
		_spawn_monster()
		spawn_timer = max(1.5, 4.0 - floors.size() * 0.2)
	for m in monsters:
		m.x -= m.speed * delta
		if m.x < 440:
			m.x = 440
			m.attack_timer -= delta
			if m.attack_timer <= 0:
				m.attack_timer = 1.5
				mana = max(0, mana - 5)
				screen_shake = 0.5
	for f in floors:
		if f.type == 3:
			f.cast_timer -= delta
			if f.cast_timer <= 0:
				f.cast_timer = max(0.5, 2.0 - f.level * 0.2)
				_fire_caster(f)
	for p in projectiles:
		p.x += p.vx * delta
		p.y += p.vy * delta
		p.life -= delta
		for m in monsters:
			if m.hp > 0 and abs(p.x - m.x) < 30 and abs(p.y - m.y) < 30:
				m.hp -= p.dmg
				p.life = 0
				_spawn_hit_particles(m.x, m.y)
				if m.hp <= 0:
					mana += m.reward
					total_mana_earned += m.reward
					_add_floater(m.x, m.y, "+%d" % int(m.reward), COL_MANA)
					_spawn_death_particles(m.x, m.y)
				break
	monsters = monsters.filter(func(m): return m.hp > 0)
	projectiles = projectiles.filter(func(p): return p.life > 0)

func _fire_caster(f):
	var spell_idx = f.spell
	if spell_idx < 0 or not researched.has(spell_idx):
		spell_idx = 0 if researched.has(0) else -1
	if spell_idx < 0:
		return
	var target = null
	for m in monsters:
		if m.hp > 0:
			target = m
			break
	if target == null:
		return
	var dmg = SPELLS[spell_idx].dmg * (1.0 + f.level * 0.3) * prestige_mult
	var dx = target.x - 420
	var dy = target.y - (560 - floors.find(f) * 42 - 20)
	var dist = sqrt(dx * dx + dy * dy)
	if dist < 1:
		dist = 1
	projectiles.append({"x": 420.0, "y": 560.0 - floors.find(f) * 42 - 20, "vx": dx / dist * 400, "vy": dy / dist * 400, "dmg": dmg, "life": 2.0, "color": FLOOR_COLORS[3]})

func _spawn_monster():
	var hp = 20.0 + floors.size() * 8.0 + prestige_count * 15.0
	var reward = 5.0 + floors.size() * 2.0 + prestige_count * 3.0
	monsters.append({"x": 900.0 + rng.randf() * 100, "y": 560.0 - rng.randf() * 40, "hp": hp, "max_hp": hp, "speed": 15.0 + rng.randf() * 10.0, "reward": reward, "attack_timer": 1.5, "id": monster_id})
	monster_id += 1

func _spawn_hit_particles(x, y):
	for i in range(6):
		var a = rng.randf() * TAU
		var s = 50.0 + rng.randf() * 100.0
		particles.append({"x": x, "y": y, "vx": cos(a) * s, "vy": sin(a) * s, "life": 0.5, "max_life": 0.5, "color": COL_MANA, "size": 4.0})

func _spawn_death_particles(x, y):
	for i in range(12):
		var a = rng.randf() * TAU
		var s = 80.0 + rng.randf() * 150.0
		particles.append({"x": x, "y": y, "vx": cos(a) * s, "vy": sin(a) * s, "life": 0.8, "max_life": 0.8, "color": COL_GOLD, "size": 5.0})

func _add_floater(x, y, text, color):
	floaters.append({"x": x, "y": y, "text": text, "color": color, "life": 1.2, "max_life": 1.2})

func _update_particles(delta):
	for p in particles:
		p.x += p.vx * delta
		p.y += p.vy * delta
		p.vy += 100 * delta
		p.life -= delta
	particles = particles.filter(func(p): return p.life > 0)
	for f in floaters:
		f.y -= 40 * delta
		f.life -= delta
	floaters = floaters.filter(func(f): return f.life > 0)

func _show_message(msg):
	message = msg
	message_timer = 2.0

func _input(event):
	if event is InputEventMouseMotion:
		_update_hover(event.position)
	elif event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
		_handle_click(event.position)
	elif event is InputEventKey and event.pressed and not event.echo:
		_handle_key(event.keycode)

func _update_hover(pos):
	hover_crystal = crystal_rect.has_point(pos)
	hover_build = build_btn_rect.has_point(pos)
	hover_research = research_btn_rect.has_point(pos)
	hover_prestige = prestige_btn_rect.has_point(pos)
	hover_title_btn = title_btn_rect.has_point(pos)
	hover_floor = -1
	for i in range(floor_rects.size()):
		if floor_rects[i].has_point(pos):
			hover_floor = i
	hover_spell = -1
	for i in range(spell_rects.size()):
		if spell_rects[i].has_point(pos):
			hover_spell = i

func _handle_click(pos):
	if state == "title":
		if title_btn_rect.has_point(pos):
			state = "play"
			_setup_floor_rects()
		return
	if state == "play":
		if crystal_rect.has_point(pos):
			var burst = 5.0 * prestige_mult
			mana += burst
			total_mana_earned += burst
			crystal_pulse = 0.0
			_add_floater(640, 540, "+%d" % int(burst), COL_MANA)
			_spawn_hit_particles(640, 600)
			return
		if build_btn_rect.has_point(pos):
			_try_build()
			return
		if research_btn_rect.has_point(pos):
			_try_research()
			return
		if prestige_btn_rect.has_point(pos):
			_try_prestige()
			return
		for i in range(spell_rects.size()):
			if spell_rects[i].has_point(pos):
				_select_spell(i)
				return
		for i in range(floor_rects.size()):
			if floor_rects[i].has_point(pos):
				_cycle_floor_spell(i)
				return

func _handle_key(key):
	if state == "title":
		if key == KEY_ENTER or key == KEY_SPACE:
			state = "play"
			_setup_floor_rects()
		return
	if state == "play":
		if key == KEY_SPACE:
			var burst = 5.0 * prestige_mult
			mana += burst
			total_mana_earned += burst
			crystal_pulse = 0.0
			_add_floater(640, 540, "+%d" % int(burst), COL_MANA)
		elif key == KEY_B:
			_try_build()
		elif key == KEY_R:
			_try_research()
		elif key == KEY_P:
			_try_prestige()
		elif key >= KEY_1 and key <= KEY_5:
			_select_spell(key - KEY_1)

func _try_build():
	if floors.size() >= MAX_FLOORS:
		_show_message("Tower at max height!")
		return
	var cost = _next_floor_cost()
	if mana < cost:
		_show_message("Not enough mana!")
		return
	mana -= cost
	var ftype = floors.size() % 5
	_add_floor(ftype)
	_setup_floor_rects()
	_show_message("Built " + FLOOR_TYPES[ftype] + "!")
	flash = 0.8
	tower_glow = 0.0

func _next_floor_cost():
	var n = floors.size()
	return FLOOR_BASE_COST[n % 5] * pow(1.6, n) * prestige_mult

func _try_research():
	if active_research >= 0:
		_show_message("Already researching!")
		return
	for i in range(SPELLS.size()):
		if not researched.has(i) and mana >= SPELLS[i].cost:
			mana -= SPELLS[i].cost
			active_research = i
			research_progress[str(i)] = 0.0
			_show_message("Researching " + SPELLS[i].name + "...")
			return
	_show_message("Cannot research yet!")

func _try_prestige():
	if floors.size() < MAX_FLOORS:
		_show_message("Need max floors to prestige!")
		return
	prestige_count += 1
	prestige_mult = 1.0 + prestige_count * 0.5
	floors.clear()
	researched.clear()
	research_progress.clear()
	active_research = -1
	mana = 0.0
	monsters.clear()
	projectiles.clear()
	_add_floor(0)
	_setup_floor_rects()
	_show_message("Prestige! Tower rebuilt higher!")
	flash = 1.0
	screen_shake = 1.0

func _select_spell(idx):
	if idx >= SPELLS.size():
		return
	if not researched.has(idx):
		_show_message("Research " + SPELLS[idx].name + " first!")
		return
	for f in floors:
		if f.type == 3:
			f.spell = idx
			_show_message("Casters assigned " + SPELLS[idx].name)
			return
	_show_message("No auto-casters built!")

func _cycle_floor_spell(idx):
	if idx >= floors.size():
		return
	var f = floors[idx]
	if f.type != 3:
		return
	var next = f.spell + 1
	while next < SPELLS.size() and not researched.has(next):
		next += 1
	if next >= SPELLS.size():
		next = -1
		for i in range(SPELLS.size()):
			if researched.has(i):
				next = i
				break
	f.spell = next
	if next >= 0:
		_show_message("Floor " + str(idx + 1) + ": " + SPELLS[next].name)

func _draw():
	var shake = Vector2.ZERO
	if screen_shake > 0:
		shake = Vector2(rng.randf_range(-4, 4) * screen_shake, rng.randf_range(-4, 4) * screen_shake)
	draw_set_transform(shake)
	if state == "title":
		_draw_title()
	else:
		_draw_play()
	draw_set_transform(Vector2.ZERO)

func _draw_title():
	draw_rect(Rect2(0, 0, VIEW_W, VIEW_H), COL_BG)
	for i in range(60):
		var sx = fmod(i * 137.5, VIEW_W)
		var sy = fmod(i * 89.3, VIEW_H * 0.7)
		var tw = 0.5 + 0.5 * sin(time_acc * 2 + i)
		draw_circle(Vector2(sx, sy), 1.5 + tw, Color(1, 1, 1, 0.3 + tw * 0.4))
	draw_texture_rect(TOWER_SVG, Rect2(460, 40, 360, 560), false)
	for i in range(8):
		var py = fmod(time_acc * 40 + i * 70, 560)
		var px = 640 + sin(time_acc + i) * 60
		draw_circle(Vector2(px, 600 - py), 3, Color(0.5, 0.85, 1.0, 0.6))
	draw_string(font, Vector2(0, 120), "ARCANE SPIRE", HORIZONTAL_ALIGNMENT_CENTER, VIEW_W, 64, COL_GOLD)
	draw_string(font, Vector2(0, 170), "Idle Spell Tower", HORIZONTAL_ALIGNMENT_CENTER, VIEW_W, 28, COL_MANA)
	var btn_col = COL_PANEL_LIGHT if hover_title_btn else COL_PANEL
	draw_rect(title_btn_rect, btn_col)
	draw_rect(title_btn_rect, COL_BORDER, false, 3)
	var glow = 0.5 + 0.5 * sin(time_acc * 3)
	draw_rect(title_btn_rect.grow(4), Color(COL_MANA.r, COL_MANA.g, COL_MANA.b, glow * 0.3), false, 2)
	draw_string(font, Vector2(title_btn_rect.position.x, title_btn_rect.position.y + 46), "ENTER THE TOWER", HORIZONTAL_ALIGNMENT_CENTER, title_btn_rect.size.x, 28, COL_TEXT)
	draw_string(font, Vector2(0, 680), "Click crystal to gather mana  |  Build floors  |  Research spells  |  Prestige", HORIZONTAL_ALIGNMENT_CENTER, VIEW_W, 22, COL_DIM)

func _draw_play():
	draw_rect(Rect2(0, 0, VIEW_W, VIEW_H), COL_BG)
	for i in range(40):
		var sx = fmod(i * 173.7, VIEW_W)
		var sy = fmod(i * 97.1, VIEW_H * 0.6)
		var tw = 0.5 + 0.5 * sin(time_acc * 1.5 + i * 0.7)
		draw_circle(Vector2(sx, sy), 1.2 + tw * 0.8, Color(1, 1, 1, 0.2 + tw * 0.3))
	_draw_tower()
	_draw_monsters()
	_draw_projectiles()
	_draw_particles()
	_draw_crystal()
	_draw_hud()
	_draw_buttons()
	_draw_spell_panel()
	_draw_floaters()
	if message_timer > 0:
		var alpha = min(1.0, message_timer)
		draw_rect(Rect2(340, 30, 600, 50), Color(COL_PANEL.r, COL_PANEL.g, COL_PANEL.b, alpha * 0.9))
		draw_rect(Rect2(340, 30, 600, 50), Color(COL_BORDER.r, COL_BORDER.g, COL_BORDER.b, alpha), false, 2)
		draw_string(font, Vector2(340, 64), message, HORIZONTAL_ALIGNMENT_CENTER, 600, 24, Color(COL_TEXT.r, COL_TEXT.g, COL_TEXT.b, alpha))
	if flash > 0:
		draw_rect(Rect2(0, 0, VIEW_W, VIEW_H), Color(1, 1, 1, flash * 0.15))

func _draw_tower():
	var base_y = 600.0
	var tower_h = floors.size() * 42.0
	var tower_rect = Rect2(200, base_y - tower_h - 40, 200, tower_h + 40)
	draw_rect(tower_rect, Color(0.12, 0.10, 0.25))
	draw_rect(tower_rect, COL_BORDER, false, 2)
	for i in range(floors.size()):
		var f = floors[i]
		var y = base_y - (i + 1) * 42.0
		var r = Rect2(210, y, 180, 38)
		var col = FLOOR_COLORS[f.type]
		draw_rect(r, Color(col.r * 0.3, col.g * 0.3, col.b * 0.3, 0.9))
		draw_rect(r, col, false, 2)
		draw_circle(Vector2(230, y + 19), 8, col)
		draw_string(font, Vector2(245, y + 26), FLOOR_TYPES[f.type], HORIZONTAL_ALIGNMENT_LEFT, 140, 18, COL_TEXT)
		if f.type == 3 and f.spell >= 0:
			draw_string(font, Vector2(245, y + 38), SPELLS[f.spell].name, HORIZONTAL_ALIGNMENT_LEFT, 140, 14, COL_GOLD)
		if hover_floor == i:
			draw_rect(r, Color(1, 1, 1, 0.15))
	var top_y = base_y - tower_h - 40
	draw_circle(Vector2(300, top_y), 20, Color(COL_PURPLE.r, COL_PURPLE.g, COL_PURPLE.b, 0.5 + 0.3 * sin(tower_glow * 2)))
	draw_circle(Vector2(300, top_y), 12, COL_PURPLE)
	draw_string(font, Vector2(200, base_y + 30), "Floors: %d / %d" % [floors.size(), MAX_FLOORS], HORIZONTAL_ALIGNMENT_CENTER, 200, 20, COL_DIM)

func _draw_monsters():
	for m in monsters:
		var tex_rect = Rect2(m.x - 30, m.y - 30, 60, 60)
		draw_texture_rect(MONSTER_SVG, tex_rect, false)
		var hp_ratio = m.hp / m.max_hp
		draw_rect(Rect2(m.x - 25, m.y - 42, 50, 6), Color(0.2, 0.1, 0.1))
		draw_rect(Rect2(m.x - 25, m.y - 42, 50 * hp_ratio, 6), COL_RED)

func _draw_projectiles():
	for p in projectiles:
		draw_circle(Vector2(p.x, p.y), 6, p.color)
		draw_circle(Vector2(p.x, p.y), 3, Color(1, 1, 1, 0.8))

func _draw_particles():
	for p in particles:
		var a = p.life / p.max_life
		draw_circle(Vector2(p.x, p.y), p.size * a, Color(p.color.r, p.color.g, p.color.b, a))

func _draw_crystal():
	var pulse = 1.0 + 0.1 * sin(crystal_pulse * 3)
	var r = crystal_rect
	var draw_r = Rect2(r.position.x + r.size.x * (1 - pulse) * 0.5, r.position.y + r.size.y * (1 - pulse) * 0.5, r.size.x * pulse, r.size.y * pulse)
	if hover_crystal:
		draw_circle(Vector2(640, 640), 90, Color(COL_MANA.r, COL_MANA.g, COL_MANA.b, 0.15))
	draw_texture_rect(CRYSTAL_SVG, draw_r, false)
	draw_string(font, Vector2(560, 740), "CLICK CRYSTAL", HORIZONTAL_ALIGNMENT_CENTER, 160, 18, COL_MANA)

func _draw_hud():
	draw_rect(Rect2(0, 0, VIEW_W, 90), Color(COL_PANEL.r, COL_PANEL.g, COL_PANEL.b, 0.95))
	draw_rect(Rect2(0, 88, VIEW_W, 3), COL_BORDER)
	draw_texture_rect(CRYSTAL_SVG, Rect2(20, 10, 70, 70), false)
	draw_string(font, Vector2(100, 45), "MANA", HORIZONTAL_ALIGNMENT_LEFT, 200, 22, COL_DIM)
	draw_string(font, Vector2(100, 80), _fmt_num(mana), HORIZONTAL_ALIGNMENT_LEFT, 300, 36, COL_MANA)
	draw_string(font, Vector2(420, 45), "RATE", HORIZONTAL_ALIGNMENT_LEFT, 100, 22, COL_DIM)
	draw_string(font, Vector2(420, 80), _fmt_num(mana_rate) + "/s", HORIZONTAL_ALIGNMENT_LEFT, 200, 32, COL_GREEN)
	draw_string(font, Vector2(680, 45), "PRESTIGE", HORIZONTAL_ALIGNMENT_LEFT, 150, 22, COL_DIM)
	draw_string(font, Vector2(680, 80), "x" + _fmt_num(prestige_mult) + " (P" + str(prestige_count) + ")", HORIZONTAL_ALIGNMENT_LEFT, 200, 32, COL_GOLD)
	draw_string(font, Vector2(960, 45), "FLOORS", HORIZONTAL_ALIGNMENT_LEFT, 100, 22, COL_DIM)
	draw_string(font, Vector2(960, 80), str(floors.size()) + "/" + str(MAX_FLOORS), HORIZONTAL_ALIGNMENT_LEFT, 100, 32, COL_TEXT)

func _draw_buttons():
	_draw_button(build_btn_rect, "BUILD FLOOR", _next_floor_cost(), hover_build, COL_GREEN)
	_draw_button(research_btn_rect, "RESEARCH", 0, hover_research, COL_PURPLE)
	var can_prestige = floors.size() >= MAX_FLOORS
	_draw_button(prestige_btn_rect, "PRESTIGE", 0, hover_prestige, COL_GOLD if can_prestige else COL_DIM)

func _draw_button(rect, label, cost, hover, col):
	var bg = COL_PANEL_LIGHT if hover else COL_PANEL
	draw_rect(rect, bg)
	draw_rect(rect, col, false, 3)
	if hover:
		draw_rect(rect.grow(3), Color(col.r, col.g, col.b, 0.3), false, 2)
	draw_string(font, Vector2(rect.position.x, rect.position.y + 30), label, HORIZONTAL_ALIGNMENT_CENTER, rect.size.x, 22, COL_TEXT)
	if cost > 0:
		draw_string(font, Vector2(rect.position.x, rect.position.y + 58), _fmt_num(cost) + " mana", HORIZONTAL_ALIGNMENT_CENTER, rect.size.x, 18, COL_MANA)

func _draw_spell_panel():
	var panel = Rect2(1010, 100, 250, 340)
	draw_rect(panel, Color(COL_PANEL.r, COL_PANEL.g, COL_PANEL.b, 0.9))
	draw_rect(panel, COL_BORDER, false, 2)
	draw_texture_rect(SPELLBOOK_SVG, Rect2(1080, 105, 60, 60), false)
	draw_string(font, Vector2(1010, 190), "SPELLS", HORIZONTAL_ALIGNMENT_CENTER, 250, 24, COL_GOLD)
	spell_rects.clear()
	for i in range(SPELLS.size()):
		var s = SPELLS[i]
		var y = 200 + i * 46
		var r = Rect2(1020, y, 230, 40)
		spell_rects.append(r)
		var is_res = researched.has(i)
		var is_active = active_research == i
		var bg = Color(0.15, 0.12, 0.28)
		if is_res:
			bg = Color(0.15, 0.25, 0.20)
		elif is_active:
			bg = Color(0.25, 0.15, 0.30)
		if hover_spell == i:
			bg = bg.lightened(0.15)
		draw_rect(r, bg)
		draw_rect(r, COL_GREEN if is_res else (COL_PURPLE if is_active else COL_DIM), false, 2)
		draw_string(font, Vector2(1028, y + 26), s.name, HORIZONTAL_ALIGNMENT_LEFT, 150, 18, COL_TEXT)
		if is_res:
			draw_string(font, Vector2(1180, y + 26), "READY", HORIZONTAL_ALIGNMENT_LEFT, 60, 16, COL_GREEN)
		elif is_active:
			var prog = research_progress.get(str(i), 0.0) / s.time
			draw_rect(Rect2(1180, y + 10, 60, 20), Color(0.1, 0.1, 0.2))
			draw_rect(Rect2(1180, y + 10, 60 * prog, 20), COL_PURPLE)
		else:
			draw_string(font, Vector2(1180, y + 26), _fmt_num(s.cost), HORIZONTAL_ALIGNMENT_LEFT, 60, 16, COL_MANA)

func _draw_floaters():
	for f in floaters:
		var a = f.life / f.max_life
		draw_string(font, Vector2(f.x - 50, f.y), f.text, HORIZONTAL_ALIGNMENT_CENTER, 100, 24, Color(f.color.r, f.color.g, f.color.b, a))

func _fmt_num(n):
	if n >= 1000000:
		return "%.1fM" % (n / 1000000.0)
	elif n >= 1000:
		return "%.1fK" % (n / 1000.0)
	else:
		return str(int(n))