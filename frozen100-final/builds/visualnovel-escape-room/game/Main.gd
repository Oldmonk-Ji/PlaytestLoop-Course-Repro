extends Node2D

const FONT_SIZE = 24
const TITLE_FONT = 64
const HUD_FONT = 22

const ROOM_STUDY = preload("res://assets/authored/room_study.svg")
const NOTE_PARCHMENT = preload("res://assets/authored/note_parchment.svg")
const KEY_BRASS = preload("res://assets/authored/key_brass.svg")
const DOOR_EXIT = preload("res://assets/authored/door_exit.svg")
const PORTRAIT_WATCHER = preload("res://assets/authored/portrait_watcher.svg")

var font: Font
var state: String = "title"
var room_index: int = 0
var puzzles_solved: int = 0
var escape_time: float = 0.0
var elapsed: float = 0.0
var ending: String = ""
var message: String = ""
var message_timer: float = 0.0
var inventory: Array = []
var selected_item: String = ""
var hotspots: Array = []
var dialogue_active: bool = false
var dialogue_text: String = ""
var dialogue_choices: Array = []
var dialogue_callback: String = ""
var code_input: String = ""
var code_active: bool = false
var code_target: String = ""
var code_callback: String = ""
var hover_hotspot: int = -1
var branch_choice: String = ""
var rooms_completed: int = 0
var total_rooms: int = 3
var flash_timer: float = 0.0
var flash_color: Color = Color.WHITE
var puzzle_state: Dictionary = {}

func _ready() -> void:
	font = ThemeDB.fallback_font
	var args = OS.get_cmdline_user_args()
	for i in range(args.size()):
		if args[i] == "--scenario" and i + 1 < args.size():
			_setup_scenario(args[i + 1])
			return
	_setup_title()

func _setup_scenario(id: String) -> void:
	if id == "room1":
		_start_room(0)
	elif id == "room2":
		_start_room(1)
	elif id == "room3":
		_start_room(2)
	elif id == "ending":
		_start_room(2)
		puzzles_solved = 6
		rooms_completed = 3
		escape_time = 245.0
		ending = "true"
		state = "result"
	elif id == "title_flow":
		_setup_title()
	else:
		_setup_title()

func _setup_title() -> void:
	state = "title"
	room_index = 0
	puzzles_solved = 0
	rooms_completed = 0
	escape_time = 0.0
	elapsed = 0.0
	inventory.clear()
	selected_item = ""
	message = ""
	message_timer = 0.0
	dialogue_active = false
	code_active = false
	branch_choice = ""

func _start_room(idx: int) -> void:
	room_index = idx
	state = "play"
	elapsed = 0.0
	inventory.clear()
	selected_item = ""
	message = ""
	message_timer = 0.0
	dialogue_active = false
	code_active = false
	puzzle_state.clear()
	_build_hotspots()

func _build_hotspots() -> void:
	hotspots.clear()
	if room_index == 0:
		hotspots.append({"id": "painting", "rect": Rect2(120, 120, 300, 220), "label": "Painting", "examined": false})
		hotspots.append({"id": "drawer", "rect": Rect2(500, 380, 280, 140), "label": "Drawer", "examined": false})
		hotspots.append({"id": "clock", "rect": Rect2(560, 60, 160, 90), "label": "Clock", "examined": false})
		hotspots.append({"id": "cabinet", "rect": Rect2(60, 400, 120, 180), "label": "Cabinet", "examined": false})
		hotspots.append({"id": "door", "rect": Rect2(1100, 400, 120, 180), "label": "Door", "examined": false})
	elif room_index == 1:
		hotspots.append({"id": "painting2", "rect": Rect2(860, 120, 300, 220), "label": "Portrait", "examined": false})
		hotspots.append({"id": "desk", "rect": Rect2(500, 380, 280, 140), "label": "Desk", "examined": false})
		hotspots.append({"id": "safe", "rect": Rect2(60, 400, 120, 180), "label": "Safe", "examined": false})
		hotspots.append({"id": "bookshelf", "rect": Rect2(1100, 400, 120, 180), "label": "Bookshelf", "examined": false})
		hotspots.append({"id": "door2", "rect": Rect2(560, 60, 160, 90), "label": "Door", "examined": false})
	else:
		hotspots.append({"id": "mirror", "rect": Rect2(120, 120, 300, 220), "label": "Mirror", "examined": false})
		hotspots.append({"id": "altar", "rect": Rect2(500, 380, 280, 140), "label": "Altar", "examined": false})
		hotspots.append({"id": "candles", "rect": Rect2(860, 120, 300, 220), "label": "Candles", "examined": false})
		hotspots.append({"id": "chest", "rect": Rect2(60, 400, 120, 180), "label": "Chest", "examined": false})
		hotspots.append({"id": "final_door", "rect": Rect2(1100, 400, 120, 180), "label": "Exit", "examined": false})

func _process(delta: float) -> void:
	elapsed += delta
	if state == "play":
		escape_time += delta
	if message_timer > 0.0:
		message_timer -= delta
		if message_timer <= 0.0:
			message = ""
	if flash_timer > 0.0:
		flash_timer -= delta
	queue_redraw()

func _input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and not event.echo:
		_handle_key(event.keycode)
	elif event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
		_handle_click(event.position)
	elif event is InputEventMouseMotion:
		_handle_hover(event.position)

func _handle_key(keycode: int) -> void:
	if state == "title":
		if keycode == KEY_ENTER or keycode == KEY_SPACE:
			_start_room(0)
		return
	if state == "result":
		if keycode == KEY_ENTER or keycode == KEY_SPACE:
			_setup_title()
		return
	if code_active:
		if keycode >= KEY_0 and keycode <= KEY_9:
			if code_input.length() < 4:
				code_input += str(keycode - KEY_0)
		elif keycode == KEY_BACKSPACE:
			if code_input.length() > 0:
				code_input = code_input.substr(0, code_input.length() - 1)
		elif keycode == KEY_ENTER:
			_submit_code()
		elif keycode == KEY_ESCAPE:
			code_active = false
			code_input = ""
		return
	if dialogue_active:
		if keycode >= KEY_1 and keycode <= KEY_9:
			var idx = keycode - KEY_1
			if idx < dialogue_choices.size():
				_pick_dialogue(idx)
		return
	if keycode == KEY_ESCAPE:
		selected_item = ""
		return
	if keycode == KEY_TAB:
		_cycle_inventory()
		return

func _handle_hover(pos: Vector2) -> void:
	hover_hotspot = -1
	if state != "play" or dialogue_active or code_active:
		return
	for i in range(hotspots.size()):
		if hotspots[i]["rect"].has_point(pos):
			hover_hotspot = i
			return

func _handle_click(pos: Vector2) -> void:
	if state == "title":
		if Rect2(440, 480, 400, 80).has_point(pos):
			_start_room(0)
		return
	if state == "result":
		if Rect2(440, 560, 400, 80).has_point(pos):
			_setup_title()
		return
	if dialogue_active:
		for i in range(dialogue_choices.size()):
			var r = Rect2(200, 480 + i * 70, 880, 60)
			if r.has_point(pos):
				_pick_dialogue(i)
				return
		return
	if code_active:
		for i in range(10):
			var col = i % 5
			var row = i / 5
			var r = Rect2(440 + col * 80, 380 + row * 80, 70, 70)
			if r.has_point(pos):
				if code_input.length() < 4:
					code_input += str(i)
				return
		if Rect2(440, 560, 180, 60).has_point(pos):
			_submit_code()
			return
		if Rect2(660, 560, 180, 60).has_point(pos):
			code_active = false
			code_input = ""
			return
		return
	# inventory clicks
	for i in range(inventory.size()):
		var r = Rect2(20 + i * 90, 640, 80, 70)
		if r.has_point(pos):
			if selected_item == inventory[i]:
				selected_item = ""
			else:
				selected_item = inventory[i]
			return
	for i in range(hotspots.size()):
		if hotspots[i]["rect"].has_point(pos):
			_examine_hotspot(i)
			return

func _cycle_inventory() -> void:
	if inventory.is_empty():
		return
	var idx = inventory.find(selected_item)
	idx = (idx + 1) % inventory.size()
	selected_item = inventory[idx]

func _examine_hotspot(idx: int) -> void:
	var h = hotspots[idx]
	var id = h["id"]
	if selected_item != "":
		_use_item_on(id)
		return
	if room_index == 0:
		_room1_examine(id)
	elif room_index == 1:
		_room2_examine(id)
	else:
		_room3_examine(id)

func _room1_examine(id: String) -> void:
	if id == "painting":
		_show_message("A painting of a hollow-eyed figure. The frame is loose...")
		if not puzzle_state.has("painting_done"):
			puzzle_state["painting_done"] = true
			_add_item("brass_key")
			_show_message("You found a BRASS KEY behind the painting!")
	elif id == "drawer":
		if puzzle_state.has("drawer_open"):
			_show_message("The drawer is empty now.")
		else:
			_show_message("The drawer is locked. A 4-digit code is needed.")
			_open_code("0417", "drawer_open")
	elif id == "clock":
		_show_message("The clock is stopped at 4:17. Curious.")
	elif id == "cabinet":
		if puzzle_state.has("cabinet_open"):
			_show_message("Nothing left in the cabinet.")
		else:
			_show_message("The cabinet is stuck. You need something to pry it.")
	elif id == "door":
		if puzzles_solved >= 2:
			_show_message("The door opens. You step into the next room...")
			rooms_completed += 1
			_start_room(1)
		else:
			_show_message("The door is sealed. Solve the room's puzzles first.")

func _room2_examine(id: String) -> void:
	if id == "painting2":
		_show_message("A portrait of a woman. Her eyes seem to follow you.")
		if not puzzle_state.has("portrait_done"):
			puzzle_state["portrait_done"] = true
			_show_message("A note falls from behind the portrait: 'The code is the hour of the hollow.'")
			_add_item("cipher_note")
	elif id == "desk":
		if puzzle_state.has("desk_done"):
			_show_message("The desk is empty.")
		else:
			_show_message("A locked journal. It needs a cipher to decode.")
			if "cipher_note" in inventory:
				puzzle_state["desk_done"] = true
				puzzles_solved += 1
				_add_item("silver_key")
				_show_message("You decode the journal and find a SILVER KEY!")
			else:
				_show_message("You need a cipher to read this.")
	elif id == "safe":
		if puzzle_state.has("safe_open"):
			_show_message("The safe is empty.")
		else:
			_show_message("A heavy safe. It needs a key.")
			if "silver_key" in inventory:
				puzzle_state["safe_open"] = true
				puzzles_solved += 1
				_add_item("iron_key")
				_show_message("The safe opens! You found an IRON KEY.")
	elif id == "bookshelf":
		_show_message("Rows of dusty books. One is titled 'The Hollow Hour'.")
		if not puzzle_state.has("book_done"):
			puzzle_state["book_done"] = true
			_show_message("Inside: 'The watcher sees all. Trust the mirror.'")
	elif id == "door2":
		if puzzles_solved >= 4:
			_show_message("The door opens. The final room awaits...")
			rooms_completed += 1
			_start_room(2)
		else:
			_show_message("The door is sealed. More puzzles remain.")

func _room3_examine(id: String) -> void:
	if id == "mirror":
		_show_message("Your reflection is wrong. It moves when you don't.")
		if not puzzle_state.has("mirror_done"):
			puzzle_state["mirror_done"] = true
			_show_dialogue("The reflection speaks: 'You chose to forget. Will you remember now?'", ["Remember the truth", "Stay in the hollow"], "mirror_choice")
	elif id == "altar":
		if puzzle_state.has("altar_done"):
			_show_message("The altar is silent.")
		else:
			_show_message("An altar with a slot for a key.")
			if "iron_key" in inventory:
				puzzle_state["altar_done"] = true
				puzzles_solved += 1
				_show_message("The altar opens. A final riddle appears: 'What is the hour of the hollow?'")
				_open_code("0417", "altar_code")
	elif id == "candles":
		_show_message("Three candles burn. Their flames point toward the mirror.")
	elif id == "chest":
		if puzzle_state.has("chest_done"):
			_show_message("The chest is empty.")
		else:
			puzzle_state["chest_done"] = true
			_show_message("You found a torn page: 'The true ending requires remembering.'")
	elif id == "final_door":
		if puzzles_solved >= 6 and branch_choice == "remember":
			_show_message("The door opens. You remember everything.")
			ending = "true"
			state = "result"
		elif puzzles_solved >= 6:
			_show_message("The door opens, but something is missing...")
			ending = "hollow"
			state = "result"
		else:
			_show_message("The exit is sealed. Solve all puzzles and face the truth.")

func _use_item_on(id: String) -> void:
	if selected_item == "brass_key" and id == "cabinet":
		puzzle_state["cabinet_open"] = true
		puzzles_solved += 1
		_remove_item("brass_key")
		_add_item("cipher_note")
		_show_message("You pry the cabinet open and find a CIPHER NOTE!")
	elif selected_item == "brass_key" and id == "drawer":
		_show_message("The key doesn't fit the drawer's code lock.")
	elif selected_item == "cipher_note" and id == "desk":
		_show_message("You already used the cipher.")
	else:
		_show_message("That doesn't work here.")
	selected_item = ""

func _add_item(item: String) -> void:
	if not item in inventory:
		inventory.append(item)
		flash_timer = 0.4
		flash_color = Color(0.9, 0.8, 0.4)

func _remove_item(item: String) -> void:
	inventory.erase(item)
	if selected_item == item:
		selected_item = ""

func _show_message(text: String) -> void:
	message = text
	message_timer = 3.5

func _show_dialogue(text: String, choices: Array, callback: String) -> void:
	dialogue_active = true
	dialogue_text = text
	dialogue_choices = choices
	dialogue_callback = callback

func _pick_dialogue(idx: int) -> void:
	dialogue_active = false
	if dialogue_callback == "mirror_choice":
		if idx == 0:
			branch_choice = "remember"
			_show_message("You choose to remember. The truth floods back.")
		else:
			branch_choice = "hollow"
			_show_message("You choose to stay. The hollow embraces you.")
	dialogue_choices = []
	dialogue_callback = ""

func _open_code(target: String, callback: String) -> void:
	code_active = true
	code_input = ""
	code_target = target
	code_callback = callback

func _submit_code() -> void:
	if code_input == code_target:
		code_active = false
		if code_callback == "drawer_open":
			puzzle_state["drawer_open"] = true
			puzzles_solved += 1
			_add_item("cipher_note")
			_show_message("The drawer opens! You found a CIPHER NOTE.")
		elif code_callback == "altar_code":
			puzzle_state["altar_code_done"] = true
			puzzles_solved += 1
			_show_message("The altar accepts the answer. The way is clear.")
		code_input = ""
	else:
		code_input = ""
		_show_message("Wrong code. Try again.")

func _draw() -> void:
	if state == "title":
		_draw_title()
	elif state == "play":
		_draw_play()
	elif state == "result":
		_draw_result()

func _draw_title() -> void:
	draw_rect(Rect2(0, 0, 1280, 720), Color(0.08, 0.06, 0.12))
	draw_texture_rect(ROOM_STUDY, Rect2(0, 0, 1280, 720), false, Color(0.5, 0.5, 0.6, 0.6))
	draw_rect(Rect2(0, 0, 1280, 720), Color(0.05, 0.03, 0.08, 0.55))
	draw_rect(Rect2(340, 120, 600, 120), Color(0.1, 0.08, 0.14, 0.9))
	draw_rect(Rect2(340, 120, 600, 120), Color(0.8, 0.65, 0.35), false, 4.0)
	draw_string(font, Vector2(640, 180), "ESCAPE ROOM", HORIZONTAL_ALIGNMENT_CENTER, 600, TITLE_FONT, Color(0.9, 0.8, 0.5))
	draw_string(font, Vector2(640, 220), "The Hollow Hour", HORIZONTAL_ALIGNMENT_CENTER, 600, 32, Color(0.7, 0.6, 0.5))
	draw_texture_rect(PORTRAIT_WATCHER, Rect2(540, 260, 200, 240), false)
	draw_rect(Rect2(440, 480, 400, 80), Color(0.2, 0.15, 0.1, 0.95))
	draw_rect(Rect2(440, 480, 400, 80), Color(0.9, 0.75, 0.4), false, 4.0)
	draw_string(font, Vector2(640, 530), "BEGIN ESCAPE", HORIZONTAL_ALIGNMENT_CENTER, 400, 32, Color(0.95, 0.85, 0.6))
	draw_string(font, Vector2(640, 620), "Click or press ENTER to start", HORIZONTAL_ALIGNMENT_CENTER, 400, HUD_FONT, Color(0.6, 0.55, 0.5))

func _draw_play() -> void:
	draw_rect(Rect2(0, 0, 1280, 720), Color(0.06, 0.04, 0.09))
	draw_texture_rect(ROOM_STUDY, Rect2(0, 0, 1280, 720), false, Color(0.7, 0.7, 0.8, 0.85))
	# room tint
	var tint = Color(0.1, 0.05, 0.15, 0.3)
	if room_index == 1:
		tint = Color(0.05, 0.1, 0.15, 0.3)
	elif room_index == 2:
		tint = Color(0.15, 0.05, 0.05, 0.3)
	draw_rect(Rect2(0, 0, 1280, 720), tint)
	# hotspots
	for i in range(hotspots.size()):
		var h = hotspots[i]
		var r = h["rect"]
		var col = Color(0.9, 0.8, 0.4, 0.15)
		if i == hover_hotspot:
			col = Color(0.9, 0.8, 0.4, 0.35)
		draw_rect(r, col)
		if i == hover_hotspot:
			draw_rect(r, Color(0.95, 0.85, 0.5), false, 3.0)
			draw_string(font, Vector2(r.position.x + 8, r.position.y - 8), h["label"], HORIZONTAL_ALIGNMENT_LEFT, -1, HUD_FONT, Color(0.95, 0.85, 0.5))
	# HUD top bar
	draw_rect(Rect2(0, 0, 1280, 50), Color(0.08, 0.06, 0.1, 0.95))
	draw_rect(Rect2(0, 48, 1280, 3), Color(0.8, 0.65, 0.35))
	var room_names = ["The Study", "The Gallery", "The Sanctum"]
	draw_string(font, Vector2(20, 34), "Room %d: %s" % [room_index + 1, room_names[room_index]], HORIZONTAL_ALIGNMENT_LEFT, -1, HUD_FONT, Color(0.9, 0.8, 0.5))
	draw_string(font, Vector2(700, 34), "Puzzles: %d/6" % puzzles_solved, HORIZONTAL_ALIGNMENT_LEFT, -1, HUD_FONT, Color(0.8, 0.75, 0.6))
	draw_string(font, Vector2(1000, 34), "Time: %d:%02d" % [int(escape_time) / 60, int(escape_time) % 60], HORIZONTAL_ALIGNMENT_LEFT, -1, HUD_FONT, Color(0.8, 0.75, 0.6))
	# inventory bar
	draw_rect(Rect2(0, 630, 1280, 90), Color(0.08, 0.06, 0.1, 0.95))
	draw_rect(Rect2(0, 630, 1280, 3), Color(0.8, 0.65, 0.35))
	draw_string(font, Vector2(20, 660), "Inventory:", HORIZONTAL_ALIGNMENT_LEFT, -1, 18, Color(0.6, 0.55, 0.5))
	for i in range(inventory.size()):
		var r = Rect2(20 + i * 90, 640, 80, 70)
		var sel = inventory[i] == selected_item
		draw_rect(r, Color(0.15, 0.12, 0.18) if not sel else Color(0.3, 0.25, 0.15))
		draw_rect(r, Color(0.9, 0.75, 0.4) if sel else Color(0.4, 0.35, 0.3), false, 3.0)
		var item = inventory[i]
		if item == "brass_key" or item == "silver_key" or item == "iron_key":
			draw_texture_rect(KEY_BRASS, Rect2(r.position.x + 10, r.position.y + 5, 60, 60), false)
		elif item == "cipher_note":
			draw_texture_rect(NOTE_PARCHMENT, Rect2(r.position.x + 10, r.position.y + 5, 60, 60), false)
		else:
			draw_string(font, Vector2(r.position.x + 40, r.position.y + 45), item.substr(0, 3).to_upper(), HORIZONTAL_ALIGNMENT_CENTER, 0, 16, Color(0.9, 0.8, 0.5))
	# message
	if message != "":
		draw_rect(Rect2(140, 560, 1000, 60), Color(0.1, 0.08, 0.12, 0.95))
		draw_rect(Rect2(140, 560, 1000, 60), Color(0.8, 0.65, 0.35), false, 3.0)
		draw_string(font, Vector2(640, 598), message, HORIZONTAL_ALIGNMENT_CENTER, 1000, HUD_FONT, Color(0.95, 0.88, 0.7))
	# dialogue
	if dialogue_active:
		draw_rect(Rect2(0, 0, 1280, 720), Color(0, 0, 0, 0.6))
		draw_rect(Rect2(160, 380, 960, 300), Color(0.1, 0.08, 0.12, 0.98))
		draw_rect(Rect2(160, 380, 960, 300), Color(0.8, 0.65, 0.35), false, 4.0)
		draw_texture_rect(PORTRAIT_WATCHER, Rect2(180, 400, 120, 144), false)
		draw_multiline_string(font, Vector2(320, 430), dialogue_text, HORIZONTAL_ALIGNMENT_LEFT, 780, HUD_FONT, 3, Color(0.9, 0.85, 0.7))
		for i in range(dialogue_choices.size()):
			var r = Rect2(200, 480 + i * 70, 880, 60)
			draw_rect(r, Color(0.2, 0.15, 0.1))
			draw_rect(r, Color(0.9, 0.75, 0.4), false, 3.0)
			draw_string(font, Vector2(220, 518 + i * 70), "%d. %s" % [i + 1, dialogue_choices[i]], HORIZONTAL_ALIGNMENT_LEFT, -1, HUD_FONT, Color(0.95, 0.85, 0.6))
	# code input
	if code_active:
		draw_rect(Rect2(0, 0, 1280, 720), Color(0, 0, 0, 0.7))
		draw_rect(Rect2(380, 200, 520, 460), Color(0.1, 0.08, 0.12, 0.98))
		draw_rect(Rect2(380, 200, 520, 460), Color(0.8, 0.65, 0.35), false, 4.0)
		draw_string(font, Vector2(640, 250), "ENTER CODE", HORIZONTAL_ALIGNMENT_CENTER, 520, 32, Color(0.9, 0.8, 0.5))
		draw_rect(Rect2(490, 280, 300, 70), Color(0.05, 0.04, 0.08))
		draw_rect(Rect2(490, 280, 300, 70), Color(0.9, 0.75, 0.4), false, 3.0)
		var display = code_input
		while display.length() < 4:
			display += "_"
		draw_string(font, Vector2(640, 328), display, HORIZONTAL_ALIGNMENT_CENTER, 300, 40, Color(0.95, 0.85, 0.6))
		for i in range(10):
			var col = i % 5
			var row = i / 5
			var r = Rect2(440 + col * 80, 380 + row * 80, 70, 70)
			draw_rect(r, Color(0.2, 0.15, 0.1))
			draw_rect(r, Color(0.9, 0.75, 0.4), false, 2.0)
			draw_string(font, Vector2(r.position.x + 35, r.position.y + 48), str(i), HORIZONTAL_ALIGNMENT_CENTER, 0, 32, Color(0.95, 0.85, 0.6))
		draw_rect(Rect2(440, 560, 180, 60), Color(0.2, 0.3, 0.15))
		draw_rect(Rect2(440, 560, 180, 60), Color(0.6, 0.9, 0.4), false, 3.0)
		draw_string(font, Vector2(530, 598), "SUBMIT", HORIZONTAL_ALIGNMENT_CENTER, 180, HUD_FONT, Color(0.8, 0.95, 0.6))
		draw_rect(Rect2(660, 560, 180, 60), Color(0.3, 0.15, 0.15))
		draw_rect(Rect2(660, 560, 180, 60), Color(0.9, 0.5, 0.4), false, 3.0)
		draw_string(font, Vector2(750, 598), "CANCEL", HORIZONTAL_ALIGNMENT_CENTER, 180, HUD_FONT, Color(0.95, 0.7, 0.6))
	# flash
	if flash_timer > 0.0:
		draw_rect(Rect2(0, 0, 1280, 720), Color(flash_color.r, flash_color.g, flash_color.b, flash_timer * 0.3))

func _draw_result() -> void:
	draw_rect(Rect2(0, 0, 1280, 720), Color(0.06, 0.04, 0.09))
	draw_texture_rect(ROOM_STUDY, Rect2(0, 0, 1280, 720), false, Color(0.3, 0.3, 0.4, 0.5))
	draw_rect(Rect2(0, 0, 1280, 720), Color(0.05, 0.03, 0.08, 0.7))
	draw_rect(Rect2(240, 80, 800, 560), Color(0.1, 0.08, 0.12, 0.97))
	draw_rect(Rect2(240, 80, 800, 560), Color(0.8, 0.65, 0.35), false, 5.0)
	var title = "ESCAPED"
	var subtitle = ""
	var col = Color(0.9, 0.8, 0.5)
	if ending == "true":
		title = "TRUE ENDING"
		subtitle = "You remembered everything. The hollow hour ends."
		col = Color(0.5, 0.9, 0.5)
	elif ending == "hollow":
		title = "HOLLOW ENDING"
		subtitle = "You escaped, but left the truth behind."
		col = Color(0.9, 0.6, 0.4)
	draw_string(font, Vector2(640, 160), title, HORIZONTAL_ALIGNMENT_CENTER, 800, 56, col)
	draw_string(font, Vector2(640, 210), subtitle, HORIZONTAL_ALIGNMENT_CENTER, 800, HUD_FONT, Color(0.8, 0.75, 0.65))
	draw_texture_rect(PORTRAIT_WATCHER, Rect2(540, 240, 200, 240), false)
	draw_string(font, Vector2(640, 520), "Escape Time: %d:%02d" % [int(escape_time) / 60, int(escape_time) % 60], HORIZONTAL_ALIGNMENT_CENTER, 800, 28, Color(0.9, 0.85, 0.7))
	draw_string(font, Vector2(640, 555), "Puzzles Solved: %d/6" % puzzles_solved, HORIZONTAL_ALIGNMENT_CENTER, 800, 28, Color(0.9, 0.85, 0.7))
	draw_string(font, Vector2(640, 590), "Rooms Completed: %d/3" % rooms_completed, HORIZONTAL_ALIGNMENT_CENTER, 800, 28, Color(0.9, 0.85, 0.7))
	if ending != "true":
		draw_string(font, Vector2(640, 625), "Hint: The mirror holds the truth. Remember.", HORIZONTAL_ALIGNMENT_CENTER, 800, HUD_FONT, Color(0.7, 0.6, 0.5))
	draw_rect(Rect2(440, 560, 400, 60), Color(0.2, 0.15, 0.1))
	draw_rect(Rect2(440, 560, 400, 60), Color(0.9, 0.75, 0.4), false, 3.0)
	draw_string(font, Vector2(640, 598), "PLAY AGAIN", HORIZONTAL_ALIGNMENT_CENTER, 400, HUD_FONT, Color(0.95, 0.85, 0.6))