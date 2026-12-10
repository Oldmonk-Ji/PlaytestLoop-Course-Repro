extends Node2D

const RenderKit = preload("res://RenderKit.gd")
const TITLE_SITE = preload("res://assets/authored/title_site.svg")
const SURVIVORS = preload("res://assets/authored/survivor_portraits.svg")
const ANOMALY = preload("res://assets/authored/anomaly.svg")
const RULE_POSTER = preload("res://assets/authored/rule_poster.svg")

const VIEW_W = 1280.0
const VIEW_H = 720.0
const PLAY_TOP = 90.0
const PLAY_BOTTOM = 640.0
const PLAY_LEFT = 40.0
const PLAY_RIGHT = 1240.0

const PAL_BG = Color(0.05, 0.06, 0.09)
const PAL_PANEL = Color(0.10, 0.12, 0.16)
const PAL_PANEL_LIGHT = Color(0.16, 0.19, 0.25)
const PAL_BORDER = Color(0.55, 0.42, 0.20)
const PAL_GOLD = Color(0.85, 0.68, 0.30)
const PAL_TEXT = Color(0.90, 0.86, 0.76)
const PAL_DIM = Color(0.55, 0.52, 0.46)
const PAL_BLOOD = Color(0.62, 0.12, 0.12)
const PAL_DANGER = Color(0.85, 0.25, 0.20)
const PAL_SAFE = Color(0.35, 0.65, 0.45)
const PAL_ACCENT = Color(0.55, 0.72, 0.85)

enum State { TITLE, SURVIVOR_SELECT, PLAY, RESULT }

var state: int = State.TITLE
var t: float = 0.0
var rng = RandomNumberGenerator.new()

var selected_survivor: int = 0
var survivor_names: Array = ["NURSE VALE", "JANITOR KRELL", "DR. ASH"]
var survivor_tools: Array = ["Steady Hands: reveals one false rule", "Night Eyes: sees anomaly radius", "Cold Logic: extra time on clock"]

var player_pos: Vector2 = Vector2(200, 400)
var player_vel: Vector2 = Vector2.ZERO
var player_speed: float = 220.0
var player_hp: float = 100.0
var player_sanity: float = 100.0
var player_hidden: bool = false

var clock: float = 0.0
var clock_max: float = 180.0
var phase: int = 0
var phase_thresholds: Array = [60.0, 120.0, 160.0]

var rooms: Array = []
var props: Array = []
var rules: Array = []
var clues_found: int = 0
var clues_needed: int = 3
var escape_ready: bool = false
var escape_room_index: int = -1

var anomalies: Array = []
var anomaly_timer: float = 0.0
var anomaly_spawn_interval: float = 6.0

var message: String = ""
var message_timer: float = 0.0
var result_text: String = ""
var result_win: bool = false
var result_reason: String = ""

var keys_down: Dictionary = {}
var interact_cooldown: float = 0.0
var show_rules: bool = false
var show_clues: bool = false
var flash_timer: float = 0.0
var flash_color: Color = Color.WHITE

var scenario: String = ""

func _ready() -> void:
	var args = OS.get_cmdline_user_args()
	for i in range(args.size()):
		if args[i] == "--scenario" and i + 1 < args.size():
			scenario = args[i + 1]
	rng.seed = 1337
	_build_site()
	if scenario == "escape_run":
		selected_survivor = 0
		_start_play()
		player_pos = Vector2(200, 400)
		clues_found = 2
		clock = 100.0
		phase = 1
		escape_ready = true
	elif scenario == "rule_violation":
		selected_survivor = 1
		_start_play()
		player_pos = Vector2(400, 300)
		clock = 140.0
		phase = 2
		player_hp = 40.0
		player_sanity = 30.0
	elif scenario == "title_flow":
		state = State.TITLE

func _build_site() -> void:
	rooms = [
		{"name": "Reception", "rect": Rect2(80, 140, 260, 200), "color": Color(0.14, 0.18, 0.24)},
		{"name": "East Hall", "rect": Rect2(380, 140, 200, 200), "color": Color(0.12, 0.16, 0.22)},
		{"name": "Ward 3", "rect": Rect2(620, 140, 260, 200), "color": Color(0.16, 0.14, 0.18)},
		{"name": "Stairwell", "rect": Rect2(920, 140, 240, 200), "color": Color(0.10, 0.14, 0.18)},
		{"name": "Records", "rect": Rect2(80, 400, 260, 200), "color": Color(0.14, 0.16, 0.20)},
		{"name": "Chapel", "rect": Rect2(380, 400, 200, 200), "color": Color(0.18, 0.14, 0.14)},
		{"name": "Morgue", "rect": Rect2(620, 400, 260, 200), "color": Color(0.10, 0.12, 0.14)},
		{"name": "Exit", "rect": Rect2(920, 400, 240, 200), "color": Color(0.20, 0.18, 0.10)},
	]
	escape_room_index = 7
	props = [
		{"pos": Vector2(180, 220), "kind": "desk", "searched": false, "clue": "A nurse's log: 'The sixth door is a lie.'"},
		{"pos": Vector2(460, 220), "kind": "cart", "searched": false, "clue": "A cart of empty vials. One still warm."},
		{"pos": Vector2(720, 220), "kind": "bed", "searched": false, "clue": "Scratched into the frame: 'COUNT THE DOORS.'"},
		{"pos": Vector2(1020, 220), "kind": "locker", "searched": false, "clue": "A locker with a name tag: 'VALE'."},
		{"pos": Vector2(180, 480), "kind": "cabinet", "searched": false, "clue": "Records show a patient admitted twice on the same night."},
		{"pos": Vector2(460, 480), "kind": "altar", "searched": false, "clue": "A prayer card: 'Do not answer the intercom.'"},
		{"pos": Vector2(720, 480), "kind": "slab", "searched": false, "clue": "The drawer is empty. The tag reads your name."},
		{"pos": Vector2(1020, 480), "kind": "door", "searched": false, "clue": "The exit door. It needs three truths."},
	]
	rules = [
		{"text": "Do not run in the halls.", "true": true, "revealed": false},
		{"text": "Count the doors. If there are six, turn back.", "true": true, "revealed": false},
		{"text": "The night nurse is not your friend.", "true": false, "revealed": false},
		{"text": "Lights out at 3:00.", "true": true, "revealed": false},
		{"text": "Do not answer the intercom after dark.", "true": true, "revealed": false},
	]

func _start_play() -> void:
	state = State.PLAY
	player_pos = Vector2(200, 400)
	player_hp = 100.0
	player_sanity = 100.0
	clock = 0.0
	phase = 0
	clues_found = 0
	escape_ready = false
	anomalies.clear()
	anomaly_timer = 0.0
	message = "Find three truths. Reach the exit."
	message_timer = 3.0
	for p in props:
		p["searched"] = false
	for r in rules:
		r["revealed"] = false

func _process(delta: float) -> void:
	t += delta
	if message_timer > 0.0:
		message_timer -= delta
	if flash_timer > 0.0:
		flash_timer -= delta
	if interact_cooldown > 0.0:
		interact_cooldown -= delta
	if state == State.PLAY:
		_update_play(delta)
	queue_redraw()

func _update_play(delta: float) -> void:
	clock += delta
	if clock >= clock_max:
		_end_run(false, "The timetable ran out. The site consumed you.")
		return
	if phase == 0 and clock >= phase_thresholds[0]:
		phase = 1
		message = "The lights flicker. Something has changed."
		message_timer = 3.0
		anomaly_spawn_interval = 4.5
	elif phase == 1 and clock >= phase_thresholds[1]:
		phase = 2
		message = "The intercom crackles. Do not answer."
		message_timer = 3.0
		anomaly_spawn_interval = 3.0
	elif phase == 2 and clock >= phase_thresholds[2]:
		phase = 3
		message = "The exit window is open. RUN."
		message_timer = 3.0
		anomaly_spawn_interval = 2.0

	var move = Vector2.ZERO
	if keys_down.has(KEY_W) or keys_down.has(KEY_UP):
		move.y -= 1
	if keys_down.has(KEY_S) or keys_down.has(KEY_DOWN):
		move.y += 1
	if keys_down.has(KEY_A) or keys_down.has(KEY_LEFT):
		move.x -= 1
	if keys_down.has(KEY_D) or keys_down.has(KEY_RIGHT):
		move.x += 1
	if move.length() > 0:
		move = move.normalized()
	player_vel = move * player_speed
	player_pos += player_vel * delta
	player_pos.x = clamp(player_pos.x, PLAY_LEFT + 20, PLAY_RIGHT - 20)
	player_pos.y = clamp(player_pos.y, PLAY_TOP + 20, PLAY_BOTTOM - 20)

	anomaly_timer += delta
	if anomaly_timer >= anomaly_spawn_interval and anomalies.size() < 4:
		anomaly_timer = 0.0
		_spawn_anomaly()

	for a in anomalies:
		a["life"] -= delta
		var to_player = player_pos - a["pos"]
		var dist = to_player.length()
		if dist > 1.0:
			a["pos"] += to_player.normalized() * a["speed"] * delta
		if dist < 30.0 and not player_hidden:
			player_hp -= 25.0 * delta
			player_sanity -= 15.0 * delta
			flash_timer = 0.15
			flash_color = PAL_DANGER
			if player_hp <= 0.0:
				_end_run(false, "An anomaly caught you in the open.")
				return
			if player_sanity <= 0.0:
				_end_run(false, "Your mind broke under the rules.")
				return
	anomalies = anomalies.filter(func(a): return a["life"] > 0.0)

	if player_hp < 100.0:
		player_hp = min(100.0, player_hp + 1.5 * delta)
	if player_sanity < 100.0:
		player_sanity = min(100.0, player_sanity + 1.0 * delta)

func _spawn_anomaly() -> void:
	var spawn_pos = Vector2.ZERO
	var edge = rng.randi() % 4
	if edge == 0:
		spawn_pos = Vector2(rng.randf_range(PLAY_LEFT, PLAY_RIGHT), PLAY_TOP + 30)
	elif edge == 1:
		spawn_pos = Vector2(rng.randf_range(PLAY_LEFT, PLAY_RIGHT), PLAY_BOTTOM - 30)
	elif edge == 2:
		spawn_pos = Vector2(PLAY_LEFT + 30, rng.randf_range(PLAY_TOP, PLAY_BOTTOM))
	else:
		spawn_pos = Vector2(PLAY_RIGHT - 30, rng.randf_range(PLAY_TOP, PLAY_BOTTOM))
	anomalies.append({"pos": spawn_pos, "speed": 60.0 + phase * 20.0, "life": 12.0})

func _end_run(win: bool, reason: String) -> void:
	state = State.RESULT
	result_win = win
	result_reason = reason
	if win:
		result_text = "ESCAPED"
	else:
		result_text = "CONSUMED"

func _input(event: InputEvent) -> void:
	if event is InputEventKey:
		var k = event as InputEventKey
		if k.pressed and not k.echo:
			keys_down[k.physical_keycode] = true
			_handle_key_press(k.physical_keycode)
		elif not k.pressed:
			keys_down.erase(k.physical_keycode)
	elif event is InputEventMouseButton:
		var mb = event as InputEventMouseButton
		if mb.pressed and mb.button_index == MOUSE_BUTTON_LEFT:
			_handle_click(mb.position)

func _handle_key_press(code: int) -> void:
	if state == State.TITLE:
		if code == KEY_ENTER or code == KEY_SPACE:
			state = State.SURVIVOR_SELECT
		elif code == KEY_1:
			selected_survivor = 0
			state = State.SURVIVOR_SELECT
	elif state == State.SURVIVOR_SELECT:
		if code == KEY_1:
			selected_survivor = 0
		elif code == KEY_2:
			selected_survivor = 1
		elif code == KEY_3:
			selected_survivor = 2
		elif code == KEY_ENTER or code == KEY_SPACE:
			_start_play()
		elif code == KEY_ESCAPE:
			state = State.TITLE
	elif state == State.PLAY:
		if code == KEY_E:
			_try_interact()
		elif code == KEY_TAB:
			show_rules = not show_rules
			show_clues = false
		elif code == KEY_C:
			show_clues = not show_clues
			show_rules = false
		elif code == KEY_H:
			player_hidden = not player_hidden
			message = "You hide." if player_hidden else "You step out."
			message_timer = 1.5
		elif code == KEY_ESCAPE:
			show_rules = false
			show_clues = false
	elif state == State.RESULT:
		if code == KEY_ENTER or code == KEY_SPACE:
			state = State.TITLE
			show_rules = false
			show_clues = false

func _handle_click(pos: Vector2) -> void:
	if state == State.TITLE:
		if Rect2(490, 480, 300, 70).has_point(pos):
			state = State.SURVIVOR_SELECT
	elif state == State.SURVIVOR_SELECT:
		for i in range(3):
			var r = Rect2(60 + i * 400, 200, 360, 320)
			if r.has_point(pos):
				selected_survivor = i
		if Rect2(490, 580, 300, 70).has_point(pos):
			_start_play()
	elif state == State.RESULT:
		if Rect2(490, 560, 300, 70).has_point(pos):
			state = State.TITLE

func _try_interact() -> void:
	if interact_cooldown > 0.0:
		return
	interact_cooldown = 0.4
	for p in props:
		var d = player_pos.distance_to(p["pos"])
		if d < 70.0:
			if p["kind"] == "door":
				if clues_found >= clues_needed:
					_end_run(true, "You spoke three truths and the exit opened.")
				else:
					message = "The door needs %d more truths." % (clues_needed - clues_found)
					message_timer = 2.5
				return
			if not p["searched"]:
				p["searched"] = true
				clues_found += 1
				message = p["clue"]
				message_timer = 4.0
				flash_timer = 0.3
				flash_color = PAL_GOLD
				if clues_found >= clues_needed:
					escape_ready = true
					message = "Three truths found. The exit will open."
					message_timer = 3.0
				return
			else:
				message = "Already searched."
				message_timer = 1.5
				return
	message = "Nothing here."
	message_timer = 1.0

func _draw() -> void:
	if state == State.TITLE:
		_draw_title()
	elif state == State.SURVIVOR_SELECT:
		_draw_survivor_select()
	elif state == State.PLAY:
		_draw_play()
	elif state == State.RESULT:
		_draw_result()

func _draw_title() -> void:
	draw_texture_rect(TITLE_SITE, Rect2(0, 0, VIEW_W, VIEW_H), false)
	var font = ThemeDB.fallback_font
	draw_rect(Rect2(0, 0, VIEW_W, VIEW_H), Color(0.02, 0.03, 0.05, 0.55))
	draw_string(font, Vector2(0, 200), "RULESCAPE", HORIZONTAL_ALIGNMENT_CENTER, VIEW_W, 96, PAL_GOLD)
	draw_string(font, Vector2(0, 260), "A rules-horror survival", HORIZONTAL_ALIGNMENT_CENTER, VIEW_W, 28, PAL_TEXT)
	draw_string(font, Vector2(0, 300), "St. Orpheus Ward — Night Shift", HORIZONTAL_ALIGNMENT_CENTER, VIEW_W, 24, PAL_DIM)
	var pulse = 0.6 + 0.4 * sin(t * 3.0)
	draw_rect(Rect2(490, 480, 300, 70), Color(0.10, 0.12, 0.16, 0.9))
	draw_rect(Rect2(490, 480, 300, 70), PAL_GOLD, false, 3.0)
	draw_string(font, Vector2(490, 525), "BEGIN", HORIZONTAL_ALIGNMENT_CENTER, 300, 32, Color(PAL_GOLD.r, PAL_GOLD.g, PAL_GOLD.b, pulse))
	draw_string(font, Vector2(0, 620), "ENTER / SPACE / Click to begin", HORIZONTAL_ALIGNMENT_CENTER, VIEW_W, 22, PAL_DIM)
	draw_string(font, Vector2(0, 660), "WASD move · E interact · TAB rules · C clues · H hide", HORIZONTAL_ALIGNMENT_CENTER, VIEW_W, 20, PAL_DIM)

func _draw_survivor_select() -> void:
	draw_rect(Rect2(0, 0, VIEW_W, VIEW_H), PAL_BG)
	var font = ThemeDB.fallback_font
	draw_string(font, Vector2(0, 80), "CHOOSE YOUR SURVIVOR", HORIZONTAL_ALIGNMENT_CENTER, VIEW_W, 44, PAL_GOLD)
	draw_string(font, Vector2(0, 130), "Each brings a different instinct to the site.", HORIZONTAL_ALIGNMENT_CENTER, VIEW_W, 24, PAL_DIM)
	draw_texture_rect(SURVIVORS, Rect2(40, 180, 1200, 400), false)
	for i in range(3):
		var r = Rect2(60 + i * 400, 200, 360, 320)
		if i == selected_survivor:
			draw_rect(r, PAL_GOLD, false, 5.0)
		else:
			draw_rect(r, Color(0.3, 0.3, 0.3, 0.5), false, 2.0)
		draw_string(font, Vector2(r.position.x, r.position.y + 360), survivor_tools[i], HORIZONTAL_ALIGNMENT_CENTER, r.size.x, 20, PAL_TEXT)
	draw_rect(Rect2(490, 580, 300, 70), PAL_PANEL_LIGHT)
	draw_rect(Rect2(490, 580, 300, 70), PAL_GOLD, false, 3.0)
	draw_string(font, Vector2(490, 625), "ENTER SITE", HORIZONTAL_ALIGNMENT_CENTER, 300, 30, PAL_GOLD)
	draw_string(font, Vector2(0, 690), "1/2/3 select · ENTER confirm · ESC back", HORIZONTAL_ALIGNMENT_CENTER, VIEW_W, 20, PAL_DIM)

func _draw_play() -> void:
	RenderKit.draw_facility(self, t, false)
	_draw_rooms()
	_draw_props()
	_draw_anomalies()
	_draw_player()
	_draw_hud()
	if show_rules:
		_draw_rules_panel()
	if show_clues:
		_draw_clues_panel()
	if message_timer > 0.0:
		_draw_message()
	if flash_timer > 0.0:
		draw_rect(Rect2(0, 0, VIEW_W, VIEW_H), Color(flash_color.r, flash_color.g, flash_color.b, flash_timer * 1.5))

func _draw_rooms() -> void:
	var font = ThemeDB.fallback_font
	for i in range(rooms.size()):
		var room = rooms[i]
		var r = room["rect"]
		var col = room["color"]
		draw_rect(r, col)
		draw_rect(r, Color(0.35, 0.30, 0.20), false, 3.0)
		draw_string(font, Vector2(r.position.x + 10, r.position.y + 28), room["name"], HORIZONTAL_ALIGNMENT_LEFT, r.size.x - 20, 20, PAL_DIM)
		if i == escape_room_index:
			var pulse = 0.5 + 0.5 * sin(t * 4.0)
			draw_rect(r, Color(PAL_GOLD.r, PAL_GOLD.g, PAL_GOLD.b, 0.3 + 0.3 * pulse), false, 4.0)

func _draw_props() -> void:
	var font = ThemeDB.fallback_font
	for p in props:
		var pos = p["pos"]
		var kind = p["kind"]
		var searched = p["searched"]
		var col = PAL_PANEL_LIGHT if not searched else Color(0.25, 0.22, 0.18)
		if kind == "door":
			col = PAL_GOLD if clues_found >= clues_needed else Color(0.4, 0.3, 0.15)
			draw_rect(Rect2(pos.x - 30, pos.y - 40, 60, 80), col)
			draw_rect(Rect2(pos.x - 30, pos.y - 40, 60, 80), PAL_BORDER, false, 3.0)
			draw_circle(Vector2(pos.x + 18, pos.y), 5, PAL_GOLD)
		elif kind == "bed":
			draw_rect(Rect2(pos.x - 40, pos.y - 25, 80, 50), col)
			draw_rect(Rect2(pos.x - 40, pos.y - 25, 80, 50), PAL_BORDER, false, 2.0)
			draw_rect(Rect2(pos.x - 35, pos.y - 20, 30, 40), Color(0.5, 0.45, 0.4))
		elif kind == "altar":
			draw_rect(Rect2(pos.x - 30, pos.y - 20, 60, 40), col)
			draw_rect(Rect2(pos.x - 30, pos.y - 20, 60, 40), PAL_BORDER, false, 2.0)
			draw_circle(Vector2(pos.x, pos.y - 30), 8, PAL_GOLD)
		elif kind == "slab":
			draw_rect(Rect2(pos.x - 45, pos.y - 20, 90, 40), col)
			draw_rect(Rect2(pos.x - 45, pos.y - 20, 90, 40), PAL_BORDER, false, 2.0)
		else:
			draw_rect(Rect2(pos.x - 30, pos.y - 25, 60, 50), col)
			draw_rect(Rect2(pos.x - 30, pos.y - 25, 60, 50), PAL_BORDER, false, 2.0)
		if not searched and kind != "door":
			var pulse = 0.5 + 0.5 * sin(t * 5.0 + pos.x)
			draw_circle(Vector2(pos.x, pos.y - 40), 6, Color(PAL_GOLD.r, PAL_GOLD.g, PAL_GOLD.b, pulse))
		if player_pos.distance_to(pos) < 70.0:
			draw_string(font, Vector2(pos.x - 40, pos.y + 55), "[E]", HORIZONTAL_ALIGNMENT_CENTER, 80, 20, PAL_GOLD)

func _draw_anomalies() -> void:
	for a in anomalies:
		var pos = a["pos"]
		var life = a["life"]
		var alpha = clamp(life / 3.0, 0.3, 1.0)
		draw_texture_rect(ANOMALY, Rect2(pos.x - 40, pos.y - 40, 80, 80), false, Color(1, 1, 1, alpha))
		if selected_survivor == 1:
			draw_circle(pos, 90, Color(PAL_DANGER.r, PAL_DANGER.g, PAL_DANGER.b, 0.08))

func _draw_player() -> void:
	var col = PAL_ACCENT
	if player_hidden:
		col = Color(0.3, 0.3, 0.3, 0.5)
	draw_circle(player_pos, 18, col)
	draw_circle(player_pos, 18, PAL_BORDER, false, 3.0)
	draw_circle(player_pos + Vector2(0, -6), 8, Color(0.9, 0.8, 0.7))
	if player_hidden:
		draw_string(ThemeDB.fallback_font, Vector2(player_pos.x - 30, player_pos.y - 30), "HIDDEN", HORIZONTAL_ALIGNMENT_CENTER, 60, 16, PAL_DIM)

func _draw_hud() -> void:
	RenderKit.draw_top_bar(self)
	var font = ThemeDB.fallback_font
	draw_string(font, Vector2(30, 40), "ST. ORPHEUS WARD", HORIZONTAL_ALIGNMENT_LEFT, 400, 26, PAL_GOLD)
	draw_string(font, Vector2(30, 70), "Survivor: " + survivor_names[selected_survivor], HORIZONTAL_ALIGNMENT_LEFT, 400, 20, PAL_TEXT)
	var clock_ratio = clamp(clock / clock_max, 0.0, 1.0)
	RenderKit.draw_meter(self, Rect2(500, 20, 280, 24), clock_ratio, clock_ratio > 0.75)
	draw_string(font, Vector2(500, 70), "TIMETABLE  %d:%02d" % [int(clock) / 60, int(clock) % 60], HORIZONTAL_ALIGNMENT_CENTER, 280, 20, PAL_TEXT)
	var hp_ratio = player_hp / 100.0
	var san_ratio = player_sanity / 100.0
	RenderKit.draw_meter(self, Rect2(820, 20, 200, 20), hp_ratio, hp_ratio < 0.4)
	draw_string(font, Vector2(820, 62), "HEALTH", HORIZONTAL_ALIGNMENT_CENTER, 200, 18, PAL_TEXT)
	RenderKit.draw_meter(self, Rect2(1040, 20, 200, 20), san_ratio, san_ratio < 0.4)
	draw_string(font, Vector2(1040, 62), "SANITY", HORIZONTAL_ALIGNMENT_CENTER, 200, 18, PAL_TEXT)
	draw_string(font, Vector2(30, 700), "Truths: %d / %d" % [clues_found, clues_needed], HORIZONTAL_ALIGNMENT_LEFT, 300, 22, PAL_GOLD if clues_found >= clues_needed else PAL_TEXT)
	draw_string(font, Vector2(400, 700), "TAB Rules · C Clues · H Hide · E Interact", HORIZONTAL_ALIGNMENT_LEFT, 600, 20, PAL_DIM)
	if phase >= 3:
		var pulse = 0.5 + 0.5 * sin(t * 6.0)
		draw_string(font, Vector2(0, 130), "EXIT WINDOW OPEN", HORIZONTAL_ALIGNMENT_CENTER, VIEW_W, 28, Color(PAL_GOLD.r, PAL_GOLD.g, PAL_GOLD.b, pulse))

func _draw_rules_panel() -> void:
	var font = ThemeDB.fallback_font
	draw_rect(Rect2(340, 120, 600, 480), Color(0.08, 0.09, 0.12, 0.96))
	draw_rect(Rect2(340, 120, 600, 480), PAL_GOLD, false, 3.0)
	draw_string(font, Vector2(340, 170), "SITE RULES", HORIZONTAL_ALIGNMENT_CENTER, 600, 32, PAL_GOLD)
	for i in range(rules.size()):
		var r = rules[i]
		var y = 220 + i * 60
		var col = PAL_TEXT
		if r["revealed"]:
			col = PAL_SAFE if r["true"] else PAL_DANGER
		draw_string(font, Vector2(370, y), "%d. %s" % [i + 1, r["text"]], HORIZONTAL_ALIGNMENT_LEFT, 540, 22, col)
	draw_string(font, Vector2(340, 580), "TAB to close", HORIZONTAL_ALIGNMENT_CENTER, 600, 20, PAL_DIM)

func _draw_clues_panel() -> void:
	var font = ThemeDB.fallback_font
	draw_rect(Rect2(340, 120, 600, 480), Color(0.08, 0.09, 0.12, 0.96))
	draw_rect(Rect2(340, 120, 600, 480), PAL_GOLD, false, 3.0)
	draw_string(font, Vector2(340, 170), "CLUES FOUND", HORIZONTAL_ALIGNMENT_CENTER, 600, 32, PAL_GOLD)
	var y = 220
	for p in props:
		if p["searched"] and p["kind"] != "door":
			draw_string(font, Vector2(370, y), "• " + p["clue"], HORIZONTAL_ALIGNMENT_LEFT, 540, 20, PAL_TEXT)
			y += 50
	if y == 220:
		draw_string(font, Vector2(340, 300), "No clues yet. Search props with E.", HORIZONTAL_ALIGNMENT_CENTER, 600, 22, PAL_DIM)
	draw_string(font, Vector2(340, 580), "C to close", HORIZONTAL_ALIGNMENT_CENTER, 600, 20, PAL_DIM)

func _draw_message() -> void:
	var font = ThemeDB.fallback_font
	var alpha = clamp(message_timer, 0.0, 1.0)
	draw_rect(Rect2(240, 600, 800, 50), Color(0.05, 0.06, 0.09, 0.9 * alpha))
	draw_rect(Rect2(240, 600, 800, 50), Color(PAL_GOLD.r, PAL_GOLD.g, PAL_GOLD.b, alpha), false, 2.0)
	draw_string(font, Vector2(240, 632), message, HORIZONTAL_ALIGNMENT_CENTER, 800, 22, Color(PAL_TEXT.r, PAL_TEXT.g, PAL_TEXT.b, alpha))

func _draw_result() -> void:
	RenderKit.draw_result_backdrop(self, t)
	var font = ThemeDB.fallback_font
	var col = PAL_GOLD if result_win else PAL_DANGER
	draw_string(font, Vector2(0, 220), result_text, HORIZONTAL_ALIGNMENT_CENTER, VIEW_W, 80, col)
	draw_string(font, Vector2(0, 300), result_reason, HORIZONTAL_ALIGNMENT_CENTER, VIEW_W, 26, PAL_TEXT)
	draw_string(font, Vector2(0, 360), "Truths found: %d / %d" % [clues_found, clues_needed], HORIZONTAL_ALIGNMENT_CENTER, VIEW_W, 24, PAL_DIM)
	draw_string(font, Vector2(0, 400), "Time survived: %d:%02d" % [int(clock) / 60, int(clock) % 60], HORIZONTAL_ALIGNMENT_CENTER, VIEW_W, 24, PAL_DIM)
	draw_rect(Rect2(490, 560, 300, 70), PAL_PANEL_LIGHT)
	draw_rect(Rect2(490, 560, 300, 70), PAL_GOLD, false, 3.0)
	draw_string(font, Vector2(490, 605), "RETURN TO TITLE", HORIZONTAL_ALIGNMENT_CENTER, 300, 26, PAL_GOLD)
	draw_string(font, Vector2(0, 690), "ENTER / SPACE / Click to continue", HORIZONTAL_ALIGNMENT_CENTER, VIEW_W, 20, PAL_DIM)