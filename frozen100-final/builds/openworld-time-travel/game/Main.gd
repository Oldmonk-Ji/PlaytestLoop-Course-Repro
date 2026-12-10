extends Node2D

const RenderKit = preload("res://RenderKit.gd")
const SVG_TITLE = preload("res://assets/authored/title_backdrop.svg")
const SVG_PAST = preload("res://assets/authored/era_past.svg")
const SVG_PRESENT = preload("res://assets/authored/era_present.svg")
const SVG_FUTURE = preload("res://assets/authored/era_future.svg")

const ERAS = ["past", "present", "future"]
const ERA_NAMES = {"past": "Ancient Veyra", "present": "Industrial Veyra", "future": "Ruined Veyra"}
const ERA_COLORS = {"past": Color(0.35, 0.75, 0.35), "present": Color(0.85, 0.6, 0.35), "future": Color(0.45, 0.55, 0.95)}
const WORLD_W = 1280.0
const WORLD_H = 720.0
const PLAYER_SPEED = 260.0
const INTERACT_RADIUS = 90.0

var state = "title"
var era_index = 0
var player_pos = Vector2(640, 560)
var player_vel = Vector2.ZERO
var facing = 1.0
var t = 0.0
var transition_t = 0.0
var transition_from = 0
var transition_to = 0
var message = ""
var message_t = 0.0
var paradox = 0.0
var paradox_active = false
var inventory = []
var flags = {}
var quests = {}
var npcs = []
var landmarks = []
var interactables = []
var selected_inv = 0
var show_inventory = false
var show_quests = false
var title_btn_rect = Rect2(490, 440, 300, 70)
var play_btn_rect = Rect2(490, 440, 300, 70)
var font = null
var rng = RandomNumberGenerator.new()

func _ready():
	font = ThemeDB.fallback_font
	rng.seed = 12345
	_parse_scenario()
	_build_world()
	if state == "title":
		pass
	else:
		state = "play"

func _parse_scenario():
	var args = OS.get_cmdline_user_args()
	for i in range(args.size()):
		if args[i] == "--scenario" and i + 1 < args.size():
			var sc = args[i + 1]
			if sc == "past_ready":
				state = "play"
				era_index = 0
				player_pos = Vector2(640, 560)
			elif sc == "future_ready":
				state = "play"
				era_index = 2
				player_pos = Vector2(640, 560)
				flags["bridge_built"] = true
				flags["tree_planted"] = true
			elif sc == "present_ready":
				state = "play"
				era_index = 1
				player_pos = Vector2(640, 560)

func _build_world():
	npcs = [
		{"id": "elder", "era": "past", "pos": Vector2(400, 480), "name": "Elder Miren", "color": Color(0.9, 0.8, 0.4), "quest": "plant_seed", "done": false},
		{"id": "smith", "era": "present", "pos": Vector2(820, 480), "name": "Smith Kael", "color": Color(0.9, 0.5, 0.3), "quest": "forge_bridge", "done": false},
		{"id": "ghost", "era": "future", "pos": Vector2(400, 480), "name": "Ghost of Miren", "color": Color(0.5, 0.7, 1.0), "quest": "restore_tree", "done": false},
	]
	landmarks = [
		{"id": "great_tree", "pos": Vector2(640, 400), "era": "past", "name": "Great Tree"},
		{"id": "great_tree", "pos": Vector2(640, 400), "era": "present", "name": "Tree Stump"},
		{"id": "great_tree", "pos": Vector2(640, 400), "era": "future", "name": "Dead Tree"},
		{"id": "bridge", "pos": Vector2(200, 560), "era": "past", "name": "Old Ford"},
		{"id": "bridge", "pos": Vector2(200, 560), "era": "present", "name": "Iron Bridge"},
		{"id": "bridge", "pos": Vector2(200, 560), "era": "future", "name": "Broken Span"},
	]
	interactables = [
		{"id": "seed", "era": "past", "pos": Vector2(300, 600), "name": "Ancient Seed", "type": "pickup"},
		{"id": "gear", "era": "present", "pos": Vector2(900, 600), "name": "Brass Gear", "type": "pickup"},
		{"id": "shard", "era": "future", "pos": Vector2(1000, 600), "name": "Time Shard", "type": "pickup"},
	]

func _process(delta):
	t += delta
	if message_t > 0:
		message_t -= delta
	if paradox_active:
		paradox += delta
		if paradox > 6.0:
			paradox_active = false
			paradox = 0.0
			message = "Paradox stabilized."
			message_t = 2.0
	if state == "play":
		_update_play(delta)
	elif state == "transition":
		transition_t += delta
		if transition_t > 0.9:
			era_index = transition_to
			state = "play"
			transition_t = 0.0
	queue_redraw()

func _update_play(delta):
	var dir = Vector2.ZERO
	if Input.is_key_pressed(KEY_LEFT) or Input.is_key_pressed(KEY_A):
		dir.x -= 1
	if Input.is_key_pressed(KEY_RIGHT) or Input.is_key_pressed(KEY_D):
		dir.x += 1
	if Input.is_key_pressed(KEY_UP) or Input.is_key_pressed(KEY_W):
		dir.y -= 1
	if Input.is_key_pressed(KEY_DOWN) or Input.is_key_pressed(KEY_S):
		dir.y += 1
	if dir.length() > 0:
		dir = dir.normalized()
		facing = dir.x if abs(dir.x) > 0.1 else facing
	player_vel = dir * PLAYER_SPEED
	player_pos += player_vel * delta
	player_pos.x = clamp(player_pos.x, 60, WORLD_W - 60)
	player_pos.y = clamp(player_pos.y, 380, WORLD_H - 40)

func _input(event):
	if event is InputEventKey and event.pressed and not event.echo:
		var k = event.keycode
		if state == "title":
			if k == KEY_ENTER or k == KEY_SPACE:
				state = "play"
				message = "You awaken in Ancient Veyra."
				message_t = 3.0
			return
		if state == "play":
			if k == KEY_TAB:
				show_inventory = not show_inventory
				show_quests = false
			elif k == KEY_Q:
				show_quests = not show_quests
				show_inventory = false
			elif k == KEY_E:
				_try_interact()
			elif k == KEY_1:
				_jump_era(0)
			elif k == KEY_2:
				_jump_era(1)
			elif k == KEY_3:
				_jump_era(2)
			elif k == KEY_ESCAPE:
				show_inventory = false
				show_quests = false
			elif k == KEY_LEFT or k == KEY_RIGHT:
				if show_inventory and inventory.size() > 0:
					selected_inv = (selected_inv + (1 if k == KEY_RIGHT else -1)) % inventory.size()
	if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
		if state == "title" and title_btn_rect.has_point(event.position):
			state = "play"
			message = "You awaken in Ancient Veyra."
			message_t = 3.0

func _jump_era(target):
	if target == era_index:
		return
	transition_from = era_index
	transition_to = target
	transition_t = 0.0
	state = "transition"
	message = "Traveling to " + ERA_NAMES[ERAS[target]] + "..."
	message_t = 2.0

func _try_interact():
	var best = null
	var best_d = INTERACT_RADIUS
	for n in npcs:
		if n.era == ERAS[era_index] and not n.done:
			var d = player_pos.distance_to(n.pos)
			if d < best_d:
				best_d = d
				best = n
	for it in interactables:
		if it.era == ERAS[era_index]:
			var d = player_pos.distance_to(it.pos)
			if d < best_d:
				best_d = d
				best = it
	if best == null:
		message = "Nothing to interact with here."
		message_t = 1.5
		return
	if best.has("type") and best.type == "pickup":
		if not flags.has("picked_" + best.id):
			flags["picked_" + best.id] = true
			inventory.append({"id": best.id, "name": best.name, "stable": best.id != "seed"})
			message = "Picked up " + best.name + "."
			message_t = 2.0
		else:
			message = "Already taken."
			message_t = 1.5
		return
	if best.has("quest"):
		_do_quest(best)

func _do_quest(npc):
	var q = npc.quest
	if q == "plant_seed":
		if flags.has("picked_seed"):
			flags["tree_planted"] = true
			npc.done = true
			message = "You plant the Ancient Seed. A great tree will grow."
			message_t = 3.0
		else:
			message = "Elder Miren: 'Find the Ancient Seed in the meadow.'"
			message_t = 2.5
	elif q == "forge_bridge":
		if flags.has("picked_gear"):
			flags["bridge_built"] = true
			npc.done = true
			message = "Smith Kael forges the Iron Bridge."
			message_t = 3.0
		else:
			message = "Smith Kael: 'Bring me a Brass Gear from the yard.'"
			message_t = 2.5
	elif q == "restore_tree":
		if flags.has("tree_planted") and flags.has("bridge_built"):
			npc.done = true
			message = "The Ghost of Miren smiles. The timeline heals."
			message_t = 3.0
			state = "victory"
		elif flags.has("tree_planted"):
			message = "Ghost: 'The tree lives, but the bridge is broken.'"
			message_t = 2.5
		else:
			message = "Ghost: 'Plant the seed in the past...'"
			message_t = 2.5
			paradox_active = true
			paradox = 0.0

func _draw():
	if state == "title":
		_draw_title()
	elif state == "transition":
		_draw_transition()
	elif state == "victory":
		_draw_victory()
	else:
		_draw_play()

func _draw_title():
	draw_texture_rect(SVG_TITLE, Rect2(0, 0, 1280, 720), false)
	var f = font
	draw_string(f, Vector2(0, 200), "CHRONOFALL", HORIZONTAL_ALIGNMENT_CENTER, 1280, 96, Color(0.95, 0.85, 0.55))
	draw_string(f, Vector2(0, 260), "Three Ages of Veyra", HORIZONTAL_ALIGNMENT_CENTER, 1280, 36, Color(0.85, 0.9, 1.0))
	RenderKit.draw_button(self, title_btn_rect, true)
	draw_string(f, Vector2(title_btn_rect.position.x, title_btn_rect.position.y + 46), "Begin Journey", HORIZONTAL_ALIGNMENT_CENTER, title_btn_rect.size.x, 32, Color(0.1, 0.05, 0.02))
	draw_string(f, Vector2(0, 620), "WASD / Arrows to move   E to interact   1/2/3 to time-jump   TAB inventory   Q quests", HORIZONTAL_ALIGNMENT_CENTER, 1280, 22, Color(0.9, 0.85, 0.7))
	draw_string(f, Vector2(0, 660), "Press ENTER or click to begin", HORIZONTAL_ALIGNMENT_CENTER, 1280, 24, Color(0.7, 0.9, 0.8))

func _draw_transition():
	var p = clamp(transition_t / 0.9, 0.0, 1.0)
	var from_tex = _era_texture(transition_from)
	var to_tex = _era_texture(transition_to)
	draw_texture_rect(from_tex, Rect2(0, 0, 1280, 720), false)
	draw_rect(Rect2(0, 0, 1280, 720), Color(0.05, 0.02, 0.1, p))
	var swirl = p * 6.28
	for i in range(12):
		var a = swirl + i * 0.52
		var r = 100 + p * 400
		var c = Vector2(640 + cos(a) * r, 360 + sin(a) * r * 0.6)
		draw_circle(c, 20 + p * 30, Color(0.5, 0.9, 1.0, 0.4 * (1.0 - p)))
	draw_string(font, Vector2(0, 360), "TEMPORAL SHIFT", HORIZONTAL_ALIGNMENT_CENTER, 1280, 64, Color(0.9, 0.95, 1.0, p))
	draw_string(font, Vector2(0, 420), ERA_NAMES[ERAS[transition_to]], HORIZONTAL_ALIGNMENT_CENTER, 1280, 32, Color(0.7, 0.9, 1.0, p))

func _draw_victory():
	RenderKit.draw_result_backdrop(self, t)
	draw_string(font, Vector2(0, 260), "TIMELINE RESTORED", HORIZONTAL_ALIGNMENT_CENTER, 1280, 72, Color(0.95, 0.85, 0.55))
	draw_string(font, Vector2(0, 340), "The Great Tree blooms across all ages.", HORIZONTAL_ALIGNMENT_CENTER, 1280, 32, Color(0.85, 0.9, 1.0))
	draw_string(font, Vector2(0, 400), "The Iron Bridge spans the river once more.", HORIZONTAL_ALIGNMENT_CENTER, 1280, 28, Color(0.85, 0.9, 1.0))
	draw_string(font, Vector2(0, 480), "Press ENTER to return to the title", HORIZONTAL_ALIGNMENT_CENTER, 1280, 26, Color(0.7, 0.9, 0.8))
	if Input.is_key_pressed(KEY_ENTER):
		state = "title"
		era_index = 0
		player_pos = Vector2(640, 560)
		flags.clear()
		inventory.clear()
		for n in npcs:
			n.done = false

func _era_texture(idx):
	if idx == 0:
		return SVG_PAST
	elif idx == 1:
		return SVG_PRESENT
	return SVG_FUTURE

func _draw_play():
	var era = ERAS[era_index]
	draw_texture_rect(_era_texture(era_index), Rect2(0, 0, 1280, 720), false)
	# Draw landmarks
	for lm in landmarks:
		if lm.era == era:
			_draw_landmark(lm)
	# Draw interactables
	for it in interactables:
		if it.era == era and not flags.has("picked_" + it.id):
			_draw_pickup(it)
	# Draw NPCs
	for n in npcs:
		if n.era == era:
			_draw_npc(n)
	# Draw player
	_draw_player()
	# HUD
	_draw_hud()
	# Message
	if message_t > 0:
		var alpha = clamp(message_t, 0.0, 1.0)
		draw_rect(Rect2(240, 640, 800, 50), Color(0.05, 0.02, 0.1, 0.85 * alpha))
		draw_rect(Rect2(240, 640, 800, 50), Color(0.8, 0.7, 0.4, alpha), false, 3)
		draw_string(font, Vector2(240, 675), message, HORIZONTAL_ALIGNMENT_CENTER, 800, 24, Color(1, 0.95, 0.8, alpha))
	# Paradox warning
	if paradox_active:
		var pulse = 0.5 + 0.5 * sin(t * 8.0)
		draw_rect(Rect2(0, 0, 1280, 720), Color(0.8, 0.1, 0.2, 0.15 * pulse))
		draw_string(font, Vector2(0, 100), "PARADOX DETECTED", HORIZONTAL_ALIGNMENT_CENTER, 1280, 48, Color(1, 0.3, 0.3, 0.7 + 0.3 * pulse))
	# Inventory
	if show_inventory:
		_draw_inventory()
	if show_quests:
		_draw_quests()

func _draw_landmark(lm):
	var pos = lm.pos
	if lm.id == "great_tree":
		if era_index == 0:
			draw_rect(Rect2(pos.x - 20, pos.y - 40, 40, 80), Color(0.4, 0.25, 0.1))
			draw_circle(pos + Vector2(0, -60), 70, Color(0.2, 0.6, 0.2))
			draw_circle(pos + Vector2(-40, -40), 50, Color(0.25, 0.7, 0.25))
			draw_circle(pos + Vector2(40, -40), 50, Color(0.25, 0.7, 0.25))
		elif era_index == 1:
			draw_rect(Rect2(pos.x - 30, pos.y - 20, 60, 40), Color(0.35, 0.25, 0.15))
			draw_circle(pos + Vector2(0, -20), 30, Color(0.4, 0.3, 0.2))
		else:
			draw_rect(Rect2(pos.x - 15, pos.y - 60, 30, 120), Color(0.2, 0.15, 0.1))
			draw_line(pos + Vector2(-30, -40), pos + Vector2(30, -60), Color(0.2, 0.15, 0.1), 8)
			draw_line(pos + Vector2(-20, -20), pos + Vector2(20, -40), Color(0.2, 0.15, 0.1), 6)
	elif lm.id == "bridge":
		if era_index == 0:
			draw_rect(Rect2(pos.x - 60, pos.y - 10, 120, 20), Color(0.5, 0.35, 0.2))
		elif era_index == 1:
			draw_rect(Rect2(pos.x - 80, pos.y - 15, 160, 30), Color(0.5, 0.5, 0.55))
			draw_rect(Rect2(pos.x - 80, pos.y - 15, 160, 6), Color(0.7, 0.7, 0.75))
		else:
			draw_rect(Rect2(pos.x - 80, pos.y - 15, 60, 30), Color(0.3, 0.3, 0.4))
			draw_rect(Rect2(pos.x + 20, pos.y - 15, 60, 30), Color(0.3, 0.3, 0.4))
	draw_string(font, pos + Vector2(-80, 40), lm.name, HORIZONTAL_ALIGNMENT_CENTER, 160, 20, Color(1, 1, 1, 0.7))

func _draw_pickup(it):
	var bob = sin(t * 3.0 + it.pos.x) * 6.0
	var pos = it.pos + Vector2(0, bob)
	draw_circle(pos, 22, Color(1, 0.9, 0.4, 0.3))
	draw_circle(pos, 14, Color(1, 0.85, 0.3))
	draw_string(font, pos + Vector2(-60, -30), it.name, HORIZONTAL_ALIGNMENT_CENTER, 120, 18, Color(1, 1, 0.8))

func _draw_npc(n):
	var pos = n.pos
	var bob = sin(t * 2.0 + pos.x) * 3.0
	draw_circle(pos + Vector2(0, bob), 26, n.color)
	draw_circle(pos + Vector2(0, bob - 30), 18, n.color.lightened(0.2))
	draw_string(font, pos + Vector2(-80, -60), n.name, HORIZONTAL_ALIGNMENT_CENTER, 160, 20, Color(1, 1, 1))
	if not n.done:
		draw_circle(pos + Vector2(0, -70), 8, Color(1, 0.9, 0.2))
		draw_string(font, pos + Vector2(-10, -64), "!", HORIZONTAL_ALIGNMENT_CENTER, 20, 18, Color(0.1, 0.05, 0.02))

func _draw_player():
	var pos = player_pos
	draw_circle(pos + Vector2(0, 20), 18, Color(0, 0, 0, 0.3))
	draw_circle(pos, 22, Color(0.9, 0.85, 0.7))
	draw_circle(pos + Vector2(0, -28), 16, Color(0.95, 0.9, 0.75))
	draw_circle(pos + Vector2(facing * 6, -30), 3, Color(0.1, 0.1, 0.1))
	draw_circle(pos + Vector2(facing * 6, -30), 1.5, Color(1, 1, 1))
	# Time device glow
	var glow = 0.5 + 0.5 * sin(t * 4.0)
	draw_circle(pos + Vector2(0, 10), 10, Color(0.4, 0.9, 1.0, 0.4 + 0.3 * glow))
	draw_circle(pos + Vector2(0, 10), 5, Color(0.7, 1.0, 1.0))

func _draw_hud():
	RenderKit.draw_top_bar(self)
	draw_string(font, Vector2(20, 40), ERA_NAMES[ERAS[era_index]], HORIZONTAL_ALIGNMENT_LEFT, 400, 28, ERA_COLORS[ERAS[era_index]])
	draw_string(font, Vector2(20, 70), "Era " + str(era_index + 1) + " / 3", HORIZONTAL_ALIGNMENT_LEFT, 200, 20, Color(0.8, 0.8, 0.8))
	# Era buttons
	for i in range(3):
		var r = Rect2(900 + i * 110, 20, 100, 50)
		var active = i == era_index
		RenderKit.draw_button(self, r, active)
		draw_string(font, Vector2(r.position.x, r.position.y + 34), ERAS[i].capitalize(), HORIZONTAL_ALIGNMENT_CENTER, r.size.x, 20, Color(0.1, 0.05, 0.02) if active else Color(0.6, 0.6, 0.6))
	# Inventory hint
	draw_string(font, Vector2(20, 700), "TAB: Inventory  Q: Quests  E: Interact  1/2/3: Jump Era", HORIZONTAL_ALIGNMENT_LEFT, 800, 20, Color(0.8, 0.8, 0.8, 0.7))

func _draw_inventory():
	RenderKit.draw_panel(self, Rect2(340, 120, 600, 480))
	draw_string(font, Vector2(340, 170), "TEMPORAL INVENTORY", HORIZONTAL_ALIGNMENT_CENTER, 600, 32, Color(0.95, 0.85, 0.55))
	if inventory.size() == 0:
		draw_string(font, Vector2(340, 260), "Empty", HORIZONTAL_ALIGNMENT_CENTER, 600, 24, Color(0.6, 0.6, 0.6))
	else:
		for i in range(inventory.size()):
			var it = inventory[i]
			var y = 220 + i * 70
			var sel = i == selected_inv
			var r = Rect2(380, y - 30, 520, 60)
			RenderKit.draw_card(self, r, sel)
			draw_string(font, Vector2(400, y + 8), it.name, HORIZONTAL_ALIGNMENT_LEFT, 300, 24, Color(1, 1, 1))
			var stable = it.stable
			var status = "STABLE" if stable else "DECAYS"
			var col = Color(0.4, 1.0, 0.5) if stable else Color(1.0, 0.4, 0.4)
			draw_string(font, Vector2(700, y + 8), status, HORIZONTAL_ALIGNMENT_LEFT, 200, 22, col)
	draw_string(font, Vector2(340, 580), "LEFT/RIGHT to select  TAB to close", HORIZONTAL_ALIGNMENT_CENTER, 600, 20, Color(0.7, 0.7, 0.7))

func _draw_quests():
	RenderKit.draw_panel(self, Rect2(340, 120, 600, 480))
	draw_string(font, Vector2(340, 170), "CROSS-ERA QUESTS", HORIZONTAL_ALIGNMENT_CENTER, 600, 32, Color(0.95, 0.85, 0.55))
	var quests_list = [
		{"name": "Plant the Ancient Seed", "done": flags.has("tree_planted")},
		{"name": "Forge the Iron Bridge", "done": flags.has("bridge_built")},
		{"name": "Restore the Timeline", "done": flags.has("tree_planted") and flags.has("bridge_built")},
	]
	for i in range(quests_list.size()):
		var q = quests_list[i]
		var y = 240 + i * 80
		var col = Color(0.4, 1.0, 0.5) if q.done else Color(0.9, 0.9, 0.9)
		var mark = "[X]" if q.done else "[ ]"
		draw_string(font, Vector2(380, y), mark + "  " + q.name, HORIZONTAL_ALIGNMENT_LEFT, 520, 26, col)
	draw_string(font, Vector2(340, 580), "Q to close", HORIZONTAL_ALIGNMENT_CENTER, 600, 20, Color(0.7, 0.7, 0.7))