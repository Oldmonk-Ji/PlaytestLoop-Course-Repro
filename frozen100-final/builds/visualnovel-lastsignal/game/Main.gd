extends Node2D

const STATION_SVG = preload("res://assets/authored/station.svg")
const RADIO_SVG = preload("res://assets/authored/radio.svg")
const CALLER_SVG = preload("res://assets/authored/caller.svg")
const DAWN_SVG = preload("res://assets/authored/dawn.svg")

const W = 1280.0
const H = 720.0

const COL_BG = Color("#0b1220")
const COL_PANEL = Color("#141d30")
const COL_PANEL2 = Color("#1c2740")
const COL_BORDER = Color("#3a4a68")
const COL_AMBER = Color("#ffcf6b")
const COL_AMBER_DIM = Color("#a06a1a")
const COL_TEXT = Color("#e8eef7")
const COL_DIM = Color("#8a9ab8")
const COL_RED = Color("#ff5a5a")
const COL_GREEN = Color("#7ad07a")
const COL_BLUE = Color("#7ad0ff")

var font: Font

# Game state
var state: String = "title"  # title, intro, call, result, ending
var supplies: int = 6
var power: int = 5
var trust: int = 3
var call_index: int = 0
var log_lines: Array = []
var last_choice_text: String = ""
var last_choice_cost: String = ""
var ending_id: String = ""
var ending_title: String = ""
var ending_body: String = ""
var t: float = 0.0
var flash: float = 0.0
var intro_page: int = 0
var pending_choice: int = -1
var choice_feedback: String = ""
var choice_feedback_timer: float = 0.0
var calls_helped: int = 0
var calls_refused: int = 0
var calls_probed: int = 0
var scenario: String = ""

# Call data
var calls: Array = []

func _ready() -> void:
	font = ThemeDB.fallback_font
	_build_calls()
	var args = OS.get_cmdline_user_args()
	for i in range(args.size()):
		if args[i] == "--scenario" and i + 1 < args.size():
			scenario = args[i + 1]
	_apply_scenario()

func _build_calls() -> void:
	calls = [
		{
			"id": "family",
			"name": "MIRA & THE ROADBLOCK FAMILY",
			"voice": "A woman's voice, hoarse, a child crying behind her.",
			"text": "\"Please — we're at the old toll road, four of us, two kids. We haven't eaten in three days. I can see your tower light from here. If you can send anything, anything at all...\"",
			"doubt": "You hear a man's voice in the background, too calm. Counting something.",
			"options": [
				{"label": "Send half your supplies", "cost_s": 3, "cost_p": 0, "cost_t": 1, "result": "You load a crate onto the handcart and send it down the road. Mira's voice cracks with thanks. The children will eat tonight.", "helped": true},
				{"label": "Ask them to describe the roadblock", "cost_s": 0, "cost_p": 1, "cost_t": 0, "result": "Mira hesitates. The man's voice stops counting. 'It's... it's just a barricade. Why?' You hear the lie in the pause. You send nothing.", "probed": true},
				{"label": "Refuse — the station comes first", "cost_s": 0, "cost_p": 0, "cost_t": -1, "result": "You tell her the station can't spare anything. The line goes quiet. Then the child's crying, cut off as she hangs up.", "refused": true}
			]
		},
		{
			"id": "stranger",
			"name": "THE STRANGER WHO KNOWS TOO MUCH",
			"voice": "A low, steady voice. No static. Too clean.",
			"text": "\"Evening, watchkeeper. I know your generator's on its last winding. I know you've got maybe six days of fuel. I'm two klicks east with a working truck. Open your door and I'll bring you a full drum.\"",
			"doubt": "How does he know the fuel count? Nobody knows the fuel count.",
			"options": [
				{"label": "Open the door — take the fuel", "cost_s": 0, "cost_p": 2, "cost_t": 1, "result": "The truck arrives. The drum is real. But he walks your perimeter twice before he leaves, and you notice he never once looks at the generator.", "helped": true},
				{"label": "Probe — ask how he knows", "cost_s": 0, "cost_p": 1, "cost_t": 0, "result": "'I've been listening a long time,' he says. 'Longer than you.' The line clicks. You lock the door and don't sleep.", "probed": true},
				{"label": "Refuse — keep the door shut", "cost_s": 0, "cost_p": 0, "cost_t": -1, "result": "You tell him no. 'Suit yourself,' he says, and the static comes back like it never left. You wonder if he was ever there at all.", "refused": true}
			]
		},
		{
			"id": "medic",
			"name": "THE FIELD MEDIC",
			"voice": "A tired woman. You hear her setting down a heavy bag.",
			"text": "\"This is Sable. I've got a boy here with a gut wound and no antibiotics. I can trade you a working radio relay for a dose. It'll triple your range. But I need the dose tonight.\"",
			"doubt": "The relay would let you reach the whole valley. But the boy is real — you can hear him breathing.",
			"options": [
				{"label": "Trade supplies for the relay", "cost_s": 2, "cost_p": 0, "cost_t": 1, "result": "Sable takes the dose and leaves the relay on your step. By morning your signal reaches three new towns. The boy lives. You'll never know for how long.", "helped": true},
				{"label": "Send the dose, take nothing", "cost_s": 2, "cost_p": 0, "cost_t": 2, "result": "You send the dose and tell her to keep the relay. 'You're a fool,' she says, voice breaking. 'A good fool.' The valley will hear about you.", "helped": true},
				{"label": "Refuse — you can't spare it", "cost_s": 0, "cost_p": 0, "cost_t": -2, "result": "You tell her the station can't spare the dose. She doesn't argue. She just hangs up. You sit with the static for a long time.", "refused": true}
			]
		},
		{
			"id": "bait",
			"name": "THE VOICE THAT MIGHT BE BAIT",
			"voice": "A child's voice, too high, too rehearsed.",
			"text": "\"Hello? Is anyone there? I'm at the north gate. I'm cold. Please open the door. Please. I'm all alone.\"",
			"doubt": "You saw movement on the north ridge an hour ago. Two shapes. Not one.",
			"options": [
				{"label": "Open the north gate", "cost_s": 0, "cost_p": 2, "cost_t": 1, "result": "You open the gate. The child is real — and so are the two men behind her. They take a drum of fuel and leave you the child. She won't stop shaking.", "helped": true},
				{"label": "Talk them down through the speaker", "cost_s": 0, "cost_p": 1, "cost_t": 1, "result": "You keep your voice low and steady. 'Come to the gate alone, sweetheart.' A long pause. Then footsteps — one set. The men on the ridge melt away. The child comes in.", "helped": true},
				{"label": "Refuse — keep the gate shut", "cost_s": 0, "cost_p": 0, "cost_t": -2, "result": "You tell the voice to go away. The crying stops. The static returns. You tell yourself it was bait. You tell yourself that a lot.", "refused": true}
			]
		}
	]

func _apply_scenario() -> void:
	if scenario == "":
		return
	if scenario == "title_flow":
		state = "title"
	elif scenario == "generous_night":
		state = "call"
		supplies = 8
		power = 6
		trust = 4
		call_index = 0
	elif scenario == "cold_night":
		state = "call"
		supplies = 4
		power = 4
		trust = 2
		call_index = 0
	elif scenario == "ending_beacon":
		state = "ending"
		ending_id = "beacon"
		ending_title = "THE BEACON"
		ending_body = "By dawn your relay reached three towns. They came at first light — a convoy of the desperate and the grateful. You gave until the station was empty, and the valley remembered your name. The long night made you a lighthouse."
	elif scenario == "ending_cold":
		state = "ending"
		ending_id = "cold"
		ending_title = "THE COLD SURVIVOR"
		ending_body = "You kept the door shut and the fuel counted. By dawn the station still hummed, and the road outside was silent. You outlasted them all. The long night made you a stone."
	elif scenario == "ending_empty":
		state = "ending"
		ending_id = "empty"
		ending_title = "THE EMPTY STATION"
		ending_body = "You gave everything. By dawn the generator was dead and the shelves were bare. You saved who you could, and then you sat in the dark with the last of the static. The long night made you a wound."
	elif scenario == "ending_truth":
		state = "ending"
		ending_id = "truth"
		ending_title = "THE DARKER TRUTH"
		ending_body = "You probed every voice and found the pattern beneath the static. The calls were never random. Someone was testing you. By dawn you knew who — and the station's light was no longer a comfort. The long night made you a witness."

func _process(delta: float) -> void:
	t += delta
	if flash > 0.0:
		flash = max(0.0, flash - delta * 2.0)
	if choice_feedback_timer > 0.0:
		choice_feedback_timer = max(0.0, choice_feedback_timer - delta)
	queue_redraw()

func _input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and not event.echo:
		var kc = event.physical_keycode
		if kc == KEY_ESCAPE:
			if state == "title":
				get_tree().quit()
			else:
				state = "title"
				_reset()
			return
		if state == "title":
			if kc == KEY_ENTER or kc == KEY_SPACE:
				state = "intro"
				intro_page = 0
				flash = 1.0
		elif state == "intro":
			if kc == KEY_SPACE or kc == KEY_ENTER:
				intro_page += 1
				flash = 0.6
				if intro_page >= 3:
					state = "call"
					call_index = 0
		elif state == "call":
			if kc == KEY_1 or kc == KEY_KP_1:
				_choose(0)
			elif kc == KEY_2 or kc == KEY_KP_2:
				_choose(1)
			elif kc == KEY_3 or kc == KEY_KP_3:
				_choose(2)
		elif state == "result":
			if kc == KEY_SPACE or kc == KEY_ENTER:
				_advance_after_result()
		elif state == "ending":
			if kc == KEY_SPACE or kc == KEY_ENTER:
				_reset()
				state = "title"
	if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
		_handle_click(event.position)

func _handle_click(pos: Vector2) -> void:
	if state == "title":
		if Rect2(490, 480, 300, 70).has_point(pos):
			state = "intro"
			intro_page = 0
			flash = 1.0
	elif state == "intro":
		if Rect2(490, 600, 300, 60).has_point(pos):
			intro_page += 1
			flash = 0.6
			if intro_page >= 3:
				state = "call"
				call_index = 0
	elif state == "call":
		for i in range(3):
			if Rect2(120, 470 + i * 70, 1040, 60).has_point(pos):
				_choose(i)
	elif state == "result":
		if Rect2(490, 600, 300, 60).has_point(pos):
			_advance_after_result()
	elif state == "ending":
		if Rect2(490, 600, 300, 60).has_point(pos):
			_reset()
			state = "title"

func _choose(idx: int) -> void:
	if call_index >= calls.size():
		return
	var call = calls[call_index]
	var opt = call["options"][idx]
	var cs = int(opt.get("cost_s", 0))
	var cp = int(opt.get("cost_p", 0))
	var ct = int(opt.get("cost_t", 0))
	if cs > supplies or cp > power:
		choice_feedback = "NOT ENOUGH RESOURCES"
		choice_feedback_timer = 1.5
		return
	supplies -= cs
	power -= cp
	trust += ct
	supplies = max(0, supplies)
	power = max(0, power)
	trust = max(-5, min(8, trust))
	last_choice_text = opt["result"]
	last_choice_cost = ""
	if cs > 0:
		last_choice_cost += "-%d supplies  " % cs
	if cp > 0:
		last_choice_cost += "-%d power  " % cp
	if ct > 0:
		last_choice_cost += "+%d trust" % ct
	elif ct < 0:
		last_choice_cost += "%d trust" % ct
	if opt.get("helped", false):
		calls_helped += 1
	if opt.get("refused", false):
		calls_refused += 1
	if opt.get("probed", false):
		calls_probed += 1
	log_lines.append("%s: %s" % [call["name"], opt["label"]])
	flash = 1.0
	state = "result"

func _advance_after_result() -> void:
	call_index += 1
	if call_index >= calls.size():
		_resolve_ending()
	else:
		state = "call"

func _resolve_ending() -> void:
	state = "ending"
	if calls_probed >= 3:
		ending_id = "truth"
		ending_title = "THE DARKER TRUTH"
		ending_body = "You probed every voice and found the pattern beneath the static. The calls were never random. Someone was testing you. By dawn you knew who — and the station's light was no longer a comfort. The long night made you a witness."
	elif supplies <= 0 and power <= 0:
		ending_id = "empty"
		ending_title = "THE EMPTY STATION"
		ending_body = "You gave everything. By dawn the generator was dead and the shelves were bare. You saved who you could, and then you sat in the dark with the last of the static. The long night made you a wound."
	elif calls_helped >= 3 and trust >= 4:
		ending_id = "beacon"
		ending_title = "THE BEACON"
		ending_body = "By dawn your relay reached three towns. They came at first light — a convoy of the desperate and the grateful. You gave until the station was empty, and the valley remembered your name. The long night made you a lighthouse."
	else:
		ending_id = "cold"
		ending_title = "THE COLD SURVIVOR"
		ending_body = "You kept the door shut and the fuel counted. By dawn the station still hummed, and the road outside was silent. You outlasted them all. The long night made you a stone."

func _reset() -> void:
	supplies = 6
	power = 5
	trust = 3
	call_index = 0
	log_lines = []
	calls_helped = 0
	calls_refused = 0
	calls_probed = 0
	intro_page = 0
	last_choice_text = ""
	last_choice_cost = ""
	ending_id = ""
	ending_title = ""
	ending_body = ""
	choice_feedback = ""
	choice_feedback_timer = 0.0

func _draw() -> void:
	draw_rect(Rect2(0, 0, W, H), COL_BG)
	if state == "title":
		_draw_title()
	elif state == "intro":
		_draw_intro()
	elif state == "call":
		_draw_call()
	elif state == "result":
		_draw_result()
	elif state == "ending":
		_draw_ending()
	if flash > 0.0:
		draw_rect(Rect2(0, 0, W, H), Color(1, 0.9, 0.6, flash * 0.15))

func _draw_title() -> void:
	draw_texture_rect(STATION_SVG, Rect2(0, 0, W, H), false)
	draw_rect(Rect2(0, 0, W, H), Color(0.04, 0.07, 0.12, 0.55))
	# Title panel
	draw_rect(Rect2(340, 120, 600, 200), Color(0.08, 0.12, 0.2, 0.92))
	draw_rect(Rect2(340, 120, 600, 200), COL_BORDER, false, 3)
	draw_string(font, Vector2(380, 200), "LAST SIGNAL", HORIZONTAL_ALIGNMENT_LEFT, -1, 64, COL_AMBER)
	draw_string(font, Vector2(380, 250), "A night watch over the end of the world", HORIZONTAL_ALIGNMENT_LEFT, -1, 24, COL_DIM)
	draw_string(font, Vector2(380, 290), "Listen. Weigh. Decide. Live with it.", HORIZONTAL_ALIGNMENT_LEFT, -1, 22, COL_TEXT)
	# Button
	var pulse = 0.5 + 0.5 * sin(t * 3.0)
	draw_rect(Rect2(490, 480, 300, 70), Color(0.2, 0.15, 0.08, 0.9))
	draw_rect(Rect2(490, 480, 300, 70), COL_AMBER, false, 3)
	draw_string(font, Vector2(540, 525), "TAKE THE WATCH", HORIZONTAL_ALIGNMENT_LEFT, -1, 28, COL_AMBER.lerp(COL_TEXT, pulse * 0.3))
	draw_string(font, Vector2(490, 600), "ENTER / SPACE", HORIZONTAL_ALIGNMENT_CENTER, 300, 20, COL_DIM)
	draw_string(font, Vector2(490, 660), "ESC to quit", HORIZONTAL_ALIGNMENT_CENTER, 300, 18, COL_DIM)

func _draw_intro() -> void:
	draw_texture_rect(STATION_SVG, Rect2(0, 0, W, H), false)
	draw_rect(Rect2(0, 0, W, H), Color(0.04, 0.07, 0.12, 0.6))
	draw_rect(Rect2(80, 80, 1120, 560), Color(0.08, 0.12, 0.2, 0.94))
	draw_rect(Rect2(80, 80, 1120, 560), COL_BORDER, false, 3)
	var pages = [
		["THE STATION", "The world went quiet three winters ago. You keep the night watch over a small radio station that still has power — a tower light, a failing generator, and a thin store of supplies. Outside, the road is dark and the survivors are hungry."],
		["THE CALLS", "They come out of the static one by one. A family at a roadblock. A stranger who knows too much. A medic with a boy who needs a dose. A child's voice that might be bait. Each one asks you to decide who to help, who to turn away, who to believe."],
		["THE NIGHT", "Every choice spends what little you have. Generosity may empty your stores before dawn. Caution may save you and damn others. The night remembers. By dawn, the watch will have made you into something. Choose carefully."]
	]
	var p = pages[intro_page]
	draw_string(font, Vector2(120, 160), p[0], HORIZONTAL_ALIGNMENT_LEFT, -1, 40, COL_AMBER)
	draw_multiline_string(font, Vector2(120, 220), p[1], HORIZONTAL_ALIGNMENT_LEFT, 1040, 26, 8, COL_TEXT)
	draw_string(font, Vector2(120, 560), "Page %d / 3" % (intro_page + 1), HORIZONTAL_ALIGNMENT_LEFT, -1, 22, COL_DIM)
	draw_rect(Rect2(490, 600, 300, 60), Color(0.2, 0.15, 0.08, 0.9))
	draw_rect(Rect2(490, 600, 300, 60), COL_AMBER, false, 3)
	draw_string(font, Vector2(540, 640), "CONTINUE", HORIZONTAL_ALIGNMENT_LEFT, -1, 26, COL_AMBER)

func _draw_call() -> void:
	draw_texture_rect(STATION_SVG, Rect2(0, 0, W, H), false)
	draw_rect(Rect2(0, 0, W, H), Color(0.04, 0.07, 0.12, 0.7))
	_draw_hud()
	if call_index >= calls.size():
		return
	var call = calls[call_index]
	# Radio illustration
	draw_texture_rect(RADIO_SVG, Rect2(60, 120, 240, 180), false)
	# Caller portrait
	draw_texture_rect(CALLER_SVG, Rect2(980, 120, 200, 200), false)
	# Call panel
	draw_rect(Rect2(320, 120, 640, 320), Color(0.08, 0.12, 0.2, 0.94))
	draw_rect(Rect2(320, 120, 640, 320), COL_BORDER, false, 3)
	draw_string(font, Vector2(340, 160), "INCOMING CALL — %d / %d" % [call_index + 1, calls.size()], HORIZONTAL_ALIGNMENT_LEFT, -1, 22, COL_AMBER)
	draw_string(font, Vector2(340, 200), call["name"], HORIZONTAL_ALIGNMENT_LEFT, -1, 26, COL_TEXT)
	draw_string(font, Vector2(340, 235), call["voice"], HORIZONTAL_ALIGNMENT_LEFT, -1, 20, COL_DIM)
	draw_multiline_string(font, Vector2(340, 275), call["text"], HORIZONTAL_ALIGNMENT_LEFT, 600, 22, 5, COL_TEXT)
	draw_string(font, Vector2(340, 410), "Doubt: " + call["doubt"], HORIZONTAL_ALIGNMENT_LEFT, -1, 18, COL_BLUE)
	# Options
	for i in range(3):
		var opt = call["options"][i]
		var y = 470 + i * 70
		var affordable = int(opt.get("cost_s", 0)) <= supplies and int(opt.get("cost_p", 0)) <= power
		var bg = Color(0.12, 0.18, 0.28, 0.95) if affordable else Color(0.15, 0.1, 0.1, 0.95)
		draw_rect(Rect2(120, y, 1040, 60), bg)
		draw_rect(Rect2(120, y, 1040, 60), COL_BORDER if affordable else COL_RED, false, 2)
		draw_string(font, Vector2(140, y + 38), "%d." % (i + 1), HORIZONTAL_ALIGNMENT_LEFT, -1, 26, COL_AMBER)
		draw_string(font, Vector2(180, y + 38), opt["label"], HORIZONTAL_ALIGNMENT_LEFT, -1, 24, COL_TEXT if affordable else COL_DIM)
		var cost_str = ""
		if int(opt.get("cost_s", 0)) > 0:
			cost_str += "S-%d " % int(opt["cost_s"])
		if int(opt.get("cost_p", 0)) > 0:
			cost_str += "P-%d " % int(opt["cost_p"])
		if int(opt.get("cost_t", 0)) != 0:
			cost_str += "T%+d" % int(opt["cost_t"])
		draw_string(font, Vector2(900, y + 38), cost_str, HORIZONTAL_ALIGNMENT_LEFT, -1, 20, COL_AMBER_DIM)
	if choice_feedback_timer > 0.0:
		draw_string(font, Vector2(120, 700), choice_feedback, HORIZONTAL_ALIGNMENT_LEFT, -1, 24, COL_RED)

func _draw_result() -> void:
	draw_texture_rect(STATION_SVG, Rect2(0, 0, W, H), false)
	draw_rect(Rect2(0, 0, W, H), Color(0.04, 0.07, 0.12, 0.7))
	_draw_hud()
	draw_rect(Rect2(160, 140, 960, 420), Color(0.08, 0.12, 0.2, 0.94))
	draw_rect(Rect2(160, 140, 960, 420), COL_BORDER, false, 3)
	draw_string(font, Vector2(200, 190), "THE LINE GOES QUIET", HORIZONTAL_ALIGNMENT_LEFT, -1, 32, COL_AMBER)
	draw_multiline_string(font, Vector2(200, 250), last_choice_text, HORIZONTAL_ALIGNMENT_LEFT, 880, 26, 8, COL_TEXT)
	if last_choice_cost != "":
		draw_string(font, Vector2(200, 500), "Cost: " + last_choice_cost, HORIZONTAL_ALIGNMENT_LEFT, -1, 22, COL_AMBER_DIM)
	draw_rect(Rect2(490, 600, 300, 60), Color(0.2, 0.15, 0.08, 0.9))
	draw_rect(Rect2(490, 600, 300, 60), COL_AMBER, false, 3)
	draw_string(font, Vector2(540, 640), "NEXT CALL", HORIZONTAL_ALIGNMENT_LEFT, -1, 26, COL_AMBER)

func _draw_ending() -> void:
	draw_texture_rect(DAWN_SVG, Rect2(0, 0, W, H), false)
	draw_rect(Rect2(0, 0, W, H), Color(0.04, 0.07, 0.12, 0.5))
	draw_rect(Rect2(140, 100, 1000, 480), Color(0.08, 0.12, 0.2, 0.94))
	draw_rect(Rect2(140, 100, 1000, 480), COL_AMBER, false, 3)
	draw_string(font, Vector2(180, 160), "DAWN BREAKS", HORIZONTAL_ALIGNMENT_LEFT, -1, 24, COL_DIM)
	draw_string(font, Vector2(180, 220), ending_title, HORIZONTAL_ALIGNMENT_LEFT, -1, 48, COL_AMBER)
	draw_multiline_string(font, Vector2(180, 280), ending_body, HORIZONTAL_ALIGNMENT_LEFT, 920, 24, 8, COL_TEXT)
	draw_string(font, Vector2(180, 520), "Calls helped: %d   Refused: %d   Probed: %d" % [calls_helped, calls_refused, calls_probed], HORIZONTAL_ALIGNMENT_LEFT, -1, 20, COL_DIM)
	draw_rect(Rect2(490, 600, 300, 60), Color(0.2, 0.15, 0.08, 0.9))
	draw_rect(Rect2(490, 600, 300, 60), COL_AMBER, false, 3)
	draw_string(font, Vector2(540, 640), "TAKE THE WATCH AGAIN", HORIZONTAL_ALIGNMENT_LEFT, -1, 24, COL_AMBER)

func _draw_hud() -> void:
	draw_rect(Rect2(0, 0, W, 90), Color(0.06, 0.1, 0.16, 0.95))
	draw_rect(Rect2(0, 88, W, 2), COL_BORDER)
	draw_string(font, Vector2(30, 40), "LAST SIGNAL", HORIZONTAL_ALIGNMENT_LEFT, -1, 28, COL_AMBER)
	draw_string(font, Vector2(30, 70), "Night watch — call %d of %d" % [min(call_index + 1, calls.size()), calls.size()], HORIZONTAL_ALIGNMENT_LEFT, -1, 18, COL_DIM)
	# Meters
	_draw_meter(400, 20, "SUPPLIES", supplies, 10, COL_GREEN)
	_draw_meter(640, 20, "POWER", power, 8, COL_BLUE)
	_draw_meter(880, 20, "TRUST", trust + 5, 13, COL_AMBER)

func _draw_meter(x: float, y: float, label: String, val: int, maxv: int, col: Color) -> void:
	draw_string(font, Vector2(x, y + 18), label, HORIZONTAL_ALIGNMENT_LEFT, -1, 18, COL_DIM)
	draw_rect(Rect2(x, y + 28, 200, 20), Color(0.1, 0.14, 0.22))
	var ratio = clamp(float(val) / float(maxv), 0.0, 1.0)
	draw_rect(Rect2(x, y + 28, 200 * ratio, 20), col)
	draw_rect(Rect2(x, y + 28, 200, 20), COL_BORDER, false, 2)
	draw_string(font, Vector2(x + 210, y + 44), str(val), HORIZONTAL_ALIGNMENT_LEFT, -1, 20, COL_TEXT)