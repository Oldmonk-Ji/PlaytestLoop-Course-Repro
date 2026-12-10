extends Node2D

const RenderKit = preload("res://RenderKit.gd")
const SVG_BOX = preload("res://assets/authored/signal_box.svg")
const SVG_TRAIN = preload("res://assets/authored/train_icon.svg")
const SVG_STATION = preload("res://assets/authored/station.svg")
const SVG_SIGNAL = preload("res://assets/authored/signal_post.svg")

const VIEW_W = 1280.0
const VIEW_H = 720.0

const COL_BG = Color("#0d131b")
const COL_PANEL = Color("#1a2530")
const COL_PANEL_HI = Color("#2c3a4a")
const COL_BORDER = Color("#4a5c70")
const COL_TEXT = Color("#e8eef4")
const COL_DIM = Color("#8a9aaa")
const COL_ACCENT = Color("#e8b04a")
const COL_GREEN = Color("#4ad06a")
const COL_RED = Color("#ff4a4a")
const COL_AMBER = Color("#ffb84a")
const COL_BLUE = Color("#4a9aff")
const COL_PURPLE = Color("#b06aff")

enum Screen { TITLE, PLAY, RESULT }

var screen: int = Screen.TITLE
var t: float = 0.0
var font: Font

# Board layout
var nodes: Array = []
var edges: Array = []
var trains: Array = []
var signals: Array = []
var switches: Array = []

# Game state
var shift_time: float = 0.0
var shift_duration: float = 90.0
var score: int = 0
var delivered: int = 0
var incidents: int = 0
var total_delay: float = 0.0
var spawn_timer: float = 0.0
var spawn_index: int = 0
var spawn_schedule: Array = []
var rng: RandomNumberGenerator
var message: String = ""
var message_timer: float = 0.0
var hover_node: int = -1
var selected_switch: int = -1
var flash: float = 0.0
var flash_color: Color = COL_GREEN

# Title buttons
var btn_start: Rect2 = Rect2(490, 440, 300, 70)
var btn_retry: Rect2 = Rect2(340, 560, 260, 64)
var btn_title: Rect2 = Rect2(680, 560, 260, 64)

func _ready() -> void:
	font = ThemeDB.fallback_font
	rng = RandomNumberGenerator.new()
	rng.seed = 12345
	_build_board()
	_build_schedule()
	var args = OS.get_cmdline_user_args()
	var scenario = ""
	for i in range(args.size()):
		if args[i] == "--scenario" and i + 1 < args.size():
			scenario = args[i + 1]
	if scenario == "shift":
		_start_shift()
	elif scenario == "result":
		_start_shift()
		shift_time = shift_duration - 1.0
		delivered = 6
		incidents = 1
		score = 420
		total_delay = 12.0
		_end_shift()

func _build_board() -> void:
	nodes = [
		{"pos": Vector2(140, 360), "name": "West Yard", "type": "entry"},
		{"pos": Vector2(400, 240), "name": "Jct A", "type": "junction"},
		{"pos": Vector2(400, 480), "name": "Jct B", "type": "junction"},
		{"pos": Vector2(640, 360), "name": "Central", "type": "station"},
		{"pos": Vector2(880, 240), "name": "Jct C", "type": "junction"},
		{"pos": Vector2(880, 480), "name": "Jct D", "type": "junction"},
		{"pos": Vector2(1140, 360), "name": "East Depot", "type": "exit"},
	]
	edges = [
		{"a": 0, "b": 1, "id": 0},
		{"a": 0, "b": 2, "id": 1},
		{"a": 1, "b": 3, "id": 2},
		{"a": 2, "b": 3, "id": 3},
		{"a": 3, "b": 4, "id": 4},
		{"a": 3, "b": 5, "id": 5},
		{"a": 4, "b": 6, "id": 6},
		{"a": 5, "b": 6, "id": 7},
	]
	signals = [
		{"node": 1, "green": true, "pos": Vector2(400, 240)},
		{"node": 2, "green": true, "pos": Vector2(400, 480)},
		{"node": 4, "green": true, "pos": Vector2(880, 240)},
		{"node": 5, "green": true, "pos": Vector2(880, 480)},
	]
	switches = [
		{"node": 1, "route": 0, "options": [2, 3]},
		{"node": 2, "route": 0, "options": [3, 2]},
		{"node": 4, "route": 0, "options": [6, 7]},
		{"node": 5, "route": 0, "options": [7, 6]},
	]

func _build_schedule() -> void:
	spawn_schedule = [
		{"time": 2.0, "color": COL_AMBER, "dest": 6, "name": "Local 12"},
		{"time": 8.0, "color": COL_BLUE, "dest": 6, "name": "Express 4"},
		{"time": 14.0, "color": COL_GREEN, "dest": 6, "name": "Freight 7"},
		{"time": 20.0, "color": COL_PURPLE, "dest": 6, "name": "Night Owl"},
		{"time": 26.0, "color": COL_AMBER, "dest": 6, "name": "Local 15"},
		{"time": 32.0, "color": COL_BLUE, "dest": 6, "name": "Express 9"},
		{"time": 38.0, "color": COL_GREEN, "dest": 6, "name": "Freight 3"},
		{"time": 44.0, "color": COL_PURPLE, "dest": 6, "name": "Night Owl 2"},
		{"time": 50.0, "color": COL_AMBER, "dest": 6, "name": "Local 18"},
		{"time": 56.0, "color": COL_BLUE, "dest": 6, "name": "Express 11"},
		{"time": 62.0, "color": COL_GREEN, "dest": 6, "name": "Freight 5"},
		{"time": 68.0, "color": COL_PURPLE, "dest": 6, "name": "Night Owl 3"},
	]

func _start_shift() -> void:
	screen = Screen.PLAY
	shift_time = 0.0
	score = 0
	delivered = 0
	incidents = 0
	total_delay = 0.0
	spawn_timer = 0.0
	spawn_index = 0
	trains.clear()
	for s in signals:
		s.green = true
	for sw in switches:
		sw.route = 0
	message = "Shift started. Route trains to East Depot."
	message_timer = 3.0

func _end_shift() -> void:
	screen = Screen.RESULT

func _process(delta: float) -> void:
	t += delta
	if message_timer > 0.0:
		message_timer -= delta
	if flash > 0.0:
		flash -= delta
	if screen == Screen.PLAY:
		_update_play(delta)
	queue_redraw()

func _update_play(delta: float) -> void:
	shift_time += delta
	if shift_time >= shift_duration:
		_end_shift()
		return
	# Spawn trains
	if spawn_index < spawn_schedule.size():
		var sched = spawn_schedule[spawn_index]
		if shift_time >= sched.time:
			_spawn_train(sched)
			spawn_index += 1
	# Update trains
	var i = trains.size() - 1
	while i >= 0:
		var tr = trains[i]
		_update_train(tr, delta)
		if tr.done:
			trains.remove_at(i)
		i -= 1

func _spawn_train(sched: Dictionary) -> void:
	var tr = {
		"pos": nodes[0].pos,
		"node": 0,
		"next": -1,
		"progress": 0.0,
		"color": sched.color,
		"name": sched.name,
		"dest": sched.dest,
		"done": false,
		"waiting": false,
		"delay": 0.0,
		"speed": 0.35,
		"path": [],
	}
	# Determine initial route
	tr.next = _pick_next(tr.node, tr.dest)
	trains.append(tr)

func _pick_next(from_node: int, dest: int) -> int:
	# Simple BFS to find next hop
	var visited = {}
	var queue = [[from_node, []]]
	while queue.size() > 0:
		var cur = queue.pop_front()
		var n = cur[0]
		var path = cur[1]
		if n == dest:
			if path.size() > 0:
				return path[0]
			return -1
		if visited.has(n):
			continue
		visited[n] = true
		for e in edges:
			var other = -1
			if e.a == n:
				other = e.b
			elif e.b == n:
				other = e.a
			if other >= 0 and not visited.has(other):
				var np = path.duplicate()
				np.append(other)
				queue.append([other, np])
	return -1

func _update_train(tr: Dictionary, delta: float) -> void:
	if tr.next < 0:
		tr.done = true
		return
	# Check signal at current node
	var sig = _signal_at(tr.node)
	if sig >= 0 and not signals[sig].green:
		tr.waiting = true
		tr.delay += delta
		total_delay += delta
		return
	tr.waiting = false
	# Check occupancy ahead
	var next_node = tr.next
	for other in trains:
		if other == tr:
			continue
		if other.node == next_node and other.progress < 0.5:
			tr.waiting = true
			tr.delay += delta
			total_delay += delta
			return
	# Move
	var from_pos = nodes[tr.node].pos
	var to_pos = nodes[next_node].pos
	tr.progress += tr.speed * delta
	if tr.progress >= 1.0:
		tr.progress = 0.0
		tr.node = next_node
		if tr.node == tr.dest:
			tr.done = true
			delivered += 1
			score += 100
			if tr.delay < 2.0:
				score += 50
			flash = 0.5
			flash_color = tr.color
			message = "%s delivered!" % tr.name
			message_timer = 2.0
			return
		tr.next = _pick_next(tr.node, tr.dest)
		# Apply switch
		var sw = _switch_at(tr.node)
		if sw >= 0:
			var opts = switches[sw].options
			if tr.next == opts[0] or tr.next == opts[1]:
				pass
	tr.pos = from_pos.lerp(to_pos, tr.progress)

func _signal_at(node: int) -> int:
	for i in range(signals.size()):
		if signals[i].node == node:
			return i
	return -1

func _switch_at(node: int) -> int:
	for i in range(switches.size()):
		if switches[i].node == node:
			return i
	return -1

func _input(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
		_handle_click(event.position)
	elif event is InputEventMouseMotion:
		hover_node = _node_at(event.position)
	elif event is InputEventKey and event.pressed:
		if event.keycode == KEY_ESCAPE:
			if screen == Screen.PLAY:
				_end_shift()
			elif screen == Screen.RESULT:
				screen = Screen.TITLE
		elif event.keycode == KEY_ENTER or event.keycode == KEY_SPACE:
			if screen == Screen.TITLE:
				_start_shift()
			elif screen == Screen.RESULT:
				_start_shift()

func _handle_click(pos: Vector2) -> void:
	if screen == Screen.TITLE:
		if btn_start.has_point(pos):
			_start_shift()
	elif screen == Screen.RESULT:
		if btn_retry.has_point(pos):
			_start_shift()
		elif btn_title.has_point(pos):
			screen = Screen.TITLE
	elif screen == Screen.PLAY:
		# Check signals
		for i in range(signals.size()):
			var sp = signals[i].pos
			if pos.distance_to(sp) < 40:
				signals[i].green = not signals[i].green
				flash = 0.3
				flash_color = COL_GREEN if signals[i].green else COL_RED
				return
		# Check switches
		for i in range(switches.size()):
			var sw = switches[i]
			var np = nodes[sw.node].pos
			if pos.distance_to(np) < 50:
				sw.route = 1 - sw.route
				flash = 0.3
				flash_color = COL_ACCENT
				return

func _node_at(pos: Vector2) -> int:
	for i in range(nodes.size()):
		if pos.distance_to(nodes[i].pos) < 40:
			return i
	return -1

func _draw() -> void:
	if screen == Screen.TITLE:
		_draw_title()
	elif screen == Screen.PLAY:
		_draw_play()
	elif screen == Screen.RESULT:
		_draw_result()

func _draw_title() -> void:
	draw_texture_rect(SVG_BOX, Rect2(0, 0, VIEW_W, VIEW_H), false)
	# Dark overlay
	draw_rect(Rect2(0, 0, VIEW_W, VIEW_H), Color(0.05, 0.08, 0.11, 0.55))
	# Title panel
	var tp = Rect2(340, 120, 600, 280)
	RenderKit.draw_panel(self, tp)
	draw_string(font, Vector2(400, 200), "SIGNAL RAIL", HORIZONTAL_ALIGNMENT_LEFT, -1, 56, COL_ACCENT)
	draw_string(font, Vector2(400, 260), "DISPATCHER", HORIZONTAL_ALIGNMENT_LEFT, -1, 56, COL_TEXT)
	draw_string(font, Vector2(400, 320), "A quiet shift. A crowded board.", HORIZONTAL_ALIGNMENT_LEFT, -1, 24, COL_DIM)
	draw_string(font, Vector2(400, 360), "Route every train. Keep the timetable.", HORIZONTAL_ALIGNMENT_LEFT, -1, 24, COL_DIM)
	# Train icon
	draw_texture_rect(SVG_TRAIN, Rect2(160, 160, 160, 96), false)
	draw_texture_rect(SVG_SIGNAL, Rect2(1000, 140, 64, 160), false)
	# Start button
	RenderKit.draw_button(self, btn_start, true)
	draw_string(font, Vector2(btn_start.position.x + 60, btn_start.position.y + 46), "START SHIFT", HORIZONTAL_ALIGNMENT_LEFT, -1, 32, COL_TEXT)
	# Instructions
	draw_string(font, Vector2(340, 560), "Click signals to hold/release. Click junctions to flip switches.", HORIZONTAL_ALIGNMENT_LEFT, -1, 22, COL_DIM)
	draw_string(font, Vector2(340, 596), "Deliver trains to East Depot before the shift ends.", HORIZONTAL_ALIGNMENT_LEFT, -1, 22, COL_DIM)

func _draw_play() -> void:
	draw_rect(Rect2(0, 0, VIEW_W, VIEW_H), COL_BG)
	# Board panel
	var bp = Rect2(40, 100, 1200, 520)
	RenderKit.draw_panel(self, bp)
	# Draw edges
	for e in edges:
		var a = nodes[e.a].pos
		var b = nodes[e.b].pos
		draw_line(a, b, Color("#2a3846"), 10)
		draw_line(a, b, Color("#3a4a5c"), 4)
	# Draw nodes
	for i in range(nodes.size()):
		var n = nodes[i]
		var p = n.pos
		if n.type == "station":
			draw_texture_rect(SVG_STATION, Rect2(p.x - 60, p.y - 40, 120, 80), false)
		elif n.type == "entry" or n.type == "exit":
			draw_circle(p, 28, COL_PANEL_HI)
			draw_circle(p, 24, COL_BORDER)
			draw_circle(p, 18, COL_PANEL)
		else:
			draw_circle(p, 22, COL_PANEL_HI)
			draw_circle(p, 18, COL_BORDER)
		draw_string(font, p + Vector2(-40, 50), n.name, HORIZONTAL_ALIGNMENT_LEFT, -1, 18, COL_DIM)
	# Draw switches
	for i in range(switches.size()):
		var sw = switches[i]
		var np = nodes[sw.node].pos
		var opts = sw.options
		var target = nodes[opts[sw.route]].pos
		var dir = (target - np).normalized()
		var arrow_end = np + dir * 40
		draw_line(np, arrow_end, COL_ACCENT, 6)
		draw_circle(arrow_end, 8, COL_ACCENT)
	# Draw signals
	for i in range(signals.size()):
		var sig = signals[i]
		var sp = sig.pos + Vector2(0, -50)
		var col = COL_GREEN if sig.green else COL_RED
		draw_circle(sp, 16, COL_PANEL)
		draw_circle(sp, 12, col)
		draw_circle(sp, 18, Color(col.r, col.g, col.b, 0.3))
	# Draw trains
	for tr in trains:
		var p = tr.pos
		draw_circle(p, 20, tr.color)
		draw_circle(p, 14, tr.color.lightened(0.3))
		draw_circle(p, 6, COL_TEXT)
		if tr.waiting:
			draw_circle(p + Vector2(0, -28), 8, COL_RED)
	# HUD
	RenderKit.draw_top_bar(self)
	draw_string(font, Vector2(40, 50), "SIGNAL RAIL DISPATCHER", HORIZONTAL_ALIGNMENT_LEFT, -1, 28, COL_ACCENT)
	var time_left = max(0.0, shift_duration - shift_time)
	draw_string(font, Vector2(500, 50), "TIME: %ds" % int(time_left), HORIZONTAL_ALIGNMENT_LEFT, -1, 26, COL_TEXT)
	draw_string(font, Vector2(700, 50), "SCORE: %d" % score, HORIZONTAL_ALIGNMENT_LEFT, -1, 26, COL_TEXT)
	draw_string(font, Vector2(900, 50), "DELIVERED: %d" % delivered, HORIZONTAL_ALIGNMENT_LEFT, -1, 26, COL_GREEN)
	draw_string(font, Vector2(1120, 50), "INC: %d" % incidents, HORIZONTAL_ALIGNMENT_LEFT, -1, 26, COL_RED)
	# Message
	if message_timer > 0.0:
		var mp = Rect2(340, 640, 600, 50)
		RenderKit.draw_panel(self, mp)
		draw_string(font, Vector2(360, 672), message, HORIZONTAL_ALIGNMENT_LEFT, -1, 24, COL_TEXT)
	# Flash
	if flash > 0.0:
		draw_rect(Rect2(0, 0, VIEW_W, VIEW_H), Color(flash_color.r, flash_color.g, flash_color.b, flash * 0.15))

func _draw_result() -> void:
	RenderKit.draw_result_backdrop(self, t)
	var rp = Rect2(340, 140, 600, 440)
	RenderKit.draw_panel(self, rp)
	draw_string(font, Vector2(400, 220), "SHIFT COMPLETE", HORIZONTAL_ALIGNMENT_LEFT, -1, 44, COL_ACCENT)
	draw_string(font, Vector2(400, 290), "Trains delivered: %d" % delivered, HORIZONTAL_ALIGNMENT_LEFT, -1, 28, COL_TEXT)
	draw_string(font, Vector2(400, 340), "Incidents: %d" % incidents, HORIZONTAL_ALIGNMENT_LEFT, -1, 28, COL_RED if incidents > 0 else COL_GREEN)
	draw_string(font, Vector2(400, 390), "Total delay: %.1fs" % total_delay, HORIZONTAL_ALIGNMENT_LEFT, -1, 28, COL_AMBER)
	draw_string(font, Vector2(400, 440), "Final score: %d" % score, HORIZONTAL_ALIGNMENT_LEFT, -1, 32, COL_ACCENT)
	var rating = "TRAINEE"
	if score >= 600:
		rating = "MASTER DISPATCHER"
	elif score >= 400:
		rating = "SENIOR DISPATCHER"
	elif score >= 200:
		rating = "DISPATCHER"
	draw_string(font, Vector2(400, 500), "Rating: %s" % rating, HORIZONTAL_ALIGNMENT_LEFT, -1, 28, COL_BLUE)
	RenderKit.draw_button(self, btn_retry, true)
	draw_string(font, Vector2(btn_retry.position.x + 50, btn_retry.position.y + 42), "RETRY", HORIZONTAL_ALIGNMENT_LEFT, -1, 28, COL_TEXT)
	RenderKit.draw_button(self, btn_title, true)
	draw_string(font, Vector2(btn_title.position.x + 40, btn_title.position.y + 42), "TITLE", HORIZONTAL_ALIGNMENT_LEFT, -1, 28, COL_TEXT)