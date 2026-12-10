extends Node2D

const RenderKit = preload("res://RenderKit.gd")
const HALL = preload("res://assets/authored/hall.svg")
const PODIUM = preload("res://assets/authored/podium.svg")
const EVIDENCE = preload("res://assets/authored/evidence.svg")
const SUSPECT = preload("res://assets/authored/suspect.svg")

const VIEW = Vector2(1280, 720)

enum Phase { TITLE, INVESTIGATE, DEBATE, RESULT }

var phase: int = Phase.TITLE
var t: float = 0.0
var font: Font

# Investigation
var locations: Array = []
var current_loc: int = 0
var evidence: Array = []
var collected: Array = []
var hotspots: Array = []

# Debate
var debate_round: int = 0
var statements: Array = []
var stmt_index: int = 0
var stmt_timer: float = 0.0
var stmt_window: float = 3.2
var selected_evidence: int = -1
var reputation: int = 100
var hits: int = 0
var misses: int = 0
var break_flash: float = 0.0
var break_text: String = ""
var objection_flash: float = 0.0
var debate_msg: String = ""
var debate_msg_timer: float = 0.0
var round_complete: bool = false
var culprit_choice: int = -1
var verdict_win: bool = false
var result_timer: float = 0.0

# Buttons
var btn_start: Rect2 = Rect2(490, 440, 300, 70)
var btn_continue: Rect2 = Rect2(490, 620, 300, 60)
var btn_object: Rect2 = Rect2(980, 620, 260, 70)
var btn_verdict: Array = []

var scenario: String = ""

func _ready() -> void:
	font = ThemeDB.fallback_font
	_build_locations()
	_build_evidence()
	_build_debate()
	var args = OS.get_cmdline_user_args()
	for i in range(args.size()):
		if args[i] == "--scenario" and i + 1 < args.size():
			scenario = args[i + 1]
	if scenario == "title_flow":
		phase = Phase.TITLE
	elif scenario == "debate":
		phase = Phase.DEBATE
		_collect_all()
		_start_debate(0)
	elif scenario == "finale":
		phase = Phase.DEBATE
		_collect_all()
		_start_debate(2)
	elif scenario == "investigate":
		phase = Phase.INVESTIGATE
		_collect_all()
	queue_redraw()

func _collect_all() -> void:
	collected.clear()
	for e in evidence:
		collected.append(e)

func _build_locations() -> void:
	locations = [
		{"name": "Classroom 3B", "desc": "Chalk dust and secrets.", "color": Color(0.32, 0.24, 0.30)},
		{"name": "The Library", "desc": "Silence speaks volumes.", "color": Color(0.22, 0.26, 0.34)},
		{"name": "Courtyard", "desc": "Where whispers travel.", "color": Color(0.26, 0.30, 0.24)},
	]

func _build_evidence() -> void:
	evidence = [
		{"id": 0, "title": "Torn Schedule", "fact": "The debate was moved to 4 PM, not 3 PM.", "source": "Notice board", "tag": "TIMING"},
		{"id": 1, "title": "Ink-Stained Glove", "fact": "Only the debate captain uses violet ink.", "source": "Lost & found", "tag": "OWNERSHIP"},
		{"id": 2, "title": "Library Log", "fact": "Someone signed in at 3:45 PM under a false name.", "source": "Front desk", "tag": "ALIBI"},
		{"id": 3, "title": "Trophy Photo", "fact": "The trophy was photographed in the courtyard at 3:30.", "source": "Yearbook", "tag": "LOCATION"},
		{"id": 4, "title": "Witness Note", "fact": "A witness saw the captain near the trophy case.", "source": "Anonymous", "tag": "WITNESS"},
	]

func _build_debate() -> void:
	statements = [
		[
			{"text": "I was in the library the entire afternoon, nowhere near the trophy.", "evidence": 2, "who": "witness"},
			{"text": "The debate started at 3 PM sharp, as scheduled.", "evidence": 0, "who": "witness"},
			{"text": "I have never touched violet ink in my life.", "evidence": 1, "who": "witness"},
		],
		[
			{"text": "The trophy never left the display case that day.", "evidence": 3, "who": "lawyer"},
			{"text": "No one saw me anywhere near the case.", "evidence": 4, "who": "lawyer"},
			{"text": "I was alone in the library, no one can vouch for me.", "evidence": 2, "who": "lawyer"},
		],
		[
			{"text": "I never entered the courtyard at any point.", "evidence": 3, "who": "judge"},
			{"text": "The schedule was never changed.", "evidence": 0, "who": "judge"},
			{"text": "I do not own any gloves.", "evidence": 1, "who": "judge"},
		],
	]

func _start_debate(r: int) -> void:
	debate_round = r
	stmt_index = 0
	stmt_timer = 0.0
	round_complete = false
	selected_evidence = -1
	debate_msg = ""
	debate_msg_timer = 0.0
	if r >= 3:
		phase = Phase.RESULT
		verdict_win = reputation > 0
		result_timer = 0.0
		_build_verdict_buttons()

func _build_verdict_buttons() -> void:
	btn_verdict = [
		{"rect": Rect2(340, 480, 260, 80), "label": "The Captain", "idx": 0},
		{"rect": Rect2(640, 480, 260, 80), "label": "The Rival", "idx": 1},
		{"rect": Rect2(940, 480, 260, 80), "label": "The Janitor", "idx": 2},
	]

func _process(delta: float) -> void:
	t += delta
	if break_flash > 0.0:
		break_flash -= delta
	if objection_flash > 0.0:
		objection_flash -= delta
	if debate_msg_timer > 0.0:
		debate_msg_timer -= delta
	if phase == Phase.DEBATE and not round_complete:
		stmt_timer += delta
		if stmt_timer > stmt_window + 1.2:
			stmt_timer = 0.0
			stmt_index += 1
			if stmt_index >= statements[debate_round].size():
				stmt_index = 0
				round_complete = true
				debate_msg = "Round complete. Press SPACE to continue."
				debate_msg_timer = 999.0
	queue_redraw()

func _input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and not event.echo:
		var kc = event.keycode
		if phase == Phase.TITLE:
			if kc == KEY_ENTER or kc == KEY_SPACE:
				phase = Phase.INVESTIGATE
		elif phase == Phase.INVESTIGATE:
			if kc >= KEY_1 and kc <= KEY_5:
				var idx = kc - KEY_1
				if idx < hotspots.size():
					_collect_hotspot(idx)
			elif kc == KEY_ENTER or kc == KEY_SPACE:
				phase = Phase.DEBATE
				_start_debate(0)
		elif phase == Phase.DEBATE:
			if kc >= KEY_1 and kc <= KEY_5:
				var idx = kc - KEY_1
				if idx < collected.size():
					selected_evidence = idx
			elif kc == KEY_SPACE:
				if round_complete:
					_advance_round()
				else:
					_fire_objection()
		elif phase == Phase.RESULT:
			if kc == KEY_ENTER:
				phase = Phase.TITLE
	if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
		var mp = event.position
		if phase == Phase.TITLE:
			if btn_start.has_point(mp):
				phase = Phase.INVESTIGATE
		elif phase == Phase.INVESTIGATE:
			for i in range(hotspots.size()):
				if hotspots[i].has_point(mp):
					_collect_hotspot(i)
			if btn_continue.has_point(mp):
				phase = Phase.DEBATE
				_start_debate(0)
		elif phase == Phase.DEBATE:
			for i in range(collected.size()):
				var r = _evidence_rect(i)
				if r.has_point(mp):
					selected_evidence = i
			if btn_object.has_point(mp):
				if round_complete:
					_advance_round()
				else:
					_fire_objection()
		elif phase == Phase.RESULT:
			for b in btn_verdict:
				if b["rect"].has_point(mp):
					culprit_choice = b["idx"]
					verdict_win = (culprit_choice == 0) and reputation > 0

func _advance_round() -> void:
	debate_round += 1
	if debate_round >= 3:
		phase = Phase.RESULT
		verdict_win = reputation > 0
		result_timer = 0.0
		_build_verdict_buttons()
	else:
		_start_debate(debate_round)

func _collect_hotspot(idx: int) -> void:
	if idx < evidence.size() and not collected.has(evidence[idx]):
		collected.append(evidence[idx])
		debate_msg = "Evidence collected: " + evidence[idx]["title"]
		debate_msg_timer = 2.0

func _fire_objection() -> void:
	if selected_evidence < 0 or selected_evidence >= collected.size():
		debate_msg = "Select evidence first (keys 1-5)."
		debate_msg_timer = 1.5
		return
	if stmt_index >= statements[debate_round].size():
		return
	var stmt = statements[debate_round][stmt_index]
	var ev = collected[selected_evidence]
	if ev["id"] == stmt["evidence"]:
		hits += 1
		break_flash = 1.2
		break_text = "OBJECTION! " + ev["title"] + " contradicts the claim!"
		stmt_index += 1
		stmt_timer = 0.0
		if stmt_index >= statements[debate_round].size():
			round_complete = true
			debate_msg = "Round complete. Press SPACE to continue."
			debate_msg_timer = 999.0
	else:
		misses += 1
		reputation -= 15
		objection_flash = 0.8
		debate_msg = "Wrong evidence! Reputation -15."
		debate_msg_timer = 1.5
		if reputation <= 0:
			phase = Phase.RESULT
			verdict_win = false
			_build_verdict_buttons()

func _evidence_rect(i: int) -> Rect2:
	return Rect2(40 + i * 240, 560, 220, 130)

func _draw() -> void:
	if phase == Phase.TITLE:
		_draw_title()
	elif phase == Phase.INVESTIGATE:
		_draw_investigate()
	elif phase == Phase.DEBATE:
		_draw_debate()
	elif phase == Phase.RESULT:
		_draw_result()

func _draw_title() -> void:
	RenderKit.draw_title_backdrop(self, t)
	draw_texture_rect(HALL, Rect2(0, 0, 1280, 720), false, Color(1, 1, 1, 0.35))
	draw_texture_rect(PODIUM, Rect2(430, 180, 420, 360), false)
	var f = font
	draw_string(f, Vector2(0, 120), "DEBATE CLUB", HORIZONTAL_ALIGNMENT_CENTER, 1280, 72, Color(0.95, 0.85, 0.55))
	draw_string(f, Vector2(0, 180), "The Gilded Quill", HORIZONTAL_ALIGNMENT_CENTER, 1280, 36, Color(0.85, 0.75, 0.55))
	RenderKit.draw_button(self, btn_start, true)
	draw_string(f, Vector2(btn_start.position.x, btn_start.position.y + 46), "BEGIN INVESTIGATION", HORIZONTAL_ALIGNMENT_CENTER, btn_start.size.x, 26, Color(0.1, 0.05, 0.02))
	draw_string(f, Vector2(0, 600), "Press ENTER or click to start", HORIZONTAL_ALIGNMENT_CENTER, 1280, 24, Color(0.9, 0.85, 0.7))
	draw_string(f, Vector2(0, 660), "Collect evidence. Catch the lies. Expose the culprit.", HORIZONTAL_ALIGNMENT_CENTER, 1280, 22, Color(0.75, 0.7, 0.6))

func _draw_investigate() -> void:
	RenderKit.draw_courtroom(self, t)
	draw_texture_rect(HALL, Rect2(0, 0, 1280, 720), false, Color(1, 1, 1, 0.25))
	RenderKit.draw_top_bar(self, "INVESTIGATION - " + locations[current_loc]["name"])
	var f = font
	draw_string(f, Vector2(40, 120), locations[current_loc]["desc"], HORIZONTAL_ALIGNMENT_LEFT, 800, 26, Color(0.9, 0.85, 0.7))
	# Hotspots
	hotspots.clear()
	for i in range(evidence.size()):
		var r = Rect2(80 + (i % 3) * 380, 200 + (i / 3) * 200, 340, 160)
		hotspots.append(r)
		var got = collected.has(evidence[i])
		RenderKit.draw_card(self, r, got)
		draw_texture_rect(EVIDENCE, Rect2(r.position.x + 10, r.position.y + 10, 80, 60), false, Color(1, 1, 1, 0.9 if got else 0.4))
		draw_string(f, Vector2(r.position.x + 100, r.position.y + 40), evidence[i]["title"], HORIZONTAL_ALIGNMENT_LEFT, 230, 24, Color(0.15, 0.08, 0.04) if got else Color(0.5, 0.4, 0.3))
		draw_string(f, Vector2(r.position.x + 100, r.position.y + 75), evidence[i]["tag"], HORIZONTAL_ALIGNMENT_LEFT, 230, 20, Color(0.6, 0.2, 0.2))
		if got:
			draw_string(f, Vector2(r.position.x + 100, r.position.y + 110), "COLLECTED", HORIZONTAL_ALIGNMENT_LEFT, 230, 20, Color(0.2, 0.5, 0.2))
		else:
			draw_string(f, Vector2(r.position.x + 100, r.position.y + 110), "Click to collect", HORIZONTAL_ALIGNMENT_LEFT, 230, 20, Color(0.4, 0.3, 0.2))
	RenderKit.draw_button(self, btn_continue, collected.size() > 0)
	draw_string(f, Vector2(btn_continue.position.x, btn_continue.position.y + 40), "ENTER DEBATE", HORIZONTAL_ALIGNMENT_CENTER, btn_continue.size.x, 26, Color(0.1, 0.05, 0.02))
	draw_string(f, Vector2(40, 700), "Evidence: %d / %d" % [collected.size(), evidence.size()], HORIZONTAL_ALIGNMENT_LEFT, 400, 24, Color(0.9, 0.85, 0.7))

func _draw_debate() -> void:
	RenderKit.draw_courtroom(self, t)
	RenderKit.draw_top_bar(self, "DEBATE - Round %d" % (debate_round + 1))
	var f = font
	# Suspect
	var who = "witness"
	if debate_round < statements.size() and stmt_index < statements[debate_round].size():
		who = statements[debate_round][stmt_index]["who"]
	RenderKit.draw_character(self, who, Rect2(60, 120, 300, 380))
	# Statement panel
	var panel = Rect2(400, 120, 820, 200)
	RenderKit.draw_panel(self, panel)
	if debate_round < statements.size() and stmt_index < statements[debate_round].size():
		var stmt = statements[debate_round][stmt_index]
		var progress = clamp(stmt_timer / stmt_window, 0.0, 1.0)
		var bar = Rect2(panel.position.x + 20, panel.position.y + panel.size.y - 30, (panel.size.x - 40) * (1.0 - progress), 16)
		draw_rect(bar, Color(0.7, 0.2, 0.2))
		draw_multiline_string(f, Vector2(panel.position.x + 30, panel.position.y + 60), stmt["text"], HORIZONTAL_ALIGNMENT_LEFT, panel.size.x - 60, 30, 3, Color(0.15, 0.08, 0.04))
	# Reputation
	RenderKit.draw_meter(self, Rect2(400, 340, 400, 30), reputation / 100.0, reputation < 40)
	draw_string(f, Vector2(820, 365), "REPUTATION %d" % reputation, HORIZONTAL_ALIGNMENT_LEFT, 300, 24, Color(0.9, 0.85, 0.7))
	# Evidence cards
	for i in range(collected.size()):
		var r = _evidence_rect(i)
		RenderKit.draw_card(self, r, selected_evidence == i)
		draw_texture_rect(EVIDENCE, Rect2(r.position.x + 8, r.position.y + 8, 60, 44), false)
		draw_string(f, Vector2(r.position.x + 76, r.position.y + 30), collected[i]["title"], HORIZONTAL_ALIGNMENT_LEFT, 140, 20, Color(0.15, 0.08, 0.04))
		draw_string(f, Vector2(r.position.x + 76, r.position.y + 58), collected[i]["tag"], HORIZONTAL_ALIGNMENT_LEFT, 140, 18, Color(0.6, 0.2, 0.2))
		draw_string(f, Vector2(r.position.x + 8, r.position.y + 100), "[%d]" % (i + 1), HORIZONTAL_ALIGNMENT_LEFT, 60, 22, Color(0.4, 0.3, 0.2))
	# Object button
	RenderKit.draw_button(self, btn_object, selected_evidence >= 0)
	var obj_label = "CONTINUE" if round_complete else "OBJECT!"
	draw_string(f, Vector2(btn_object.position.x, btn_object.position.y + 46), obj_label, HORIZONTAL_ALIGNMENT_CENTER, btn_object.size.x, 30, Color(0.1, 0.05, 0.02))
	# Messages
	if debate_msg_timer > 0.0:
		draw_string(f, Vector2(0, 540), debate_msg, HORIZONTAL_ALIGNMENT_CENTER, 1280, 26, Color(0.95, 0.85, 0.55))
	# Break flash
	if break_flash > 0.0:
		RenderKit.draw_objection(self, break_flash)
		draw_string(f, Vector2(0, 400), break_text, HORIZONTAL_ALIGNMENT_CENTER, 1280, 28, Color(1, 0.9, 0.5))
	if objection_flash > 0.0:
		draw_rect(Rect2(0, 0, 1280, 720), Color(0.8, 0.1, 0.1, objection_flash * 0.3))

func _draw_result() -> void:
	RenderKit.draw_result_backdrop(self, t)
	RenderKit.draw_verdict(self, verdict_win)
	var f = font
	var title = "CASE CLOSED" if verdict_win else "CASE DISMISSED"
	draw_string(f, Vector2(0, 120), title, HORIZONTAL_ALIGNMENT_CENTER, 1280, 64, Color(0.95, 0.85, 0.55))
	draw_string(f, Vector2(0, 200), "Reputation: %d" % reputation, HORIZONTAL_ALIGNMENT_CENTER, 1280, 32, Color(0.9, 0.85, 0.7))
	draw_string(f, Vector2(0, 250), "Correct objections: %d" % hits, HORIZONTAL_ALIGNMENT_CENTER, 1280, 28, Color(0.9, 0.85, 0.7))
	draw_string(f, Vector2(0, 295), "Wrong objections: %d" % misses, HORIZONTAL_ALIGNMENT_CENTER, 1280, 28, Color(0.9, 0.85, 0.7))
	var acc = 0.0
	if hits + misses > 0:
		acc = float(hits) / float(hits + misses) * 100.0
	draw_string(f, Vector2(0, 340), "Accuracy: %.0f%%" % acc, HORIZONTAL_ALIGNMENT_CENTER, 1280, 28, Color(0.9, 0.85, 0.7))
	draw_string(f, Vector2(0, 420), "Who was the culprit?", HORIZONTAL_ALIGNMENT_CENTER, 1280, 30, Color(0.95, 0.85, 0.55))
	for b in btn_verdict:
		RenderKit.draw_button(self, b["rect"], culprit_choice == b["idx"])
		draw_string(f, Vector2(b["rect"].position.x, b["rect"].position.y + 50), b["label"], HORIZONTAL_ALIGNMENT_CENTER, b["rect"].size.x, 26, Color(0.1, 0.05, 0.02))
	if culprit_choice >= 0:
		var msg = "Correct! The Captain was the culprit." if culprit_choice == 0 else "Wrong suspect."
		draw_string(f, Vector2(0, 620), msg, HORIZONTAL_ALIGNMENT_CENTER, 1280, 28, Color(0.95, 0.85, 0.55))
	draw_string(f, Vector2(0, 690), "Press ENTER to return to title", HORIZONTAL_ALIGNMENT_CENTER, 1280, 24, Color(0.75, 0.7, 0.6))