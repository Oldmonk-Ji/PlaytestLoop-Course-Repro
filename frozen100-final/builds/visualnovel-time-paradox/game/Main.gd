extends Node2D

const FONT_SIZE = 24
const TITLE_FONT = 64
const SUB_FONT = 28

const TITLE_BG = preload("res://assets/authored/title_bg.svg")
const PRESENT_ROOM = preload("res://assets/authored/present_room.svg")
const PAST_ROOM = preload("res://assets/authored/past_room.svg")
const DEVICE = preload("res://assets/authored/device.svg")

var font: Font
var state: String = "title"
var timeline: String = "present"
var paradox_meter: float = 0.0
var paradox_max: float = 100.0
var choices_made: Array = []
var present_problems: Array = []
var past_choices: Array = []
var dialogue_text: String = ""
var dialogue_speaker: String = ""
var choice_options: Array = []
var selected_choice: int = 0
var time: float = 0.0
var flash_timer: float = 0.0
var flash_color: Color = Color.WHITE
var ending_type: String = ""
var paradoxes_resolved: int = 0
var total_paradoxes: int = 0
var message_log: Array = []
var show_timeline_map: bool = false
var transition_alpha: float = 0.0
var transition_dir: float = 0.0
var pending_timeline: String = ""

var past_scenes: Array = []
var current_past_scene: int = 0

func _ready() -> void:
	font = ThemeDB.fallback_font
	_setup_scenarios()
	var args = OS.get_cmdline_user_args()
	var scenario = ""
	for i in range(args.size()):
		if args[i] == "--scenario" and i + 1 < args.size():
			scenario = args[i + 1]
	if scenario == "paradox":
		_start_paradox_scenario()
	elif scenario == "stable":
		_start_stable_scenario()
	else:
		state = "title"

func _setup_scenarios() -> void:
	past_scenes = [
		{
			"id": "lab",
			"title": "The Lab - 3 Days Ago",
			"speaker": "Dr. Voss",
			"text": "The resonance coil is unstable. If we calibrate it now, we can save the archive. But it will drain the auxiliary cell.",
			"choices": [
				{"text": "Calibrate the coil (save archive)", "effect": "save_archive", "paradox": 0},
				{"text": "Preserve the auxiliary cell", "effect": "preserve_cell", "paradox": 0},
				{"text": "Overload both systems", "effect": "overload", "paradox": 25}
			]
		},
		{
			"id": "corridor",
			"title": "The Corridor - 2 Days Ago",
			"speaker": "Mira",
			"text": "I saw someone tamper with the power relay. If I report it, they'll know I was here. If I stay silent, the blackout happens.",
			"choices": [
				{"text": "Tell Mira to report it", "effect": "mira_reports", "paradox": 0},
				{"text": "Tell Mira to stay silent", "effect": "mira_silent", "paradox": 0},
				{"text": "Confront the saboteur yourself", "effect": "confront", "paradox": 20}
			]
		},
		{
			"id": "vault",
			"title": "The Vault - 1 Day Ago",
			"speaker": "Kael",
			"text": "The vault needs a key. I have one, but using it locks the emergency exit. Someone else might need that exit.",
			"choices": [
				{"text": "Use the key to open the vault", "effect": "open_vault", "paradox": 0},
				{"text": "Keep the exit clear", "effect": "keep_exit", "paradox": 0},
				{"text": "Force the vault with the coil", "effect": "force_vault", "paradox": 30}
			]
		}
	]

func _start_paradox_scenario() -> void:
	state = "play"
	timeline = "present"
	paradox_meter = 55.0
	choices_made = ["save_archive", "mira_silent"]
	past_choices = [0, 1]
	current_past_scene = 2
	present_problems = ["archive_saved", "mira_missing"]
	_update_present_dialogue()
	message_log = ["Timeline destabilized...", "Paradox detected in sector 7"]

func _start_stable_scenario() -> void:
	state = "play"
	timeline = "present"
	paradox_meter = 10.0
	choices_made = ["save_archive", "mira_reports", "open_vault"]
	past_choices = [0, 0, 0]
	current_past_scene = 0
	present_problems = ["archive_saved", "mira_present", "vault_open"]
	_update_present_dialogue()
	message_log = ["Timeline stabilizing...", "All anchors aligned"]

func _update_present_dialogue() -> void:
	dialogue_speaker = "Present Day"
	var lines: Array = []
	if "archive_saved" in present_problems:
		lines.append("The archive stands intact. Data streams flow again.")
	else:
		lines.append("The archive is a smoking ruin. Years of research, gone.")
	if "mira_present" in present_problems:
		lines.append("Mira is here, alive. She nods at you.")
	elif "mira_missing" in present_problems:
		lines.append("Mira's desk is empty. No one remembers her.")
	else:
		lines.append("Mira is gone. The corridor is silent.")
	if "vault_open" in present_problems:
		lines.append("The vault door hangs open. Something was taken.")
	else:
		lines.append("The vault remains sealed. Kael's key is missing.")
	dialogue_text = " ".join(lines)
	choice_options = [
		{"text": "Jump to the past (T)", "action": "jump_past"},
		{"text": "Examine the timeline map (M)", "action": "map"},
		{"text": "Stabilize reality (SPACE)", "action": "stabilize"}
	]
	selected_choice = 0

func _update_past_dialogue() -> void:
	if current_past_scene >= past_scenes.size():
		current_past_scene = past_scenes.size() - 1
	var scene = past_scenes[current_past_scene]
	dialogue_speaker = scene["speaker"]
	dialogue_text = scene["text"]
	choice_options = []
	for c in scene["choices"]:
		choice_options.append({"text": c["text"], "action": "past_choice", "effect": c["effect"], "paradox": c["paradox"]})
	choice_options.append({"text": "Return to present (T)", "action": "jump_present"})
	selected_choice = 0

func _input(event: InputEvent) -> void:
	if state == "title":
		if event is InputEventKey and event.pressed and not event.echo:
			if event.keycode == KEY_ENTER or event.keycode == KEY_SPACE:
				_start_game()
		return
	if state == "result":
		if event is InputEventKey and event.pressed and not event.echo:
			if event.keycode == KEY_ENTER or event.keycode == KEY_SPACE:
				state = "title"
				paradox_meter = 0.0
				choices_made = []
				past_choices = []
				present_problems = []
				message_log = []
		return
	if state != "play":
		return
	if event is InputEventKey and event.pressed and not event.echo:
		if event.keycode == KEY_UP:
			selected_choice = max(0, selected_choice - 1)
		elif event.keycode == KEY_DOWN:
			selected_choice = min(choice_options.size() - 1, selected_choice + 1)
		elif event.keycode == KEY_1:
			selected_choice = 0
			_activate_choice()
		elif event.keycode == KEY_2:
			selected_choice = 1
			_activate_choice()
		elif event.keycode == KEY_3:
			selected_choice = 2
			_activate_choice()
		elif event.keycode == KEY_4:
			selected_choice = 3
			_activate_choice()
		elif event.keycode == KEY_SPACE or event.keycode == KEY_ENTER:
			_activate_choice()
		elif event.keycode == KEY_T:
			if timeline == "present":
				_jump_to_past()
			else:
				_jump_to_present()
		elif event.keycode == KEY_M:
			show_timeline_map = not show_timeline_map
		elif event.keycode == KEY_ESCAPE:
			if show_timeline_map:
				show_timeline_map = false

func _start_game() -> void:
	state = "play"
	timeline = "present"
	paradox_meter = 0.0
	choices_made = []
	past_choices = []
	present_problems = ["archive_destroyed", "mira_missing"]
	current_past_scene = 0
	_update_present_dialogue()
	message_log = ["You arrive in the present. Something is wrong."]

func _activate_choice() -> void:
	if selected_choice < 0 or selected_choice >= choice_options.size():
		return
	var opt = choice_options[selected_choice]
	var action = opt.get("action", "")
	if action == "jump_past":
		_jump_to_past()
	elif action == "jump_present":
		_jump_to_present()
	elif action == "map":
		show_timeline_map = true
	elif action == "stabilize":
		_stabilize()
	elif action == "past_choice":
		_apply_past_choice(opt)

func _apply_past_choice(opt: Dictionary) -> void:
	var effect = opt.get("effect", "")
	var paradox_add = opt.get("paradox", 0)
	paradox_meter = min(paradox_max, paradox_meter + paradox_add)
	if paradox_add > 0:
		flash_timer = 0.5
		flash_color = Color(1, 0.3, 0.3, 0.4)
		message_log.append("Paradox spike! +%d" % paradox_add)
	if effect == "save_archive":
		if "archive_destroyed" in present_problems:
			present_problems.erase("archive_destroyed")
		if "archive_saved" not in present_problems:
			present_problems.append("archive_saved")
		message_log.append("The archive flickers back into existence.")
	elif effect == "preserve_cell":
		message_log.append("The auxiliary cell hums with stored power.")
	elif effect == "overload":
		if "archive_saved" not in present_problems:
			present_problems.append("archive_saved")
		message_log.append("Both systems scream. Reality shudders.")
	elif effect == "mira_reports":
		if "mira_missing" in present_problems:
			present_problems.erase("mira_missing")
		if "mira_present" not in present_problems:
			present_problems.append("mira_present")
		message_log.append("Mira's voice echoes through the corridor.")
	elif effect == "mira_silent":
		if "mira_present" in present_problems:
			present_problems.erase("mira_present")
		if "mira_missing" not in present_problems:
			present_problems.append("mira_missing")
		message_log.append("Silence. The corridor feels emptier.")
	elif effect == "confront":
		message_log.append("You confront the saboteur. They vanish.")
	elif effect == "open_vault":
		if "vault_open" not in present_problems:
			present_problems.append("vault_open")
		message_log.append("The vault opens. Something is missing.")
	elif effect == "keep_exit":
		message_log.append("The exit stays clear. A wise choice.")
	elif effect == "force_vault":
		if "vault_open" not in present_problems:
			present_problems.append("vault_open")
		message_log.append("The vault cracks open. The coil strains.")
	if effect != "":
		choices_made.append(effect)
		past_choices.append(selected_choice)
	if paradox_meter >= paradox_max:
		_trigger_collapse()
		return
	_update_past_dialogue()
	if current_past_scene < past_scenes.size() - 1:
		current_past_scene += 1
		_update_past_dialogue()

func _stabilize() -> void:
	var resolved = 0
	if "archive_saved" in present_problems and "mira_present" in present_problems:
		resolved += 1
	if "vault_open" in present_problems:
		resolved += 1
	paradoxes_resolved += resolved
	paradox_meter = max(0.0, paradox_meter - 20.0)
	message_log.append("You stabilize the timeline. Paradox reduced.")
	if paradox_meter <= 0.0 and present_problems.size() >= 2:
		_trigger_stable_ending()
	elif paradox_meter <= 0.0:
		_trigger_stable_ending()

func _trigger_collapse() -> void:
	state = "result"
	ending_type = "collapse"
	flash_timer = 1.0
	flash_color = Color(1, 0.2, 0.2, 0.6)

func _trigger_stable_ending() -> void:
	state = "result"
	ending_type = "stable"

func _jump_to_past() -> void:
	transition_dir = 1.0
	pending_timeline = "past"
	_update_past_dialogue()

func _jump_to_present() -> void:
	transition_dir = 1.0
	pending_timeline = "present"
	_update_present_dialogue()

func _process(delta: float) -> void:
	time += delta
	if flash_timer > 0:
		flash_timer -= delta
	if transition_dir != 0.0:
		transition_alpha += transition_dir * delta * 3.0
		if transition_alpha >= 1.0:
			transition_alpha = 1.0
			timeline = pending_timeline
			transition_dir = -1.0
		elif transition_alpha <= 0.0:
			transition_alpha = 0.0
			transition_dir = 0.0
	queue_redraw()

func _draw() -> void:
	if state == "title":
		_draw_title()
	elif state == "play":
		_draw_play()
	elif state == "result":
		_draw_result()
	if flash_timer > 0:
		var c = flash_color
		c.a = flash_timer * flash_color.a
		draw_rect(Rect2(0, 0, 1280, 720), c)
	if transition_alpha > 0:
		draw_rect(Rect2(0, 0, 1280, 720), Color(0.05, 0.1, 0.2, transition_alpha))

func _draw_title() -> void:
	draw_texture_rect(TITLE_BG, Rect2(0, 0, 1280, 720), false)
	var pulse = 0.5 + 0.5 * sin(time * 2.0)
	draw_string(font, Vector2(640 - 280, 200), "TIME PARADOX", HORIZONTAL_ALIGNMENT_LEFT, -1, TITLE_FONT, Color(0.5 + pulse * 0.3, 0.9, 1.0))
	draw_string(font, Vector2(640 - 200, 260), "A Temporal Mystery", HORIZONTAL_ALIGNMENT_LEFT, -1, SUB_FONT, Color(0.7, 0.85, 1.0, 0.8))
	draw_texture_rect(DEVICE, Rect2(540, 300, 200, 260), false)
	var blink = 0.6 + 0.4 * sin(time * 3.0)
	draw_string(font, Vector2(640 - 180, 620), "Press ENTER to begin", HORIZONTAL_ALIGNMENT_LEFT, -1, FONT_SIZE, Color(0.8, 0.95, 1.0, blink))
	draw_string(font, Vector2(640 - 220, 670), "Travel between past and present.", HORIZONTAL_ALIGNMENT_LEFT, -1, 20, Color(0.6, 0.7, 0.8, 0.7))

func _draw_play() -> void:
	if timeline == "present":
		draw_texture_rect(PRESENT_ROOM, Rect2(0, 0, 1280, 720), false)
	else:
		draw_texture_rect(PAST_ROOM, Rect2(0, 0, 1280, 720), false)
	_draw_hud()
	_draw_dialogue_panel()
	if show_timeline_map:
		_draw_timeline_map()

func _draw_hud() -> void:
	draw_rect(Rect2(0, 0, 1280, 60), Color(0.05, 0.08, 0.15, 0.9))
	draw_line(Vector2(0, 60), Vector2(1280, 60), Color(0.3, 0.6, 0.9, 0.6), 3)
	var tl_label = "PRESENT" if timeline == "present" else "PAST"
	var tl_color = Color(0.4, 0.8, 1.0) if timeline == "present" else Color(1.0, 0.8, 0.4)
	draw_string(font, Vector2(30, 40), "TIMELINE: " + tl_label, HORIZONTAL_ALIGNMENT_LEFT, -1, 26, tl_color)
	var bar_x = 500.0
	var bar_w = 400.0
	var bar_h = 24.0
	var bar_y = 18.0
	draw_rect(Rect2(bar_x, bar_y, bar_w, bar_h), Color(0.1, 0.1, 0.15))
	var ratio = paradox_meter / paradox_max
	var bar_color = Color(0.3, 0.9, 0.4) if ratio < 0.4 else (Color(1.0, 0.8, 0.2) if ratio < 0.7 else Color(1.0, 0.3, 0.3))
	draw_rect(Rect2(bar_x, bar_y, bar_w * ratio, bar_h), bar_color)
	draw_rect(Rect2(bar_x, bar_y, bar_w, bar_h), Color(0.5, 0.6, 0.8), false, 2)
	draw_string(font, Vector2(bar_x + bar_w + 20, 40), "PARADOX %d%%" % int(ratio * 100), HORIZONTAL_ALIGNMENT_LEFT, -1, 22, bar_color)
	draw_string(font, Vector2(1080, 40), "[T] Jump  [M] Map", HORIZONTAL_ALIGNMENT_LEFT, -1, 20, Color(0.6, 0.7, 0.8))

func _draw_dialogue_panel() -> void:
	var panel_y = 480.0
	draw_rect(Rect2(40, panel_y, 1200, 220), Color(0.05, 0.08, 0.15, 0.92))
	draw_rect(Rect2(40, panel_y, 1200, 220), Color(0.3, 0.6, 0.9, 0.5), false, 3)
	draw_string(font, Vector2(70, panel_y + 40), dialogue_speaker, HORIZONTAL_ALIGNMENT_LEFT, -1, 26, Color(0.5, 0.9, 1.0))
	draw_multiline_string(font, Vector2(70, panel_y + 80), dialogue_text, HORIZONTAL_ALIGNMENT_LEFT, 1140, 22, 3, Color(0.85, 0.9, 1.0))
	var choice_y = panel_y + 140
	for i in range(choice_options.size()):
		var opt = choice_options[i]
		var is_sel = i == selected_choice
		var col = Color(1.0, 0.9, 0.4) if is_sel else Color(0.6, 0.7, 0.8)
		var prefix = "> " if is_sel else "  "
		draw_string(font, Vector2(70, choice_y + i * 26), prefix + str(i + 1) + ". " + opt["text"], HORIZONTAL_ALIGNMENT_LEFT, -1, 20, col)

func _draw_timeline_map() -> void:
	draw_rect(Rect2(0, 0, 1280, 720), Color(0.02, 0.04, 0.08, 0.85))
	draw_rect(Rect2(200, 100, 880, 520), Color(0.05, 0.08, 0.15, 0.95))
	draw_rect(Rect2(200, 100, 880, 520), Color(0.3, 0.6, 0.9, 0.6), false, 3)
	draw_string(font, Vector2(240, 150), "TIMELINE MAP", HORIZONTAL_ALIGNMENT_LEFT, -1, 32, Color(0.5, 0.9, 1.0))
	var nodes = [
		{"label": "Lab", "x": 350, "y": 250, "active": current_past_scene >= 0},
		{"label": "Corridor", "x": 640, "y": 250, "active": current_past_scene >= 1},
		{"label": "Vault", "x": 930, "y": 250, "active": current_past_scene >= 2},
		{"label": "Present", "x": 640, "y": 450, "active": true}
	]
	for i in range(nodes.size() - 1):
		var a = nodes[i]
		var b = nodes[i + 1]
		draw_line(Vector2(a["x"], a["y"]), Vector2(b["x"], b["y"]), Color(0.3, 0.6, 0.9, 0.5), 3)
	draw_line(Vector2(640, 250), Vector2(640, 450), Color(0.3, 0.6, 0.9, 0.5), 3)
	for n in nodes:
		var c = Color(0.4, 0.9, 1.0) if n["active"] else Color(0.3, 0.35, 0.45)
		draw_circle(Vector2(n["x"], n["y"]), 30, c)
		draw_circle(Vector2(n["x"], n["y"]), 30, Color(0.1, 0.2, 0.3), false, 3)
		draw_string(font, Vector2(n["x"] - 30, n["y"] + 55), n["label"], HORIZONTAL_ALIGNMENT_LEFT, -1, 20, c)
	draw_string(font, Vector2(240, 580), "Press M to close", HORIZONTAL_ALIGNMENT_LEFT, -1, 20, Color(0.6, 0.7, 0.8))

func _draw_result() -> void:
	draw_texture_rect(TITLE_BG, Rect2(0, 0, 1280, 720), false)
	draw_rect(Rect2(0, 0, 1280, 720), Color(0.02, 0.04, 0.08, 0.7))
	draw_rect(Rect2(240, 120, 800, 480), Color(0.05, 0.08, 0.15, 0.95))
	draw_rect(Rect2(240, 120, 800, 480), Color(0.3, 0.6, 0.9, 0.6), false, 3)
	if ending_type == "collapse":
		draw_string(font, Vector2(340, 200), "TIMELINE COLLAPSED", HORIZONTAL_ALIGNMENT_LEFT, -1, 48, Color(1.0, 0.3, 0.3))
		draw_string(font, Vector2(340, 270), "Reality fractured under the weight of paradox.", HORIZONTAL_ALIGNMENT_LEFT, -1, 24, Color(0.9, 0.7, 0.7))
		draw_string(font, Vector2(340, 320), "Paradox level: %d%%" % int(paradox_meter), HORIZONTAL_ALIGNMENT_LEFT, -1, 24, Color(1.0, 0.5, 0.5))
	else:
		draw_string(font, Vector2(340, 200), "TIMELINE STABILIZED", HORIZONTAL_ALIGNMENT_LEFT, -1, 48, Color(0.4, 1.0, 0.6))
		draw_string(font, Vector2(340, 270), "You resolved the paradoxes and saved reality.", HORIZONTAL_ALIGNMENT_LEFT, -1, 24, Color(0.7, 1.0, 0.8))
		draw_string(font, Vector2(340, 320), "Paradoxes resolved: %d" % paradoxes_resolved, HORIZONTAL_ALIGNMENT_LEFT, -1, 24, Color(0.5, 0.9, 0.6))
	draw_string(font, Vector2(340, 400), "Choices made: %d" % choices_made.size(), HORIZONTAL_ALIGNMENT_LEFT, -1, 22, Color(0.7, 0.8, 0.9))
	draw_string(font, Vector2(340, 440), "Final paradox: %d%%" % int(paradox_meter), HORIZONTAL_ALIGNMENT_LEFT, -1, 22, Color(0.7, 0.8, 0.9))
	draw_string(font, Vector2(340, 540), "Press ENTER to return to title", HORIZONTAL_ALIGNMENT_LEFT, -1, 24, Color(0.8, 0.9, 1.0, 0.7 + 0.3 * sin(time * 3.0)))