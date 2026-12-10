extends Node2D

const RenderKit = preload("res://RenderKit.gd")
const SVG_LIGHTHOUSE = preload("res://assets/authored/lighthouse.svg")
const SVG_CREATURE = preload("res://assets/authored/creature.svg")
const SVG_SHIP = preload("res://assets/authored/ship.svg")
const SVG_LAMP = preload("res://assets/authored/lamp.svg")

const FLOORS = ["Lamp Room", "Quarters", "Fuel Store", "Dock"]
const FLOOR_Y = [120, 280, 440, 600]
const FLOOR_H = 150

var state = "title"
var scenario = ""
var t = 0.0
var rng = RandomNumberGenerator.new()

var floor_idx = 0
var fuel = 100.0
var lens_dirt = 0.0
var rotation_jam = 0.0
var beam_angle = 0.0
var beam_on = true
var brightness = 1.0
var night = 1
var ships_guided = 0
var ships_lost = 0
var guilt = 0
var creature_rage = 0.0
var whisper_timer = 0.0
var whisper_text = ""
var whisper_show = 0.0
var ships = []
var spawn_timer = 3.0
var supply_timer = 20.0
var tentacle_timer = 8.0
var tentacle_active = 0.0
var tentacle_floor = -1
var message = ""
var message_timer = 0.0
var game_over = false
var win = false
var night_timer = 0.0
var night_length = 45.0
var flash = 0.0
var shake = 0.0
var action_cooldown = 0.0
var buttons = []
var hover_btn = -1
var title_btn = Rect2(490, 520, 300, 70)
var restart_btn = Rect2(490, 560, 300, 70)
var dim_btn = Rect2(40, 660, 200, 50)
var bright_btn = Rect2(260, 660, 200, 50)
var action_btn = Rect2(1040, 660, 200, 50)

func _ready():
	rng.seed = 12345
	var args = OS.get_cmdline_user_args()
	for i in range(args.size()):
		if args[i] == "--scenario" and i + 1 < args.size():
			scenario = args[i + 1]
	if scenario != "":
		start_scenario(scenario)
	else:
		state = "title"

func start_scenario(s):
	state = "play"
	game_over = false
	win = false
	night = 1
	fuel = 100.0
	lens_dirt = 0.0
	rotation_jam = 0.0
	ships_guided = 0
	ships_lost = 0
	guilt = 0
	creature_rage = 0.0
	night_timer = 0.0
	floor_idx = 0
	ships.clear()
	spawn_timer = 2.0
	if s == "night1":
		night = 1
	elif s == "night2":
		night = 2
		fuel = 70.0
		creature_rage = 30.0
	elif s == "night3":
		night = 3
		fuel = 50.0
		creature_rage = 60.0
		lens_dirt = 30.0
	elif s == "final":
		night = 3
		fuel = 40.0
		creature_rage = 80.0
		night_timer = night_length - 15.0
	elif s == "creature":
		night = 2
		creature_rage = 70.0
		tentacle_active = 1.0
		tentacle_floor = 3
	elif s == "lowfuel":
		night = 2
		fuel = 15.0
		creature_rage = 40.0
	message = "Night %d begins. Keep the light burning." % night
	message_timer = 3.0

func _input(event):
	if state == "title":
		if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
			if title_btn.has_point(event.position):
				start_scenario("night1")
		if event is InputEventKey and event.pressed and event.keycode == KEY_ENTER:
			start_scenario("night1")
		return
	if state == "result":
		if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
			if restart_btn.has_point(event.position):
				state = "title"
		if event is InputEventKey and event.pressed and event.keycode == KEY_ENTER:
			state = "title"
		return
	if state == "play":
		if event is InputEventKey and event.pressed:
			if event.keycode == KEY_UP or event.keycode == KEY_W:
				floor_idx = max(0, floor_idx - 1)
			elif event.keycode == KEY_DOWN or event.keycode == KEY_S:
				floor_idx = min(3, floor_idx + 1)
			elif event.keycode == KEY_SPACE:
				do_action()
			elif event.keycode == KEY_1:
				brightness = 1.0
			elif event.keycode == KEY_2:
				brightness = 0.5
			elif event.keycode == KEY_ESCAPE:
				state = "title"
		if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
			if dim_btn.has_point(event.position):
				brightness = 0.5
			elif bright_btn.has_point(event.position):
				brightness = 1.0
			elif action_btn.has_point(event.position):
				do_action()

func do_action():
	if action_cooldown > 0:
		return
	action_cooldown = 0.3
	if floor_idx == 0:
		if lens_dirt > 5:
			lens_dirt = max(0, lens_dirt - 40)
			message = "You clean the lens. The beam sharpens."
			message_timer = 2.0
		elif rotation_jam > 5:
			rotation_jam = max(0, rotation_jam - 50)
			message = "You free the rotation gear."
			message_timer = 2.0
		else:
			message = "The lamp hums. Nothing to fix."
			message_timer = 1.5
	elif floor_idx == 2:
		if fuel < 100:
			var add = min(30, 100 - fuel)
			fuel += add
			message = "Refueled +%d" % int(add)
			message_timer = 2.0
		else:
			message = "Fuel tank full."
			message_timer = 1.5
	elif floor_idx == 3:
		if tentacle_active > 0:
			tentacle_active = 0
			creature_rage = max(0, creature_rage - 20)
			message = "You hack at the tentacle. It recoils."
			message_timer = 2.0
			flash = 0.5
		else:
			message = "The dock is quiet... for now."
			message_timer = 1.5
	else:
		message = "You listen to the storm."
		message_timer = 1.5

func _process(delta):
	t += delta
	if state != "play":
		return
	if game_over:
		return
	action_cooldown = max(0, action_cooldown - delta)
	message_timer = max(0, message_timer - delta)
	flash = max(0, flash - delta * 2)
	shake = max(0, shake - delta * 3)
	whisper_show = max(0, whisper_show - delta)
	night_timer += delta
	beam_angle += delta * (1.2 if rotation_jam < 50 else 0.3)
	if beam_on:
		var drain = 0.6 * brightness
		fuel = max(0, fuel - drain * delta)
		if fuel <= 0:
			beam_on = false
			message = "The light dies. Darkness."
			message_timer = 3.0
	lens_dirt = min(100, lens_dirt + delta * (2.0 + night * 1.5))
	rotation_jam = min(100, rotation_jam + delta * (1.0 + night * 0.8))
	creature_rage = min(100, creature_rage + delta * (0.5 + night * 0.4))
	spawn_timer -= delta
	if spawn_timer <= 0:
		spawn_ship()
		spawn_timer = max(3.0, 8.0 - night * 1.5) + rng.randf() * 3.0
	supply_timer -= delta
	if supply_timer <= 0:
		fuel = min(100, fuel + 25)
		message = "Supply boat arrives! +25 fuel"
		message_timer = 2.5
		supply_timer = 25.0 + rng.randf() * 10.0
	tentacle_timer -= delta
	if tentacle_timer <= 0 and creature_rage > 40:
		tentacle_active = 1.0
		tentacle_floor = rng.randi_range(2, 3)
		tentacle_timer = 12.0 - night * 2.0
		message = "A tentacle reaches for the %s!" % FLOORS[tentacle_floor]
		message_timer = 2.5
		shake = 1.0
	if tentacle_active > 0:
		tentacle_active -= delta * 0.15
		if tentacle_active <= 0:
			tentacle_active = 0
			fuel = max(0, fuel - 10)
			message = "The tentacle damages the fuel line!"
			message_timer = 2.0
	whisper_timer -= delta
	if whisper_timer <= 0:
		whisper_timer = 8.0 + rng.randf() * 6.0
		var whispers = ["Extinguish the light...", "They don't need you.", "Come to the water.", "The dark is kind.", "Let it go out.", "We are waiting below."]
		whisper_text = whispers[rng.randi() % whispers.size()]
		whisper_show = 3.0
		creature_rage = min(100, creature_rage + 3)
	for s in ships:
		s.x += s.speed * delta
		if s.x > 1280:
			s.done = true
			if s.guided:
				ships_guided += 1
				message = "Ship passed safely!"
				message_timer = 2.0
			else:
				ships_lost += 1
				guilt += 1
				message = "A ship strikes the rocks..."
				message_timer = 2.5
				shake = 1.0
				flash = 0.6
		if not s.done and not s.guided:
			var beam_hits = beam_on and brightness > 0.3 and lens_dirt < 70
			if beam_hits:
				var beam_dir = Vector2(cos(beam_angle), sin(beam_angle))
				var to_ship = Vector2(s.x - 640, s.y - 360).normalized()
				if beam_dir.dot(to_ship) > 0.85:
					s.guided = true
					s.guided_timer = 1.0
	ships = ships.filter(func(s): return not s.done)
	if night_timer >= night_length:
		night_timer = 0
		night += 1
		if night > 3:
			game_over = true
			win = ships_lost <= 2
			state = "result"
		else:
			message = "Night %d. The storm deepens." % night
			message_timer = 3.0
			creature_rage = min(100, creature_rage + 10)
			fuel = min(100, fuel + 20)

func spawn_ship():
	var s = {
		"x": -60.0,
		"y": 300.0 + rng.randf() * 200.0,
		"speed": 40.0 + rng.randf() * 30.0,
		"guided": false,
		"guided_timer": 0.0,
		"done": false,
		"fake": rng.randf() < 0.2 and creature_rage > 50
	}
	ships.append(s)

func _draw():
	var font = ThemeDB.fallback_font
	if state == "title":
		draw_title(font)
	elif state == "play":
		draw_play(font)
	elif state == "result":
		draw_result(font)

func draw_title(font):
	RenderKit.draw_title(self, t)
	draw_texture_rect(SVG_LIGHTHOUSE, Rect2(430, 40, 420, 460), false)
	draw_string(font, Vector2(340, 560), "HORROR LIGHTHOUSE", HORIZONTAL_ALIGNMENT_CENTER, 600, 52, Color("#ffe9a8"))
	draw_string(font, Vector2(340, 600), "The Keeper's Vigil", HORIZONTAL_ALIGNMENT_CENTER, 600, 28, Color("#8a94a6"))
	RenderKit.draw_button(self, title_btn, true)
	draw_string(font, Vector2(title_btn.position.x, title_btn.position.y + 46), "BEGIN THE VIGIL", HORIZONTAL_ALIGNMENT_CENTER, title_btn.size.x, 28, Color("#0d1626"))
	draw_string(font, Vector2(340, 660), "Arrows/WASD move  |  SPACE act  |  1 bright  2 dim", HORIZONTAL_ALIGNMENT_CENTER, 600, 22, Color("#5a6a7a"))

func draw_play(font):
	var cam = Vector2(rng.randf_range(-shake, shake) * 8, rng.randf_range(-shake, shake) * 8)
	RenderKit.draw_facility(self, t, false)
	draw_set_transform(cam)
	draw_lighthouse(font)
	draw_ships()
	draw_creature()
	draw_set_transform(Vector2.ZERO)
	draw_hud(font)
	if whisper_show > 0:
		var a = min(1.0, whisper_show)
		draw_string(font, Vector2(340, 200), whisper_text, HORIZONTAL_ALIGNMENT_CENTER, 600, 34, Color(0.5, 1.0, 0.8, a))
	if message_timer > 0:
		RenderKit.draw_panel(self, Rect2(340, 620, 600, 50))
		draw_string(font, Vector2(340, 655), message, HORIZONTAL_ALIGNMENT_CENTER, 600, 24, Color("#ffe9a8"))
	if flash > 0:
		draw_rect(Rect2(0, 0, 1280, 720), Color(1, 0.3, 0.2, flash * 0.4))

func draw_lighthouse(font):
	var cx = 640
	draw_rect(Rect2(cx - 120, 60, 240, 600), Color("#1a1f28"))
	for i in range(4):
		var y = FLOOR_Y[i]
		var col = Color("#2b303a") if i != floor_idx else Color("#3a4a5a")
		draw_rect(Rect2(cx - 110, y, 220, FLOOR_H - 10), col)
		draw_rect(Rect2(cx - 110, y, 220, FLOOR_H - 10), Color("#8a94a6"), false, 3)
		draw_string(font, Vector2(cx - 100, y + 30), FLOORS[i], HORIZONTAL_ALIGNMENT_LEFT, 200, 22, Color("#c9d6e0"))
		if i == floor_idx:
			draw_rect(Rect2(cx - 110, y, 220, FLOOR_H - 10), Color("#ffe9a8"), false, 4)
	if floor_idx == 0:
		draw_texture_rect(SVG_LAMP, Rect2(cx - 50, 140, 100, 100), false)
		draw_beam(cx, 190)
		draw_string(font, Vector2(cx - 100, 260), "Lens: %d%%  Gear: %d%%" % [int(100 - lens_dirt), int(100 - rotation_jam)], HORIZONTAL_ALIGNMENT_LEFT, 200, 20, Color("#c9d6e0"))
	elif floor_idx == 2:
		draw_rect(Rect2(cx - 80, 480, 160, 80), Color("#0d1626"))
		draw_rect(Rect2(cx - 80, 480 + 80 * (1 - fuel / 100.0), 160, 80 * (fuel / 100.0)), Color("#ffcf5a"))
		draw_string(font, Vector2(cx - 100, 590), "Fuel: %d%%" % int(fuel), HORIZONTAL_ALIGNMENT_LEFT, 200, 22, Color("#ffe9a8"))
	elif floor_idx == 3:
		draw_texture_rect(SVG_SHIP, Rect2(cx + 130, 500, 120, 96), false)
		if tentacle_active > 0:
			draw_tentacle(cx, 560)
	draw_string(font, Vector2(cx - 100, 700), "Floor %d/4" % (floor_idx + 1), HORIZONTAL_ALIGNMENT_LEFT, 200, 20, Color("#8a94a6"))

func draw_beam(cx, cy):
	if not beam_on:
		return
	var alpha = brightness * (1.0 - lens_dirt / 150.0)
	var len = 500
	var dir = Vector2(cos(beam_angle), sin(beam_angle))
	var perp = Vector2(-dir.y, dir.x)
	var p1 = Vector2(cx, cy) + dir * len + perp * 80
	var p2 = Vector2(cx, cy) + dir * len - perp * 80
	draw_colored_polygon(PackedVector2Array([Vector2(cx, cy), p1, p2]), Color(1, 0.9, 0.6, alpha * 0.4))

func draw_tentacle(cx, cy):
	for i in range(3):
		var off = (i - 1) * 30
		var pts = PackedVector2Array()
		for j in range(8):
			var yy = cy - j * 20
			var xx = cx + 150 + off + sin(t * 2 + j * 0.5 + i) * 15
			pts.append(Vector2(xx, yy))
		draw_polyline(pts, Color("#1f4a3e"), 12)

func draw_ships():
	for s in ships:
		var col = Color("#7dffd0") if s.fake else Color("#ffe9a8")
		if s.guided:
			col = Color("#7dffa0")
		draw_circle(Vector2(s.x, s.y), 8, col)
		draw_circle(Vector2(s.x, s.y), 16, Color(col.r, col.g, col.b, 0.3))
		if s.guided:
			draw_string(ThemeDB.fallback_font, Vector2(s.x - 30, s.y - 20), "SAFE", HORIZONTAL_ALIGNMENT_LEFT, 60, 18, Color("#7dffa0"))

func draw_creature():
	if creature_rage > 30:
		var a = (creature_rage - 30) / 70.0
		draw_texture_rect(SVG_CREATURE, Rect2(20, 380, 240, 200), false, Color(1, 1, 1, a * 0.7))

func draw_hud(font):
	RenderKit.draw_top_bar(self)
	draw_string(font, Vector2(20, 40), "NIGHT %d" % night, HORIZONTAL_ALIGNMENT_LEFT, 200, 28, Color("#ffe9a8"))
	draw_string(font, Vector2(220, 40), "Guided: %d  Lost: %d" % [ships_guided, ships_lost], HORIZONTAL_ALIGNMENT_LEFT, 300, 24, Color("#c9d6e0"))
	RenderKit.draw_meter(self, Rect2(560, 20, 200, 24), fuel / 100.0, fuel < 25)
	draw_string(font, Vector2(770, 40), "FUEL", HORIZONTAL_ALIGNMENT_LEFT, 100, 22, Color("#c9d6e0"))
	RenderKit.draw_meter(self, Rect2(880, 20, 200, 24), creature_rage / 100.0, creature_rage > 70)
	draw_string(font, Vector2(1090, 40), "DREAD", HORIZONTAL_ALIGNMENT_LEFT, 100, 22, Color("#c9d6e0"))
	RenderKit.draw_button(self, dim_btn, brightness < 0.7)
	draw_string(font, Vector2(dim_btn.position.x, dim_btn.position.y + 34), "DIM [2]", HORIZONTAL_ALIGNMENT_CENTER, dim_btn.size.x, 24, Color("#0d1626"))
	RenderKit.draw_button(self, bright_btn, brightness > 0.7)
	draw_string(font, Vector2(bright_btn.position.x, bright_btn.position.y + 34), "BRIGHT [1]", HORIZONTAL_ALIGNMENT_CENTER, bright_btn.size.x, 24, Color("#0d1626"))
	RenderKit.draw_button(self, action_btn, action_cooldown <= 0)
	var act_label = "ACT [SPACE]"
	if floor_idx == 0:
		act_label = "CLEAN/REPAIR"
	elif floor_idx == 2:
		act_label = "REFUEL"
	elif floor_idx == 3:
		act_label = "FIGHT"
	draw_string(font, Vector2(action_btn.position.x, action_btn.position.y + 34), act_label, HORIZONTAL_ALIGNMENT_CENTER, action_btn.size.x, 22, Color("#0d1626"))
	var night_ratio = night_timer / night_length
	RenderKit.draw_meter(self, Rect2(480, 680, 320, 16), night_ratio, false)

func draw_result(font):
	RenderKit.draw_result_backdrop(self, t)
	var title = "THE LIGHT ENDURES" if win else "THE LIGHT FAILS"
	var col = Color("#7dffa0") if win else Color("#ff5a4a")
	draw_string(font, Vector2(340, 200), title, HORIZONTAL_ALIGNMENT_CENTER, 600, 52, col)
	draw_string(font, Vector2(340, 280), "Ships guided: %d" % ships_guided, HORIZONTAL_ALIGNMENT_CENTER, 600, 30, Color("#c9d6e0"))
	draw_string(font, Vector2(340, 330), "Ships lost: %d" % ships_lost, HORIZONTAL_ALIGNMENT_CENTER, 600, 30, Color("#c9d6e0"))
	draw_string(font, Vector2(340, 380), "Guilt: %d" % guilt, HORIZONTAL_ALIGNMENT_CENTER, 600, 30, Color("#c9d6e0"))
	RenderKit.draw_button(self, restart_btn, true)
	draw_string(font, Vector2(restart_btn.position.x, restart_btn.position.y + 46), "RETURN TO SHORE", HORIZONTAL_ALIGNMENT_CENTER, restart_btn.size.x, 28, Color("#0d1626"))