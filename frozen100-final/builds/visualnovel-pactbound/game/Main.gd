extends Node2D

const FONT_SIZE = 26
const TITLE_SIZE = 64
const SUB_SIZE = 30

const ROAD_TEX = preload("res://assets/authored/road.svg")
const HEARTH_TEX = preload("res://assets/authored/hearth.svg")
const BEAST_TEX = preload("res://assets/authored/beast.svg")
const DEMON_TEX = preload("res://assets/authored/demon.svg")
const SEAL_TEX = preload("res://assets/authored/seal.svg")

var font: Font
var t: float = 0.0
var state: String = "title"
var scenario: String = ""

# Pact roster: array of dicts {id, name, faction, power, price}
var pacts: Array = []
var deception_count: int = 0
var encounters_done: int = 0
var current_encounter: int = 0
var ending_id: String = ""
var ending_text: String = ""
var ending_title: String = ""

# Encounter data
var encounters: Array = []
var choice_buttons: Array = []
var hover_choice: int = -1

# Narration / dialogue
var narration_lines: Array = []
var narration_index: int = 0
var narration_done: bool = false

# Faction tallies
var faction_hearth: int = 0
var faction_wild: int = 0
var faction_abyss: int = 0
var faction_unbound: int = 0

func _ready() -> void:
	font = ThemeDB.fallback_font
	_build_encounters()
	var args = OS.get_cmdline_user_args()
	for i in range(args.size()):
		if args[i] == "--scenario" and i + 1 < args.size():
			scenario = args[i + 1]
	if scenario != "":
		_load_scenario(scenario)
	else:
		state = "title"

func _build_encounters() -> void:
	encounters = [
		{
			"id": "hearth",
			"name": "Ember, the Hearth-Spirit",
			"faction": "hearth",
			"tex": HEARTH_TEX,
			"intro": "A small flame flickers at the roadside, warm as a remembered kitchen. It speaks in a voice like crackling wood: 'Traveler. I am Ember. I have kept a thousand hearths. Bind me, and I will keep yours — but I will not abide cruelty, and I will dim if you turn cold.'",
			"power": "Warmth: opens the Hearthroad and calms hostile spirits.",
			"price": "Mercy: you cannot strike a surrendered foe.",
			"bind_text": "You press your palm to the flame. It does not burn. Ember settles into your chest, a small steady light.",
			"refuse_text": "You bow and step past. The flame dims, but does not go out. 'Walk warm, then,' it whispers.",
			"deceive_text": "You speak the words of binding but mean none of them. Ember flickers — uncertain — then settles. Somewhere, a debt is written."
		},
		{
			"id": "beast",
			"name": "Vharo, the Proud Beast",
			"faction": "wild",
			"tex": BEAST_TEX,
			"intro": "A great shadow pads onto the road, eyes like struck flint. 'I am Vharo. I have broken kings and eaten their crowns. Bind me and I will break what stands before you — but I answer only to strength, and I will test you.'",
			"power": "Fury: shatters barriers and cowing foes.",
			"price": "Pride: you must never show weakness.",
			"bind_text": "You meet Vharo's eyes and do not look away. The beast lowers its head — not in submission, but in acknowledgment. Its fury coils behind your ribs.",
			"refuse_text": "You step aside. Vharo snorts. 'A waste,' it says, and vanishes into the dark.",
			"deceive_text": "You promise strength you do not have. Vharo's eyes narrow, but it follows. It will remember the lie."
		},
		{
			"id": "demon",
			"name": "Nyx, the Whispering Demon",
			"faction": "abyss",
			"tex": DEMON_TEX,
			"intro": "The air grows cold. A shape of smoke and rose-light unfolds. 'Nyx,' it purrs. 'I know what you want before you want it. Bind me and I will give you secrets — but every secret has a price, and I collect.'",
			"power": "Whisper: reveals hidden paths and hidden truths.",
			"price": "Debt: every secret costs a memory.",
			"bind_text": "You speak the binding. Nyx laughs — delighted — and pours into your shadow. You feel lighter. You cannot remember what you lost.",
			"refuse_text": "You close your ears. Nyx sighs. 'Another time, then. There is always another time.'",
			"deceive_text": "You mouth the words without conviction. Nyx tilts its head. 'Oh, clever. We will see who collects first.'"
		}
	]

func _load_scenario(id: String) -> void:
	state = "play"
	narration_done = true
	if id == "ending_monarch":
		pacts = [
			{"id": "beast", "name": "Vharo", "faction": "wild"},
			{"id": "demon", "name": "Nyx", "faction": "abyss"}
		]
		faction_wild = 2
		faction_abyss = 1
		encounters_done = 3
		_show_ending("monarch")
	elif id == "ending_unbound":
		pacts = []
		faction_unbound = 3
		encounters_done = 3
		_show_ending("unbound")
	elif id == "ending_betrayer":
		pacts = [
			{"id": "hearth", "name": "Ember", "faction": "hearth"},
			{"id": "demon", "name": "Nyx", "faction": "abyss"}
		]
		deception_count = 2
		faction_hearth = 1
		faction_abyss = 1
		encounters_done = 3
		_show_ending("betrayer")
	elif id == "ending_peacemaker":
		pacts = [
			{"id": "hearth", "name": "Ember", "faction": "hearth"},
			{"id": "beast", "name": "Vharo", "faction": "wild"}
		]
		faction_hearth = 2
		faction_wild = 2
		encounters_done = 3
		_show_ending("peacemaker")
	elif id == "encounter_beast":
		current_encounter = 1
		_start_encounter()
	elif id == "encounter_demon":
		current_encounter = 2
		_start_encounter()
	else:
		current_encounter = 0
		_start_encounter()

func _start_encounter() -> void:
	state = "play"
	narration_done = false
	narration_index = 0
	var enc = encounters[current_encounter]
	narration_lines = [enc["intro"]]
	choice_buttons = []

func _show_ending(id: String) -> void:
	state = "ending"
	ending_id = id
	if id == "monarch":
		ending_title = "Crowned Among Monsters"
		ending_text = "The road ends at a throne of bone and shadow. Vharo's fury and Nyx's whispers have made you something the world fears to name. The spirits of the wild and the abyss kneel — not in love, but in recognition. You are the Monarch of the Bound Road. The crown is heavy. It fits."
	elif id == "unbound":
		ending_title = "Champion of the Unbound"
		ending_text = "You walk the road alone, and the road remembers. No spirit rides your shadow, no price waits at your door. The unbound see you and take heart: it can be done. You are the Champion of the Unbound, and your name is spoken in every free village."
	elif id == "betrayer":
		ending_title = "The Betrayer Alone"
		ending_text = "The false pacts come due all at once. Ember's light gutters; Nyx's laughter turns to knives. You bound what you did not mean to keep, and the road collects. You stand alone at the end — not free, but empty. The Betrayer's road is quiet."
	elif id == "peacemaker":
		ending_title = "Peacemaker Between Worlds"
		ending_text = "Ember's warmth and Vharo's strength, held in one hand, do not cancel — they balance. The hearth-spirits and the wild beasts meet on the road and do not fight. You are the Peacemaker, and the road is wider for it."

func _process(delta: float) -> void:
	t += delta
	queue_redraw()

func _input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and not event.echo:
		var kc = event.keycode
		if kc == KEY_ESCAPE:
			if state == "ending":
				_reset_to_title()
			return
		if state == "title":
			if kc == KEY_ENTER or kc == KEY_SPACE:
				_begin_journey()
		elif state == "play":
			if narration_done:
				if kc == KEY_1:
					_make_choice(0)
				elif kc == KEY_2:
					_make_choice(1)
				elif kc == KEY_3:
					_make_choice(2)
			else:
				if kc == KEY_SPACE or kc == KEY_ENTER:
					_advance_narration()
		elif state == "ending":
			if kc == KEY_ENTER or kc == KEY_SPACE:
				_reset_to_title()
	elif event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
		_handle_click(event.position)
	elif event is InputEventMouseMotion:
		_handle_hover(event.position)

func _handle_hover(pos: Vector2) -> void:
	hover_choice = -1
	if state == "play" and narration_done:
		for i in range(choice_buttons.size()):
			if choice_buttons[i].has_point(pos):
				hover_choice = i

func _handle_click(pos: Vector2) -> void:
	if state == "title":
		if Rect2(490, 440, 300, 70).has_point(pos):
			_begin_journey()
	elif state == "play":
		if not narration_done:
			_advance_narration()
		else:
			for i in range(choice_buttons.size()):
				if choice_buttons[i].has_point(pos):
					_make_choice(i)
					return
	elif state == "ending":
		if Rect2(490, 620, 300, 60).has_point(pos):
			_reset_to_title()

func _begin_journey() -> void:
	state = "play"
	current_encounter = 0
	pacts = []
	deception_count = 0
	encounters_done = 0
	faction_hearth = 0
	faction_wild = 0
	faction_abyss = 0
	faction_unbound = 0
	_start_encounter()

func _advance_narration() -> void:
	narration_index += 1
	if narration_index >= narration_lines.size():
		narration_done = true
		_build_choices()

func _build_choices() -> void:
	choice_buttons = [
		Rect2(140, 480, 320, 80),
		Rect2(480, 480, 320, 80),
		Rect2(820, 480, 320, 80)
	]

func _make_choice(idx: int) -> void:
	if idx < 0 or idx > 2:
		return
	var enc = encounters[current_encounter]
	if idx == 0:
		# Bind
		pacts.append({"id": enc["id"], "name": enc["name"], "faction": enc["faction"]})
		if enc["faction"] == "hearth":
			faction_hearth += 2
		elif enc["faction"] == "wild":
			faction_wild += 2
		elif enc["faction"] == "abyss":
			faction_abyss += 2
		narration_lines = [enc["bind_text"]]
	elif idx == 1:
		# Refuse
		faction_unbound += 1
		narration_lines = [enc["refuse_text"]]
	elif idx == 2:
		# Deceive
		deception_count += 1
		pacts.append({"id": enc["id"], "name": enc["name"], "faction": enc["faction"], "false": true})
		narration_lines = [enc["deceive_text"]]
	narration_index = 0
	narration_done = false
	choice_buttons = []
	encounters_done += 1

func _after_encounter() -> void:
	current_encounter += 1
	if current_encounter >= encounters.size():
		_resolve_ending()
	else:
		_start_encounter()

func _resolve_ending() -> void:
	if deception_count >= 2:
		_show_ending("betrayer")
	elif faction_wild >= 2 and faction_abyss >= 1:
		_show_ending("monarch")
	elif faction_hearth >= 2 and faction_wild >= 2:
		_show_ending("peacemaker")
	elif pacts.size() == 0:
		_show_ending("unbound")
	elif faction_hearth >= 2:
		_show_ending("peacemaker")
	else:
		_show_ending("unbound")

func _reset_to_title() -> void:
	state = "title"
	pacts = []
	deception_count = 0
	encounters_done = 0
	current_encounter = 0
	narration_lines = []
	narration_done = false
	choice_buttons = []

func _draw() -> void:
	if state == "title":
		_draw_title()
	elif state == "play":
		_draw_play()
	elif state == "ending":
		_draw_ending()

func _draw_title() -> void:
	draw_texture_rect(ROAD_TEX, Rect2(0, 0, 1280, 720), false)
	# Dark overlay
	draw_rect(Rect2(0, 0, 1280, 720), Color(0.05, 0.02, 0.1, 0.35))
	# Title panel
	draw_rect(Rect2(340, 120, 600, 260), Color(0.1, 0.05, 0.15, 0.85))
	draw_rect(Rect2(340, 120, 600, 260), Color(0.9, 0.7, 0.4, 0.8), false, 4)
	draw_string(font, Vector2(640, 220), "PACTBOUND", HORIZONTAL_ALIGNMENT_CENTER, 600, TITLE_SIZE, Color(1.0, 0.85, 0.55))
	draw_string(font, Vector2(640, 280), "A Summoner's Road", HORIZONTAL_ALIGNMENT_CENTER, 600, SUB_SIZE, Color(0.85, 0.75, 0.9))
	draw_string(font, Vector2(640, 340), "Bind. Refuse. Deceive.", HORIZONTAL_ALIGNMENT_CENTER, 600, 24, Color(0.7, 0.6, 0.8))
	# Seal
	draw_texture_rect(SEAL_TEX, Rect2(590, 360, 100, 100), false)
	# Start button
	var btn = Rect2(490, 440, 300, 70)
	var hover = btn.has_point(get_local_mouse_position())
	draw_rect(btn, Color(0.3, 0.15, 0.25, 0.9) if not hover else Color(0.5, 0.25, 0.35, 0.95))
	draw_rect(btn, Color(1.0, 0.8, 0.5), false, 3)
	draw_string(font, Vector2(640, 485), "SET OUT", HORIZONTAL_ALIGNMENT_CENTER, 300, 32, Color(1.0, 0.9, 0.7))
	draw_string(font, Vector2(640, 560), "Press ENTER or click to begin", HORIZONTAL_ALIGNMENT_CENTER, 600, 22, Color(0.7, 0.6, 0.8))

func _draw_play() -> void:
	draw_texture_rect(ROAD_TEX, Rect2(0, 0, 1280, 720), false)
	draw_rect(Rect2(0, 0, 1280, 720), Color(0.05, 0.02, 0.1, 0.45))
	# Top bar
	draw_rect(Rect2(0, 0, 1280, 60), Color(0.1, 0.05, 0.15, 0.9))
	draw_rect(Rect2(0, 58, 1280, 3), Color(0.9, 0.7, 0.4, 0.8))
	draw_string(font, Vector2(30, 40), "PACTBOUND", HORIZONTAL_ALIGNMENT_LEFT, 300, 28, Color(1.0, 0.85, 0.55))
	# Pact count
	var pact_str = "Pacts: %d" % pacts.size()
	draw_string(font, Vector2(900, 40), pact_str, HORIZONTAL_ALIGNMENT_LEFT, 200, 24, Color(0.85, 0.75, 0.9))
	# Faction tallies
	draw_string(font, Vector2(1050, 40), "H:%d W:%d A:%d" % [faction_hearth, faction_wild, faction_abyss], HORIZONTAL_ALIGNMENT_LEFT, 220, 20, Color(0.7, 0.6, 0.8))
	
	if not narration_done:
		_draw_narration()
	else:
		_draw_choices()

func _draw_narration() -> void:
	var enc = encounters[current_encounter]
	# Character portrait
	var tex = enc["tex"]
	draw_texture_rect(tex, Rect2(80, 100, 320, 320), false)
	# Name
	draw_rect(Rect2(80, 430, 320, 50), Color(0.15, 0.08, 0.2, 0.9))
	draw_string(font, Vector2(240, 465), enc["name"], HORIZONTAL_ALIGNMENT_CENTER, 320, 24, Color(1.0, 0.85, 0.55))
	# Dialogue panel
	draw_rect(Rect2(440, 100, 780, 380), Color(0.08, 0.04, 0.12, 0.92))
	draw_rect(Rect2(440, 100, 780, 380), Color(0.9, 0.7, 0.4, 0.7), false, 3)
	var line = narration_lines[narration_index] if narration_index < narration_lines.size() else ""
	draw_multiline_string(font, Vector2(470, 150), line, HORIZONTAL_ALIGNMENT_LEFT, 720, 24, 12, Color(0.9, 0.85, 0.95))
	# Continue prompt
	draw_string(font, Vector2(640, 450), "Press SPACE to continue", HORIZONTAL_ALIGNMENT_CENTER, 780, 22, Color(0.7, 0.6, 0.8))

func _draw_choices() -> void:
	var enc = encounters[current_encounter]
	# Character portrait
	var tex = enc["tex"]
	draw_texture_rect(tex, Rect2(80, 100, 320, 320), false)
	draw_rect(Rect2(80, 430, 320, 50), Color(0.15, 0.08, 0.2, 0.9))
	draw_string(font, Vector2(240, 465), enc["name"], HORIZONTAL_ALIGNMENT_CENTER, 320, 24, Color(1.0, 0.85, 0.55))
	# Power/price panel
	draw_rect(Rect2(440, 100, 780, 340), Color(0.08, 0.04, 0.12, 0.92))
	draw_rect(Rect2(440, 100, 780, 340), Color(0.9, 0.7, 0.4, 0.7), false, 3)
	draw_string(font, Vector2(470, 140), "POWER", HORIZONTAL_ALIGNMENT_LEFT, 720, 22, Color(0.6, 0.9, 0.6))
	draw_multiline_string(font, Vector2(470, 175), enc["power"], HORIZONTAL_ALIGNMENT_LEFT, 720, 24, 3, Color(0.85, 0.95, 0.85))
	draw_string(font, Vector2(470, 260), "PRICE", HORIZONTAL_ALIGNMENT_LEFT, 720, 22, Color(0.9, 0.5, 0.5))
	draw_multiline_string(font, Vector2(470, 295), enc["price"], HORIZONTAL_ALIGNMENT_LEFT, 720, 24, 3, Color(0.95, 0.8, 0.8))
	# Choice buttons
	var labels = ["BIND", "REFUSE", "DECEIVE"]
	var colors = [Color(0.2, 0.4, 0.2), Color(0.3, 0.3, 0.35), Color(0.4, 0.15, 0.3)]
	for i in range(3):
		var r = choice_buttons[i]
		var c = colors[i]
		if hover_choice == i:
			c = c.lightened(0.2)
		draw_rect(r, c)
		draw_rect(r, Color(1.0, 0.8, 0.5), false, 3)
		draw_string(font, Vector2(r.position.x + r.size.x * 0.5, r.position.y + 50), labels[i], HORIZONTAL_ALIGNMENT_CENTER, r.size.x, 30, Color(1.0, 0.95, 0.85))
		draw_string(font, Vector2(r.position.x + r.size.x * 0.5, r.position.y + 75), "[%d]" % (i + 1), HORIZONTAL_ALIGNMENT_CENTER, r.size.x, 18, Color(0.8, 0.75, 0.85))
	# Pact roster
	_draw_roster()

func _draw_roster() -> void:
	draw_rect(Rect2(80, 580, 1120, 120), Color(0.08, 0.04, 0.12, 0.85))
	draw_rect(Rect2(80, 580, 1120, 120), Color(0.9, 0.7, 0.4, 0.5), false, 2)
	draw_string(font, Vector2(100, 610), "YOUR PACTS", HORIZONTAL_ALIGNMENT_LEFT, 300, 22, Color(1.0, 0.85, 0.55))
	if pacts.size() == 0:
		draw_string(font, Vector2(100, 650), "None yet. The road is long.", HORIZONTAL_ALIGNMENT_LEFT, 1000, 22, Color(0.6, 0.55, 0.7))
	else:
		for i in range(pacts.size()):
			var p = pacts[i]
			var x = 100 + i * 260
			var col = Color(0.85, 0.75, 0.9)
			if p.has("false") and p["false"]:
				col = Color(0.9, 0.5, 0.5)
			draw_string(font, Vector2(x, 650), p["name"], HORIZONTAL_ALIGNMENT_LEFT, 240, 22, col)
			if p.has("false") and p["false"]:
				draw_string(font, Vector2(x, 675), "(false pact)", HORIZONTAL_ALIGNMENT_LEFT, 240, 18, Color(0.9, 0.5, 0.5))

func _draw_ending() -> void:
	draw_texture_rect(ROAD_TEX, Rect2(0, 0, 1280, 720), false)
	draw_rect(Rect2(0, 0, 1280, 720), Color(0.02, 0.01, 0.05, 0.7))
	# Ending panel
	draw_rect(Rect2(200, 80, 880, 520), Color(0.08, 0.04, 0.12, 0.95))
	draw_rect(Rect2(200, 80, 880, 520), Color(1.0, 0.8, 0.5, 0.9), false, 4)
	# Seal
	draw_texture_rect(SEAL_TEX, Rect2(590, 100, 100, 100), false)
	draw_string(font, Vector2(640, 240), ending_title, HORIZONTAL_ALIGNMENT_CENTER, 880, 40, Color(1.0, 0.85, 0.55))
	draw_multiline_string(font, Vector2(240, 300), ending_text, HORIZONTAL_ALIGNMENT_LEFT, 800, 24, 10, Color(0.9, 0.85, 0.95))
	# Pacts summary
	var pact_names = []
	for p in pacts:
		pact_names.append(p["name"])
	var pact_str = "Pacts carried: " + (", ".join(pact_names) if pact_names.size() > 0 else "none")
	draw_string(font, Vector2(640, 540), pact_str, HORIZONTAL_ALIGNMENT_CENTER, 880, 22, Color(0.7, 0.6, 0.8))
	# Restart button
	var btn = Rect2(490, 620, 300, 60)
	var hover = btn.has_point(get_local_mouse_position())
	draw_rect(btn, Color(0.3, 0.15, 0.25, 0.9) if not hover else Color(0.5, 0.25, 0.35, 0.95))
	draw_rect(btn, Color(1.0, 0.8, 0.5), false, 3)
	draw_string(font, Vector2(640, 660), "SET OUT AGAIN", HORIZONTAL_ALIGNMENT_CENTER, 300, 28, Color(1.0, 0.9, 0.7))