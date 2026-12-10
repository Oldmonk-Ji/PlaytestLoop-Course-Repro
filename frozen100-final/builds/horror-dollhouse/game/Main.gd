extends Node2D

const DOLLHOUSE_TEX = preload("res://assets/authored/dollhouse.svg")
const REALHOUSE_TEX = preload("res://assets/authored/realhouse.svg")
const FIGURINE_TEX = preload("res://assets/authored/figurine.svg")
const KEY_TEX = preload("res://assets/authored/key.svg")
const PANEL_TEX = preload("res://assets/authored/panel.svg")

const VIEW_W = 1280.0
const VIEW_H = 720.0

# Palette
const C_BG = Color("#0a0810")
const C_PANEL = Color("#2a1815")
const C_GOLD = Color("#e8c070")
const C_GOLD_DIM = Color("#8a6a30")
const C_TEXT = Color("#e8d8c8")
const C_TEXT_DIM = Color("#8a7a70")
const C_RED = Color("#c04040")
const C_GREEN = Color("#60c080")
const C_BLUE = Color("#6090d0")
const C_PURPLE = Color("#a060c0")

# Game states
enum State { TITLE, PLAY, RESULT }
var state = State.TITLE
var t = 0.0
var font = null

# Player
var player_pos = Vector2(200, 400)
var player_vel = Vector2.ZERO
var player_scale = 1.0
var in_dollhouse = false

# World
var current_room = 0  # 0=hall, 1=study, 2=attic
var rooms = ["Hall", "Study", "Attic"]
var room_locked = [false, true, false]
var dollhouse_room = 0
var dollhouse_objects = []  # {type, pos, active, id}
var real_objects = []
var inventory = []
var flags = {}
var message = ""
var message_timer = 0.0
var anomaly_count = 0
var investigated = 0
var dollhouse_anomaly = false
var dollhouse_anomaly_timer = 0.0
var ending = ""

# UI
var buttons = []
var hover_btn = -1
var selected_obj = -1
var drag_obj = -1
var drag_start = Vector2.ZERO
var drag_offset = Vector2.ZERO

# Dollhouse view
var dollhouse_zoom = false
var dollhouse_rect = Rect2(340, 120, 600, 480)
var real_rect = Rect2(340, 120, 600, 480)

# Scenario
var scenario = ""

func _ready():
	font = ThemeDB.fallback_font
	var args = OS.get_cmdline_user_args()
	for i in range(args.size()):
		if args[i] == "--scenario" and i + 1 < args.size():
			scenario = args[i + 1]
	setup_scenario()
	queue_redraw()

func setup_scenario():
	if scenario == "":
		state = State.TITLE
		return
	state = State.PLAY
	if scenario == "hall":
		current_room = 0
		player_pos = Vector2(200, 400)
	elif scenario == "study":
		current_room = 1
		player_pos = Vector2(200, 400)
		room_locked[1] = false
		flags["study_open"] = true
	elif scenario == "attic":
		current_room = 2
		player_pos = Vector2(200, 400)
		flags["has_dollhouse"] = true
	elif scenario == "dollhouse":
		current_room = 2
		player_pos = Vector2(200, 400)
		flags["has_dollhouse"] = true
		dollhouse_zoom = true
	elif scenario == "near_victory":
		current_room = 0
		player_pos = Vector2(200, 400)
		flags["study_open"] = true
		flags["has_dollhouse"] = true
		flags["key_found"] = true
		flags["lamp_on"] = true
		flags["bookcase_moved"] = true
		room_locked[1] = false
		inventory.append("key")
		investigated = 2
		anomaly_count = 2
	elif scenario == "ending_good":
		state = State.RESULT
		ending = "good"
	elif scenario == "ending_bad":
		state = State.RESULT
		ending = "bad"
	init_objects()

func init_objects():
	dollhouse_objects = [
		{"type": "lamp", "pos": Vector2(0.25, 0.3), "active": false, "id": "lamp"},
		{"type": "bookcase", "pos": Vector2(0.7, 0.3), "active": false, "id": "bookcase"},
		{"type": "door", "pos": Vector2(0.5, 0.7), "active": false, "id": "door"},
		{"type": "figure", "pos": Vector2(0.15, 0.7), "active": false, "id": "figure"},
	]
	real_objects = [
		{"type": "lamp", "pos": Vector2(0.25, 0.3), "active": false, "id": "lamp"},
		{"type": "bookcase", "pos": Vector2(0.7, 0.3), "active": false, "id": "bookcase"},
		{"type": "door", "pos": Vector2(0.5, 0.7), "active": false, "id": "door"},
	]

func _process(delta):
	t += delta
	if message_timer > 0:
		message_timer -= delta
		if message_timer <= 0:
			message = ""
	if state == State.PLAY:
		update_play(delta)
	queue_redraw()

func update_play(delta):
	# Player movement
	var speed = 220.0
	var move = Vector2.ZERO
	if Input.is_key_pressed(KEY_A) or Input.is_key_pressed(KEY_LEFT):
		move.x -= 1
	if Input.is_key_pressed(KEY_D) or Input.is_key_pressed(KEY_RIGHT):
		move.x += 1
	if Input.is_key_pressed(KEY_W) or Input.is_key_pressed(KEY_UP):
		move.y -= 1
	if Input.is_key_pressed(KEY_S) or Input.is_key_pressed(KEY_DOWN):
		move.y += 1
	if move.length() > 0:
		move = move.normalized()
	player_pos += move * speed * delta
	player_pos.x = clamp(player_pos.x, 60, VIEW_W - 60)
	player_pos.y = clamp(player_pos.y, 200, 620)
	
	# Dollhouse anomaly
	if dollhouse_anomaly:
		dollhouse_anomaly_timer -= delta
		if dollhouse_anomaly_timer <= 0:
			dollhouse_anomaly = false
			# Move a dollhouse object
			for obj in dollhouse_objects:
				if obj.id == "figure":
					obj.pos = Vector2(randf_range(0.1, 0.9), randf_range(0.1, 0.9))
					break

func _input(event):
	if event is InputEventKey and event.pressed and not event.echo:
		handle_key(event.keycode)
	elif event is InputEventMouseButton:
		if event.pressed:
			handle_click(event.position, event.button_index)
		else:
			handle_release(event.position, event.button_index)
	elif event is InputEventMouseMotion:
		handle_motion(event.position)

func handle_key(keycode):
	if state == State.TITLE:
		if keycode == KEY_ENTER or keycode == KEY_SPACE:
			start_game()
	elif state == State.PLAY:
		if keycode == KEY_ESCAPE:
			if dollhouse_zoom:
				dollhouse_zoom = false
			else:
				state = State.TITLE
		elif keycode == KEY_E:
			interact()
		elif keycode == KEY_TAB:
			if current_room == 2 and flags.get("has_dollhouse", false):
				dollhouse_zoom = not dollhouse_zoom
		elif keycode == KEY_1:
			if current_room == 2 and flags.get("has_dollhouse", false):
				dollhouse_zoom = true
		elif keycode == KEY_2:
			if current_room == 2 and flags.get("has_dollhouse", false):
				dollhouse_zoom = false
	elif state == State.RESULT:
		if keycode == KEY_ENTER or keycode == KEY_SPACE:
			state = State.TITLE
			reset_game()

func start_game():
	state = State.PLAY
	current_room = 0
	player_pos = Vector2(200, 400)
	room_locked = [false, true, false]
	flags = {}
	inventory = []
	investigated = 0
	anomaly_count = 0
	ending = ""
	init_objects()
	show_message("The house is wrong. Find a way out.")

func reset_game():
	flags = {}
	inventory = []
	investigated = 0
	anomaly_count = 0
	ending = ""
	init_objects()

func show_message(msg):
	message = msg
	message_timer = 3.0

func interact():
	if dollhouse_zoom:
		# Interact with dollhouse objects
		var local = get_dollhouse_local(player_pos)
		for i in range(dollhouse_objects.size()):
			var obj = dollhouse_objects[i]
			var obj_pos = dollhouse_rect.position + obj.pos * dollhouse_rect.size
			if local.distance_to(obj_pos) < 50:
				toggle_dollhouse_object(i)
				return
		show_message("Nothing here.")
	else:
		# Interact with real objects
		for i in range(real_objects.size()):
			var obj = real_objects[i]
			var obj_pos = real_rect.position + obj.pos * real_rect.size
			if player_pos.distance_to(obj_pos) < 80:
				toggle_real_object(i)
				return
		# Check doors
		if current_room == 0 and player_pos.x > 500:
			if flags.get("study_open", false):
				current_room = 1
				player_pos = Vector2(200, 400)
				show_message("The study. A cold draft.")
			else:
				show_message("The study door is locked.")
		elif current_room == 1 and player_pos.x < 100:
			current_room = 0
			player_pos = Vector2(500, 400)
		elif current_room == 1 and player_pos.x > 500:
			if flags.get("attic_open", false):
				current_room = 2
				player_pos = Vector2(200, 400)
				show_message("The attic. A dollhouse sits in the corner.")
			else:
				show_message("The attic stairs are blocked.")
		elif current_room == 2 and player_pos.x < 100:
			current_room = 1
			player_pos = Vector2(500, 400)
		elif current_room == 0 and player_pos.x < 100:
			if flags.get("key_found", false):
				show_message("The front door is open. You escape...")
				ending = "good" if investigated >= 2 else "bad"
				state = State.RESULT
			else:
				show_message("The front door is locked. You need a key.")

func toggle_dollhouse_object(idx):
	var obj = dollhouse_objects[idx]
	obj.active = not obj.active
	if obj.id == "lamp":
		flags["lamp_on"] = obj.active
		real_objects[0].active = obj.active
		show_message("The tiny lamp flickers. Light spills into the real study.")
	elif obj.id == "bookcase":
		flags["bookcase_moved"] = obj.active
		real_objects[1].active = obj.active
		if obj.active:
			show_message("The bookcase slides aside. A passage opens in the real house.")
		else:
			show_message("The bookcase slides back.")
	elif obj.id == "door":
		flags["door_locked"] = obj.active
		show_message("The dollhouse door clicks. Something in the real house stops moving.")
	elif obj.id == "figure":
		obj.active = not obj.active
		if obj.active:
			show_message("The figurine turns its head. You feel watched.")
			investigated += 1
			anomaly_count += 1
		else:
			show_message("The figurine is still.")

func toggle_real_object(idx):
	var obj = real_objects[idx]
	if obj.id == "lamp":
		if flags.get("lamp_on", false):
			show_message("The lamp is already lit by the dollhouse.")
		else:
			show_message("The lamp is dark. The dollhouse controls it.")
	elif obj.id == "bookcase":
		if flags.get("bookcase_moved", false):
			show_message("The passage is open. A key glints inside.")
			if not flags.get("key_found", false):
				flags["key_found"] = true
				inventory.append("key")
				show_message("You found a key!")
		else:
			show_message("The bookcase is heavy. It won't budge.")
	elif obj.id == "door":
		if flags.get("door_locked", false):
			show_message("The door is locked from the other side.")
		else:
			show_message("The door is open. Something moved.")

func handle_click(pos, button):
	if state == State.TITLE:
		if Rect2(490, 480, 300, 70).has_point(pos):
			start_game()
	elif state == State.PLAY:
		if dollhouse_zoom:
			# Click dollhouse objects
			for i in range(dollhouse_objects.size()):
				var obj = dollhouse_objects[i]
				var obj_pos = dollhouse_rect.position + obj.pos * dollhouse_rect.size
				if pos.distance_to(obj_pos) < 50:
					toggle_dollhouse_object(i)
					return
		else:
			# Click real objects
			for i in range(real_objects.size()):
				var obj = real_objects[i]
				var obj_pos = real_rect.position + obj.pos * real_rect.size
				if pos.distance_to(obj_pos) < 60:
					toggle_real_object(i)
					return
	elif state == State.RESULT:
		if Rect2(490, 560, 300, 70).has_point(pos):
			state = State.TITLE
			reset_game()

func handle_release(pos, button):
	pass

func handle_motion(pos):
	pass

func get_dollhouse_local(pos):
	return pos

func _draw():
	if state == State.TITLE:
		draw_title()
	elif state == State.PLAY:
		draw_play()
	elif state == State.RESULT:
		draw_result()

func draw_title():
	# Background
	draw_rect(Rect2(0, 0, VIEW_W, VIEW_H), C_BG)
	# Split view
	draw_texture_rect(DOLLHOUSE_TEX, Rect2(40, 100, 560, 420), false)
	draw_texture_rect(REALHOUSE_TEX, Rect2(680, 100, 560, 420), false)
	# Divider
	draw_rect(Rect2(636, 80, 8, 460), C_GOLD_DIM)
	# Title
	var title = "The Hollow House"
	var tw = font.get_string_size(title, HORIZONTAL_ALIGNMENT_LEFT, -1, 64).x
	draw_string(font, Vector2((VIEW_W - tw) / 2, 70), title, HORIZONTAL_ALIGNMENT_LEFT, -1, 64, C_GOLD)
	# Subtitle
	var sub = "A dollhouse that remembers"
	var sw = font.get_string_size(sub, HORIZONTAL_ALIGNMENT_LEFT, -1, 28).x
	draw_string(font, Vector2((VIEW_W - sw) / 2, 110), sub, HORIZONTAL_ALIGNMENT_LEFT, -1, 28, C_TEXT_DIM)
	# Play button
	var btn = Rect2(490, 480, 300, 70)
	draw_texture_rect(PANEL_TEX, btn, false)
	draw_rect(btn, C_GOLD, false, 3)
	var pt = "Enter the House"
	var pw = font.get_string_size(pt, HORIZONTAL_ALIGNMENT_LEFT, -1, 32).x
	draw_string(font, Vector2(btn.position.x + (btn.size.x - pw) / 2, btn.position.y + 46), pt, HORIZONTAL_ALIGNMENT_LEFT, -1, 32, C_GOLD)
	# Instructions
	var inst = "WASD / Arrows to move  |  E to interact  |  TAB to toggle dollhouse"
	var iw = font.get_string_size(inst, HORIZONTAL_ALIGNMENT_LEFT, -1, 22).x
	draw_string(font, Vector2((VIEW_W - iw) / 2, 600), inst, HORIZONTAL_ALIGNMENT_LEFT, -1, 22, C_TEXT_DIM)
	# Figurine decoration
	draw_texture_rect(FIGURINE_TEX, Rect2(600, 560, 80, 130), false)

func draw_play():
	draw_rect(Rect2(0, 0, VIEW_W, VIEW_H), C_BG)
	
	if dollhouse_zoom:
		draw_dollhouse_view()
	else:
		draw_real_view()
	
	# HUD
	draw_hud()

func draw_real_view():
	# Room background
	draw_texture_rect(REALHOUSE_TEX, real_rect, false)
	
	# Room label
	var room_name = rooms[current_room]
	draw_string(font, Vector2(40, 60), room_name, HORIZONTAL_ALIGNMENT_LEFT, -1, 36, C_GOLD)
	
	# Real objects
	for obj in real_objects:
		var obj_pos = real_rect.position + obj.pos * real_rect.size
		if obj.id == "lamp":
			var col = C_GOLD if obj.active else C_TEXT_DIM
			draw_circle(obj_pos, 20, col)
			if obj.active:
				draw_circle(obj_pos, 50, Color(C_GOLD, 0.15))
		elif obj.id == "bookcase":
			var col = C_GOLD_DIM if obj.active else C_TEXT_DIM
			draw_rect(Rect2(obj_pos.x - 30, obj_pos.y - 40, 60, 80), col)
			if obj.active:
				draw_rect(Rect2(obj_pos.x - 20, obj_pos.y - 30, 40, 60), C_BG)
		elif obj.id == "door":
			var col = C_RED if obj.active else C_TEXT_DIM
			draw_rect(Rect2(obj_pos.x - 25, obj_pos.y - 50, 50, 100), col)
	
	# Player
	draw_circle(player_pos, 18, C_BLUE)
	draw_circle(player_pos + Vector2(0, -8), 12, C_TEXT)
	
	# Interaction hint
	if player_pos.distance_to(real_rect.position + real_objects[0].pos * real_rect.size) < 80:
		draw_string(font, Vector2(player_pos.x - 40, player_pos.y - 40), "[E]", HORIZONTAL_ALIGNMENT_LEFT, -1, 24, C_GOLD)
	
	# Door hints
	if current_room == 0 and player_pos.x > 450:
		draw_string(font, Vector2(500, 300), "Study Door", HORIZONTAL_ALIGNMENT_LEFT, -1, 24, C_GOLD_DIM)
	if current_room == 0 and player_pos.x < 150:
		draw_string(font, Vector2(60, 300), "Front Door", HORIZONTAL_ALIGNMENT_LEFT, -1, 24, C_GOLD_DIM)
	if current_room == 1 and player_pos.x > 450:
		draw_string(font, Vector2(500, 300), "Attic Stairs", HORIZONTAL_ALIGNMENT_LEFT, -1, 24, C_GOLD_DIM)

func draw_dollhouse_view():
	# Dollhouse background
	draw_texture_rect(DOLLHOUSE_TEX, dollhouse_rect, false)
	
	# Dollhouse objects
	for obj in dollhouse_objects:
		var obj_pos = dollhouse_rect.position + obj.pos * dollhouse_rect.size
		if obj.id == "lamp":
			var col = C_GOLD if obj.active else C_TEXT_DIM
			draw_circle(obj_pos, 15, col)
			if obj.active:
				draw_circle(obj_pos, 40, Color(C_GOLD, 0.2))
		elif obj.id == "bookcase":
			var col = C_GOLD_DIM if obj.active else C_TEXT_DIM
			draw_rect(Rect2(obj_pos.x - 20, obj_pos.y - 30, 40, 60), col)
		elif obj.id == "door":
			var col = C_RED if obj.active else C_TEXT_DIM
			draw_rect(Rect2(obj_pos.x - 18, obj_pos.y - 35, 36, 70), col)
		elif obj.id == "figure":
			draw_texture_rect(FIGURINE_TEX, Rect2(obj_pos.x - 20, obj_pos.y - 40, 40, 70), false)
	
	# Label
	draw_string(font, Vector2(40, 60), "Dollhouse", HORIZONTAL_ALIGNMENT_LEFT, -1, 36, C_PURPLE)
	draw_string(font, Vector2(40, 100), "Click objects to manipulate", HORIZONTAL_ALIGNMENT_LEFT, -1, 22, C_TEXT_DIM)
	
	# Anomaly indicator
	if dollhouse_anomaly:
		draw_string(font, Vector2(900, 60), "Something moved...", HORIZONTAL_ALIGNMENT_LEFT, -1, 28, C_RED)

func draw_hud():
	# Top bar
	draw_rect(Rect2(0, 0, VIEW_W, 50), Color(C_PANEL, 0.9))
	draw_rect(Rect2(0, 50, VIEW_W, 3), C_GOLD_DIM)
	
	# Room indicator
	draw_string(font, Vector2(20, 35), "Room: " + rooms[current_room], HORIZONTAL_ALIGNMENT_LEFT, -1, 24, C_TEXT)
	
	# Inventory
	var inv_text = "Items: "
	if inventory.size() == 0:
		inv_text += "none"
	else:
		for item in inventory:
			inv_text += item + " "
	draw_string(font, Vector2(400, 35), inv_text, HORIZONTAL_ALIGNMENT_LEFT, -1, 24, C_GOLD)
	
	# Anomaly counter
	draw_string(font, Vector2(900, 35), "Anomalies: " + str(anomaly_count), HORIZONTAL_ALIGNMENT_LEFT, -1, 24, C_PURPLE)
	
	# Message
	if message != "":
		var mw = font.get_string_size(message, HORIZONTAL_ALIGNMENT_LEFT, -1, 26).x
		draw_rect(Rect2((VIEW_W - mw) / 2 - 20, 620, mw + 40, 50), Color(C_PANEL, 0.9))
		draw_rect(Rect2((VIEW_W - mw) / 2 - 20, 620, mw + 40, 50), C_GOLD_DIM, false, 2)
		draw_string(font, Vector2((VIEW_W - mw) / 2, 652), message, HORIZONTAL_ALIGNMENT_LEFT, -1, 26, C_TEXT)
	
	# Controls hint
	draw_string(font, Vector2(20, 700), "WASD: Move  |  E: Interact  |  TAB: Dollhouse  |  ESC: Menu", HORIZONTAL_ALIGNMENT_LEFT, -1, 20, C_TEXT_DIM)
	
	# Dollhouse toggle hint
	if current_room == 2 and flags.get("has_dollhouse", false):
		var hint = "TAB: View Dollhouse" if not dollhouse_zoom else "TAB: View House"
		draw_string(font, Vector2(900, 700), hint, HORIZONTAL_ALIGNMENT_LEFT, -1, 22, C_PURPLE)

func draw_result():
	draw_rect(Rect2(0, 0, VIEW_W, VIEW_H), C_BG)
	
	# Background art
	draw_texture_rect(DOLLHOUSE_TEX, Rect2(40, 100, 560, 420), false)
	draw_texture_rect(REALHOUSE_TEX, Rect2(680, 100, 560, 420), false)
	
	# Result panel
	var panel = Rect2(340, 200, 600, 320)
	draw_texture_rect(PANEL_TEX, panel, false)
	draw_rect(panel, C_GOLD, false, 4)
	
	if ending == "good":
		var title = "You Escaped"
		var tw = font.get_string_size(title, HORIZONTAL_ALIGNMENT_LEFT, -1, 56).x
		draw_string(font, Vector2(panel.position.x + (panel.size.x - tw) / 2, panel.position.y + 80), title, HORIZONTAL_ALIGNMENT_LEFT, -1, 56, C_GREEN)
		var desc = "You investigated the anomalies and understood the house.\nThe dollhouse releases you."
		draw_multiline_string(font, Vector2(panel.position.x + 40, panel.position.y + 140), desc, HORIZONTAL_ALIGNMENT_LEFT, panel.size.x - 80, 26, 3, C_TEXT)
	else:
		var title = "You Are Trapped"
		var tw = font.get_string_size(title, HORIZONTAL_ALIGNMENT_LEFT, -1, 56).x
		draw_string(font, Vector2(panel.position.x + (panel.size.x - tw) / 2, panel.position.y + 80), title, HORIZONTAL_ALIGNMENT_LEFT, -1, 56, C_RED)
		var desc = "You ignored the signs. The dollhouse claims another resident.\nYou become part of the miniature world."
		draw_multiline_string(font, Vector2(panel.position.x + 40, panel.position.y + 140), desc, HORIZONTAL_ALIGNMENT_LEFT, panel.size.x - 80, 26, 3, C_TEXT)
	
	# Stats
	var stats = "Anomalies investigated: " + str(investigated) + " / " + str(anomaly_count)
	draw_string(font, Vector2(panel.position.x + 40, panel.position.y + 240), stats, HORIZONTAL_ALIGNMENT_LEFT, -1, 24, C_GOLD)
	
	# Play again button
	var btn = Rect2(490, 560, 300, 70)
	draw_texture_rect(PANEL_TEX, btn, false)
	draw_rect(btn, C_GOLD, false, 3)
	var pt = "Return to Title"
	var pw = font.get_string_size(pt, HORIZONTAL_ALIGNMENT_LEFT, -1, 32).x
	draw_string(font, Vector2(btn.position.x + (btn.size.x - pw) / 2, btn.position.y + 46), pt, HORIZONTAL_ALIGNMENT_LEFT, -1, 32, C_GOLD)
	
	# Figurine
	draw_texture_rect(FIGURINE_TEX, Rect2(600, 560, 80, 130), false)