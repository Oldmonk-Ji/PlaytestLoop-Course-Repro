extends Node2D

const FONT_SIZE = 24
const TITLE_FONT = 64
const BIG_FONT = 40

const RING_SVG = preload("res://assets/authored/ring.svg")
const BOXER_SVG = preload("res://assets/authored/boxer.svg")
const OPP_SVG = preload("res://assets/authored/opponent.svg")
const BELL_SVG = preload("res://assets/authored/bell.svg")
const GLOVE_SVG = preload("res://assets/authored/glove.svg")

const COL_BG = Color("#0b1026")
const COL_PANEL = Color("#1a2140")
const COL_PANEL_LIGHT = Color("#2a3358")
const COL_GOLD = Color("#f0d488")
const COL_GOLD_DARK = Color("#c9a24a")
const COL_RED = Color("#d23a4a")
const COL_RED_DARK = Color("#8c1f2e")
const COL_BLUE = Color("#3a6ea8")
const COL_TEXT = Color("#e8e2d0")
const COL_DIM = Color("#8a8aa0")
const COL_GREEN = Color("#5ac97a")
const COL_ORANGE = Color("#e8a04a")

enum State { TITLE, CAREER, TRAINING, FIGHT, RESULT, CHAMPION }

var state = State.TITLE
var t = 0.0
var rng = RandomNumberGenerator.new()

# Career
var player_name = "Kid Marlowe"
var rank = 5
var wins = 0
var losses = 0
var power = 3
var speed = 3
var stamina_stat = 3
var fight_index = 0

var opponents = [
	{"name": "Dusty Vance", "record": "3-1", "power": 2, "speed": 2, "hp": 100, "tell_speed": 1.0, "color": COL_BLUE},
	{"name": "Iron Kessler", "record": "7-2", "power": 3, "speed": 3, "hp": 120, "tell_speed": 0.85, "color": Color("#7a4aa8")},
	{"name": "Silk Moreau", "record": "11-1", "power": 3, "speed": 4, "hp": 130, "tell_speed": 0.72, "color": Color("#3aa87a")},
	{"name": "The Hammer", "record": "15-0", "power": 5, "speed": 4, "hp": 150, "tell_speed": 0.6, "color": COL_RED},
]

# Training
var training_done = false
var training_type = 0  # 0 bag, 1 speed, 2 rope
var training_score = 0
var training_target = 0
var training_timer = 0.0
var training_beat = 0.0
var training_sequence = []
var training_input = []
var training_phase = 0
var training_feedback = ""
var training_feedback_t = 0.0

# Fight
var player_hp = 100.0
var player_max_hp = 100.0
var player_stamina = 100.0
var player_max_stamina = 100.0
var opp_hp = 100.0
var opp_max_hp = 100.0
var opp_stamina = 100.0
var round_num = 1
var max_rounds = 3
var round_timer = 0.0
var round_length = 20.0
var fight_phase = "intro"  # intro, fighting, round_end, fight_end
var phase_timer = 0.0
var opp_tell = ""  # "", "jab", "hook", "upper"
var opp_tell_timer = 0.0
var opp_attack_timer = 0.0
var opp_cooldown = 0.0
var player_action = ""  # "", "jab", "hook", "upper", "dodge_high", "dodge_low", "block"
var player_action_timer = 0.0
var player_anim = 0.0
var opp_anim = 0.0
var combo_count = 0
var combo_timer = 0.0
var last_punch = ""
var hit_flash = 0.0
var opp_hit_flash = 0.0
var message = ""
var message_timer = 0.0
var fight_result = ""
var fight_log = []
var opp_pattern = []
var opp_pattern_idx = 0
var opp_pattern_timer = 0.0
var opp_attack_windup = 0.0
var opp_attack_type = ""
var opp_attack_active = false
var player_dodge_window = 0.0
var player_blocking = false
var player_dodging = ""
var counter_window = 0.0
var screen_shake = 0.0

# UI
var buttons = []
var mouse_pos = Vector2.ZERO

func _ready():
	rng.seed = 12345
	var args = OS.get_cmdline_user_args()
	var scenario = ""
	for i in range(args.size()):
		if args[i] == "--scenario" and i + 1 < args.size():
			scenario = args[i + 1]
	if scenario != "":
		load_scenario(scenario)

func load_scenario(s):
	if s == "fight":
		state = State.FIGHT
		start_fight()
	elif s == "career":
		state = State.CAREER
	elif s == "training":
		state = State.TRAINING
		start_training(0)
	elif s == "result_win":
		state = State.RESULT
		fight_result = "win"
		player_hp = 45
		opp_hp = 0
	elif s == "champion":
		state = State.CHAMPION
	elif s == "title_flow":
		state = State.TITLE

func start_fight():
	var opp = opponents[fight_index]
	player_max_hp = 100.0 + stamina_stat * 10.0
	player_hp = player_max_hp
	player_max_stamina = 100.0
	player_stamina = player_max_stamina
	opp_max_hp = opp["hp"]
	opp_hp = opp_max_hp
	opp_stamina = 100.0
	round_num = 1
	round_timer = 0.0
	fight_phase = "intro"
	phase_timer = 0.0
	opp_tell = ""
	opp_tell_timer = 0.0
	opp_cooldown = 1.5
	opp_pattern = []
	opp_pattern_idx = 0
	opp_pattern_timer = 0.0
	opp_attack_active = false
	opp_attack_type = ""
	combo_count = 0
	combo_timer = 0.0
	last_punch = ""
	message = "ROUND 1"
	message_timer = 1.5
	fight_result = ""
	fight_log = []
	player_action = ""
	player_action_timer = 0.0
	player_blocking = false
	player_dodging = ""
	counter_window = 0.0
	player_dodge_window = 0.0
	hit_flash = 0.0
	opp_hit_flash = 0.0
	screen_shake = 0.0
	generate_opp_pattern()

func generate_opp_pattern():
	opp_pattern = []
	var opp = opponents[fight_index]
	var count = 4 + fight_index * 2
	for i in range(count):
		var r = rng.randi() % 3
		if r == 0:
			opp_pattern.append("jab")
		elif r == 1:
			opp_pattern.append("hook")
		else:
			opp_pattern.append("upper")
	opp_pattern_idx = 0

func start_training(tt):
	training_type = tt
	training_score = 0
	training_phase = 0
	training_feedback = ""
	training_feedback_t = 0.0
	training_timer = 0.0
	training_beat = 0.0
	training_sequence = []
	training_input = []
	if tt == 0:
		training_target = 5
		training_timer = 0.0
	elif tt == 1:
		training_target = 8
		training_timer = 0.0
		training_beat = 0.0
	else:
		training_target = 6
		for i in range(6):
			training_sequence.append(rng.randi() % 4)
		training_timer = 0.0

func _input(event):
	if event is InputEventKey and event.pressed and not event.echo:
		var k = event.keycode
		handle_key(k)
	elif event is InputEventMouseButton and event.pressed:
		if event.button_index == MOUSE_BUTTON_LEFT:
			handle_click(event.position)
	elif event is InputEventMouseMotion:
		mouse_pos = event.position

func handle_key(k):
	if state == State.TITLE:
		if k == KEY_ENTER or k == KEY_SPACE:
			state = State.CAREER
	elif state == State.CAREER:
		if k == KEY_ENTER or k == KEY_SPACE:
			state = State.TRAINING
			start_training(0)
		elif k == KEY_1:
			state = State.TRAINING
			start_training(0)
		elif k == KEY_2:
			state = State.TRAINING
			start_training(1)
		elif k == KEY_3:
			state = State.TRAINING
			start_training(2)
	elif state == State.TRAINING:
		handle_training_key(k)
	elif state == State.FIGHT:
		handle_fight_key(k)
	elif state == State.RESULT:
		if k == KEY_ENTER or k == KEY_SPACE:
			advance_after_result()
	elif state == State.CHAMPION:
		if k == KEY_ENTER or k == KEY_SPACE:
			state = State.TITLE

func handle_training_key(k):
	if training_type == 0:
		# heavy bag: press SPACE when marker in zone
		if k == KEY_SPACE:
			var pos = fmod(training_timer, 1.5) / 1.5
			if pos > 0.4 and pos < 0.6:
				training_score += 1
				training_feedback = "PERFECT!"
				training_feedback_t = 0.6
			elif pos > 0.3 and pos < 0.7:
				training_score += 1
				training_feedback = "GOOD"
				training_feedback_t = 0.5
			else:
				training_feedback = "MISS"
				training_feedback_t = 0.5
			if training_score >= training_target:
				finish_training()
	elif training_type == 1:
		# speed bag: press SPACE on beat
		if k == KEY_SPACE:
			var beat_pos = fmod(training_beat, 0.8)
			if beat_pos < 0.15 or beat_pos > 0.65:
				training_score += 1
				training_feedback = "HIT!"
				training_feedback_t = 0.4
			else:
				training_feedback = "OFF BEAT"
				training_feedback_t = 0.4
			if training_score >= training_target:
				finish_training()
	elif training_type == 2:
		# jump rope: match sequence with arrow keys
		if training_phase < training_sequence.size():
			var expected = training_sequence[training_phase]
			var pressed = -1
			if k == KEY_LEFT: pressed = 0
			elif k == KEY_UP: pressed = 1
			elif k == KEY_RIGHT: pressed = 2
			elif k == KEY_DOWN: pressed = 3
			if pressed >= 0:
				if pressed == expected:
					training_score += 1
					training_feedback = "NICE"
					training_feedback_t = 0.4
				else:
					training_feedback = "WRONG"
					training_feedback_t = 0.4
				training_phase += 1
				if training_phase >= training_sequence.size():
					finish_training()

func finish_training():
	training_phase = 99
	training_feedback = "TRAINING COMPLETE!"
	training_feedback_t = 2.0
	if training_type == 0:
		power += 1
	elif training_type == 1:
		speed += 1
	else:
		stamina_stat += 1

func handle_fight_key(k):
	if fight_phase == "intro":
		return
	if fight_phase == "round_end":
		return
	if fight_phase == "fight_end":
		return
	if k == KEY_A:
		do_punch("jab")
	elif k == KEY_S:
		do_punch("hook")
	elif k == KEY_D:
		do_punch("upper")
	elif k == KEY_LEFT:
		do_dodge("high")
	elif k == KEY_RIGHT:
		do_dodge("low")
	elif k == KEY_DOWN:
		do_block()

func do_punch(ptype):
	if player_stamina < 10:
		message = "TOO TIRED!"
		message_timer = 0.6
		return
	if player_action_timer > 0:
		return
	var cost = 10.0
	var dmg = 0.0
	var speed_mod = 1.0
	if ptype == "jab":
		cost = 8.0
		dmg = 4.0 + power * 1.5
		speed_mod = 1.0
	elif ptype == "hook":
		cost = 14.0
		dmg = 7.0 + power * 2.0
		speed_mod = 0.8
	elif ptype == "upper":
		cost = 18.0
		dmg = 10.0 + power * 2.5
		speed_mod = 0.6
	if player_stamina < 30:
		dmg *= 0.6
	player_stamina -= cost
	player_action = ptype
	player_action_timer = 0.35 / speed_mod
	player_anim = 1.0
	# combo
	if combo_timer > 0 and last_punch != "" and last_punch != ptype:
		combo_count += 1
		dmg *= 1.0 + combo_count * 0.15
	else:
		combo_count = 0
	combo_timer = 1.2
	last_punch = ptype
	# check if opponent is attacking and we can counter
	if opp_attack_active and counter_window > 0:
		dmg *= 2.0
		message = "COUNTER!"
		message_timer = 0.8
		opp_attack_active = false
		opp_attack_windup = 0.0
	# check if opponent is in tell phase - hitting during tell is a counter
	if opp_tell != "" and opp_tell_timer > 0:
		dmg *= 1.5
		message = "COUNTER!"
		message_timer = 0.8
		opp_tell = ""
		opp_tell_timer = 0.0
		opp_cooldown = 1.0
	# apply damage
	opp_hp -= dmg
	opp_hit_flash = 0.3
	screen_shake = 0.15
	if opp_hp <= 0:
		opp_hp = 0
		end_fight("win")

func do_dodge(direction):
	if player_stamina < 8:
		return
	if player_action_timer > 0:
		return
	player_stamina -= 8.0
	player_dodging = direction
	player_action = "dodge_" + direction
	player_action_timer = 0.4
	player_anim = 0.5
	# check if dodging the right attack
	if opp_attack_active:
		var atk = opp_attack_type
		if (direction == "high" and atk == "hook") or (direction == "low" and atk == "upper") or (direction == "high" and atk == "jab"):
			message = "SLIP!"
			message_timer = 0.6
			opp_attack_active = false
			opp_attack_windup = 0.0
			counter_window = 0.8
			player_stamina += 5.0
		else:
			message = "MISSED DODGE"
			message_timer = 0.5

func do_block():
	if player_stamina < 5:
		return
	player_blocking = true
	player_action = "block"
	player_action_timer = 0.5
	player_stamina -= 5.0

func handle_click(pos):
	if state == State.TITLE:
		state = State.CAREER
	elif state == State.CAREER:
		state = State.TRAINING
		start_training(0)
	elif state == State.TRAINING:
		if training_phase == 99:
			state = State.FIGHT
			start_fight()
	elif state == State.RESULT:
		advance_after_result()
	elif state == State.CHAMPION:
		state = State.TITLE

func advance_after_result():
	if fight_result == "win":
		wins += 1
		rank -= 1
		fight_index += 1
		if fight_index >= opponents.size():
			state = State.CHAMPION
		else:
			state = State.CAREER
			training_done = false
	else:
		losses += 1
		state = State.CAREER

func end_fight(result):
	fight_result = result
	fight_phase = "fight_end"
	phase_timer = 0.0
	if result == "win":
		message = "VICTORY!"
	else:
		message = "DEFEAT"
	message_timer = 3.0

func _process(delta):
	t += delta
	if message_timer > 0:
		message_timer -= delta
	if hit_flash > 0:
		hit_flash -= delta
	if opp_hit_flash > 0:
		opp_hit_flash -= delta
	if screen_shake > 0:
		screen_shake -= delta
	if training_feedback_t > 0:
		training_feedback_t -= delta
	if player_action_timer > 0:
		player_action_timer -= delta
	if player_anim > 0:
		player_anim -= delta * 3.0
	if opp_anim > 0:
		opp_anim -= delta * 3.0
	if combo_timer > 0:
		combo_timer -= delta
	if counter_window > 0:
		counter_window -= delta
	if state == State.TRAINING:
		update_training(delta)
	elif state == State.FIGHT:
		update_fight(delta)
	queue_redraw()

func update_training(delta):
	if training_phase == 99:
		return
	training_timer += delta
	if training_type == 1:
		training_beat += delta

func update_fight(delta):
	if fight_phase == "intro":
		phase_timer += delta
		if phase_timer > 1.5:
			fight_phase = "fighting"
			phase_timer = 0.0
		return
	if fight_phase == "round_end":
		phase_timer += delta
		if phase_timer > 2.0:
			if round_num >= max_rounds:
				if player_hp > opp_hp:
					end_fight("win")
				elif opp_hp > player_hp:
					end_fight("loss")
				else:
					end_fight("draw")
			else:
				round_num += 1
				round_timer = 0.0
				player_stamina = min(player_max_stamina, player_stamina + 40.0)
				opp_stamina = min(100.0, opp_stamina + 40.0)
				fight_phase = "intro"
				phase_timer = 0.0
				message = "ROUND " + str(round_num)
				message_timer = 1.5
		return
	if fight_phase == "fight_end":
		phase_timer += delta
		if phase_timer > 2.5:
			state = State.RESULT
		return
	# fighting
	round_timer += delta
	player_stamina = min(player_max_stamina, player_stamina + delta * 4.0)
	opp_stamina = min(100.0, opp_stamina + delta * 3.0)
	if player_blocking and player_action_timer <= 0:
		player_blocking = false
	if player_dodging != "" and player_action_timer <= 0:
		player_dodging = ""
	# opponent AI
	if opp_tell != "":
		opp_tell_timer -= delta
		if opp_tell_timer <= 0:
			# attack launches
			opp_attack_active = true
			opp_attack_type = opp_tell
			opp_attack_windup = 0.35
			opp_tell = ""
			opp_anim = 1.0
	elif opp_attack_active:
		opp_attack_windup -= delta
		if opp_attack_windup <= 0:
			# resolve attack
			resolve_opp_attack()
			opp_attack_active = false
			opp_cooldown = 1.2 + rng.randf() * 0.8
	else:
		opp_cooldown -= delta
		if opp_cooldown <= 0 and opp_stamina > 15:
			# start tell
			var atk = opp_pattern[opp_pattern_idx % opp_pattern.size()]
			opp_pattern_idx += 1
			opp_tell = atk
			var opp = opponents[fight_index]
			opp_tell_timer = 0.9 * opp["tell_speed"]
			opp_stamina -= 12.0
	# round timer
	if round_timer >= round_length:
		fight_phase = "round_end"
		phase_timer = 0.0
		message = "ROUND OVER"
		message_timer = 2.0
	# check KO
	if player_hp <= 0:
		player_hp = 0
		end_fight("loss")

func resolve_opp_attack():
	var opp = opponents[fight_index]
	var dmg = 6.0 + opp["power"] * 2.0
	var atk = opp_attack_type
	# check player defense
	if player_blocking:
		dmg *= 0.3
		message = "BLOCKED"
		message_timer = 0.6
		player_stamina -= 10.0
	elif player_dodging != "":
		var dodged = false
		if player_dodging == "high" and (atk == "hook" or atk == "jab"):
			dodged = true
		elif player_dodging == "low" and atk == "upper":
			dodged = true
		if dodged:
			message = "SLIPPED!"
			message_timer = 0.6
			counter_window = 0.8
			return
		else:
			dmg *= 1.2
			message = "HIT!"
			message_timer = 0.6
	else:
		message = "HIT!"
		message_timer = 0.6
	player_hp -= dmg
	hit_flash = 0.3
	screen_shake = 0.2
	if player_hp <= 0:
		player_hp = 0
		end_fight("loss")

func _draw():
	var font = ThemeDB.fallback_font
	var shake = Vector2.ZERO
	if screen_shake > 0:
		shake = Vector2(rng.randf_range(-6, 6), rng.randf_range(-6, 6))
	draw_set_transform(shake, 0, Vector2.ONE)
	if state == State.TITLE:
		draw_title(font)
	elif state == State.CAREER:
		draw_career(font)
	elif state == State.TRAINING:
		draw_training(font)
	elif state == State.FIGHT:
		draw_fight(font)
	elif state == State.RESULT:
		draw_result(font)
	elif state == State.CHAMPION:
		draw_champion(font)
	draw_set_transform(Vector2.ZERO, 0, Vector2.ONE)

func draw_title(font):
	draw_texture_rect(RING_SVG, Rect2(0, 0, 1280, 720), false)
	# darken
	draw_rect(Rect2(0, 0, 1280, 720), Color(0, 0, 0, 0.35))
	# title
	var title = "RINGCRAFT"
	var tw = font.get_string_size(title, HORIZONTAL_ALIGNMENT_LEFT, -1, TITLE_FONT).x
	draw_string(font, Vector2(640 - tw / 2 + 4, 200 + 4), title, HORIZONTAL_ALIGNMENT_LEFT, -1, TITLE_FONT, Color(0, 0, 0, 0.6))
	draw_string(font, Vector2(640 - tw / 2, 200), title, HORIZONTAL_ALIGNMENT_LEFT, -1, TITLE_FONT, COL_GOLD)
	var sub = "THE SWEET SCIENCE"
	var sw = font.get_string_size(sub, HORIZONTAL_ALIGNMENT_LEFT, -1, 28).x
	draw_string(font, Vector2(640 - sw / 2, 250), sub, HORIZONTAL_ALIGNMENT_LEFT, -1, 28, COL_TEXT)
	# bell button
	var bell_rect = Rect2(540, 380, 200, 200)
	var pulse = 1.0 + sin(t * 3.0) * 0.05
	var br = Rect2(bell_rect.position + bell_rect.size * (1 - pulse) / 2, bell_rect.size * pulse)
	draw_texture_rect(BELL_SVG, br, false)
	# prompt
	var prompt = "PRESS ENTER OR CLICK THE BELL"
	var pw = font.get_string_size(prompt, HORIZONTAL_ALIGNMENT_LEFT, -1, 26).x
	draw_string(font, Vector2(640 - pw / 2, 640), prompt, HORIZONTAL_ALIGNMENT_LEFT, -1, 26, COL_GOLD)
	# boxer silhouettes
	draw_texture_rect(BOXER_SVG, Rect2(120, 380, 180, 260), false)
	draw_texture_rect(OPP_SVG, Rect2(980, 380, 180, 260), false)

func draw_career(font):
	draw_rect(Rect2(0, 0, 1280, 720), COL_BG)
	# header
	draw_rect(Rect2(0, 0, 1280, 80), COL_PANEL)
	draw_rect(Rect2(0, 78, 1280, 4), COL_GOLD)
	draw_string(font, Vector2(40, 52), "CAREER", HORIZONTAL_ALIGNMENT_LEFT, -1, 36, COL_GOLD)
	draw_string(font, Vector2(1000, 52), "RANK #" + str(rank), HORIZONTAL_ALIGNMENT_LEFT, -1, 28, COL_TEXT)
	# player card
	draw_panel(Rect2(40, 110, 560, 280))
	draw_texture_rect(BOXER_SVG, Rect2(60, 130, 140, 200), false)
	draw_string(font, Vector2(220, 160), player_name, HORIZONTAL_ALIGNMENT_LEFT, -1, 32, COL_GOLD)
	draw_string(font, Vector2(220, 200), "Record: " + str(wins) + "-" + str(losses), HORIZONTAL_ALIGNMENT_LEFT, -1, 24, COL_TEXT)
	draw_stat_bar(font, Vector2(220, 230), "POWER", power, 10, COL_RED)
	draw_stat_bar(font, Vector2(220, 270), "SPEED", speed, 10, COL_BLUE)
	draw_stat_bar(font, Vector2(220, 310), "STAMINA", stamina_stat, 10, COL_GREEN)
	# opponent card
	draw_panel(Rect2(640, 110, 600, 280))
	if fight_index < opponents.size():
		var opp = opponents[fight_index]
		draw_texture_rect(OPP_SVG, Rect2(660, 130, 140, 200), false)
		draw_string(font, Vector2(820, 160), "NEXT OPPONENT", HORIZONTAL_ALIGNMENT_LEFT, -1, 22, COL_DIM)
		draw_string(font, Vector2(820, 200), opp["name"], HORIZONTAL_ALIGNMENT_LEFT, -1, 32, COL_GOLD)
		draw_string(font, Vector2(820, 240), "Record: " + opp["record"], HORIZONTAL_ALIGNMENT_LEFT, -1, 24, COL_TEXT)
		draw_string(font, Vector2(820, 280), "Power: " + str(opp["power"]) + "  Speed: " + str(opp["speed"]), HORIZONTAL_ALIGNMENT_LEFT, -1, 24, COL_TEXT)
		draw_string(font, Vector2(820, 320), "HP: " + str(opp["hp"]), HORIZONTAL_ALIGNMENT_LEFT, -1, 24, COL_TEXT)
	# training options
	draw_string(font, Vector2(40, 440), "TRAINING", HORIZONTAL_ALIGNMENT_LEFT, -1, 32, COL_GOLD)
	draw_training_card(font, Rect2(40, 470, 380, 180), "HEAVY BAG", "Timing combos", "POWER +1", COL_RED, "1")
	draw_training_card(font, Rect2(450, 470, 380, 180), "SPEED BAG", "Rhythm clicking", "SPEED +1", COL_BLUE, "2")
	draw_training_card(font, Rect2(860, 470, 380, 180), "JUMP ROPE", "Pattern matching", "STAMINA +1", COL_GREEN, "3")
	# prompt
	draw_string(font, Vector2(40, 700), "Press 1/2/3 to train, ENTER to fight", HORIZONTAL_ALIGNMENT_LEFT, -1, 22, COL_DIM)

func draw_training_card(font, rect, title, desc, reward, col, key):
	draw_panel(rect)
	draw_rect(Rect2(rect.position.x, rect.position.y, 8, rect.size.y), col)
	draw_string(font, Vector2(rect.position.x + 24, rect.position.y + 44), title, HORIZONTAL_ALIGNMENT_LEFT, -1, 28, COL_GOLD)
	draw_string(font, Vector2(rect.position.x + 24, rect.position.y + 84), desc, HORIZONTAL_ALIGNMENT_LEFT, -1, 22, COL_TEXT)
	draw_string(font, Vector2(rect.position.x + 24, rect.position.y + 124), reward, HORIZONTAL_ALIGNMENT_LEFT, -1, 24, col)
	draw_string(font, Vector2(rect.position.x + rect.size.x - 50, rect.position.y + 44), "[" + key + "]", HORIZONTAL_ALIGNMENT_LEFT, -1, 24, COL_DIM)

func draw_stat_bar(font, pos, label, val, maxv, col):
	draw_string(font, pos + Vector2(0, 0), label, HORIZONTAL_ALIGNMENT_LEFT, -1, 20, COL_DIM)
	var bx = pos.x + 110
	for i in range(maxv):
		var c = col if i < val else COL_PANEL_LIGHT
		draw_rect(Rect2(bx + i * 26, pos.y - 16, 22, 20), c)

func draw_panel(rect):
	draw_rect(rect, COL_PANEL)
	draw_rect(rect, COL_GOLD_DARK, false, 3)
	draw_rect(Rect2(rect.position.x + 4, rect.position.y + 4, rect.size.x - 8, 4), COL_GOLD)

func draw_training(font):
	draw_rect(Rect2(0, 0, 1280, 720), COL_BG)
	draw_rect(Rect2(0, 0, 1280, 80), COL_PANEL)
	draw_rect(Rect2(0, 78, 1280, 4), COL_GOLD)
	var names = ["HEAVY BAG", "SPEED BAG", "JUMP ROPE"]
	draw_string(font, Vector2(40, 52), "TRAINING: " + names[training_type], HORIZONTAL_ALIGNMENT_LEFT, -1, 36, COL_GOLD)
	draw_string(font, Vector2(1000, 52), "SCORE: " + str(training_score) + "/" + str(training_target), HORIZONTAL_ALIGNMENT_LEFT, -1, 28, COL_TEXT)
	if training_type == 0:
		draw_heavy_bag(font)
	elif training_type == 1:
		draw_speed_bag(font)
	else:
		draw_jump_rope(font)
	if training_feedback_t > 0:
		var fw = font.get_string_size(training_feedback, HORIZONTAL_ALIGNMENT_LEFT, -1, 48).x
		draw_string(font, Vector2(640 - fw / 2, 200), training_feedback, HORIZONTAL_ALIGNMENT_LEFT, -1, 48, COL_GOLD)
	if training_phase == 99:
		draw_string(font, Vector2(440, 640), "CLICK OR PRESS ENTER TO FIGHT", HORIZONTAL_ALIGNMENT_LEFT, -1, 28, COL_GOLD)

func draw_heavy_bag(font):
	# bag
	var bag_x = 640
	draw_rect(Rect2(bag_x - 60, 200, 120, 300), Color("#5a3a22"))
	draw_rect(Rect2(bag_x - 60, 200, 120, 300), Color("#3a2212"), false, 4)
	draw_rect(Rect2(bag_x - 60, 200, 120, 30), Color("#8a6a24"))
	draw_rect(Rect2(bag_x - 60, 470, 120, 30), Color("#8a6a24"))
	draw_line(Vector2(bag_x, 100), Vector2(bag_x, 200), Color("#8a8aa0"), 6)
	# timing bar
	var bar_rect = Rect2(340, 560, 600, 50)
	draw_rect(bar_rect, COL_PANEL)
	draw_rect(bar_rect, COL_GOLD_DARK, false, 3)
	var pos = fmod(training_timer, 1.5) / 1.5
	# zone
	draw_rect(Rect2(bar_rect.position.x + 600 * 0.4, bar_rect.position.y, 600 * 0.2, 50), Color(COL_GREEN, 0.4))
	draw_rect(Rect2(bar_rect.position.x + 600 * 0.3, bar_rect.position.y, 600 * 0.4, 50), Color(COL_GOLD, 0.2))
	# marker
	draw_rect(Rect2(bar_rect.position.x + 600 * pos - 6, bar_rect.position.y - 10, 12, 70), COL_RED)
	draw_string(font, Vector2(340, 650), "Press SPACE when marker is in the green zone", HORIZONTAL_ALIGNMENT_LEFT, -1, 24, COL_TEXT)

func draw_speed_bag(font):
	var cx = 640
	var cy = 320
	# bag
	var swing = sin(training_beat * 8.0) * 0.3
	draw_set_transform(Vector2(cx, cy - 100), swing, Vector2.ONE)
	draw_rect(Rect2(-40, 0, 80, 120), Color("#8a1f2e"))
	draw_rect(Rect2(-40, 0, 80, 120), Color("#5a1220"), false, 4)
	draw_rect(Rect2(-40, 0, 80, 20), Color("#c9a24a"))
	draw_set_transform(Vector2.ZERO, 0, Vector2.ONE)
	draw_line(Vector2(cx, 100), Vector2(cx, cy - 100), Color("#8a8aa0"), 6)
	# beat indicator
	var beat_pos = fmod(training_beat, 0.8) / 0.8
	var ring_r = 80 + beat_pos * 40
	draw_arc(Vector2(cx, cy + 100), ring_r, 0, TAU, 32, Color(COL_GOLD, 1.0 - beat_pos), 6)
	draw_circle(Vector2(cx, cy + 100), 30, COL_GOLD if beat_pos < 0.15 else COL_PANEL_LIGHT)
	draw_string(font, Vector2(340, 650), "Press SPACE on the beat (when ring is small)", HORIZONTAL_ALIGNMENT_LEFT, -1, 24, COL_TEXT)

func draw_jump_rope(font):
	var cx = 640
	var cy = 300
	# rope arc
	var rope_phase = fmod(training_timer, 1.0)
	draw_arc(Vector2(cx, cy), 200, PI + 0.3, TAU - 0.3, 32, COL_GOLD, 6)
	# boxer
	draw_texture_rect(BOXER_SVG, Rect2(cx - 80, cy - 60, 160, 240), false)
	# sequence display
	var seq_y = 560
	var start_x = 640 - training_sequence.size() * 50
	for i in range(training_sequence.size()):
		var x = start_x + i * 100
		var col = COL_PANEL_LIGHT
		if i < training_phase:
			col = COL_GREEN
		elif i == training_phase:
			col = COL_GOLD
		draw_rect(Rect2(x, seq_y, 80, 80), col)
		draw_rect(Rect2(x, seq_y, 80, 80), COL_GOLD_DARK, false, 3)
		var arrow = ["<", "^", ">", "v"][training_sequence[i]]
		draw_string(font, Vector2(x + 28, seq_y + 54), arrow, HORIZONTAL_ALIGNMENT_LEFT, -1, 40, COL_BG)
	draw_string(font, Vector2(340, 680), "Match the arrow sequence with arrow keys", HORIZONTAL_ALIGNMENT_LEFT, -1, 24, COL_TEXT)

func draw_fight(font):
	draw_texture_rect(RING_SVG, Rect2(0, 0, 1280, 720), false)
	draw_rect(Rect2(0, 0, 1280, 720), Color(0, 0, 0, 0.25))
	# fighters
	var p_off = Vector2.ZERO
	if player_anim > 0:
		p_off = Vector2(30 * player_anim, 0)
	if player_dodging == "high":
		p_off = Vector2(-20, -30)
	elif player_dodging == "low":
		p_off = Vector2(-20, 30)
	var o_off = Vector2.ZERO
	if opp_anim > 0:
		o_off = Vector2(-30 * opp_anim, 0)
	# player
	var p_col = Color.WHITE
	if hit_flash > 0:
		p_col = Color(1, 0.4, 0.4)
	draw_texture_rect(BOXER_SVG, Rect2(280 + p_off.x, 340 + p_off.y, 200, 290), false, p_col)
	# opponent
	var o_col = Color.WHITE
	if opp_hit_flash > 0:
		o_col = Color(1, 0.4, 0.4)
	draw_texture_rect(OPP_SVG, Rect2(800 + o_off.x, 340 + o_off.y, 200, 290), false, o_col)
	# opponent tell indicator
	if opp_tell != "":
		var tell_col = COL_ORANGE
		var tell_text = ""
		if opp_tell == "jab":
			tell_text = "JAB!"
		elif opp_tell == "hook":
			tell_text = "HOOK!"
		else:
			tell_text = "UPPER!"
		var tw = font.get_string_size(tell_text, HORIZONTAL_ALIGNMENT_LEFT, -1, 40).x
		draw_rect(Rect2(900 - tw / 2 - 20, 260, tw + 40, 60), Color(0, 0, 0, 0.7))
		draw_rect(Rect2(900 - tw / 2 - 20, 260, tw + 40, 60), tell_col, false, 4)
		draw_string(font, Vector2(900 - tw / 2, 305), tell_text, HORIZONTAL_ALIGNMENT_LEFT, -1, 40, tell_col)
		# tell bar
		var opp = opponents[fight_index]
		var ratio = opp_tell_timer / (0.9 * opp["tell_speed"])
		draw_rect(Rect2(800, 330, 200, 12), COL_PANEL)
		draw_rect(Rect2(800, 330, 200 * ratio, 12), tell_col)
	if opp_attack_active:
		draw_rect(Rect2(800, 340, 200, 290), Color(1, 0.3, 0.3, 0.3))
	# HUD
	draw_fight_hud(font)
	# message
	if message_timer > 0:
		var mw = font.get_string_size(message, HORIZONTAL_ALIGNMENT_LEFT, -1, 56).x
		draw_rect(Rect2(640 - mw / 2 - 30, 180, mw + 60, 80), Color(0, 0, 0, 0.7))
		draw_string(font, Vector2(640 - mw / 2, 240), message, HORIZONTAL_ALIGNMENT_LEFT, -1, 56, COL_GOLD)
	# combo
	if combo_count > 0 and combo_timer > 0:
		draw_string(font, Vector2(280, 300), "COMBO x" + str(combo_count + 1), HORIZONTAL_ALIGNMENT_LEFT, -1, 32, COL_ORANGE)
	# controls
	draw_string(font, Vector2(40, 700), "A: Jab  S: Hook  D: Uppercut  LEFT: Dodge High  RIGHT: Dodge Low  DOWN: Block", HORIZONTAL_ALIGNMENT_LEFT, -1, 20, COL_DIM)

func draw_fight_hud(font):
	# player HP
	draw_rect(Rect2(40, 30, 400, 30), COL_PANEL)
	draw_rect(Rect2(40, 30, 400 * (player_hp / player_max_hp), 30), COL_GREEN)
	draw_rect(Rect2(40, 30, 400, 30), COL_GOLD_DARK, false, 3)
	draw_string(font, Vector2(40, 24), player_name, HORIZONTAL_ALIGNMENT_LEFT, -1, 22, COL_TEXT)
	# player stamina
	draw_rect(Rect2(40, 70, 400, 18), COL_PANEL)
	draw_rect(Rect2(40, 70, 400 * (player_stamina / player_max_stamina), 18), COL_GOLD)
	draw_rect(Rect2(40, 70, 400, 18), COL_GOLD_DARK, false, 2)
	# opponent HP
	draw_rect(Rect2(840, 30, 400, 30), COL_PANEL)
	draw_rect(Rect2(840 + 400 * (1 - opp_hp / opp_max_hp), 30, 400 * (opp_hp / opp_max_hp), 30), COL_RED)
	draw_rect(Rect2(840, 30, 400, 30), COL_GOLD_DARK, false, 3)
	var opp = opponents[fight_index]
	draw_string(font, Vector2(840, 24), opp["name"], HORIZONTAL_ALIGNMENT_LEFT, -1, 22, COL_TEXT)
	# round info
	draw_rect(Rect2(540, 30, 200, 60), COL_PANEL)
	draw_rect(Rect2(540, 30, 200, 60), COL_GOLD_DARK, false, 3)
	var rt = "ROUND " + str(round_num) + "/" + str(max_rounds)
	var rtw = font.get_string_size(rt, HORIZONTAL_ALIGNMENT_LEFT, -1, 24).x
	draw_string(font, Vector2(640 - rtw / 2, 58), rt, HORIZONTAL_ALIGNMENT_LEFT, -1, 24, COL_GOLD)
	var time_left = max(0, round_length - round_timer)
	var ttw = font.get_string_size(str(int(time_left)), HORIZONTAL_ALIGNMENT_LEFT, -1, 28).x
	draw_string(font, Vector2(640 - ttw / 2, 84), str(int(time_left)), HORIZONTAL_ALIGNMENT_LEFT, -1, 28, COL_TEXT)

func draw_result(font):
	draw_rect(Rect2(0, 0, 1280, 720), COL_BG)
	# spotlight
	draw_circle(Vector2(640, 300), 400, Color(COL_GOLD, 0.05))
	var title = "VICTORY" if fight_result == "win" else "DEFEAT"
	var col = COL_GOLD if fight_result == "win" else COL_RED
	var tw = font.get_string_size(title, HORIZONTAL_ALIGNMENT_LEFT, -1, 96).x
	draw_string(font, Vector2(640 - tw / 2, 240), title, HORIZONTAL_ALIGNMENT_LEFT, -1, 96, col)
	# boxer
	if fight_result == "win":
		draw_texture_rect(BOXER_SVG, Rect2(540, 280, 200, 290), false)
	else:
		draw_texture_rect(OPP_SVG, Rect2(540, 280, 200, 290), false)
	# stats
	var opp = opponents[fight_index]
	draw_string(font, Vector2(440, 620), "vs " + opp["name"], HORIZONTAL_ALIGNMENT_LEFT, -1, 28, COL_TEXT)
	draw_string(font, Vector2(440, 660), "Record: " + str(wins) + "-" + str(losses), HORIZONTAL_ALIGNMENT_LEFT, -1, 24, COL_DIM)
	draw_string(font, Vector2(440, 700), "Press ENTER to continue", HORIZONTAL_ALIGNMENT_LEFT, -1, 24, COL_GOLD)

func draw_champion(font):
	draw_rect(Rect2(0, 0, 1280, 720), COL_BG)
	# gold rays
	for i in range(12):
		var a = i * TAU / 12 + t * 0.2
		var p1 = Vector2(640, 300) + Vector2(cos(a), sin(a)) * 200
		var p2 = Vector2(640, 300) + Vector2(cos(a), sin(a)) * 600
		draw_line(p1, p2, Color(COL_GOLD, 0.1), 40)
	draw_circle(Vector2(640, 300), 180, Color(COL_GOLD, 0.15))
	draw_texture_rect(BOXER_SVG, Rect2(540, 200, 200, 290), false)
	var title = "CHAMPION!"
	var tw = font.get_string_size(title, HORIZONTAL_ALIGNMENT_LEFT, -1, 80).x
	draw_string(font, Vector2(640 - tw / 2, 160), title, HORIZONTAL_ALIGNMENT_LEFT, -1, 80, COL_GOLD)
	draw_string(font, Vector2(440, 560), "You conquered the ranks!", HORIZONTAL_ALIGNMENT_LEFT, -1, 32, COL_TEXT)
	draw_string(font, Vector2(440, 620), "Final Record: " + str(wins) + "-" + str(losses), HORIZONTAL_ALIGNMENT_LEFT, -1, 28, COL_GOLD)
	draw_string(font, Vector2(440, 680), "Press ENTER to return to title", HORIZONTAL_ALIGNMENT_LEFT, -1, 24, COL_DIM)