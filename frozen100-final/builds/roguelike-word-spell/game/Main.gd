extends Node2D

const WIZARD_SVG = preload("res://assets/authored/wizard.svg")
const ENEMY_SVG = preload("res://assets/authored/enemy.svg")
const TILE_SVG = preload("res://assets/authored/tile_frame.svg")
const BG_SVG = preload("res://assets/authored/dungeon_bg.svg")

const SCREEN_W = 1280
const SCREEN_H = 720

const LETTER_POOL = "EEEEAAAIIIOOOUUNNRRTTLLSSDDGGBCMPFHVWYKJXQZ"
const VOWELS = "AEIOU"

const ELEMENT_WORDS = {
	"fire": "burn", "flame": "burn", "burn": "burn", "ember": "burn",
	"ice": "freeze", "frost": "freeze", "cold": "freeze", "snow": "freeze",
	"heal": "heal", "cure": "heal", "mend": "heal", "life": "heal",
	"bolt": "shock", "shock": "shock", "zap": "shock", "storm": "shock",
}

const COMMON_WORDS = [
	"the","and","for","are","but","not","you","all","can","had","her","was","one","our","out",
	"day","get","has","him","his","how","man","new","now","old","see","two","way","who","boy",
	"did","its","let","put","say","she","too","use","that","with","have","this","will","your",
	"from","they","know","want","been","good","much","some","time","very","when","come","here",
	"just","like","long","make","many","over","such","take","than","them","well","were","what",
	"fire","ice","heal","bolt","flame","frost","cure","zap","storm","ember","life","mend",
	"cat","dog","run","hit","big","red","sun","sky","sea","ice","arm","leg","eye","ear","toe",
	"war","win","lose","fear","hope","dark","light","star","moon","gold","iron","stone","wind",
	"rain","snow","leaf","tree","root","seed","grow","bloom","burn","freeze","shock","heal",
	"spell","magic","power","sword","shield","armor","potion","scroll","wand","staff","rune",
	"dragon","wizard","knight","castle","tower","dungeon","cave","forest","river","mountain",
	"strong","weak","fast","slow","brave","wise","dark","bright","cold","warm","sharp","dull",
	"attack","defend","strike","block","dodge","parry","slash","pierce","crush","smash",
	"ancient","mystic","arcane","divine","cursed","blessed","hidden","secret","forbidden",
]

var screen = "title"
var rng = RandomNumberGenerator.new()
var seed_val = 12345

var player_hp = 30
var player_max_hp = 30
var player_gold = 0
var floor_num = 1
var longest_word = ""
var score = 0

var tile_pool = []
var hand = []
var spelling = []
var selected_tile_idx = -1
var dragging = false
var drag_pos = Vector2.ZERO
var drag_tile = null

var enemy = {}
var enemy_attack_timer = 0
var enemy_max_timer = 3
var turn_count = 0
var combat_log = []
var log_timer = 0

var reward_options = []
var reward_chosen = false
var map_nodes = []
var current_node = 0
var map_path = []

var anim_t = 0.0
var shake = 0.0
var flash = 0.0
var flash_color = Color.WHITE
var particles = []

var buttons = []

func _ready():
	var args = OS.get_cmdline_user_args()
	var scenario = ""
	for i in range(args.size()):
		if args[i] == "--scenario" and i + 1 < args.size():
			scenario = args[i + 1]
	rng.seed = seed_val
	_init_pool()
	if scenario == "battle":
		_start_run()
		_start_combat()
	elif scenario == "reward":
		_start_run()
		floor_num = 3
		_show_reward()
	elif scenario == "map":
		_start_run()
		_show_map()
	elif scenario == "boss":
		_start_run()
		floor_num = 8
		_start_combat()
		enemy = _make_enemy("boss")
	elif scenario == "death":
		_start_run()
		player_hp = 1
		_start_combat()
	else:
		screen = "title"

func _init_pool():
	tile_pool = []
	var base = "EEEEAAAIIIOOOUUNNRRTTLLSSDDGGBCMPFHVWY"
	for i in range(base.length()):
		tile_pool.append({"letter": base[i], "golden": false, "bonus": ""})

func _start_run():
	player_hp = 30
	player_max_hp = 30
	player_gold = 0
	floor_num = 1
	longest_word = ""
	score = 0
	_init_pool()
	_start_combat()

func _make_enemy(kind):
	var e = {"name": "Slime", "hp": 20, "max_hp": 20, "atk": 4, "kind": kind, "burn": 0, "freeze": 0}
	if kind == "goblin":
		e = {"name": "Goblin", "hp": 28, "max_hp": 28, "atk": 6, "kind": kind, "burn": 0, "freeze": 0}
	elif kind == "skeleton":
		e = {"name": "Skeleton", "hp": 36, "max_hp": 36, "atk": 8, "kind": kind, "burn": 0, "freeze": 0}
	elif kind == "wraith":
		e = {"name": "Wraith", "hp": 44, "max_hp": 44, "atk": 10, "kind": kind, "burn": 0, "freeze": 0}
	elif kind == "boss":
		e = {"name": "Archlich", "hp": 90, "max_hp": 90, "atk": 14, "kind": kind, "burn": 0, "freeze": 0}
	return e

func _start_combat():
	screen = "combat"
	spelling = []
	selected_tile_idx = -1
	dragging = false
	drag_tile = null
	turn_count = 0
	combat_log = []
	log_timer = 0
	enemy_attack_timer = 3
	enemy_max_timer = 3
	var kinds = ["slime", "goblin", "skeleton", "wraith"]
	var kind = kinds[min(floor_num - 1, kinds.size() - 1)]
	if floor_num >= 8:
		kind = "boss"
	enemy = _make_enemy(kind)
	_draw_hand()

func _draw_hand():
	hand = []
	var pool_copy = tile_pool.duplicate()
	pool_copy.shuffle()
	for i in range(min(7, pool_copy.size())):
		hand.append(pool_copy[i])

func _show_reward():
	screen = "reward"
	reward_options = []
	reward_chosen = false
	var opts = []
	var letters = "AEIOURSTLN"
	for i in range(3):
		var l = letters[rng.randi() % letters.length()]
		var golden = rng.randf() < 0.3
		opts.append({"type": "tile", "letter": l, "golden": golden, "desc": "Add tile " + l + (" (golden)" if golden else "")})
	opts.append({"type": "upgrade", "desc": "Upgrade a random tile to golden"})
	opts.append({"type": "remove", "desc": "Remove a weak tile from pool"})
	opts.append({"type": "heal", "desc": "Restore 10 HP"})
	opts.shuffle()
	reward_options = opts.slice(0, 3)

func _show_map():
	screen = "map"
	map_nodes = []
	for i in range(5):
		var row = []
		for j in range(3):
			row.append({"type": ["combat", "rest", "shop"][rng.randi() % 3], "visited": false})
		map_nodes.append(row)
	current_node = 0

func _process(delta):
	anim_t += delta
	if shake > 0:
		shake = max(0, shake - delta * 8)
	if flash > 0:
		flash = max(0, flash - delta * 3)
	for p in particles:
		p.pos += p.vel * delta
		p.vel.y += 400 * delta
		p.life -= delta
	particles = particles.filter(func(p): return p.life > 0)
	if log_timer > 0:
		log_timer -= delta
	queue_redraw()

func _add_log(msg):
	combat_log.append(msg)
	if combat_log.size() > 4:
		combat_log.pop_front()
	log_timer = 2.0

func _spawn_particles(pos, color, count):
	for i in range(count):
		var ang = rng.randf() * TAU
		var spd = 100 + rng.randf() * 200
		particles.append({"pos": pos, "vel": Vector2(cos(ang), sin(ang)) * spd, "life": 0.6 + rng.randf() * 0.4, "color": color})

func _input(event):
	if event is InputEventKey and event.pressed and not event.echo:
		if event.keycode == KEY_ESCAPE:
			if screen == "combat" or screen == "reward" or screen == "map":
				screen = "title"
			return
		if screen == "title" and (event.keycode == KEY_ENTER or event.keycode == KEY_SPACE):
			_start_run()
			return
		if screen == "combat":
			if event.keycode == KEY_BACKSPACE and spelling.size() > 0:
				var t = spelling.pop_back()
				hand.append(t)
				return
			if event.keycode == KEY_ENTER or event.keycode == KEY_SPACE:
				_cast_spell()
				return
			var ch = char(event.keycode)
			if ch.length() == 1 and ch >= "A" and ch <= "Z":
				_select_letter(ch)
				return
		if screen == "reward":
			if event.keycode == KEY_1:
				_pick_reward(0)
			elif event.keycode == KEY_2:
				_pick_reward(1)
			elif event.keycode == KEY_3:
				_pick_reward(2)
			return
		if screen == "gameover" or screen == "victory":
			if event.keycode == KEY_ENTER or event.keycode == KEY_SPACE:
				screen = "title"
			return
	if event is InputEventMouseButton:
		if event.button_index == MOUSE_BUTTON_LEFT:
			if event.pressed:
				_handle_click(event.position)
			else:
				_handle_release(event.position)
	if event is InputEventMouseMotion:
		if dragging:
			drag_pos = event.position

func _select_letter(ch):
	for i in range(hand.size()):
		if hand[i].letter == ch:
			spelling.append(hand[i])
			hand.remove_at(i)
			return

func _handle_click(pos):
	if screen == "title":
		if Rect2(490, 440, 300, 70).has_point(pos):
			_start_run()
		return
	if screen == "combat":
		for i in range(hand.size()):
			var r = _hand_rect(i)
			if r.has_point(pos):
				dragging = true
				drag_tile = hand[i]
				selected_tile_idx = i
				drag_pos = pos
				return
		for i in range(spelling.size()):
			var r = _spell_rect(i)
			if r.has_point(pos):
				var t = spelling[i]
				spelling.remove_at(i)
				hand.append(t)
				return
		if Rect2(490, 400, 300, 70).has_point(pos):
			_cast_spell()
			return
		return
	if screen == "reward":
		for i in range(reward_options.size()):
			var r = Rect2(240 + i * 280, 280, 240, 260)
			if r.has_point(pos):
				_pick_reward(i)
				return
		return
	if screen == "map":
		for i in range(map_nodes.size()):
			for j in range(map_nodes[i].size()):
				var r = Rect2(340 + j * 220, 140 + i * 100, 160, 70)
				if r.has_point(pos):
					_enter_node(i, j)
					return
		return
	if screen == "gameover" or screen == "victory":
		if Rect2(490, 560, 300, 70).has_point(pos):
			screen = "title"
		return

func _handle_release(pos):
	if dragging and drag_tile != null:
		if Rect2(240, 340, 800, 100).has_point(pos):
			spelling.append(drag_tile)
			hand.remove_at(selected_tile_idx)
		dragging = false
		drag_tile = null
		selected_tile_idx = -1

func _hand_rect(i):
	var total = hand.size()
	var w = 90
	var gap = 12
	var total_w = total * w + (total - 1) * gap
	var start_x = (SCREEN_W - total_w) / 2
	return Rect2(start_x + i * (w + gap), 580, w, 100)

func _spell_rect(i):
	var total = spelling.size()
	var w = 90
	var gap = 12
	var total_w = total * w + (total - 1) * gap
	var start_x = (SCREEN_W - total_w) / 2
	return Rect2(start_x + i * (w + gap), 350, w, 100)

func _cast_spell():
	if spelling.size() < 3:
		_add_log("Word too short! Need 3+ letters.")
		shake = 0.3
		return
	var word = ""
	for t in spelling:
		word += t.letter
	word = word.to_lower()
	if not _is_valid_word(word):
		_add_log("'" + word.to_upper() + "' fizzles!")
		shake = 0.5
		flash = 0.5
		flash_color = Color(0.5, 0.5, 0.5)
		_end_turn()
		return
	var dmg = spelling.size() * 4
	var golden_count = 0
	for t in spelling:
		if t.golden:
			golden_count += 1
	dmg += golden_count * 4
	var elem = ""
	for k in ELEMENT_WORDS:
		if word.contains(k):
			elem = ELEMENT_WORDS[k]
			break
	if word.length() > longest_word.length():
		longest_word = word.to_upper()
	_add_log("Cast " + word.to_upper() + " for " + str(dmg) + " dmg!")
	enemy.hp -= dmg
	shake = 0.4
	flash = 0.6
	flash_color = Color(1, 0.8, 0.3)
	_spawn_particles(Vector2(900, 280), Color(1, 0.8, 0.3), 20)
	if elem == "burn":
		enemy.burn = 3
		_add_log("BURN! Enemy takes fire damage.")
	elif elem == "freeze":
		enemy.freeze = 2
		_add_log("FREEZE! Enemy slowed.")
	elif elem == "heal":
		player_hp = min(player_max_hp, player_hp + 8)
		_add_log("HEAL! Restored 8 HP.")
	elif elem == "shock":
		enemy.hp -= 6
		_add_log("SHOCK! Extra 6 damage.")
	spelling = []
	_draw_hand()
	if enemy.hp <= 0:
		_win_combat()
		return
	_end_turn()

func _is_valid_word(word):
	if word.length() < 3:
		return false
	for w in COMMON_WORDS:
		if w == word:
			return true
	return false

func _end_turn():
	turn_count += 1
	if enemy.burn > 0:
		enemy.hp -= 3
		enemy.burn -= 1
		_add_log("Burn deals 3 damage.")
	if enemy.hp <= 0:
		_win_combat()
		return
	if enemy.freeze > 0:
		enemy.freeze -= 1
		_add_log("Enemy frozen, skips attack.")
		enemy_attack_timer = enemy_max_timer
		return
	enemy_attack_timer -= 1
	if enemy_attack_timer <= 0:
		player_hp -= enemy.atk
		shake = 0.6
		flash = 0.5
		flash_color = Color(1, 0.2, 0.2)
		_spawn_particles(Vector2(380, 280), Color(1, 0.2, 0.2), 15)
		_add_log(enemy.name + " hits for " + str(enemy.atk) + "!")
		enemy_attack_timer = enemy_max_timer
		if player_hp <= 0:
			player_hp = 0
			_game_over()
			return

func _win_combat():
	player_gold += 10 + floor_num * 5
	score += 100 * floor_num
	_add_log("Victory! +" + str(10 + floor_num * 5) + " gold")
	floor_num += 1
	if floor_num > 8:
		screen = "victory"
		score += 1000
		return
	_show_reward()

func _game_over():
	screen = "gameover"
	score = floor_num * 100 + longest_word.length() * 50

func _pick_reward(idx):
	if reward_chosen or idx >= reward_options.size():
		return
	reward_chosen = true
	var opt = reward_options[idx]
	if opt.type == "tile":
		tile_pool.append({"letter": opt.letter, "golden": opt.golden, "bonus": ""})
	elif opt.type == "upgrade":
		for t in tile_pool:
			if not t.golden:
				t.golden = true
				break
	elif opt.type == "remove":
		if tile_pool.size() > 10:
			tile_pool.pop_back()
	elif opt.type == "heal":
		player_hp = min(player_max_hp, player_hp + 10)
	_show_map()

func _enter_node(i, j):
	var node = map_nodes[i][j]
	if node.type == "combat":
		_start_combat()
	elif node.type == "rest":
		player_hp = min(player_max_hp, player_hp + 15)
		_add_log("Rested. +15 HP")
		_show_reward()
	elif node.type == "shop":
		player_gold += 20
		_show_reward()

func _draw():
	var font = ThemeDB.fallback_font
	draw_set_transform(Vector2(0, 0), 0, Vector2(1, 1))
	if shake > 0:
		var off = Vector2(rng.randf_range(-1, 1), rng.randf_range(-1, 1)) * shake * 20
		draw_set_transform(off, 0, Vector2(1, 1))
	draw_texture_rect(BG_SVG, Rect2(0, 0, SCREEN_W, SCREEN_H), false)
	if screen == "title":
		_draw_title(font)
	elif screen == "combat":
		_draw_combat(font)
	elif screen == "reward":
		_draw_reward(font)
	elif screen == "map":
		_draw_map(font)
	elif screen == "gameover":
		_draw_gameover(font)
	elif screen == "victory":
		_draw_victory(font)
	if flash > 0:
		draw_rect(Rect2(0, 0, SCREEN_W, SCREEN_H), Color(flash_color.r, flash_color.g, flash_color.b, flash * 0.4))
	for p in particles:
		var a = clamp(p.life, 0, 1)
		draw_circle(p.pos, 6 * a, Color(p.color.r, p.color.g, p.color.b, a))
	draw_set_transform(Vector2(0, 0), 0, Vector2(1, 1))

func _draw_title(font):
	var bob = sin(anim_t * 2) * 8
	draw_texture_rect(WIZARD_SVG, Rect2(540, 120 + bob, 200, 260), false)
	draw_string(font, Vector2(0, 90), "WORD SPELL", HORIZONTAL_ALIGNMENT_CENTER, SCREEN_W, 72, Color(1, 0.85, 0.3))
	draw_string(font, Vector2(0, 140), "A Word-Forming Roguelike", HORIZONTAL_ALIGNMENT_CENTER, SCREEN_W, 28, Color(0.8, 0.7, 1))
	var letters = "WORDSPELL"
	for i in range(letters.length()):
		var x = 340 + i * 70
		var y = 400 + sin(anim_t * 3 + i * 0.5) * 10
		draw_texture_rect(TILE_SVG, Rect2(x, y, 60, 60), false)
		draw_string(font, Vector2(x, y + 44), letters[i], HORIZONTAL_ALIGNMENT_CENTER, 60, 32, Color(0.2, 0.1, 0.05))
	var btn = Rect2(490, 440, 300, 70)
	draw_rect(btn, Color(0.4, 0.25, 0.7))
	draw_rect(btn, Color(1, 0.85, 0.3), false, 4)
	draw_string(font, Vector2(490, 490), "START RUN", HORIZONTAL_ALIGNMENT_CENTER, 300, 36, Color(1, 1, 1))
	draw_string(font, Vector2(0, 560), "Drag tiles to spell words. Longer = more damage.", HORIZONTAL_ALIGNMENT_CENTER, SCREEN_W, 22, Color(0.7, 0.65, 0.85))
	draw_string(font, Vector2(0, 595), "Type letters or click tiles. ENTER to cast.", HORIZONTAL_ALIGNMENT_CENTER, SCREEN_W, 22, Color(0.7, 0.65, 0.85))
	draw_string(font, Vector2(0, 630), "Fire burns, Ice freezes, Heal restores.", HORIZONTAL_ALIGNMENT_CENTER, SCREEN_W, 22, Color(0.7, 0.65, 0.85))

func _draw_combat(font):
	draw_string(font, Vector2(30, 50), "FLOOR " + str(floor_num), HORIZONTAL_ALIGNMENT_LEFT, 300, 32, Color(1, 0.85, 0.3))
	draw_string(font, Vector2(30, 90), "HP " + str(player_hp) + "/" + str(player_max_hp), HORIZONTAL_ALIGNMENT_LEFT, 300, 26, Color(1, 0.5, 0.5))
	draw_rect(Rect2(30, 100, 200, 16), Color(0.2, 0.1, 0.1))
	draw_rect(Rect2(30, 100, 200 * float(player_hp) / player_max_hp, 16), Color(0.9, 0.3, 0.3))
	draw_string(font, Vector2(SCREEN_W - 230, 50), "GOLD " + str(player_gold), HORIZONTAL_ALIGNMENT_RIGHT, 200, 26, Color(1, 0.85, 0.3))
	draw_texture_rect(WIZARD_SVG, Rect2(280, 160, 160, 210), false)
	draw_texture_rect(ENEMY_SVG, Rect2(840, 140, 180, 210), false)
	draw_string(font, Vector2(840, 130), enemy.name, HORIZONTAL_ALIGNMENT_CENTER, 180, 26, Color(1, 0.6, 0.6))
	draw_rect(Rect2(840, 360, 180, 18), Color(0.2, 0.1, 0.1))
	draw_rect(Rect2(840, 360, 180 * float(max(0, enemy.hp)) / enemy.max_hp, 18), Color(0.9, 0.3, 0.3))
	draw_string(font, Vector2(840, 400), str(max(0, enemy.hp)) + "/" + str(enemy.max_hp), HORIZONTAL_ALIGNMENT_CENTER, 180, 22, Color(1, 0.8, 0.8))
	var atk_col = Color(1, 0.3, 0.3) if enemy_attack_timer <= 1 else Color(1, 0.8, 0.3)
	draw_circle(Vector2(930, 460), 30, Color(0.3, 0.1, 0.1))
	draw_circle(Vector2(930, 460), 30, atk_col, false, 3)
	draw_string(font, Vector2(900, 472), str(enemy_attack_timer), HORIZONTAL_ALIGNMENT_CENTER, 60, 32, atk_col)
	draw_string(font, Vector2(840, 510), "ATK " + str(enemy.atk), HORIZONTAL_ALIGNMENT_CENTER, 180, 22, Color(1, 0.6, 0.6))
	if enemy.burn > 0:
		draw_string(font, Vector2(840, 540), "BURN " + str(enemy.burn), HORIZONTAL_ALIGNMENT_CENTER, 180, 22, Color(1, 0.5, 0.2))
	if enemy.freeze > 0:
		draw_string(font, Vector2(840, 570), "FROZEN " + str(enemy.freeze), HORIZONTAL_ALIGNMENT_CENTER, 180, 22, Color(0.5, 0.8, 1))
	draw_rect(Rect2(240, 340, 800, 100), Color(0.1, 0.05, 0.2, 0.8))
	draw_rect(Rect2(240, 340, 800, 100), Color(0.6, 0.4, 1), false, 3)
	if spelling.size() == 0:
		draw_string(font, Vector2(240, 400), "Drag tiles here to spell...", HORIZONTAL_ALIGNMENT_CENTER, 800, 26, Color(0.5, 0.45, 0.7))
	for i in range(spelling.size()):
		var r = _spell_rect(i)
		_draw_tile(r, spelling[i], font)
	var btn = Rect2(490, 400, 300, 70)
	draw_rect(btn, Color(0.4, 0.25, 0.7))
	draw_rect(btn, Color(1, 0.85, 0.3), false, 4)
	draw_string(font, Vector2(490, 450), "CAST", HORIZONTAL_ALIGNMENT_CENTER, 300, 36, Color(1, 1, 1))
	for i in range(hand.size()):
		var r = _hand_rect(i)
		if dragging and i == selected_tile_idx:
			continue
		_draw_tile(r, hand[i], font)
	if dragging and drag_tile != null:
		_draw_tile(Rect2(drag_pos.x - 45, drag_pos.y - 50, 90, 100), drag_tile, font)
	for i in range(combat_log.size()):
		var a = 1.0
		if log_timer < 0.5:
			a = log_timer * 2
		draw_string(font, Vector2(30, 200 + i * 30), combat_log[i], HORIZONTAL_ALIGNMENT_LEFT, 400, 22, Color(1, 1, 0.8, a))

func _draw_tile(r, tile, font):
	draw_texture_rect(TILE_SVG, r, false)
	var col = Color(0.2, 0.1, 0.05)
	if tile.golden:
		draw_rect(r, Color(1, 0.85, 0.3, 0.4))
		col = Color(0.6, 0.3, 0)
	draw_string(font, Vector2(r.position.x, r.position.y + 68), tile.letter, HORIZONTAL_ALIGNMENT_CENTER, r.size.x, 48, col)

func _draw_reward(font):
	draw_string(font, Vector2(0, 80), "CHOOSE A REWARD", HORIZONTAL_ALIGNMENT_CENTER, SCREEN_W, 48, Color(1, 0.85, 0.3))
	draw_string(font, Vector2(0, 130), "Floor " + str(floor_num) + " cleared!", HORIZONTAL_ALIGNMENT_CENTER, SCREEN_W, 26, Color(0.8, 0.7, 1))
	for i in range(reward_options.size()):
		var opt = reward_options[i]
		var r = Rect2(240 + i * 280, 280, 240, 260)
		draw_rect(r, Color(0.15, 0.1, 0.3))
		draw_rect(r, Color(0.6, 0.4, 1), false, 4)
		draw_string(font, Vector2(r.position.x, r.position.y + 40), str(i + 1), HORIZONTAL_ALIGNMENT_CENTER, 240, 32, Color(1, 0.85, 0.3))
		if opt.type == "tile":
			draw_texture_rect(TILE_SVG, Rect2(r.position.x + 70, r.position.y + 70, 100, 100), false)
			draw_string(font, Vector2(r.position.x + 70, r.position.y + 145), opt.letter, HORIZONTAL_ALIGNMENT_CENTER, 100, 48, Color(0.2, 0.1, 0.05))
		draw_multiline_string(font, Vector2(r.position.x + 20, r.position.y + 200), opt.desc, HORIZONTAL_ALIGNMENT_CENTER, 200, 22, 3, Color(1, 1, 1))
	draw_string(font, Vector2(0, 620), "Press 1, 2, or 3 to choose", HORIZONTAL_ALIGNMENT_CENTER, SCREEN_W, 24, Color(0.7, 0.65, 0.85))

func _draw_map(font):
	draw_string(font, Vector2(0, 80), "DUNGEON MAP", HORIZONTAL_ALIGNMENT_CENTER, SCREEN_W, 48, Color(1, 0.85, 0.3))
	draw_string(font, Vector2(0, 120), "Floor " + str(floor_num) + " - Choose your path", HORIZONTAL_ALIGNMENT_CENTER, SCREEN_W, 24, Color(0.8, 0.7, 1))
	for i in range(map_nodes.size()):
		for j in range(map_nodes[i].size()):
			var node = map_nodes[i][j]
			var r = Rect2(340 + j * 220, 140 + i * 100, 160, 70)
			var col = Color(0.2, 0.15, 0.4)
			if node.type == "combat":
				col = Color(0.5, 0.15, 0.15)
			elif node.type == "rest":
				col = Color(0.15, 0.4, 0.2)
			elif node.type == "shop":
				col = Color(0.4, 0.35, 0.1)
			draw_rect(r, col)
			draw_rect(r, Color(0.8, 0.7, 1), false, 3)
			var label = {"combat": "COMBAT", "rest": "REST", "shop": "SHOP"}[node.type]
			draw_string(font, Vector2(r.position.x, r.position.y + 44), label, HORIZONTAL_ALIGNMENT_CENTER, 160, 24, Color(1, 1, 1))

func _draw_gameover(font):
	draw_string(font, Vector2(0, 200), "YOU DIED", HORIZONTAL_ALIGNMENT_CENTER, SCREEN_W, 72, Color(0.9, 0.2, 0.2))
	draw_string(font, Vector2(0, 300), "Floor Reached: " + str(floor_num), HORIZONTAL_ALIGNMENT_CENTER, SCREEN_W, 32, Color(1, 0.85, 0.3))
	draw_string(font, Vector2(0, 350), "Longest Word: " + (longest_word if longest_word != "" else "-"), HORIZONTAL_ALIGNMENT_CENTER, SCREEN_W, 32, Color(0.8, 0.7, 1))
	draw_string(font, Vector2(0, 400), "Score: " + str(score), HORIZONTAL_ALIGNMENT_CENTER, SCREEN_W, 40, Color(1, 1, 1))
	var btn = Rect2(490, 560, 300, 70)
	draw_rect(btn, Color(0.4, 0.25, 0.7))
	draw_rect(btn, Color(1, 0.85, 0.3), false, 4)
	draw_string(font, Vector2(490, 610), "TITLE", HORIZONTAL_ALIGNMENT_CENTER, 300, 36, Color(1, 1, 1))

func _draw_victory(font):
	draw_string(font, Vector2(0, 200), "VICTORY!", HORIZONTAL_ALIGNMENT_CENTER, SCREEN_W, 72, Color(1, 0.85, 0.3))
	draw_string(font, Vector2(0, 300), "You defeated the Archlich!", HORIZONTAL_ALIGNMENT_CENTER, SCREEN_W, 32, Color(0.8, 0.7, 1))
	draw_string(font, Vector2(0, 350), "Longest Word: " + (longest_word if longest_word != "" else "-"), HORIZONTAL_ALIGNMENT_CENTER, SCREEN_W, 32, Color(0.8, 0.7, 1))
	draw_string(font, Vector2(0, 400), "Score: " + str(score), HORIZONTAL_ALIGNMENT_CENTER, SCREEN_W, 40, Color(1, 1, 1))
	var btn = Rect2(490, 560, 300, 70)
	draw_rect(btn, Color(0.4, 0.25, 0.7))
	draw_rect(btn, Color(1, 0.85, 0.3), false, 4)
	draw_string(font, Vector2(490, 610), "TITLE", HORIZONTAL_ALIGNMENT_CENTER, 300, 36, Color(1, 1, 1))