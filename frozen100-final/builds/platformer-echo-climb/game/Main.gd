extends Node2D

const TOWER_SVG = preload("res://assets/authored/tower.svg")
const CLIMBER_SVG = preload("res://assets/authored/climber.svg")
const GHOST_SVG = preload("res://assets/authored/ghost.svg")
const PANEL_SVG = preload("res://assets/authored/panel.svg")

const VIEW_W = 1280.0
const VIEW_H = 720.0
const GRAVITY = 1500.0
const MOVE_SPEED = 320.0
const JUMP_VEL = -620.0
const WALL_SLIDE_SPEED = 120.0
const PLAYER_W = 34.0
const PLAYER_H = 52.0
const WORLD_LEFT = 200.0
const WORLD_RIGHT = 1080.0
const GROUND_Y = 660.0
const CAMERA_ANCHOR_Y = 480.0
const MAX_GHOSTS = 12
const SOLIDIFY_EVERY = 5

const COL_BG = Color("#0b1026")
const COL_PANEL = Color("#1a1d30")
const COL_ACCENT = Color("#6ab0f0")
const COL_ACCENT2 = Color("#ffd166")
const COL_GHOST = Color("#a8f0ff")
const COL_TEXT = Color("#e8eef8")
const COL_DIM = Color("#8a93b0")
const COL_DANGER = Color("#ff6b6b")

var font: Font

# Game state
var state: String = "title"  # title, play, dead, solidify, result
var scenario: String = ""
var frame_count: int = 0
var rng_seed: int = 12345

# Player
var player_pos: Vector2 = Vector2(640, GROUND_Y - PLAYER_H)
var player_vel: Vector2 = Vector2.ZERO
var on_ground: bool = false
var on_wall: int = 0
var facing: int = 1
var jump_buffer: int = 0
var coyote: int = 0
var trail: Array = []

# Camera
var cam_y: float = 0.0
var cam_target: float = 0.0

# World
var platforms: Array = []  # {rect: Rect2, kind: String}
var ghosts: Array = []  # {frames: Array of Vector2, color: Color, solidified: bool, solid_rect: Rect2}
var current_recording: Array = []
var record_timer: int = 0

# Progress
var best_height: float = 0.0
var current_height: float = 0.0
var attempt: int = 1
var ghosts_created: int = 0
var solidify_available: bool = false
var solidify_choice: int = 0
var milestone: int = 0
var trail_unlocked: bool = false
var message: String = ""
var message_timer: int = 0

# Input
var input_left: bool = false
var input_right: bool = false
var input_jump: bool = false
var jump_pressed: bool = false

# UI
var title_pulse: float = 0.0
var death_timer: int = 0
var result_timer: int = 0

func _ready() -> void:
	font = ThemeDB.fallback_font
	randomize()
	rng_seed = randi()
	seed(rng_seed)
	_parse_scenario()
	_build_world()
	if scenario == "ghost_climb":
		_setup_ghost_climb()
	elif scenario == "solidify":
		_setup_solidify()
	elif scenario == "title_flow":
		state = "title"
	else:
		state = "title"

func _parse_scenario() -> void:
	var args = OS.get_cmdline_user_args()
	for i in range(args.size()):
		if args[i] == "--scenario" and i + 1 < args.size():
			scenario = args[i + 1]

func _build_world() -> void:
	platforms.clear()
	# Ground
	platforms.append({"rect": Rect2(WORLD_LEFT, GROUND_Y, WORLD_RIGHT - WORLD_LEFT, 60), "kind": "ground"})
	# Sparse fixed ledges - deterministic layout
	var ledges = [
		Vector2(320, 560), Vector2(820, 520), Vector2(420, 440),
		Vector2(760, 380), Vector2(300, 320), Vector2(880, 280),
		Vector2(480, 220), Vector2(720, 160), Vector2(360, 100),
		Vector2(840, 40), Vector2(560, -40), Vector2(680, -120),
		Vector2(400, -200), Vector2(800, -280), Vector2(560, -360),
	]
	for p in ledges:
		platforms.append({"rect": Rect2(p.x, p.y, 140, 18), "kind": "ledge"})

func _setup_ghost_climb() -> void:
	state = "play"
	attempt = 3
	ghosts_created = 2
	best_height = 320.0
	# Create two pre-recorded ghosts
	for g in range(2):
		var frames: Array = []
		var base_x = 500.0 + g * 120.0
		for f in range(180):
			var t = f / 180.0
			var x = base_x + sin(t * 6.0 + g) * 60.0
			var y = GROUND_Y - PLAYER_H - t * 280.0
			frames.append(Vector2(x, y))
		ghosts.append({"frames": frames, "color": COL_GHOST, "solidified": false, "solid_rect": Rect2()})
	player_pos = Vector2(640, GROUND_Y - PLAYER_H)
	player_vel = Vector2.ZERO
	cam_y = 0.0
	cam_target = 0.0

func _setup_solidify() -> void:
	state = "solidify"
	attempt = 6
	ghosts_created = 5
	best_height = 480.0
	solidify_available = true
	for g in range(5):
		var frames: Array = []
		var base_x = 400.0 + g * 100.0
		for f in range(120):
			var t = f / 120.0
			var x = base_x + sin(t * 4.0 + g) * 40.0
			var y = GROUND_Y - PLAYER_H - t * 200.0 - g * 40.0
			frames.append(Vector2(x, y))
		ghosts.append({"frames": frames, "color": COL_GHOST, "solidified": false, "solid_rect": Rect2()})

func _input(event: InputEvent) -> void:
	if event is InputEventKey:
		var k = event as InputEventKey
		if k.pressed and not k.echo:
			_handle_key_press(k.keycode)
		elif not k.pressed:
			_handle_key_release(k.keycode)
	elif event is InputEventMouseButton:
		var m = event as InputEventMouseButton
		if m.pressed and m.button_index == MOUSE_BUTTON_LEFT:
			_handle_click(m.position)

func _handle_key_press(key: int) -> void:
	if key == KEY_LEFT or key == KEY_A:
		input_left = true
	elif key == KEY_RIGHT or key == KEY_D:
		input_right = true
	elif key == KEY_SPACE or key == KEY_UP or key == KEY_W:
		input_jump = true
		jump_pressed = true
	elif key == KEY_ENTER:
		if state == "title":
			_start_run()
		elif state == "result":
			_start_run()
		elif state == "solidify":
			_confirm_solidify()
	elif key == KEY_R:
		if state == "play" or state == "dead":
			_end_run()
	elif key == KEY_ESCAPE:
		if state == "play":
			_end_run()
		elif state == "solidify":
			state = "play"
	elif key == KEY_1:
		if state == "solidify":
			solidify_choice = 0
			_confirm_solidify()
	elif key == KEY_2:
		if state == "solidify":
			solidify_choice = 1
			_confirm_solidify()
	elif key == KEY_3:
		if state == "solidify":
			solidify_choice = 2
			_confirm_solidify()

func _handle_key_release(key: int) -> void:
	if key == KEY_LEFT or key == KEY_A:
		input_left = false
	elif key == KEY_RIGHT or key == KEY_D:
		input_right = false
	elif key == KEY_SPACE or key == KEY_UP or key == KEY_W:
		input_jump = false

func _handle_click(pos: Vector2) -> void:
	if state == "title":
		_start_run()
	elif state == "result":
		_start_run()
	elif state == "solidify":
		# Click on ghost cards
		for i in range(min(3, ghosts.size())):
			var card_rect = Rect2(240 + i * 280, 300, 240, 200)
			if card_rect.has_point(pos):
				solidify_choice = i
				_confirm_solidify()
				return

func _start_run() -> void:
	state = "play"
	player_pos = Vector2(640, GROUND_Y - PLAYER_H)
	player_vel = Vector2.ZERO
	current_recording.clear()
	record_timer = 0
	current_height = 0.0
	cam_y = 0.0
	cam_target = 0.0
	on_ground = false
	on_wall = 0
	trail.clear()
	message = ""
	message_timer = 0
	# Reset ghost playback
	for g in ghosts:
		g["playback_frame"] = 0

func _end_run() -> void:
	# Record current run as ghost
	if current_recording.size() > 10:
		var new_ghost = {
			"frames": current_recording.duplicate(),
			"color": COL_GHOST,
			"solidified": false,
			"solid_rect": Rect2(),
			"playback_frame": 0
		}
		ghosts.append(new_ghost)
		ghosts_created += 1
		if ghosts.size() > MAX_GHOSTS:
			ghosts.pop_front()
		attempt += 1
		if attempt % SOLIDIFY_EVERY == 0:
			solidify_available = true
	state = "result"
	result_timer = 0
	if current_height > best_height:
		best_height = current_height
		message = "NEW BEST HEIGHT!"
		message_timer = 120
	# Milestone check
	var new_milestone = int(best_height / 200.0)
	if new_milestone > milestone:
		milestone = new_milestone
		trail_unlocked = true
		message = "TRAIL UNLOCKED!"

func _confirm_solidify() -> void:
	if ghosts.size() > 0:
		var idx = min(solidify_choice, ghosts.size() - 1)
		var g = ghosts[idx]
		g["solidified"] = true
		var frames = g["frames"]
		if frames.size() > 0:
			var mid = frames[frames.size() / 2]
			g["solid_rect"] = Rect2(mid.x - 50, mid.y, 100, 16)
		ghosts.remove_at(idx)
		platforms.append({"rect": g["solid_rect"], "kind": "solid_ghost"})
	solidify_available = false
	state = "play"
	player_pos = Vector2(640, GROUND_Y - PLAYER_H)
	player_vel = Vector2.ZERO
	current_recording.clear()
	record_timer = 0
	current_height = 0.0
	cam_y = 0.0
	cam_target = 0.0

func _process(delta: float) -> void:
	frame_count += 1
	title_pulse += delta
	if message_timer > 0:
		message_timer -= 1
	if state == "play":
		_update_play(delta)
	elif state == "dead":
		death_timer += 1
		if death_timer > 40:
			_end_run()
	elif state == "result":
		result_timer += 1
	queue_redraw()

func _update_play(delta: float) -> void:
	# Horizontal movement
	var move = 0.0
	if input_left:
		move -= 1.0
	if input_right:
		move += 1.0
	if move != 0:
		facing = int(move)
	player_vel.x = move * MOVE_SPEED

	# Gravity
	player_vel.y += GRAVITY * delta
	if on_wall != 0 and player_vel.y > WALL_SLIDE_SPEED:
		player_vel.y = WALL_SLIDE_SPEED

	# Jump
	if jump_pressed and (on_ground or coyote > 0 or on_wall != 0):
		player_vel.y = JUMP_VEL
		if on_wall != 0:
			player_vel.x = -on_wall * MOVE_SPEED * 1.2
		on_ground = false
		coyote = 0
		on_wall = 0
	jump_pressed = false

	# Move
	player_pos.x += player_vel.x * delta
	player_pos.y += player_vel.y * delta

	# Clamp horizontal
	player_pos.x = clamp(player_pos.x, WORLD_LEFT + PLAYER_W * 0.5, WORLD_RIGHT - PLAYER_W * 0.5)

	# Collision
	on_ground = false
	on_wall = 0
	var player_rect = Rect2(player_pos.x - PLAYER_W * 0.5, player_pos.y - PLAYER_H, PLAYER_W, PLAYER_H)

	# Check platforms
	for p in platforms:
		var pr = p["rect"]
		if player_rect.intersects(pr):
			# Landing on top
			if player_vel.y >= 0 and player_rect.position.y + PLAYER_H <= pr.position.y + 20:
				player_pos.y = pr.position.y
				player_vel.y = 0
				on_ground = true
			# Hitting from below
			elif player_vel.y < 0 and player_rect.position.y >= pr.position.y + pr.size.y - 10:
				player_pos.y = pr.position.y + pr.size.y + PLAYER_H
				player_vel.y = 0

	# Check ghost platforms (solidified)
	for g in ghosts:
		if g["solidified"]:
			var gr = g["solid_rect"]
			if player_rect.intersects(gr):
				if player_vel.y >= 0 and player_rect.position.y + PLAYER_H <= gr.position.y + 20:
					player_pos.y = gr.position.y
					player_vel.y = 0
					on_ground = true

	# Check ghost bodies (non-solidified - can stand on them)
	for g in ghosts:
		if not g["solidified"] and g["frames"].size() > 0:
			var pf = g.get("playback_frame", 0)
			if pf < g["frames"].size():
				var gp = g["frames"][pf]
				var ghost_rect = Rect2(gp.x - 20, gp.y, 40, 16)
				if player_rect.intersects(ghost_rect):
					if player_vel.y >= 0 and player_rect.position.y + PLAYER_H <= ghost_rect.position.y + 20:
						player_pos.y = ghost_rect.position.y
						player_vel.y = 0
						on_ground = true

	# Wall detection
	if player_pos.x <= WORLD_LEFT + PLAYER_W * 0.5 + 2:
		on_wall = -1
	elif player_pos.x >= WORLD_RIGHT - PLAYER_W * 0.5 - 2:
		on_wall = 1

	# Coyote time
	if on_ground:
		coyote = 8
	elif coyote > 0:
		coyote -= 1

	# Height tracking
	current_height = max(current_height, GROUND_Y - player_pos.y)
	if current_height > best_height:
		best_height = current_height

	# Camera
	cam_target = player_pos.y - CAMERA_ANCHOR_Y
	cam_y = lerp(cam_y, cam_target, 0.1)

	# Recording
	record_timer += 1
	if record_timer % 2 == 0:
		current_recording.append(player_pos)

	# Ghost playback
	for g in ghosts:
		if not g["solidified"]:
			g["playback_frame"] = (g.get("playback_frame", 0) + 1) % max(1, g["frames"].size())

	# Trail
	if trail_unlocked:
		trail.append({"pos": player_pos, "life": 20})
	for t in trail:
		t["life"] -= 1
	trail = trail.filter(func(t): return t["life"] > 0)

	# Death check
	if player_pos.y > GROUND_Y + 200:
		state = "dead"
		death_timer = 0

func _draw() -> void:
	if state == "title":
		_draw_title()
	elif state == "play" or state == "dead":
		_draw_play()
	elif state == "solidify":
		_draw_solidify()
	elif state == "result":
		_draw_result()

func _draw_title() -> void:
	draw_texture_rect(TOWER_SVG, Rect2(0, 0, VIEW_W, VIEW_H), false)
	# Title text
	var title_y = 180.0 + sin(title_pulse * 2.0) * 8.0
	draw_string(font, Vector2(0, title_y), "ECHO CLIMB", HORIZONTAL_ALIGNMENT_CENTER, VIEW_W, 72, COL_ACCENT2)
	draw_string(font, Vector2(0, title_y + 50), "Climb the tower. Your past runs become your path.", HORIZONTAL_ALIGNMENT_CENTER, VIEW_W, 26, COL_TEXT)
	# Ghost silhouettes
	for i in range(3):
		var gx = 400.0 + i * 240.0
		var gy = 400.0 + sin(title_pulse * 1.5 + i) * 15.0
		draw_texture_rect(GHOST_SVG, Rect2(gx - 32, gy - 40, 64, 80), false, Color(1, 1, 1, 0.6))
	# Start prompt
	var pulse = 0.6 + 0.4 * sin(title_pulse * 3.0)
	draw_string(font, Vector2(0, 580), "Press ENTER or Click to Begin", HORIZONTAL_ALIGNMENT_CENTER, VIEW_W, 32, Color(COL_ACCENT2, pulse))
	# Stats
	draw_string(font, Vector2(0, 640), "Best Height: %d m   |   Ghosts: %d   |   Attempt: %d" % [int(best_height / 10), ghosts_created, attempt], HORIZONTAL_ALIGNMENT_CENTER, VIEW_W, 22, COL_DIM)
	# Controls
	draw_string(font, Vector2(0, 690), "A/D or Arrows: Move   |   SPACE: Jump   |   R: End Run   |   Wall Slide: Hold toward wall", HORIZONTAL_ALIGNMENT_CENTER, VIEW_W, 20, COL_DIM)

func _draw_play() -> void:
	# Background
	draw_rect(Rect2(0, 0, VIEW_W, VIEW_H), COL_BG)
	# Stars
	for i in range(40):
		var sx = fmod(i * 137.0 + 50.0, VIEW_W)
		var sy = fmod(i * 89.0 + cam_y * 0.1, VIEW_H)
		draw_circle(Vector2(sx, sy), 1.5, Color(1, 1, 1, 0.4))

	# Tower walls
	var wall_color = Color("#3a3f5c")
	draw_rect(Rect2(WORLD_LEFT - 40, -2000, 40, 4000), wall_color)
	draw_rect(Rect2(WORLD_RIGHT, -2000, 40, 4000), wall_color)
	# Wall texture lines
	for i in range(-20, 20):
		var wy = i * 100.0
		draw_line(Vector2(WORLD_LEFT - 40, wy), Vector2(WORLD_LEFT, wy), Color("#2a2e45"), 3)
		draw_line(Vector2(WORLD_RIGHT, wy), Vector2(WORLD_RIGHT + 40, wy), Color("#2a2e45"), 3)

	# Platforms
	for p in platforms:
		var r = p["rect"]
		var screen_r = Rect2(r.position.x, r.position.y - cam_y, r.size.x, r.size.y)
		if screen_r.position.y > VIEW_H + 100 or screen_r.position.y + screen_r.size.y < -100:
			continue
		if p["kind"] == "ground":
			draw_rect(screen_r, Color("#4a4f6a"))
			draw_rect(Rect2(screen_r.position.x, screen_r.position.y, screen_r.size.x, 6), Color("#6a7090"))
		elif p["kind"] == "solid_ghost":
			draw_rect(screen_r, Color("#4a8fd0"))
			draw_rect(Rect2(screen_r.position.x, screen_r.position.y, screen_r.size.x, 4), COL_GHOST)
		else:
			draw_rect(screen_r, Color("#5a6080"))
			draw_rect(Rect2(screen_r.position.x, screen_r.position.y, screen_r.size.x, 4), Color("#8a93b0"))

	# Ghosts
	for g in ghosts:
		if g["solidified"]:
			continue
		var pf = g.get("playback_frame", 0)
		if pf < g["frames"].size():
			var gp = g["frames"][pf]
			var screen_pos = Vector2(gp.x, gp.y - cam_y)
			if screen_pos.y > -100 and screen_pos.y < VIEW_H + 100:
				draw_texture_rect(GHOST_SVG, Rect2(screen_pos.x - 24, screen_pos.y - 30, 48, 60), false, Color(1, 1, 1, 0.7))
				# Solid platform indicator
				draw_rect(Rect2(screen_pos.x - 20, screen_pos.y, 40, 6), Color(COL_GHOST, 0.5))

	# Trail
	if trail_unlocked:
		for t in trail:
			var tp = t["pos"]
			var alpha = t["life"] / 20.0 * 0.5
			draw_circle(Vector2(tp.x, tp.y - cam_y - PLAYER_H * 0.5), 8, Color(COL_ACCENT2, alpha))

	# Player
	var psp = Vector2(player_pos.x, player_pos.y - cam_y)
	draw_texture_rect(CLIMBER_SVG, Rect2(psp.x - 24, psp.y - PLAYER_H - 8, 48, 60), false)
	# Wall slide indicator
	if on_wall != 0:
		draw_circle(Vector2(psp.x + on_wall * 20, psp.y - PLAYER_H * 0.5), 6, Color(COL_ACCENT, 0.6))

	# HUD
	_draw_hud()

func _draw_hud() -> void:
	# Top bar
	draw_rect(Rect2(0, 0, VIEW_W, 70), Color(COL_PANEL, 0.9))
	draw_line(Vector2(0, 70), Vector2(VIEW_W, 70), COL_ACCENT, 3)
	# Height meter
	var height_ratio = clamp(current_height / 2000.0, 0.0, 1.0)
	var best_ratio = clamp(best_height / 2000.0, 0.0, 1.0)
	draw_rect(Rect2(40, 20, 300, 30), Color("#0b1026"))
	draw_rect(Rect2(40, 20, 300 * height_ratio, 30), COL_ACCENT)
	draw_rect(Rect2(40, 20, 300 * best_ratio, 30), Color(COL_ACCENT2, 0.4))
	draw_string(font, Vector2(40, 16), "HEIGHT: %d m" % int(current_height / 10), HORIZONTAL_ALIGNMENT_LEFT, 300, 18, COL_TEXT)
	draw_string(font, Vector2(350, 42), "BEST: %d m" % int(best_height / 10), HORIZONTAL_ALIGNMENT_LEFT, 200, 22, COL_ACCENT2)
	# Ghost count
	draw_string(font, Vector2(560, 42), "GHOSTS: %d" % ghosts.size(), HORIZONTAL_ALIGNMENT_LEFT, 200, 22, COL_GHOST)
	# Attempt
	draw_string(font, Vector2(760, 42), "ATTEMPT: %d" % attempt, HORIZONTAL_ALIGNMENT_LEFT, 200, 22, COL_TEXT)
	# Solidify indicator
	if solidify_available:
		var pulse = 0.6 + 0.4 * sin(title_pulse * 4.0)
		draw_string(font, Vector2(980, 42), "SOLIDIFY READY!", HORIZONTAL_ALIGNMENT_LEFT, 280, 22, Color(COL_ACCENT2, pulse))
	# Message
	if message_timer > 0:
		draw_string(font, Vector2(0, 120), message, HORIZONTAL_ALIGNMENT_CENTER, VIEW_W, 36, COL_ACCENT2)
	# Controls hint
	draw_string(font, Vector2(0, VIEW_H - 20), "A/D: Move  |  SPACE: Jump  |  R: End Run  |  Wall Slide: Hold toward wall", HORIZONTAL_ALIGNMENT_CENTER, VIEW_W, 20, COL_DIM)

func _draw_solidify() -> void:
	draw_rect(Rect2(0, 0, VIEW_W, VIEW_H), COL_BG)
	# Stars
	for i in range(30):
		var sx = fmod(i * 137.0 + 50.0, VIEW_W)
		var sy = fmod(i * 89.0, VIEW_H)
		draw_circle(Vector2(sx, sy), 1.5, Color(1, 1, 1, 0.3))
	draw_string(font, Vector2(0, 100), "SOLIDIFY A GHOST", HORIZONTAL_ALIGNMENT_CENTER, VIEW_W, 48, COL_ACCENT2)
	draw_string(font, Vector2(0, 150), "Choose a ghost to become a permanent platform", HORIZONTAL_ALIGNMENT_CENTER, VIEW_W, 24, COL_TEXT)
	# Ghost cards
	for i in range(min(3, ghosts.size())):
		var card_rect = Rect2(240 + i * 280, 220, 240, 280)
		draw_texture_rect(PANEL_SVG, card_rect, false)
		var g = ghosts[i]
		# Ghost preview
		draw_texture_rect(GHOST_SVG, Rect2(card_rect.position.x + 80, card_rect.position.y + 40, 80, 100), false, Color(1, 1, 1, 0.8))
		# Info
		var frames = g["frames"]
		var max_h = 0.0
		for f in frames:
			max_h = max(max_h, GROUND_Y - f.y)
		draw_string(font, Vector2(card_rect.position.x + 20, card_rect.position.y + 180), "Ghost #%d" % (i + 1), HORIZONTAL_ALIGNMENT_LEFT, 200, 24, COL_TEXT)
		draw_string(font, Vector2(card_rect.position.x + 20, card_rect.position.y + 215), "Height: %d m" % int(max_h / 10), HORIZONTAL_ALIGNMENT_LEFT, 200, 20, COL_DIM)
		draw_string(font, Vector2(card_rect.position.x + 20, card_rect.position.y + 245), "Press %d" % (i + 1), HORIZONTAL_ALIGNMENT_LEFT, 200, 22, COL_ACCENT)
	# Skip option
	draw_string(font, Vector2(0, 560), "Press ESC to skip", HORIZONTAL_ALIGNMENT_CENTER, VIEW_W, 24, COL_DIM)

func _draw_result() -> void:
	draw_rect(Rect2(0, 0, VIEW_W, VIEW_H), COL_BG)
	# Stars
	for i in range(30):
		var sx = fmod(i * 137.0 + 50.0, VIEW_W)
		var sy = fmod(i * 89.0, VIEW_H)
		draw_circle(Vector2(sx, sy), 1.5, Color(1, 1, 1, 0.3))
	# Panel
	var panel_rect = Rect2(340, 120, 600, 480)
	draw_texture_rect(PANEL_SVG, panel_rect, false)
	draw_string(font, Vector2(0, 200), "RUN COMPLETE", HORIZONTAL_ALIGNMENT_CENTER, VIEW_W, 48, COL_ACCENT2)
	draw_string(font, Vector2(0, 270), "Height Reached: %d m" % int(current_height / 10), HORIZONTAL_ALIGNMENT_CENTER, VIEW_W, 32, COL_TEXT)
	draw_string(font, Vector2(0, 320), "Best Height: %d m" % int(best_height / 10), HORIZONTAL_ALIGNMENT_CENTER, VIEW_W, 28, COL_ACCENT2)
	draw_string(font, Vector2(0, 370), "Ghosts Created: %d" % ghosts_created, HORIZONTAL_ALIGNMENT_CENTER, VIEW_W, 28, COL_GHOST)
	draw_string(font, Vector2(0, 420), "Attempt: %d" % attempt, HORIZONTAL_ALIGNMENT_CENTER, VIEW_W, 28, COL_TEXT)
	if trail_unlocked:
		draw_string(font, Vector2(0, 470), "Trail Effect Unlocked!", HORIZONTAL_ALIGNMENT_CENTER, VIEW_W, 26, COL_ACCENT2)
	if message_timer > 0:
		draw_string(font, Vector2(0, 520), message, HORIZONTAL_ALIGNMENT_CENTER, VIEW_W, 30, COL_ACCENT2)
	# Prompt
	var pulse = 0.6 + 0.4 * sin(title_pulse * 3.0)
	draw_string(font, Vector2(0, 580), "Press ENTER to Climb Again", HORIZONTAL_ALIGNMENT_CENTER, VIEW_W, 30, Color(COL_ACCENT, pulse))