extends Node2D

const FONT_SIZE = 24
const TITLE_SIZE = 64
const SUB_SIZE = 30

const RAIN_CITY = preload("res://assets/authored/rain_city.svg")
const DETECTIVE = preload("res://assets/authored/detective.svg")
const EVIDENCE_BOARD = preload("res://assets/authored/evidence_board.svg")
const SUSPECT = preload("res://assets/authored/suspect.svg")
const NOTEBOOK = preload("res://assets/authored/notebook.svg")

const COL_BG = Color("#0b1220")
const COL_PANEL = Color("#16233a")
const COL_PANEL_LIGHT = Color("#243a52")
const COL_GOLD = Color("#f2c46b")
const COL_TEXT = Color("#e8dcc0")
const COL_DIM = Color("#8fb4d6")
const COL_RED = Color("#b03a3a")
const COL_GREEN = Color("#5a9a6a")

var font: Font
var state: String = "title"
var case_index: int = 0
var credibility: int = 3
var evidence_found: Array = []
var suspects_interviewed: Array = []
var connections: Array = []
var selected_evidence: int = -1
var selected_suspect: int = -1
var message: String = ""
var message_timer: float = 0.0
var t: float = 0.0
var accusation_weapon: int = 0
var accusation_time: int = 0
var result_win: bool = false
var result_text: String = ""
var hover_rect: Rect2 = Rect2()
var hover_active: bool = false
var drag_from: int = -1
var drag_pos: Vector2 = Vector2.ZERO
var dragging: bool = false
var case_solved: bool = false
var reveal_timer: float = 0.0

var cases: Array = [
	{
		"title": "The Rain Ledger",
		"difficulty": "Easy",
		"victim": "Marcus Vale, accountant",
		"location": "Vale's Office, 3rd Floor",
		"evidence": [
			{"name": "Bloodstain", "desc": "Dried blood near the desk. Someone was hurt here.", "icon": 0},
			{"name": "Torn Letter", "desc": "A letter torn in half. '...the ledger must not...'", "icon": 1},
			{"name": "Brass Key", "desc": "A small brass key, recently polished.", "icon": 2},
			{"name": "Wet Footprints", "desc": "Muddy prints leading to the window.", "icon": 3},
		],
		"suspects": [
			{"name": "Vivian Cross", "role": "Business Partner", "statement": "I was at dinner until midnight. Marcus was fine when I left.", "truth": "She was seen near the office at 11 PM."},
			{"name": "Eddie Marsh", "role": "Night Janitor", "statement": "I only clean the lobby. Never went upstairs.", "truth": "His key opens the 3rd floor office."},
			{"name": "Clara Vale", "role": "The Widow", "statement": "Marcus called me at 10. He sounded afraid.", "truth": "She inherits everything."},
		],
		"culprit": 0,
		"weapon": "Brass Key",
		"time": "11 PM",
		"solution": "Vivian Cross used the brass key to enter the office at 11 PM. The torn letter proves she was after the ledger.",
	},
	{
		"title": "The Blue Note",
		"difficulty": "Medium",
		"victim": "Lena Hart, jazz singer",
		"location": "The Blue Note Club",
		"evidence": [
			{"name": "Broken Glass", "desc": "A shattered glass near the stage.", "icon": 0},
			{"name": "Sheet Music", "desc": "A song with a hidden message in the notes.", "icon": 1},
			{"name": "Silk Scarf", "desc": "A scarf that doesn't belong to Lena.", "icon": 2},
			{"name": "Backstage Pass", "desc": "A pass with a forged signature.", "icon": 3},
		],
		"suspects": [
			{"name": "Duke Harmon", "role": "Club Owner", "statement": "Lena was my star. I'd never hurt her.", "truth": "She was leaving for a rival club."},
			{"name": "Rita Cole", "role": "Rival Singer", "statement": "I was in my dressing room all night.", "truth": "Her scarf was found backstage."},
			{"name": "Sam Pike", "role": "Pianist", "statement": "I heard a scream around 1 AM.", "truth": "He was the last to see her alive."},
		],
		"culprit": 1,
		"weapon": "Silk Scarf",
		"time": "1 AM",
		"solution": "Rita Cole strangled Lena with her own scarf at 1 AM. The forged pass let her backstage.",
	},
]

func _ready() -> void:
	font = ThemeDB.fallback_font
	var args = OS.get_cmdline_user_args()
	for i in range(args.size()):
		if args[i] == "--scenario" and i + 1 < args.size():
			var sc = args[i + 1]
			if sc == "case1":
				state = "crime_scene"
				case_index = 0
			elif sc == "case2":
				state = "crime_scene"
				case_index = 1
			elif sc == "deduction":
				state = "deduction"
				case_index = 0
				evidence_found = [0, 1, 2, 3]
				suspects_interviewed = [0, 1, 2]
			elif sc == "accuse":
				state = "accuse"
				case_index = 0
				evidence_found = [0, 1, 2, 3]
				suspects_interviewed = [0, 1, 2]
			elif sc == "result":
				state = "result"
				case_index = 0
				result_win = true
				result_text = cases[0]["solution"]
				evidence_found = [0, 1, 2, 3]
			elif sc == "title_flow":
				state = "title"

func _process(delta: float) -> void:
	t += delta
	if message_timer > 0:
		message_timer -= delta
		if message_timer <= 0:
			message = ""
	if state == "reveal":
		reveal_timer += delta
		if reveal_timer > 3.0:
			state = "result"
			reveal_timer = 0.0
	queue_redraw()

func _input(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.pressed:
		if event.button_index == MOUSE_BUTTON_LEFT:
			_handle_click(event.position)
	elif event is InputEventMouseMotion:
		drag_pos = event.position
		if dragging:
			queue_redraw()
	elif event is InputEventKey and event.pressed:
		if event.keycode == KEY_ESCAPE:
			if state != "title":
				state = "title"
				_reset_case()
		elif event.keycode == KEY_ENTER or event.keycode == KEY_SPACE:
			if state == "title":
				state = "case_select"
			elif state == "result":
				state = "title"
				_reset_case()

func _reset_case() -> void:
	evidence_found = []
	suspects_interviewed = []
	connections = []
	selected_evidence = -1
	selected_suspect = -1
	credibility = 3
	case_solved = false
	accusation_weapon = 0
	accusation_time = 0

func _handle_click(pos: Vector2) -> void:
	if state == "title":
		if Rect2(440, 480, 400, 70).has_point(pos):
			state = "case_select"
	elif state == "case_select":
		for i in range(cases.size()):
			var r = Rect2(140, 200 + i * 180, 1000, 150)
			if r.has_point(pos):
				case_index = i
				_reset_case()
				state = "crime_scene"
		if Rect2(40, 640, 200, 60).has_point(pos):
			state = "title"
	elif state == "crime_scene":
		var evs = cases[case_index]["evidence"]
		for i in range(evs.size()):
			var r = Rect2(80 + i * 290, 380, 260, 200)
			if r.has_point(pos):
				if not evidence_found.has(i):
					evidence_found.append(i)
					message = "Evidence found: " + evs[i]["name"]
					message_timer = 2.5
		if Rect2(1000, 640, 240, 60).has_point(pos):
			state = "interview"
		if Rect2(40, 640, 200, 60).has_point(pos):
			state = "case_select"
	elif state == "interview":
		var sus = cases[case_index]["suspects"]
		for i in range(sus.size()):
			var r = Rect2(80 + i * 380, 200, 340, 380)
			if r.has_point(pos):
				if not suspects_interviewed.has(i):
					suspects_interviewed.append(i)
					message = sus[i]["name"] + ": \"" + sus[i]["statement"] + "\""
					message_timer = 4.0
				else:
					message = "Truth: " + sus[i]["truth"]
					message_timer = 3.0
		if Rect2(1000, 640, 240, 60).has_point(pos):
			state = "deduction"
		if Rect2(40, 640, 200, 60).has_point(pos):
			state = "crime_scene"
	elif state == "deduction":
		var evs = cases[case_index]["evidence"]
		for i in range(evs.size()):
			var r = Rect2(60 + i * 290, 120, 260, 160)
			if r.has_point(pos):
				if selected_evidence == i:
					selected_evidence = -1
				else:
					selected_evidence = i
		var sus = cases[case_index]["suspects"]
		for i in range(sus.size()):
			var r = Rect2(60 + i * 380, 400, 340, 160)
			if r.has_point(pos):
				if selected_evidence >= 0:
					var key = str(selected_evidence) + "_" + str(i)
					if not connections.has(key):
						connections.append(key)
						message = "Connection made!"
						message_timer = 1.5
					selected_evidence = -1
		if Rect2(1000, 640, 240, 60).has_point(pos):
			if connections.size() >= 3:
				state = "accuse"
			else:
				message = "Need at least 3 connections to accuse."
				message_timer = 2.0
		if Rect2(40, 640, 200, 60).has_point(pos):
			state = "interview"
	elif state == "accuse":
		var sus = cases[case_index]["suspects"]
		for i in range(sus.size()):
			var r = Rect2(80 + i * 380, 160, 340, 100)
			if r.has_point(pos):
				selected_suspect = i
		var weapons = ["Brass Key", "Silk Scarf", "Broken Glass"]
		for i in range(weapons.size()):
			var r = Rect2(80 + i * 380, 320, 340, 80)
			if r.has_point(pos):
				accusation_weapon = i
		var times = ["10 PM", "11 PM", "1 AM"]
		for i in range(times.size()):
			var r = Rect2(80 + i * 380, 460, 340, 80)
			if r.has_point(pos):
				accusation_time = i
		if Rect2(500, 620, 280, 70).has_point(pos):
			_make_accusation()
	elif state == "result":
		if Rect2(500, 620, 280, 70).has_point(pos):
			state = "title"
			_reset_case()

func _make_accusation() -> void:
	var c = cases[case_index]
	var correct_suspect = selected_suspect == c["culprit"]
	var correct_weapon = accusation_weapon == 0 if c["weapon"] == "Brass Key" else (accusation_weapon == 1 if c["weapon"] == "Silk Scarf" else accusation_weapon == 2)
	var correct_time = accusation_time == 1 if c["time"] == "11 PM" else (accusation_time == 2 if c["time"] == "1 AM" else accusation_time == 0)
	if correct_suspect and correct_weapon and correct_time:
		result_win = true
		result_text = c["solution"]
		state = "reveal"
		reveal_timer = 0.0
		case_solved = true
	else:
		credibility -= 1
		if credibility <= 0:
			result_win = false
			result_text = "The case has gone cold. Too many wrong accusations."
			state = "result"
		else:
			message = "Wrong! Credibility lost. " + str(credibility) + " remaining."
			message_timer = 2.5
			state = "deduction"

func _draw() -> void:
	if state == "title":
		_draw_title()
	elif state == "case_select":
		_draw_case_select()
	elif state == "crime_scene":
		_draw_crime_scene()
	elif state == "interview":
		_draw_interview()
	elif state == "deduction":
		_draw_deduction()
	elif state == "accuse":
		_draw_accuse()
	elif state == "reveal":
		_draw_reveal()
	elif state == "result":
		_draw_result()

func _draw_title() -> void:
	draw_texture_rect(RAIN_CITY, Rect2(0, 0, 1280, 720), false)
	draw_rect(Rect2(0, 0, 1280, 720), Color(0.04, 0.07, 0.12, 0.55))
	draw_texture_rect(DETECTIVE, Rect2(80, 180, 300, 400), false)
	draw_string(font, Vector2(440, 200), "DETECTIVE", HORIZONTAL_ALIGNMENT_LEFT, -1, TITLE_SIZE, COL_GOLD)
	draw_string(font, Vector2(440, 270), "NOIR", HORIZONTAL_ALIGNMENT_LEFT, -1, TITLE_SIZE, COL_GOLD)
	draw_string(font, Vector2(440, 330), "The Rain Ledger", HORIZONTAL_ALIGNMENT_LEFT, -1, SUB_SIZE, COL_TEXT)
	draw_string(font, Vector2(440, 380), "A deduction mystery in the rain-soaked city.", HORIZONTAL_ALIGNMENT_LEFT, -1, FONT_SIZE, COL_DIM)
	var btn = Rect2(440, 480, 400, 70)
	_draw_button(btn, "BEGIN INVESTIGATION", true)
	draw_string(font, Vector2(440, 600), "Press ENTER or click to start", HORIZONTAL_ALIGNMENT_LEFT, -1, 22, COL_DIM)

func _draw_case_select() -> void:
	draw_texture_rect(RAIN_CITY, Rect2(0, 0, 1280, 720), false)
	draw_rect(Rect2(0, 0, 1280, 720), Color(0.04, 0.07, 0.12, 0.7))
	draw_string(font, Vector2(140, 120), "CASE BOARD", HORIZONTAL_ALIGNMENT_LEFT, -1, 48, COL_GOLD)
	for i in range(cases.size()):
		var c = cases[i]
		var r = Rect2(140, 200 + i * 180, 1000, 150)
		_draw_panel(r)
		draw_texture_rect(NOTEBOOK, Rect2(r.position.x + 20, r.position.y + 15, 120, 120), false)
		draw_string(font, Vector2(r.position.x + 160, r.position.y + 50), c["title"], HORIZONTAL_ALIGNMENT_LEFT, -1, 32, COL_GOLD)
		draw_string(font, Vector2(r.position.x + 160, r.position.y + 90), "Difficulty: " + c["difficulty"], HORIZONTAL_ALIGNMENT_LEFT, -1, FONT_SIZE, COL_DIM)
		draw_string(font, Vector2(r.position.x + 160, r.position.y + 125), "Victim: " + c["victim"], HORIZONTAL_ALIGNMENT_LEFT, -1, 22, COL_TEXT)
	_draw_button(Rect2(40, 640, 200, 60), "BACK", true)

func _draw_crime_scene() -> void:
	draw_texture_rect(RAIN_CITY, Rect2(0, 0, 1280, 720), false)
	draw_rect(Rect2(0, 0, 1280, 720), Color(0.04, 0.07, 0.12, 0.6))
	var c = cases[case_index]
	draw_string(font, Vector2(80, 80), c["title"], HORIZONTAL_ALIGNMENT_LEFT, -1, 40, COL_GOLD)
	draw_string(font, Vector2(80, 130), "Location: " + c["location"], HORIZONTAL_ALIGNMENT_LEFT, -1, FONT_SIZE, COL_DIM)
	draw_string(font, Vector2(80, 170), "Click hotspots to examine evidence", HORIZONTAL_ALIGNMENT_LEFT, -1, 22, COL_TEXT)
	var evs = c["evidence"]
	for i in range(evs.size()):
		var r = Rect2(80 + i * 290, 380, 260, 200)
		var found = evidence_found.has(i)
		_draw_panel(r)
		if found:
			draw_rect(Rect2(r.position.x + 10, r.position.y + 10, r.size.x - 20, r.size.y - 20), Color(0.2, 0.4, 0.25, 0.3))
			draw_string(font, Vector2(r.position.x + 20, r.position.y + 50), evs[i]["name"], HORIZONTAL_ALIGNMENT_LEFT, -1, 26, COL_GREEN)
			draw_multiline_string(font, Vector2(r.position.x + 20, r.position.y + 90), evs[i]["desc"], HORIZONTAL_ALIGNMENT_LEFT, r.size.x - 40, 20, 4, COL_TEXT)
		else:
			draw_string(font, Vector2(r.position.x + 20, r.position.y + 50), "???", HORIZONTAL_ALIGNMENT_LEFT, -1, 26, COL_DIM)
			draw_string(font, Vector2(r.position.x + 20, r.position.y + 100), "Click to examine", HORIZONTAL_ALIGNMENT_LEFT, -1, 20, COL_DIM)
	_draw_button(Rect2(40, 640, 200, 60), "BACK", true)
	_draw_button(Rect2(1000, 640, 240, 60), "INTERVIEWS", true)
	_draw_message()

func _draw_interview() -> void:
	draw_texture_rect(RAIN_CITY, Rect2(0, 0, 1280, 720), false)
	draw_rect(Rect2(0, 0, 1280, 720), Color(0.04, 0.07, 0.12, 0.65))
	var c = cases[case_index]
	draw_string(font, Vector2(80, 80), "INTERVIEWS", HORIZONTAL_ALIGNMENT_LEFT, -1, 40, COL_GOLD)
	draw_string(font, Vector2(80, 130), "Click a suspect to hear their statement", HORIZONTAL_ALIGNMENT_LEFT, -1, FONT_SIZE, COL_DIM)
	var sus = c["suspects"]
	for i in range(sus.size()):
		var r = Rect2(80 + i * 380, 200, 340, 380)
		_draw_panel(r)
		draw_texture_rect(SUSPECT, Rect2(r.position.x + 90, r.position.y + 20, 160, 200), false)
		draw_string(font, Vector2(r.position.x + 20, r.position.y + 250), sus[i]["name"], HORIZONTAL_ALIGNMENT_LEFT, -1, 26, COL_GOLD)
		draw_string(font, Vector2(r.position.x + 20, r.position.y + 285), sus[i]["role"], HORIZONTAL_ALIGNMENT_LEFT, -1, 20, COL_DIM)
		if suspects_interviewed.has(i):
			draw_string(font, Vector2(r.position.x + 20, r.position.y + 320), "Interviewed", HORIZONTAL_ALIGNMENT_LEFT, -1, 20, COL_GREEN)
		else:
			draw_string(font, Vector2(r.position.x + 20, r.position.y + 320), "Click to interview", HORIZONTAL_ALIGNMENT_LEFT, -1, 20, COL_DIM)
	_draw_button(Rect2(40, 640, 200, 60), "BACK", true)
	_draw_button(Rect2(1000, 640, 240, 60), "DEDUCTION", true)
	_draw_message()

func _draw_deduction() -> void:
	draw_texture_rect(RAIN_CITY, Rect2(0, 0, 1280, 720), false)
	draw_rect(Rect2(0, 0, 1280, 720), Color(0.04, 0.07, 0.12, 0.7))
	draw_texture_rect(EVIDENCE_BOARD, Rect2(0, 0, 1280, 720), false)
	draw_rect(Rect2(0, 0, 1280, 720), Color(0.04, 0.07, 0.12, 0.4))
	var c = cases[case_index]
	draw_string(font, Vector2(60, 60), "DEDUCTION BOARD", HORIZONTAL_ALIGNMENT_LEFT, -1, 36, COL_GOLD)
	draw_string(font, Vector2(60, 95), "Select evidence, then click a suspect to connect", HORIZONTAL_ALIGNMENT_LEFT, -1, 20, COL_TEXT)
	var evs = c["evidence"]
	for i in range(evs.size()):
		var r = Rect2(60 + i * 290, 120, 260, 160)
		var sel = selected_evidence == i
		_draw_panel(r, sel)
		draw_string(font, Vector2(r.position.x + 15, r.position.y + 40), evs[i]["name"], HORIZONTAL_ALIGNMENT_LEFT, -1, 22, COL_GOLD if sel else COL_TEXT)
		draw_multiline_string(font, Vector2(r.position.x + 15, r.position.y + 75), evs[i]["desc"], HORIZONTAL_ALIGNMENT_LEFT, r.size.x - 30, 18, 3, COL_DIM)
	var sus = c["suspects"]
	for i in range(sus.size()):
		var r = Rect2(60 + i * 380, 400, 340, 160)
		_draw_panel(r)
		draw_string(font, Vector2(r.position.x + 15, r.position.y + 40), sus[i]["name"], HORIZONTAL_ALIGNMENT_LEFT, -1, 24, COL_GOLD)
		draw_string(font, Vector2(r.position.x + 15, r.position.y + 75), sus[i]["role"], HORIZONTAL_ALIGNMENT_LEFT, -1, 20, COL_DIM)
		var conn_count = 0
		for k in connections:
			if k.ends_with("_" + str(i)):
				conn_count += 1
		draw_string(font, Vector2(r.position.x + 15, r.position.y + 110), "Links: " + str(conn_count), HORIZONTAL_ALIGNMENT_LEFT, -1, 20, COL_GREEN if conn_count > 0 else COL_DIM)
	draw_string(font, Vector2(60, 620), "Connections: " + str(connections.size()) + " / 3 needed", HORIZONTAL_ALIGNMENT_LEFT, -1, 22, COL_TEXT)
	_draw_button(Rect2(40, 640, 200, 60), "BACK", true)
	_draw_button(Rect2(1000, 640, 240, 60), "ACCUSE", connections.size() >= 3)
	_draw_message()

func _draw_accuse() -> void:
	draw_texture_rect(RAIN_CITY, Rect2(0, 0, 1280, 720), false)
	draw_rect(Rect2(0, 0, 1280, 720), Color(0.04, 0.07, 0.12, 0.75))
	draw_string(font, Vector2(80, 80), "MAKE YOUR ACCUSATION", HORIZONTAL_ALIGNMENT_LEFT, -1, 40, COL_GOLD)
	draw_string(font, Vector2(80, 120), "Credibility: " + str(credibility), HORIZONTAL_ALIGNMENT_LEFT, -1, FONT_SIZE, COL_RED if credibility <= 1 else COL_TEXT)
	var c = cases[case_index]
	draw_string(font, Vector2(80, 160), "Who did it?", HORIZONTAL_ALIGNMENT_LEFT, -1, 24, COL_DIM)
	var sus = c["suspects"]
	for i in range(sus.size()):
		var r = Rect2(80 + i * 380, 180, 340, 100)
		var sel = selected_suspect == i
		_draw_panel(r, sel)
		draw_string(font, Vector2(r.position.x + 20, r.position.y + 45), sus[i]["name"], HORIZONTAL_ALIGNMENT_LEFT, -1, 24, COL_GOLD if sel else COL_TEXT)
		draw_string(font, Vector2(r.position.x + 20, r.position.y + 80), sus[i]["role"], HORIZONTAL_ALIGNMENT_LEFT, -1, 18, COL_DIM)
	draw_string(font, Vector2(80, 320), "What weapon?", HORIZONTAL_ALIGNMENT_LEFT, -1, 24, COL_DIM)
	var weapons = ["Brass Key", "Silk Scarf", "Broken Glass"]
	for i in range(weapons.size()):
		var r = Rect2(80 + i * 380, 340, 340, 80)
		var sel = accusation_weapon == i
		_draw_panel(r, sel)
		draw_string(font, Vector2(r.position.x + 20, r.position.y + 50), weapons[i], HORIZONTAL_ALIGNMENT_LEFT, -1, 24, COL_GOLD if sel else COL_TEXT)
	draw_string(font, Vector2(80, 460), "When?", HORIZONTAL_ALIGNMENT_LEFT, -1, 24, COL_DIM)
	var times = ["10 PM", "11 PM", "1 AM"]
	for i in range(times.size()):
		var r = Rect2(80 + i * 380, 480, 340, 80)
		var sel = accusation_time == i
		_draw_panel(r, sel)
		draw_string(font, Vector2(r.position.x + 20, r.position.y + 50), times[i], HORIZONTAL_ALIGNMENT_LEFT, -1, 24, COL_GOLD if sel else COL_TEXT)
	_draw_button(Rect2(500, 620, 280, 70), "CONFIRM ACCUSATION", true)
	_draw_message()

func _draw_reveal() -> void:
	draw_texture_rect(RAIN_CITY, Rect2(0, 0, 1280, 720), false)
	draw_rect(Rect2(0, 0, 1280, 720), Color(0.04, 0.07, 0.12, 0.85))
	var alpha = min(reveal_timer / 1.0, 1.0)
	draw_string(font, Vector2(140, 200), "CASE SOLVED", HORIZONTAL_ALIGNMENT_LEFT, -1, 64, Color(COL_GOLD.r, COL_GOLD.g, COL_GOLD.b, alpha))
	draw_texture_rect(DETECTIVE, Rect2(140, 260, 240, 320), false)
	draw_multiline_string(font, Vector2(420, 300), cases[case_index]["solution"], HORIZONTAL_ALIGNMENT_LEFT, 700, 26, 8, Color(COL_TEXT.r, COL_TEXT.g, COL_TEXT.b, alpha))

func _draw_result() -> void:
	draw_texture_rect(RAIN_CITY, Rect2(0, 0, 1280, 720), false)
	draw_rect(Rect2(0, 0, 1280, 720), Color(0.04, 0.07, 0.12, 0.8))
	if result_win:
		draw_string(font, Vector2(140, 160), "CASE CLOSED", HORIZONTAL_ALIGNMENT_LEFT, -1, 64, COL_GOLD)
		draw_texture_rect(DETECTIVE, Rect2(140, 220, 240, 320), false)
		draw_multiline_string(font, Vector2(420, 260), result_text, HORIZONTAL_ALIGNMENT_LEFT, 700, 26, 8, COL_TEXT)
		draw_string(font, Vector2(420, 500), "Evidence found: " + str(evidence_found.size()) + " / " + str(cases[case_index]["evidence"].size()), HORIZONTAL_ALIGNMENT_LEFT, -1, 24, COL_GREEN)
		draw_string(font, Vector2(420, 540), "Credibility remaining: " + str(credibility), HORIZONTAL_ALIGNMENT_LEFT, -1, 24, COL_TEXT)
	else:
		draw_string(font, Vector2(140, 160), "CASE GONE COLD", HORIZONTAL_ALIGNMENT_LEFT, -1, 64, COL_RED)
		draw_texture_rect(DETECTIVE, Rect2(140, 220, 240, 320), false)
		draw_multiline_string(font, Vector2(420, 260), result_text, HORIZONTAL_ALIGNMENT_LEFT, 700, 26, 8, COL_TEXT)
	_draw_button(Rect2(500, 620, 280, 70), "RETURN TO TITLE", true)

func _draw_panel(r: Rect2, selected: bool = false) -> void:
	draw_rect(r, COL_PANEL)
	draw_rect(r, COL_GOLD if selected else COL_PANEL_LIGHT, false, 3.0)
	if selected:
		draw_rect(r, Color(COL_GOLD.r, COL_GOLD.g, COL_GOLD.b, 0.15))

func _draw_button(r: Rect2, label: String, active: bool) -> void:
	var bg = COL_PANEL_LIGHT if active else Color("#1a1a1a")
	draw_rect(r, bg)
	draw_rect(r, COL_GOLD if active else COL_DIM, false, 3.0)
	var tw = font.get_string_size(label, HORIZONTAL_ALIGNMENT_LEFT, -1, 24).x
	draw_string(font, Vector2(r.position.x + (r.size.x - tw) / 2, r.position.y + r.size.y / 2 + 8), label, HORIZONTAL_ALIGNMENT_LEFT, -1, 24, COL_GOLD if active else COL_DIM)

func _draw_message() -> void:
	if message != "":
		var r = Rect2(200, 560, 880, 50)
		draw_rect(r, Color(0.1, 0.15, 0.22, 0.9))
		draw_rect(r, COL_GOLD, false, 2.0)
		draw_string(font, Vector2(r.position.x + 20, r.position.y + 33), message, HORIZONTAL_ALIGNMENT_LEFT, -1, 22, COL_TEXT)