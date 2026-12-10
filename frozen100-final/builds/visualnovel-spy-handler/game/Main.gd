extends Node2D

const FONT_SIZE = 24
const SMALL_FONT = 20
const TITLE_FONT = 56
const HUD_FONT = 26

const COL_BG = Color("#0d131b")
const COL_PANEL = Color("#1a2430")
const COL_PANEL_LIGHT = Color("#243444")
const COL_BORDER = Color("#3a5a72")
const COL_ACCENT = Color("#e8b84a")
const COL_DANGER = Color("#d94a4a")
const COL_SAFE = Color("#4fae6e")
const COL_TEXT = Color("#e8dcc0")
const COL_DIM = Color("#8a9aaa")
const COL_AMBER = Color("#ffb84a")

const OpsRoom = preload("res://assets/authored/ops_room.svg")
const AgentPortrait = preload("res://assets/authored/agent_portrait.svg")
const DossierFolder = preload("res://assets/authored/dossier_folder.svg")
const RadioTower = preload("res://assets/authored/radio_tower.svg")

enum Screen { TITLE, PLAY, RESULT }

var screen = Screen.TITLE
var time_elapsed = 0.0
var time_scale = 1.0
var game_time = 0.0
var paused = false

var agents = []
var messages = []
var active_message = -1
var selected_option = -1
var intel_gathered = 0
var operations_completed = 0
var operations_failed = 0
var total_operations = 4
var game_over = false
var result_timer = 0.0
var flash_timer = 0.0
var flash_color = Color.WHITE
var message_queue = []
var next_message_time = 0.0
var rng = RandomNumberGenerator.new()
var scenario_name = ""
var hover_option = -1
var hover_button = ""
var title_pulse = 0.0
var log_lines = []
var selected_agent = -1
var show_dossier = false
var dossier_agent = -1

var buttons = {}

func _ready():
	rng.seed = 12345
	var args = OS.get_cmdline_user_args()
	for i in range(args.size()):
		if args[i] == "--scenario" and i + 1 < args.size():
			scenario_name = args[i + 1]
	_init_agents()
	_init_messages()
	if scenario_name != "":
		_load_scenario(scenario_name)
	else:
		screen = Screen.TITLE

func _init_agents():
	agents = [
		{"name": "MIRAGE", "trust": 85, "status": "active", "location": "Prague", "op": "Operation Glasshouse", "portrait_tint": Color.WHITE},
		{"name": "CIPHER", "trust": 70, "status": "active", "location": "Vienna", "op": "Operation Nightfall", "portrait_tint": Color("#aaccff")},
		{"name": "RAVEN", "trust": 60, "status": "active", "location": "Budapest", "op": "Operation Ironveil", "portrait_tint": Color("#ffccaa")},
		{"name": "GHOST", "trust": 45, "status": "active", "location": "Berlin", "op": "Operation Coldfront", "portrait_tint": Color("#ccffcc")},
	]

func _init_messages():
	messages = []
	message_queue = []
	# Message 0: MIRAGE - target sighting
	message_queue.append({
		"agent": 0,
		"text": "Target sighted at Cafe Louvre. He's meeting a contact. I can tail or wait for your order. Window is tight.",
		"urgency": 2,
		"options": [
			{"text": "Tail the target. Do not lose him.", "cost": 0, "intel": 2, "risk": 30, "trust_delta": 5, "result": "MIRAGE tails the target through winding streets. Intel secured."},
			{"text": "Hold position. Photograph the contact.", "cost": 0, "intel": 1, "risk": 10, "trust_delta": 2, "result": "MIRAGE photographs the contact. Partial intel."},
			{"text": "Abort. Return to safehouse.", "cost": 0, "intel": 0, "risk": 0, "trust_delta": -5, "result": "MIRAGE withdraws. Window closes."},
		],
		"arrival": 2.0,
	})
	# Message 1: CIPHER - tail warning
	message_queue.append({
		"agent": 1,
		"text": "I've picked up a tail near Stephansplatz. Two men, dark coats. Requesting extraction or evasion protocol.",
		"urgency": 3,
		"options": [
			{"text": "Evasion protocol. Lose them in the crowd.", "cost": 0, "intel": 1, "risk": 25, "trust_delta": 3, "result": "CIPHER slips the tail through the cathedral crowd."},
			{"text": "Extraction team. Costly but safe.", "cost": 2, "intel": 0, "risk": 5, "trust_delta": 8, "result": "Extraction successful. CIPHER is safe."},
			{"text": "Stand by. We need that intel.", "cost": 0, "intel": 2, "risk": 45, "trust_delta": -8, "result": "CIPHER is compromised. Intel is tainted."},
		],
		"arrival": 8.0,
	})
	# Message 2: RAVEN - suspicious intel
	message_queue.append({
		"agent": 2,
		"text": "I have the documents. But something feels wrong. The safehouse was too easy to find. Requesting verification before I move.",
		"urgency": 2,
		"options": [
			{"text": "Proceed. The intel is verified.", "cost": 0, "intel": 2, "risk": 40, "trust_delta": -10, "result": "RAVEN walks into a trap. Documents are forged."},
			{"text": "Abort. Burn the safehouse.", "cost": 1, "intel": 0, "risk": 5, "trust_delta": 10, "result": "RAVEN burns the safehouse. Network is safe."},
			{"text": "Cross-reference with MIRAGE's report.", "cost": 0, "intel": 1, "risk": 15, "trust_delta": 5, "result": "Cross-reference reveals the intel is planted. RAVEN withdraws."},
		],
		"arrival": 14.0,
	})
	# Message 3: GHOST - extraction request
	message_queue.append({
		"agent": 3,
		"text": "I'm burned. They know my face. I need extraction NOW or I won't make it to the border.",
		"urgency": 3,
		"options": [
			{"text": "Extraction. All resources to GHOST.", "cost": 3, "intel": 0, "risk": 10, "trust_delta": 10, "result": "GHOST is extracted. Costly but alive."},
			{"text": "Go dark. We'll find another way.", "cost": 0, "intel": 0, "risk": 50, "trust_delta": -15, "result": "GHOST goes dark. Contact lost."},
			{"text": "One more job first. Then extraction.", "cost": 0, "intel": 2, "risk": 60, "trust_delta": -20, "result": "GHOST is captured. Intel is lost."},
		],
		"arrival": 20.0,
	})
	# Message 4: MIRAGE - follow-up
	message_queue.append({
		"agent": 0,
		"text": "The contact is meeting someone new. I think it's a double agent. Should I intercept?",
		"urgency": 2,
		"options": [
			{"text": "Intercept. We need answers.", "cost": 1, "intel": 2, "risk": 35, "trust_delta": 5, "result": "MIRAGE intercepts the double agent. Critical intel."},
			{"text": "Observe only. Do not engage.", "cost": 0, "intel": 1, "risk": 10, "trust_delta": 2, "result": "MIRAGE observes. Partial intel."},
		],
		"arrival": 26.0,
	})
	# Message 5: CIPHER - final report
	message_queue.append({
		"agent": 1,
		"text": "I've decoded the transmission. It's a list of our safehouses. Someone inside is leaking.",
		"urgency": 3,
		"options": [
			{"text": "Bring it in. We'll handle it internally.", "cost": 1, "intel": 3, "risk": 15, "trust_delta": 8, "result": "CIPHER delivers the list. Network secured."},
			{"text": "Destroy it. We can't risk it falling into wrong hands.", "cost": 0, "intel": 0, "risk": 5, "trust_delta": -5, "result": "The list is destroyed. The leak remains."},
		],
		"arrival": 32.0,
	})

func _load_scenario(name):
	screen = Screen.PLAY
	game_time = 0.0
	time_elapsed = 0.0
	if name == "mid_game":
		game_time = 15.0
		time_elapsed = 15.0
		# Process first few messages
		for i in range(3):
			if i < message_queue.size():
				var msg = message_queue[i]
				msg["arrived"] = true
				msg["resolved"] = true
				msg["chosen"] = 0
				intel_gathered += msg["options"][0]["intel"]
				operations_completed += 1
		# Set next message
		next_message_time = 20.0
		# Add a pending message
		if message_queue.size() > 3:
			var pending = message_queue[3]
			pending["arrived"] = true
			messages.append(pending)
			active_message = 0
	elif name == "result":
		game_time = 40.0
		time_elapsed = 40.0
		intel_gathered = 7
		operations_completed = 3
		operations_failed = 1
		game_over = true
		screen = Screen.RESULT
	elif name == "title_flow":
		screen = Screen.TITLE
	else:
		screen = Screen.PLAY

func _process(delta):
	title_pulse += delta
	if flash_timer > 0:
		flash_timer -= delta
	if screen == Screen.TITLE:
		return
	if screen == Screen.RESULT:
		result_timer += delta
		return
	if paused or game_over:
		return
	time_elapsed += delta * time_scale
	game_time += delta * time_scale
	# Check for new messages
	if message_queue.size() > 0:
		var next_msg = message_queue[0]
		if game_time >= next_msg["arrival"]:
			next_msg["arrived"] = true
			messages.append(next_msg)
			message_queue.pop_front()
			if active_message < 0:
				active_message = 0
			flash_timer = 0.5
			flash_color = COL_AMBER
			_add_log("New transmission from " + agents[next_msg["agent"]]["name"])
	# Check for message timeouts
	for i in range(messages.size()):
		var msg = messages[i]
		if msg.get("resolved", false):
			continue
		var age = game_time - msg["arrival"]
		var timeout = 12.0 + msg["urgency"] * 4.0
		if age > timeout:
			_resolve_message(i, -1)
	# Check game end
	if message_queue.size() == 0 and messages.size() == 0 and not game_over:
		_end_game()
	# Update agent statuses
	for a in agents:
		if a["trust"] <= 0:
			a["status"] = "turned"
		elif a["trust"] < 30:
			a["status"] = "compromised"

func _add_log(text):
	log_lines.append(text)
	if log_lines.size() > 6:
		log_lines.pop_front()

func _resolve_message(idx, option_idx):
	if idx < 0 or idx >= messages.size():
		return
	var msg = messages[idx]
	if msg.get("resolved", false):
		return
	msg["resolved"] = true
	msg["chosen"] = option_idx
	var agent = agents[msg["agent"]]
	if option_idx >= 0 and option_idx < msg["options"].size():
		var opt = msg["options"][option_idx]
		intel_gathered += opt["intel"]
		agent["trust"] += opt["trust_delta"]
		agent["trust"] = clampi(agent["trust"], 0, 100)
		var risk_roll = rng.randi_range(0, 100)
		if risk_roll < opt["risk"]:
			agent["status"] = "captured"
			operations_failed += 1
			flash_color = COL_DANGER
			_add_log(agent["name"] + " CAPTURED: " + opt["result"])
		else:
			operations_completed += 1
			flash_color = COL_SAFE
			_add_log(agent["name"] + ": " + opt["result"])
		flash_timer = 0.6
	else:
		agent["trust"] -= 10
		agent["trust"] = clampi(agent["trust"], 0, 100)
		operations_failed += 1
		flash_color = COL_DANGER
		flash_timer = 0.6
		_add_log(agent["name"] + ": No response. Window closed.")
	# Remove resolved message after a delay
	messages.remove_at(idx)
	if active_message >= messages.size():
		active_message = messages.size() - 1
	if active_message < 0 and messages.size() > 0:
		active_message = 0

func _end_game():
	game_over = true
	screen = Screen.RESULT
	result_timer = 0.0

func _input(event):
	if event is InputEventKey and event.pressed and not event.echo:
		_handle_key(event.keycode)
	elif event is InputEventMouseButton and event.pressed:
		if event.button_index == MOUSE_BUTTON_LEFT:
			_handle_click(event.position)
	elif event is InputEventMouseMotion:
		_handle_hover(event.position)

func _handle_key(keycode):
	if screen == Screen.TITLE:
		if keycode == KEY_ENTER or keycode == KEY_SPACE:
			screen = Screen.PLAY
			game_time = 0.0
			time_elapsed = 0.0
		return
	if screen == Screen.RESULT:
		if keycode == KEY_ENTER or keycode == KEY_SPACE:
			_restart()
		return
	if game_over:
		return
	if keycode == KEY_SPACE:
		paused = not paused
		return
	if keycode == KEY_1 or keycode == KEY_2 or keycode == KEY_3 or keycode == KEY_4:
		var opt_idx = keycode - KEY_1
		if active_message >= 0 and active_message < messages.size():
			var msg = messages[active_message]
			if opt_idx < msg["options"].size():
				_resolve_message(active_message, opt_idx)
		return
	if keycode == KEY_TAB:
		if messages.size() > 0:
			active_message = (active_message + 1) % messages.size()
		return
	if keycode == KEY_UP:
		time_scale = min(time_scale + 0.5, 3.0)
		return
	if keycode == KEY_DOWN:
		time_scale = max(time_scale - 0.5, 0.5)
		return
	if keycode == KEY_D:
		show_dossier = not show_dossier
		return
	if keycode == KEY_ESCAPE:
		if show_dossier:
			show_dossier = false
		else:
			screen = Screen.TITLE
		return

func _handle_click(pos):
	if screen == Screen.TITLE:
		if Rect2(490, 480, 300, 70).has_point(pos):
			screen = Screen.PLAY
			game_time = 0.0
			time_elapsed = 0.0
		return
	if screen == Screen.RESULT:
		if Rect2(490, 560, 300, 70).has_point(pos):
			_restart()
		return
	if game_over:
		return
	# Check option buttons
	if active_message >= 0 and active_message < messages.size():
		var msg = messages[active_message]
		var base_y = 420
		for i in range(msg["options"].size()):
			var rect = Rect2(340, base_y + i * 62, 600, 54)
			if rect.has_point(pos):
				_resolve_message(active_message, i)
				return
	# Check message tabs
	for i in range(messages.size()):
		var rect = Rect2(20, 140 + i * 70, 280, 60)
		if rect.has_point(pos):
			active_message = i
			return
	# Check time controls
	if Rect2(1100, 640, 60, 50).has_point(pos):
		time_scale = min(time_scale + 0.5, 3.0)
		return
	if Rect2(1170, 640, 60, 50).has_point(pos):
		time_scale = max(time_scale - 0.5, 0.5)
		return
	# Check dossier
	if Rect2(20, 640, 200, 50).has_point(pos):
		show_dossier = not show_dossier
		return

func _handle_hover(pos):
	hover_option = -1
	hover_button = ""
	if screen == Screen.TITLE:
		if Rect2(490, 480, 300, 70).has_point(pos):
			hover_button = "start"
		return
	if screen == Screen.RESULT:
		if Rect2(490, 560, 300, 70).has_point(pos):
			hover_button = "restart"
		return
	if active_message >= 0 and active_message < messages.size():
		var msg = messages[active_message]
		var base_y = 420
		for i in range(msg["options"].size()):
			var rect = Rect2(340, base_y + i * 62, 600, 54)
			if rect.has_point(pos):
				hover_option = i
				return

func _restart():
	screen = Screen.TITLE
	game_time = 0.0
	time_elapsed = 0.0
	game_over = false
	intel_gathered = 0
	operations_completed = 0
	operations_failed = 0
	active_message = -1
	selected_option = -1
	show_dossier = false
	log_lines = []
	time_scale = 1.0
	paused = false
	_init_agents()
	_init_messages()

func _draw():
	var font = ThemeDB.fallback_font
	if screen == Screen.TITLE:
		_draw_title(font)
	elif screen == Screen.PLAY:
		_draw_play(font)
	elif screen == Screen.RESULT:
		_draw_result(font)

func _draw_title(font):
	draw_texture_rect(OpsRoom, Rect2(0, 0, 1280, 720), false)
	draw_rect(Rect2(0, 0, 1280, 720), Color(0, 0, 0, 0.55))
	# Title panel
	draw_rect(Rect2(340, 120, 600, 320), Color(0.1, 0.14, 0.18, 0.92))
	draw_rect(Rect2(340, 120, 600, 320), COL_BORDER, false, 3)
	draw_rect(Rect2(340, 120, 600, 6), COL_ACCENT)
	# Radio tower icon
	draw_texture_rect(RadioTower, Rect2(560, 140, 160, 200), false)
	# Title text
	var title = "SPY HANDLER"
	var tw = font.get_string_size(title, HORIZONTAL_ALIGNMENT_LEFT, -1, TITLE_FONT).x
	draw_string(font, Vector2(640 - tw / 2, 380), title, HORIZONTAL_ALIGNMENT_LEFT, -1, TITLE_FONT, COL_ACCENT)
	var sub = "DEAD DROP"
	var sw = font.get_string_size(sub, HORIZONTAL_ALIGNMENT_LEFT, -1, 32).x
	draw_string(font, Vector2(640 - sw / 2, 420), sub, HORIZONTAL_ALIGNMENT_LEFT, -1, 32, COL_TEXT)
	# Start button
	var btn_col = COL_ACCENT if hover_button == "start" else COL_PANEL_LIGHT
	draw_rect(Rect2(490, 480, 300, 70), btn_col)
	draw_rect(Rect2(490, 480, 300, 70), COL_BORDER, false, 3)
	var st = "BEGIN OPERATIONS"
	var stw = font.get_string_size(st, HORIZONTAL_ALIGNMENT_LEFT, -1, 28).x
	draw_string(font, Vector2(640 - stw / 2, 525), st, HORIZONTAL_ALIGNMENT_LEFT, -1, 28, COL_BG if hover_button == "start" else COL_TEXT)
	# Instructions
	var inst = "Press ENTER or click to start"
	var iw = font.get_string_size(inst, HORIZONTAL_ALIGNMENT_LEFT, -1, SMALL_FONT).x
	draw_string(font, Vector2(640 - iw / 2, 590), inst, HORIZONTAL_ALIGNMENT_LEFT, -1, SMALL_FONT, COL_DIM)
	# Dossier folder decoration
	draw_texture_rect(DossierFolder, Rect2(80, 500, 200, 160), false)
	draw_texture_rect(DossierFolder, Rect2(1000, 500, 200, 160), false)

func _draw_play(font):
	draw_texture_rect(OpsRoom, Rect2(0, 0, 1280, 720), false)
	draw_rect(Rect2(0, 0, 1280, 720), Color(0, 0, 0, 0.35))
	# Top bar
	draw_rect(Rect2(0, 0, 1280, 60), Color(0.08, 0.12, 0.16, 0.95))
	draw_rect(Rect2(0, 58, 1280, 3), COL_BORDER)
	draw_string(font, Vector2(20, 40), "SPY HANDLER", HORIZONTAL_ALIGNMENT_LEFT, -1, HUD_FONT, COL_ACCENT)
	# Time display
	var time_str = "T+%02d:%02d" % [int(game_time) / 60, int(game_time) % 60]
	draw_string(font, Vector2(400, 40), time_str, HORIZONTAL_ALIGNMENT_LEFT, -1, HUD_FONT, COL_TEXT)
	# Speed indicator
	var speed_str = "SPEED x%.1f" % time_scale
	draw_string(font, Vector2(560, 40), speed_str, HORIZONTAL_ALIGNMENT_LEFT, -1, SMALL_FONT, COL_AMBER)
	# Intel counter
	var intel_str = "INTEL: %d" % intel_gathered
	draw_string(font, Vector2(800, 40), intel_str, HORIZONTAL_ALIGNMENT_LEFT, -1, HUD_FONT, COL_SAFE)
	# Ops counter
	var ops_str = "OPS: %d/%d" % [operations_completed, total_operations]
	draw_string(font, Vector2(1000, 40), ops_str, HORIZONTAL_ALIGNMENT_LEFT, -1, HUD_FONT, COL_TEXT)
	# Paused indicator
	if paused:
		draw_rect(Rect2(0, 0, 1280, 720), Color(0, 0, 0, 0.5))
		var pt = "PAUSED"
		var pw = font.get_string_size(pt, HORIZONTAL_ALIGNMENT_LEFT, -1, 48).x
		draw_string(font, Vector2(640 - pw / 2, 360), pt, HORIZONTAL_ALIGNMENT_LEFT, -1, 48, COL_ACCENT)
		var ph = "Press SPACE to resume"
		var phw = font.get_string_size(ph, HORIZONTAL_ALIGNMENT_LEFT, -1, SMALL_FONT).x
		draw_string(font, Vector2(640 - phw / 2, 410), ph, HORIZONTAL_ALIGNMENT_LEFT, -1, SMALL_FONT, COL_DIM)
		return
	# Left panel: agent list
	draw_rect(Rect2(10, 70, 300, 560), Color(0.1, 0.14, 0.18, 0.9))
	draw_rect(Rect2(10, 70, 300, 560), COL_BORDER, false, 2)
	draw_string(font, Vector2(30, 100), "AGENTS", HORIZONTAL_ALIGNMENT_LEFT, -1, SMALL_FONT, COL_ACCENT)
	for i in range(agents.size()):
		var a = agents[i]
		var y = 120 + i * 100
		var status_col = COL_SAFE
		if a["status"] == "captured":
			status_col = COL_DANGER
		elif a["status"] == "turned":
			status_col = COL_DANGER
		elif a["status"] == "compromised":
			status_col = COL_AMBER
		draw_rect(Rect2(20, y, 280, 90), COL_PANEL_LIGHT)
		draw_rect(Rect2(20, y, 280, 90), status_col, false, 2)
		# Portrait
		draw_texture_rect(AgentPortrait, Rect2(28, y + 8, 74, 74), false, a["portrait_tint"])
		draw_string(font, Vector2(112, y + 30), a["name"], HORIZONTAL_ALIGNMENT_LEFT, -1, SMALL_FONT, COL_TEXT)
		draw_string(font, Vector2(112, y + 55), a["location"], HORIZONTAL_ALIGNMENT_LEFT, -1, 18, COL_DIM)
		# Trust bar
		var trust_ratio = a["trust"] / 100.0
		draw_rect(Rect2(112, y + 65, 160, 12), Color(0.15, 0.2, 0.25))
		var trust_col = COL_SAFE if a["trust"] > 60 else (COL_AMBER if a["trust"] > 30 else COL_DANGER)
		draw_rect(Rect2(112, y + 65, 160 * trust_ratio, 12), trust_col)
		draw_string(font, Vector2(280, y + 76), str(a["trust"]), HORIZONTAL_ALIGNMENT_LEFT, -1, 16, COL_DIM)
	# Message tabs
	draw_string(font, Vector2(30, 540), "TRANSMISSIONS", HORIZONTAL_ALIGNMENT_LEFT, -1, SMALL_FONT, COL_ACCENT)
	for i in range(messages.size()):
		var msg = messages[i]
		var y = 555 + i * 20
		if y > 620:
			break
		var agent_name = agents[msg["agent"]]["name"]
		var tab_col = COL_AMBER if i == active_message else COL_DIM
		draw_string(font, Vector2(30, y), "> " + agent_name, HORIZONTAL_ALIGNMENT_LEFT, -1, 18, tab_col)
	# Center: active message
	if active_message >= 0 and active_message < messages.size():
		var msg = messages[active_message]
		var agent = agents[msg["agent"]]
		# Message panel
		draw_rect(Rect2(330, 80, 620, 320), Color(0.1, 0.14, 0.18, 0.95))
		draw_rect(Rect2(330, 80, 620, 320), COL_BORDER, false, 2)
		draw_rect(Rect2(330, 80, 620, 6), COL_AMBER)
		# Agent header
		draw_texture_rect(AgentPortrait, Rect2(350, 100, 60, 60), false, agent["portrait_tint"])
		draw_string(font, Vector2(425, 125), agent["name"], HORIZONTAL_ALIGNMENT_LEFT, -1, HUD_FONT, COL_ACCENT)
		draw_string(font, Vector2(425, 150), agent["op"], HORIZONTAL_ALIGNMENT_LEFT, -1, 18, COL_DIM)
		# Urgency indicator
		var urg_col = COL_DANGER if msg["urgency"] >= 3 else (COL_AMBER if msg["urgency"] >= 2 else COL_SAFE)
		draw_rect(Rect2(850, 100, 80, 30), urg_col)
		var urg_text = "URGENT" if msg["urgency"] >= 3 else ("PRIORITY" if msg["urgency"] >= 2 else "ROUTINE")
		draw_string(font, Vector2(860, 122), urg_text, HORIZONTAL_ALIGNMENT_LEFT, -1, 16, COL_BG)
		# Message text
		draw_multiline_string(font, Vector2(350, 190), msg["text"], HORIZONTAL_ALIGNMENT_LEFT, 580, SMALL_FONT, 4, COL_TEXT)
		# Time remaining bar
		var age = game_time - msg["arrival"]
		var timeout = 12.0 + msg["urgency"] * 4.0
		var remaining = max(0.0, 1.0 - age / timeout)
		draw_rect(Rect2(350, 370, 580, 16), Color(0.15, 0.2, 0.25))
		var time_col = COL_SAFE if remaining > 0.5 else (COL_AMBER if remaining > 0.25 else COL_DANGER)
		draw_rect(Rect2(350, 370, 580 * remaining, 16), time_col)
		# Options
		var base_y = 420
		for i in range(msg["options"].size()):
			var opt = msg["options"][i]
			var rect = Rect2(340, base_y + i * 62, 600, 54)
			var opt_col = COL_PANEL_LIGHT
			if i == hover_option:
				opt_col = COL_BORDER
			draw_rect(rect, opt_col)
			draw_rect(rect, COL_BORDER, false, 2)
			# Key number
			draw_rect(Rect2(rect.position.x + 8, rect.position.y + 8, 38, 38), COL_ACCENT)
			draw_string(font, Vector2(rect.position.x + 18, rect.position.y + 36), str(i + 1), HORIZONTAL_ALIGNMENT_LEFT, -1, 24, COL_BG)
			# Option text
			draw_string(font, Vector2(rect.position.x + 58, rect.position.y + 34), opt["text"], HORIZONTAL_ALIGNMENT_LEFT, -1, SMALL_FONT, COL_TEXT)
			# Cost indicator
			if opt["cost"] > 0:
				draw_string(font, Vector2(rect.position.x + 500, rect.position.y + 34), "COST: %d" % opt["cost"], HORIZONTAL_ALIGNMENT_LEFT, -1, 18, COL_DANGER)
	else:
		# No active message
		draw_rect(Rect2(330, 80, 620, 320), Color(0.1, 0.14, 0.18, 0.7))
		draw_rect(Rect2(330, 80, 620, 320), COL_BORDER, false, 2)
		var wait_text = "AWAITING TRANSMISSION..."
		var ww = font.get_string_size(wait_text, HORIZONTAL_ALIGNMENT_LEFT, -1, HUD_FONT).x
		draw_string(font, Vector2(640 - ww / 2, 240), wait_text, HORIZONTAL_ALIGNMENT_LEFT, -1, HUD_FONT, COL_DIM)
	# Right panel: log
	draw_rect(Rect2(970, 70, 300, 560), Color(0.1, 0.14, 0.18, 0.9))
	draw_rect(Rect2(970, 70, 300, 560), COL_BORDER, false, 2)
	draw_string(font, Vector2(990, 100), "OPERATIONS LOG", HORIZONTAL_ALIGNMENT_LEFT, -1, SMALL_FONT, COL_ACCENT)
	for i in range(log_lines.size()):
		var y = 130 + i * 50
		draw_multiline_string(font, Vector2(990, y), log_lines[i], HORIZONTAL_ALIGNMENT_LEFT, 260, 18, 2, COL_DIM)
	# Bottom bar: controls
	draw_rect(Rect2(0, 640, 1280, 80), Color(0.08, 0.12, 0.16, 0.95))
	draw_rect(Rect2(0, 640, 1280, 3), COL_BORDER)
	# Dossier button
	var doss_col = COL_BORDER if show_dossier else COL_PANEL_LIGHT
	draw_rect(Rect2(20, 650, 200, 50), doss_col)
	draw_rect(Rect2(20, 650, 200, 50), COL_BORDER, false, 2)
	draw_string(font, Vector2(40, 682), "DOSSIERS [D]", HORIZONTAL_ALIGNMENT_LEFT, -1, SMALL_FONT, COL_TEXT)
	# Speed controls
	draw_string(font, Vector2(400, 682), "SPEED:", HORIZONTAL_ALIGNMENT_LEFT, -1, SMALL_FONT, COL_DIM)
	draw_rect(Rect2(500, 650, 60, 50), COL_PANEL_LIGHT)
	draw_rect(Rect2(500, 650, 60, 50), COL_BORDER, false, 2)
	draw_string(font, Vector2(520, 682), "-", HORIZONTAL_ALIGNMENT_LEFT, -1, 28, COL_TEXT)
	draw_rect(Rect2(570, 650, 60, 50), COL_PANEL_LIGHT)
	draw_rect(Rect2(570, 650, 60, 50), COL_BORDER, false, 2)
	draw_string(font, Vector2(590, 682), "+", HORIZONTAL_ALIGNMENT_LEFT, -1, 28, COL_TEXT)
	# Pause hint
	draw_string(font, Vector2(700, 682), "SPACE: Pause  |  1-4: Respond  |  TAB: Switch", HORIZONTAL_ALIGNMENT_LEFT, -1, 18, COL_DIM)
	# Flash effect
	if flash_timer > 0:
		draw_rect(Rect2(0, 0, 1280, 720), Color(flash_color.r, flash_color.g, flash_color.b, flash_timer * 0.3))
	# Dossier overlay
	if show_dossier:
		_draw_dossier(font)

func _draw_dossier(font):
	draw_rect(Rect2(0, 0, 1280, 720), Color(0, 0, 0, 0.7))
	draw_rect(Rect2(240, 80, 800, 560), Color(0.12, 0.16, 0.2, 0.98))
	draw_rect(Rect2(240, 80, 800, 560), COL_BORDER, false, 3)
	draw_rect(Rect2(240, 80, 800, 6), COL_ACCENT)
	draw_string(font, Vector2(280, 130), "AGENT DOSSIERS", HORIZONTAL_ALIGNMENT_LEFT, -1, 36, COL_ACCENT)
	draw_texture_rect(DossierFolder, Rect2(900, 100, 120, 96), false)
	for i in range(agents.size()):
		var a = agents[i]
		var y = 170 + i * 110
		draw_rect(Rect2(270, y, 740, 95), COL_PANEL_LIGHT)
		draw_rect(Rect2(270, y, 740, 95), COL_BORDER, false, 2)
		draw_texture_rect(AgentPortrait, Rect2(285, y + 8, 78, 78), false, a["portrait_tint"])
		draw_string(font, Vector2(380, y + 30), a["name"], HORIZONTAL_ALIGNMENT_LEFT, -1, HUD_FONT, COL_TEXT)
		draw_string(font, Vector2(380, y + 58), a["op"] + " | " + a["location"], HORIZONTAL_ALIGNMENT_LEFT, -1, 18, COL_DIM)
		var status_col = COL_SAFE
		if a["status"] == "captured" or a["status"] == "turned":
			status_col = COL_DANGER
		elif a["status"] == "compromised":
			status_col = COL_AMBER
		draw_string(font, Vector2(380, y + 82), "STATUS: " + a["status"].to_upper(), HORIZONTAL_ALIGNMENT_LEFT, -1, 18, status_col)
		# Trust bar
		draw_rect(Rect2(700, y + 30, 280, 20), Color(0.15, 0.2, 0.25))
		var trust_col = COL_SAFE if a["trust"] > 60 else (COL_AMBER if a["trust"] > 30 else COL_DANGER)
		draw_rect(Rect2(700, y + 30, 280 * a["trust"] / 100.0, 20), trust_col)
		draw_string(font, Vector2(700, y + 75), "TRUST: %d%%" % a["trust"], HORIZONTAL_ALIGNMENT_LEFT, -1, 18, COL_DIM)
	draw_string(font, Vector2(280, 620), "Press D or ESC to close", HORIZONTAL_ALIGNMENT_LEFT, -1, SMALL_FONT, COL_DIM)

func _draw_result(font):
	draw_texture_rect(OpsRoom, Rect2(0, 0, 1280, 720), false)
	draw_rect(Rect2(0, 0, 1280, 720), Color(0, 0, 0, 0.7))
	# Result panel
	draw_rect(Rect2(240, 60, 800, 600), Color(0.1, 0.14, 0.18, 0.96))
	draw_rect(Rect2(240, 60, 800, 600), COL_BORDER, false, 3)
	draw_rect(Rect2(240, 60, 800, 8), COL_ACCENT)
	# Header
	var header = "OPERATION COMPLETE"
	var hw = font.get_string_size(header, HORIZONTAL_ALIGNMENT_LEFT, -1, 40).x
	draw_string(font, Vector2(640 - hw / 2, 120), header, HORIZONTAL_ALIGNMENT_LEFT, -1, 40, COL_ACCENT)
	# Radio tower decoration
	draw_texture_rect(RadioTower, Rect2(560, 140, 160, 200), false)
	# Stats
	var stats_y = 360
	draw_string(font, Vector2(320, stats_y), "INTELLIGENCE GATHERED:", HORIZONTAL_ALIGNMENT_LEFT, -1, SMALL_FONT, COL_DIM)
	draw_string(font, Vector2(700, stats_y), str(intel_gathered), HORIZONTAL_ALIGNMENT_LEFT, -1, HUD_FONT, COL_SAFE)
	draw_string(font, Vector2(320, stats_y + 45), "OPERATIONS SUCCEEDED:", HORIZONTAL_ALIGNMENT_LEFT, -1, SMALL_FONT, COL_DIM)
	draw_string(font, Vector2(700, stats_y + 45), str(operations_completed), HORIZONTAL_ALIGNMENT_LEFT, -1, HUD_FONT, COL_SAFE)
	draw_string(font, Vector2(320, stats_y + 90), "OPERATIONS FAILED:", HORIZONTAL_ALIGNMENT_LEFT, -1, SMALL_FONT, COL_DIM)
	draw_string(font, Vector2(700, stats_y + 90), str(operations_failed), HORIZONTAL_ALIGNMENT_LEFT, -1, HUD_FONT, COL_DANGER)
	# Agent statuses
	draw_string(font, Vector2(320, stats_y + 140), "AGENT STATUS:", HORIZONTAL_ALIGNMENT_LEFT, -1, SMALL_FONT, COL_DIM)
	for i in range(agents.size()):
		var a = agents[i]
		var y = stats_y + 175 + i * 35
		var status_col = COL_SAFE
		if a["status"] == "captured" or a["status"] == "turned":
			status_col = COL_DANGER
		elif a["status"] == "compromised":
			status_col = COL_AMBER
		draw_string(font, Vector2(340, y), a["name"], HORIZONTAL_ALIGNMENT_LEFT, -1, SMALL_FONT, COL_TEXT)
		draw_string(font, Vector2(520, y), a["status"].to_upper(), HORIZONTAL_ALIGNMENT_LEFT, -1, SMALL_FONT, status_col)
		draw_string(font, Vector2(700, y), "Trust: %d%%" % a["trust"], HORIZONTAL_ALIGNMENT_LEFT, -1, 18, COL_DIM)
	# Overall rating
	var rating = "MISSION ACCOMPLISHED"
	var rating_col = COL_SAFE
	if operations_failed > operations_completed:
		rating = "MISSION COMPROMISED"
		rating_col = COL_DANGER
	elif intel_gathered < 4:
		rating = "PARTIAL SUCCESS"
		rating_col = COL_AMBER
	var rw = font.get_string_size(rating, HORIZONTAL_ALIGNMENT_LEFT, -1, 32).x
	draw_string(font, Vector2(640 - rw / 2, 540), rating, HORIZONTAL_ALIGNMENT_LEFT, -1, 32, rating_col)
	# Restart button
	var btn_col = COL_ACCENT if hover_button == "restart" else COL_PANEL_LIGHT
	draw_rect(Rect2(490, 560, 300, 70), btn_col)
	draw_rect(Rect2(490, 560, 300, 70), COL_BORDER, false, 3)
	var rt = "NEW OPERATION"
	var rtw = font.get_string_size(rt, HORIZONTAL_ALIGNMENT_LEFT, -1, 28).x
	draw_string(font, Vector2(640 - rtw / 2, 605), rt, HORIZONTAL_ALIGNMENT_LEFT, -1, 28, COL_BG if hover_button == "restart" else COL_TEXT)
