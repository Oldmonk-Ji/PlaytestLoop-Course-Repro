extends Node2D

const FONT_SIZE = 24
const TITLE = 0
const PLAY = 1
const RESULT = 2

var state = TITLE
var food = 0.0
var eggs = 0.0
var prestige_points = 0
var prestige_mult = 1.0
var total_food_earned = 0.0
var colony_size = 1
var gatherers = 1
var builders = 0
var soldiers = 0
var nurses = 0
var unlocked_types = {"leaf": false, "fire": false, "flying": false, "mega": false}
var challenge_timer = 0.0
var challenge_active = false
var challenge_type = ""
var challenge_progress = 0.0
var challenge_needed = 0.0
var challenge_reward = 0.0
var message = ""
var message_timer = 0.0
var time_elapsed = 0.0
var click_pulse = 0.0
var ant_anim = 0.0
var scenario = ""
var rng = RandomNumberGenerator.new()
var buttons = []
var title_leaf_rect = Rect2(460, 400, 360, 140)
var prestige_rect = Rect2(1040, 620, 220, 70)
var result_rect = Rect2(490, 500, 300, 90)
var font = null
var colony_svg = null
var leaf_svg = null
var icons_svg = null

func _ready():
	font = ThemeDB.fallback_font
	colony_svg = preload("res://assets/authored/colony_cross.svg")
	leaf_svg = preload("res://assets/authored/leaf_button.svg")
	icons_svg = preload("res://assets/authored/ant_icons.svg")
	rng.seed = 12345
	var args = OS.get_cmdline_user_args()
	for i in range(args.size()):
		if args[i] == "--scenario" and i + 1 < args.size():
			scenario = args[i + 1]
	if scenario == "colony":
		state = PLAY
		food = 50.0
		colony_size = 8
		gatherers = 3
		builders = 2
		soldiers = 1
		nurses = 2
	elif scenario == "prestige":
		state = PLAY
		food = 5000.0
		total_food_earned = 5000.0
		colony_size = 40
		gatherers = 15
		builders = 10
		soldiers = 8
		nurses = 7
		unlocked_types = {"leaf": true, "fire": true, "flying": false, "mega": false}
		prestige_points = 3
		prestige_mult = 1.6
	_build_buttons()

func _build_buttons():
	buttons = [
		{"rect": Rect2(40, 540, 260, 70), "label": "Gatherer +1", "action": "gatherer", "cost": 10.0},
		{"rect": Rect2(320, 540, 260, 70), "label": "Builder +1", "action": "builder", "cost": 15.0},
		{"rect": Rect2(600, 540, 260, 70), "label": "Soldier +1", "action": "soldier", "cost": 20.0},
		{"rect": Rect2(880, 540, 260, 70), "label": "Nurse +1", "action": "nurse", "cost": 12.0},
		{"rect": Rect2(40, 630, 260, 70), "label": "Hatch Egg", "action": "hatch", "cost": 25.0},
		{"rect": Rect2(320, 630, 260, 70), "label": "Leaf-Cutter", "action": "unlock_leaf", "cost": 100.0},
		{"rect": Rect2(600, 630, 260, 70), "label": "Fire Ant", "action": "unlock_fire", "cost": 200.0},
		{"rect": Rect2(880, 630, 260, 70), "label": "Flying Ant", "action": "unlock_flying", "cost": 400.0},
	]

func _process(delta):
	time_elapsed += delta
	ant_anim += delta
	click_pulse = max(0.0, click_pulse - delta * 3.0)
	if message_timer > 0:
		message_timer -= delta
		if message_timer <= 0:
			message = ""
	if state == PLAY:
		_update_play(delta)
	queue_redraw()

func _update_play(delta):
	var gather_rate = gatherers * 1.0 * prestige_mult
	if unlocked_types["leaf"]:
		gather_rate *= 1.5
	if unlocked_types["mega"]:
		gather_rate *= 10.0
	food += gather_rate * delta
	total_food_earned += gather_rate * delta
	var nurse_rate = nurses * 0.2 * prestige_mult
	eggs += nurse_rate * delta
	if eggs >= 1.0:
		var hatched = int(eggs)
		eggs -= hatched
		colony_size += hatched
	challenge_timer += delta
	if not challenge_active and challenge_timer > 25.0:
		_start_challenge()
	if challenge_active:
		challenge_progress += delta * (builders + soldiers + 1) * 0.5
		if challenge_progress >= challenge_needed:
			challenge_active = false
			challenge_timer = 0.0
			food += challenge_reward
			total_food_earned += challenge_reward
			message = "Challenge survived! +%d food" % int(challenge_reward)
			message_timer = 3.0
	if total_food_earned >= 10000.0 and state == PLAY:
		state = RESULT

func _start_challenge():
	challenge_active = true
	challenge_progress = 0.0
	var roll = rng.randi() % 3
	if roll == 0:
		challenge_type = "rain"
		challenge_needed = 20.0 + colony_size * 0.5
		challenge_reward = 50.0 + colony_size * 5.0
		message = "RAIN! Flooding tunnels - builders needed!"
	elif roll == 1:
		challenge_type = "predator"
		challenge_needed = 25.0 + colony_size * 0.6
		challenge_reward = 60.0 + colony_size * 6.0
		message = "PREDATOR! Soldiers needed to defend!"
	else:
		challenge_type = "winter"
		challenge_needed = 15.0 + colony_size * 0.4
		challenge_reward = 40.0 + colony_size * 4.0
		message = "WINTER! Need food stockpiles!"
	message_timer = 4.0

func _input(event):
	if event is InputEventKey and event.pressed and not event.echo:
		if event.keycode == KEY_ESCAPE:
			if state == PLAY:
				state = TITLE
			elif state == RESULT:
				state = TITLE
		elif event.keycode == KEY_ENTER or event.keycode == KEY_SPACE:
			if state == TITLE:
				state = PLAY
			elif state == RESULT:
				_reset_game()
				state = PLAY
		elif event.keycode == KEY_1 and state == PLAY:
			_do_action("gatherer")
		elif event.keycode == KEY_2 and state == PLAY:
			_do_action("builder")
		elif event.keycode == KEY_3 and state == PLAY:
			_do_action("soldier")
		elif event.keycode == KEY_4 and state == PLAY:
			_do_action("nurse")
		elif event.keycode == KEY_5 and state == PLAY:
			_do_action("hatch")
	if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
		_handle_click(event.position)

func _handle_click(pos):
	if state == TITLE:
		if title_leaf_rect.has_point(pos):
			state = PLAY
	elif state == PLAY:
		if prestige_rect.has_point(pos):
			_do_prestige()
			return
		for b in buttons:
			if b["rect"].has_point(pos):
				_do_action(b["action"])
				return
		if pos.y < 500:
			_manual_gather()
	elif state == RESULT:
		if result_rect.has_point(pos):
			_reset_game()
			state = PLAY

func _manual_gather():
	var amount = 1.0 * prestige_mult
	if unlocked_types["leaf"]:
		amount *= 1.5
	food += amount
	total_food_earned += amount
	click_pulse = 1.0

func _do_action(action):
	match action:
		"gatherer":
			if food >= 10.0:
				food -= 10.0
				gatherers += 1
				colony_size += 1
				message = "Gatherer assigned!"
				message_timer = 1.5
		"builder":
			if food >= 15.0:
				food -= 15.0
				builders += 1
				colony_size += 1
				message = "Builder assigned!"
				message_timer = 1.5
		"soldier":
			if food >= 20.0:
				food -= 20.0
				soldiers += 1
				colony_size += 1
				message = "Soldier assigned!"
				message_timer = 1.5
		"nurse":
			if food >= 12.0:
				food -= 12.0
				nurses += 1
				colony_size += 1
				message = "Nurse assigned!"
				message_timer = 1.5
		"hatch":
			if food >= 25.0:
				food -= 25.0
				colony_size += 1
				message = "Egg hatched!"
				message_timer = 1.5
		"unlock_leaf":
			if not unlocked_types["leaf"] and food >= 100.0:
				food -= 100.0
				unlocked_types["leaf"] = true
				message = "Leaf-Cutters unlocked! +50% food"
				message_timer = 2.5
		"unlock_fire":
			if not unlocked_types["fire"] and food >= 200.0:
				food -= 200.0
				unlocked_types["fire"] = true
				message = "Fire Ants unlocked! +defence"
				message_timer = 2.5
		"unlock_flying":
			if not unlocked_types["flying"] and food >= 400.0:
				food -= 400.0
				unlocked_types["flying"] = true
				message = "Flying Ants unlocked! +exploration"
				message_timer = 2.5

func _do_prestige():
	if total_food_earned >= 5000.0:
		prestige_points += 1
		prestige_mult += 0.2
		_reset_game()
		message = "Prestige! Permanent multiplier: %.1fx" % prestige_mult
		message_timer = 3.0

func _reset_game():
	food = 0.0
	eggs = 0.0
	colony_size = 1
	gatherers = 1
	builders = 0
	soldiers = 0
	nurses = 0
	total_food_earned = 0.0
	challenge_timer = 0.0
	challenge_active = false
	unlocked_types = {"leaf": false, "fire": false, "flying": false, "mega": false}

func _draw():
	if state == TITLE:
		_draw_title()
	elif state == PLAY:
		_draw_play()
	elif state == RESULT:
		_draw_result()

func _draw_title():
	draw_texture_rect(colony_svg, Rect2(0, 0, 1280, 720), false)
	draw_rect(Rect2(0, 0, 1280, 720), Color(0, 0, 0, 0.35))
	var f = font
	draw_string(f, Vector2(640, 180), "IDLE ANT EMPIRE", HORIZONTAL_ALIGNMENT_CENTER, 800, 72, Color("#f2d9a8"))
	draw_string(f, Vector2(640, 240), "Build your colony from a single queen", HORIZONTAL_ALIGNMENT_CENTER, 800, 28, Color("#c9a24a"))
	var pulse = 1.0 + sin(time_elapsed * 3.0) * 0.05
	var lr = Rect2(title_leaf_rect.position.x - (pulse - 1.0) * 180, title_leaf_rect.position.y - (pulse - 1.0) * 70, title_leaf_rect.size.x * pulse, title_leaf_rect.size.y * pulse)
	draw_texture_rect(leaf_svg, lr, false)
	draw_string(f, Vector2(640, 620), "Click the leaf or press ENTER to begin", HORIZONTAL_ALIGNMENT_CENTER, 800, 24, Color("#f2d9a8"))

func _draw_play():
	draw_texture_rect(colony_svg, Rect2(0, 0, 1280, 720), false)
	draw_rect(Rect2(0, 0, 1280, 720), Color(0, 0, 0, 0.25))
	var f = font
	# Top HUD bar
	draw_rect(Rect2(0, 0, 1280, 80), Color("#2a1608"))
	draw_rect(Rect2(0, 78, 1280, 4), Color("#c9a24a"))
	draw_string(f, Vector2(30, 50), "FOOD: %d" % int(food), HORIZONTAL_ALIGNMENT_LEFT, 300, 32, Color("#f2d9a8"))
	draw_string(f, Vector2(340, 50), "COLONY: %d" % colony_size, HORIZONTAL_ALIGNMENT_LEFT, 300, 32, Color("#f2d9a8"))
	draw_string(f, Vector2(650, 50), "EGGS: %.1f" % eggs, HORIZONTAL_ALIGNMENT_LEFT, 300, 32, Color("#f2d9a8"))
	draw_string(f, Vector2(950, 50), "PRESTIGE: %dx (%.1fx)" % [prestige_points, prestige_mult], HORIZONTAL_ALIGNMENT_LEFT, 320, 28, Color("#c9a24a"))
	# Role counts
	draw_string(f, Vector2(30, 120), "Gatherers: %d  Builders: %d  Soldiers: %d  Nurses: %d" % [gatherers, builders, soldiers, nurses], HORIZONTAL_ALIGNMENT_LEFT, 800, 24, Color("#f2d9a8"))
	# Ant icons
	draw_texture_rect(icons_svg, Rect2(40, 140, 480, 120), false)
	# Challenge bar
	if challenge_active:
		draw_rect(Rect2(40, 280, 1200, 60), Color("#3d2412"))
		draw_rect(Rect2(40, 280, 1200, 60), Color("#c9a24a"), false, 3)
		var ratio = clamp(challenge_progress / challenge_needed, 0.0, 1.0)
		draw_rect(Rect2(44, 284, 1192 * ratio, 52), Color("#8a2a1a"))
		draw_string(f, Vector2(640, 318), "%s  %d/%d" % [challenge_type.to_upper(), int(challenge_progress), int(challenge_needed)], HORIZONTAL_ALIGNMENT_CENTER, 800, 26, Color("#f2d9a8"))
	# Message
	if message != "":
		draw_rect(Rect2(340, 360, 600, 50), Color(0, 0, 0, 0.7))
		draw_string(f, Vector2(640, 395), message, HORIZONTAL_ALIGNMENT_CENTER, 600, 24, Color("#f2d9a8"))
	# Click hint
	draw_string(f, Vector2(640, 460), "Click the colony to gather food manually", HORIZONTAL_ALIGNMENT_CENTER, 800, 22, Color("#c9a24a"))
	# Buttons
	for b in buttons:
		var r = b["rect"]
		var can_afford = food >= b["cost"]
		var col = Color("#5a3a1a") if can_afford else Color("#3a2410")
		draw_rect(r, col)
		draw_rect(r, Color("#c9a24a") if can_afford else Color("#6a4a2a"), false, 3)
		var label = b["label"]
		if b["action"].begins_with("unlock_"):
			var key = b["action"].substr(7)
			if unlocked_types.get(key, false):
				label = "UNLOCKED"
		draw_string(f, Vector2(r.position.x + r.size.x / 2, r.position.y + 30), label, HORIZONTAL_ALIGNMENT_CENTER, r.size.x, 22, Color("#f2d9a8"))
		draw_string(f, Vector2(r.position.x + r.size.x / 2, r.position.y + 58), "%d food" % int(b["cost"]), HORIZONTAL_ALIGNMENT_CENTER, r.size.x, 18, Color("#c9a24a"))
	# Prestige button
	var can_prestige = total_food_earned >= 5000.0
	draw_rect(prestige_rect, Color("#6a2a8a") if can_prestige else Color("#3a2410"))
	draw_rect(prestige_rect, Color("#c9a24a"), false, 3)
	draw_string(f, Vector2(prestige_rect.position.x + prestige_rect.size.x / 2, prestige_rect.position.y + 30), "PRESTIGE", HORIZONTAL_ALIGNMENT_CENTER, prestige_rect.size.x, 24, Color("#f2d9a8"))
	draw_string(f, Vector2(prestige_rect.position.x + prestige_rect.size.x / 2, prestige_rect.position.y + 58), "Need 5000 total", HORIZONTAL_ALIGNMENT_CENTER, prestige_rect.size.x, 16, Color("#c9a24a"))
	# Click pulse
	if click_pulse > 0:
		draw_circle(Vector2(640, 300), 40 * click_pulse, Color(1, 0.9, 0.5, click_pulse * 0.5))

func _draw_result():
	draw_texture_rect(colony_svg, Rect2(0, 0, 1280, 720), false)
	draw_rect(Rect2(0, 0, 1280, 720), Color(0, 0, 0, 0.6))
	var f = font
	draw_string(f, Vector2(640, 200), "COLONY COMPLETE!", HORIZONTAL_ALIGNMENT_CENTER, 800, 64, Color("#f2d9a8"))
	draw_string(f, Vector2(640, 280), "Your empire has grown beyond measure.", HORIZONTAL_ALIGNMENT_CENTER, 800, 28, Color("#c9a24a"))
	draw_string(f, Vector2(640, 340), "Final Colony Size: %d" % colony_size, HORIZONTAL_ALIGNMENT_CENTER, 800, 32, Color("#f2d9a8"))
	draw_string(f, Vector2(640, 390), "Total Food Earned: %d" % int(total_food_earned), HORIZONTAL_ALIGNMENT_CENTER, 800, 32, Color("#f2d9a8"))
	draw_string(f, Vector2(640, 440), "Prestige Level: %d" % prestige_points, HORIZONTAL_ALIGNMENT_CENTER, 800, 32, Color("#f2d9a8"))
	draw_rect(result_rect, Color("#5a3a1a"))
	draw_rect(result_rect, Color("#c9a24a"), false, 3)
	draw_string(f, Vector2(640, 555), "PLAY AGAIN", HORIZONTAL_ALIGNMENT_CENTER, 300, 32, Color("#f2d9a8"))
	draw_string(f, Vector2(640, 640), "Press ENTER or click to restart", HORIZONTAL_ALIGNMENT_CENTER, 800, 22, Color("#c9a24a"))