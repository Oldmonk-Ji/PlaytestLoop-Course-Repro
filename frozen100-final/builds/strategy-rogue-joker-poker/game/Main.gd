extends Node2D

const FONT_SIZE = 24
const SMALL_FONT = 20
const TITLE_FONT = 64
const BIG_FONT = 40

const FELT_TEX = preload("res://assets/authored/felt_table.svg")
const JOKER_TEX = preload("res://assets/authored/joker_portrait.svg")
const CHIP_TEX = preload("res://assets/authored/chip_stack.svg")
const BADGE_TEX = preload("res://assets/authored/blind_badge.svg")

const SUITS = ["H", "D", "C", "S"]
const SUIT_COLORS = {"H": Color(0.95, 0.25, 0.35), "D": Color(0.95, 0.45, 0.25), "C": Color(0.25, 0.75, 0.45), "S": Color(0.35, 0.55, 0.95)}
const SUIT_SYMBOLS = {"H": "♥", "D": "♦", "C": "♣", "S": "♠"}
const RANKS = ["2", "3", "4", "5", "6", "7", "8", "9", "10", "J", "Q", "K", "A"]
const RANK_VALUES = {"2": 2, "3": 3, "4": 4, "5": 5, "6": 6, "7": 7, "8": 8, "9": 9, "10": 10, "J": 11, "Q": 12, "K": 13, "A": 14}

const HAND_NAMES = {
	"high": "High Card", "pair": "Pair", "twopair": "Two Pair", "three": "Three of a Kind",
	"straight": "Straight", "flush": "Flush", "fullhouse": "Full House", "four": "Four of a Kind",
	"straightflush": "Straight Flush", "royal": "Royal Flush"
}
const HAND_BASE = {
	"high": [5, 1], "pair": [10, 2], "twopair": [20, 2], "three": [30, 3],
	"straight": [30, 4], "flush": [35, 4], "fullhouse": [40, 4], "four": [60, 7],
	"straightflush": [100, 8], "royal": [150, 10]
}

const JOKER_DEFS = [
	{"id": "clown", "name": "Grinning Clown", "desc": "+4 mult always", "cost": 4},
	{"id": "suit", "name": "Suit Collector", "desc": "+30 chips per flush", "cost": 5},
	{"id": "pair", "name": "Twin Fanatic", "desc": "+8 mult on pair", "cost": 5},
	{"id": "straight", "name": "Ladder Walker", "desc": "+50 chips on straight", "cost": 6},
	{"id": "face", "name": "Face Card Fan", "desc": "+3 mult per face card", "cost": 6},
	{"id": "odd", "name": "Odd One", "desc": "+20 chips per odd card", "cost": 4},
	{"id": "glass", "name": "Glass Cannon", "desc": "x2 mult, -1 hand", "cost": 8},
	{"id": "echo", "name": "Echo Chamber", "desc": "Replay last hand type bonus", "cost": 7},
]

const BLINDS = [
	{"name": "Small Blind", "target": 300, "hands": 4, "discards": 3, "boss": ""},
	{"name": "Big Blind", "target": 800, "hands": 4, "discards": 3, "boss": ""},
	{"name": "Boss: Suit Lock", "target": 1600, "hands": 4, "discards": 2, "boss": "suit_lock"},
	{"name": "Small Blind", "target": 2600, "hands": 4, "discards": 3, "boss": ""},
	{"name": "Big Blind", "target": 4200, "hands": 4, "discards": 3, "boss": ""},
	{"name": "Boss: Discard Tax", "target": 6500, "hands": 4, "discards": 2, "boss": "discard_tax"},
	{"name": "Small Blind", "target": 9000, "hands": 4, "discards": 3, "boss": ""},
	{"name": "Final Boss: Reversal", "target": 14000, "hands": 4, "discards": 2, "boss": "reversal"},
]

var state = "title"
var rng = RandomNumberGenerator.new()
var deck = []
var hand = []
var selected = []
var hand_size = 8
var hands_left = 4
var discards_left = 3
var blind_index = 0
var score = 0
var target = 300
var money = 6
var jokers = []
var shop_items = []
var shop_selected = -1
var last_hand_type = ""
var anim_timer = 0.0
var anim_phase = 0
var anim_score_from = 0
var anim_score_to = 0
var anim_joker_index = 0
var anim_joker_bonus = 0
var anim_joker_mult = 0
var anim_hand_name = ""
var anim_base_chips = 0
var anim_base_mult = 0
var anim_final_chips = 0
var anim_final_mult = 0
var anim_joker_fired = []
var message = ""
var message_timer = 0.0
var time = 0.0
var card_rects = []
var button_rects = {}
var shop_rects = []
var title_rects = {}
var result_rects = {}
var boss_rule = ""
var disabled_suit = ""
var discard_tax = 0
var reversed_jokers = false
var run_won = false
var run_lost = false
var score_display = 0.0
var shake = 0.0
var flash = 0.0
var joker_pulse = []

func _ready():
	rng.randomize()
	var args = OS.get_cmdline_user_args()
	var scenario = ""
	for i in range(args.size()):
		if args[i] == "--scenario" and i + 1 < args.size():
			scenario = args[i + 1]
	if scenario == "shop":
		rng.seed = 12345
		start_run()
		blind_index = 1
		enter_shop()
	elif scenario == "boss":
		rng.seed = 777
		start_run()
		blind_index = 2
		start_blind()
	elif scenario == "near_victory":
		rng.seed = 999
		start_run()
		blind_index = 7
		jokers = [JOKER_DEFS[0], JOKER_DEFS[1], JOKER_DEFS[2], JOKER_DEFS[4]]
		start_blind()
	else:
		state = "title"

func start_run():
	rng.seed = 424242
	deck = build_deck()
	hand = []
	selected = []
	hands_left = 4
	discards_left = 3
	blind_index = 0
	score = 0
	money = 6
	jokers = []
	last_hand_type = ""
	run_won = false
	run_lost = false
	start_blind()

func build_deck():
	var d = []
	for s in SUITS:
		for r in RANKS:
			d.append({"rank": r, "suit": s})
	d.shuffle()
	return d

func start_blind():
	var b = BLINDS[blind_index]
	target = b["target"]
	hands_left = b["hands"]
	discards_left = b["discards"]
	boss_rule = b["boss"]
	disabled_suit = ""
	discard_tax = 0
	reversed_jokers = false
	if boss_rule == "suit_lock":
		disabled_suit = SUITS[rng.randi() % 4]
	elif boss_rule == "discard_tax":
		discard_tax = 1
	elif boss_rule == "reversal":
		reversed_jokers = true
	score = 0
	score_display = 0.0
	deck = build_deck()
	hand = []
	selected = []
	deal_hand()
	state = "play"
	message = ""
	message_timer = 0.0

func deal_hand():
	while hand.size() < hand_size and deck.size() > 0:
		hand.append(deck.pop_back())
	selected = []
	for i in range(hand.size()):
		selected.append(false)

func _process(delta):
	time += delta
	if message_timer > 0:
		message_timer -= delta
		if message_timer <= 0:
			message = ""
	if shake > 0:
		shake = max(0, shake - delta * 8)
	if flash > 0:
		flash = max(0, flash - delta * 3)
	for i in range(joker_pulse.size()):
		if joker_pulse[i] > 0:
			joker_pulse[i] = max(0, joker_pulse[i] - delta * 3)
	if state == "scoring":
		anim_timer += delta
		update_scoring_anim()
	if state == "play":
		score_display = lerp(score_display, float(score), delta * 8)
	queue_redraw()

func update_scoring_anim():
	var step_time = 0.35
	var total_steps = 2 + anim_joker_fired.size()
	var step = int(anim_timer / step_time)
	if step >= total_steps + 1:
		finish_scoring()
		return
	if step == 0:
		anim_phase = 0
	elif step == 1:
		anim_phase = 1
	elif step >= 2 and step < 2 + anim_joker_fired.size():
		anim_phase = 2
		anim_joker_index = step - 2
	else:
		anim_phase = 3

func _input(event):
	if event is InputEventKey and event.pressed and not event.echo:
		handle_key(event.keycode)
	elif event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
		handle_click(event.position)

func handle_key(keycode):
	if state == "title":
		if keycode == KEY_ENTER or keycode == KEY_SPACE:
			start_run()
	elif state == "play":
		if keycode >= KEY_1 and keycode <= KEY_8:
			var idx = keycode - KEY_1
			if idx < hand.size():
				selected[idx] = not selected[idx]
		elif keycode == KEY_SPACE:
			play_hand()
		elif keycode == KEY_D:
			discard_cards()
		elif keycode == KEY_ESCAPE:
			state = "title"
	elif state == "scoring":
		pass
	elif state == "shop":
		if keycode >= KEY_1 and keycode <= KEY_4:
			var idx = keycode - KEY_1
			if idx < shop_items.size():
				buy_item(idx)
		elif keycode == KEY_ENTER or keycode == KEY_SPACE:
			next_blind()
		elif keycode == KEY_ESCAPE:
			state = "title"
	elif state == "result":
		if keycode == KEY_ENTER or keycode == KEY_SPACE:
			start_run()
		elif keycode == KEY_ESCAPE:
			state = "title"

func handle_click(pos):
	if state == "title":
		if title_rects.has("start") and title_rects["start"].has_point(pos):
			start_run()
	elif state == "play":
		for i in range(card_rects.size()):
			if card_rects[i].has_point(pos):
				selected[i] = not selected[i]
				return
		if button_rects.has("play") and button_rects["play"].has_point(pos):
			play_hand()
		elif button_rects.has("discard") and button_rects["discard"].has_point(pos):
			discard_cards()
	elif state == "shop":
		for i in range(shop_rects.size()):
			if shop_rects[i].has_point(pos):
				buy_item(i)
				return
		if button_rects.has("next") and button_rects["next"].has_point(pos):
			next_blind()
	elif state == "result":
		if result_rects.has("retry") and result_rects["retry"].has_point(pos):
			start_run()
		elif result_rects.has("title") and result_rects["title"].has_point(pos):
			state = "title"

func play_hand():
	if hands_left <= 0:
		return
	var sel_cards = []
	for i in range(hand.size()):
		if selected[i]:
			sel_cards.append(hand[i])
	if sel_cards.size() == 0:
		message = "Select at least one card!"
		message_timer = 1.5
		return
	var result = evaluate_hand(sel_cards)
	anim_hand_name = result["name"]
	anim_base_chips = result["chips"]
	anim_base_mult = result["mult"]
	anim_final_chips = result["chips"]
	anim_final_mult = result["mult"]
	anim_joker_fired = []
	anim_joker_bonus = 0
	anim_joker_mult = 0
	anim_score_from = score
	anim_score_to = score
	anim_timer = 0.0
	anim_phase = 0
	joker_pulse = []
	for i in range(jokers.size()):
		joker_pulse.append(0.0)
	# compute joker effects
	var joker_order = range(jokers.size())
	if reversed_jokers:
		joker_order.reverse()
	for ji in joker_order:
		var j = jokers[ji]
		var bonus = 0
		var mult = 0
		match j["id"]:
			"clown":
				mult = 4
			"suit":
				if result["name"] == "Flush" or result["name"] == "Straight Flush" or result["name"] == "Royal Flush":
					bonus = 30
			"pair":
				if result["name"] == "Pair" or result["name"] == "Two Pair" or result["name"] == "Full House":
					mult = 8
			"straight":
				if result["name"] == "Straight" or result["name"] == "Straight Flush":
					bonus = 50
			"face":
				var faces = 0
				for c in sel_cards:
					if c["rank"] == "J" or c["rank"] == "Q" or c["rank"] == "K":
						faces += 1
				mult = faces * 3
			"odd":
				var odds = 0
				for c in sel_cards:
					if RANK_VALUES[c["rank"]] % 2 == 1:
						odds += 1
				bonus = odds * 20
			"glass":
				mult = 0
				anim_final_mult *= 2
			"echo":
				if last_hand_type == result["name"]:
					bonus = 40
					mult = 4
		if bonus > 0 or mult > 0:
			anim_joker_fired.append({"index": ji, "bonus": bonus, "mult": mult})
			anim_final_chips += bonus
			anim_final_mult += mult
	# apply disabled suit
	if disabled_suit != "":
		var has_disabled = false
		for c in sel_cards:
			if c["suit"] == disabled_suit:
				has_disabled = true
		if has_disabled:
			anim_final_mult = max(1, anim_final_mult - 2)
	last_hand_type = result["name"]
	anim_score_to = score + anim_final_chips * anim_final_mult
	hands_left -= 1
	state = "scoring"
	shake = 0.3

func finish_scoring():
	score = anim_score_to
	score_display = float(score)
	# remove played cards
	var new_hand = []
	for i in range(hand.size()):
		if not selected[i]:
			new_hand.append(hand[i])
	hand = new_hand
	selected = []
	if score >= target:
		win_blind()
	elif hands_left <= 0:
		lose_run()
	else:
		deal_hand()
		state = "play"

func win_blind():
	money += 3 + blind_index
	flash = 1.0
	if blind_index >= BLINDS.size() - 1:
		run_won = true
		state = "result"
	else:
		enter_shop()

func lose_run():
	run_lost = true
	state = "result"

func enter_shop():
	state = "shop"
	shop_items = []
	var pool = JOKER_DEFS.duplicate()
	pool.shuffle()
	for i in range(min(4, pool.size())):
		shop_items.append(pool[i])
	shop_selected = -1

func buy_item(idx):
	if idx >= shop_items.size():
		return
	var item = shop_items[idx]
	if money >= item["cost"]:
		money -= item["cost"]
		jokers.append(item)
		shop_items.remove_at(idx)
		message = "Bought " + item["name"] + "!"
		message_timer = 1.5
		flash = 0.5
	else:
		message = "Not enough chips!"
		message_timer = 1.5

func next_blind():
	blind_index += 1
	if blind_index >= BLINDS.size():
		run_won = true
		state = "result"
	else:
		start_blind()

func discard_cards():
	if discards_left <= 0:
		message = "No discards left!"
		message_timer = 1.5
		return
	var count = 0
	for i in range(hand.size()):
		if selected[i]:
			count += 1
	if count == 0:
		message = "Select cards to discard!"
		message_timer = 1.5
		return
	discards_left -= 1
	if discard_tax > 0:
		money = max(0, money - discard_tax)
	var new_hand = []
	for i in range(hand.size()):
		if not selected[i]:
			new_hand.append(hand[i])
	hand = new_hand
	selected = []
	deal_hand()
	message = "Discarded %d cards" % count
	message_timer = 1.2

func evaluate_hand(cards):
	var ranks = []
	var suits = []
	for c in cards:
		ranks.append(RANK_VALUES[c["rank"]])
		suits.append(c["suit"])
	ranks.sort()
	var is_flush = true
	for s in suits:
		if s != suits[0]:
			is_flush = false
	var is_straight = false
	if ranks.size() >= 5:
		var unique = []
		for r in ranks:
			if not unique.has(r):
				unique.append(r)
		if unique.size() == 5:
			if unique[4] - unique[0] == 4:
				is_straight = true
			if unique == [2, 3, 4, 5, 14]:
				is_straight = true
	var counts = {}
	for r in ranks:
		counts[r] = counts.get(r, 0) + 1
	var count_vals = []
	for k in counts:
		count_vals.append(counts[k])
	count_vals.sort()
	count_vals.reverse()
	var hand_type = "high"
	if is_straight and is_flush and ranks.size() >= 5:
		if ranks[0] == 10 and ranks[4] == 14:
			hand_type = "royal"
		else:
			hand_type = "straightflush"
	elif count_vals.size() > 0 and count_vals[0] == 4:
		hand_type = "four"
	elif count_vals.size() > 1 and count_vals[0] == 3 and count_vals[1] == 2:
		hand_type = "fullhouse"
	elif is_flush:
		hand_type = "flush"
	elif is_straight:
		hand_type = "straight"
	elif count_vals.size() > 0 and count_vals[0] == 3:
		hand_type = "three"
	elif count_vals.size() > 1 and count_vals[0] == 2 and count_vals[1] == 2:
		hand_type = "twopair"
	elif count_vals.size() > 0 and count_vals[0] == 2:
		hand_type = "pair"
	var base = HAND_BASE[hand_type]
	var chips = base[0]
	var mult = base[1]
	for c in cards:
		chips += RANK_VALUES[c["rank"]]
	return {"name": HAND_NAMES[hand_type], "chips": chips, "mult": mult, "type": hand_type}

func _draw():
	var font = ThemeDB.fallback_font
	var offset = Vector2.ZERO
	if shake > 0:
		offset = Vector2(rng.randf_range(-4, 4) * shake, rng.randf_range(-4, 4) * shake)
	draw_set_transform(offset)
	draw_texture_rect(FELT_TEX, Rect2(0, 0, 1280, 720), false)
	if state == "title":
		draw_title(font)
	elif state == "play" or state == "scoring":
		draw_play(font)
	elif state == "shop":
		draw_shop(font)
	elif state == "result":
		draw_result(font)
	if flash > 0:
		draw_rect(Rect2(0, 0, 1280, 720), Color(1, 1, 1, flash * 0.3))
	draw_set_transform(Vector2.ZERO)

func draw_title(font):
	draw_rect(Rect2(0, 0, 1280, 720), Color(0.02, 0.02, 0.08, 0.55))
	draw_texture_rect(BADGE_TEX, Rect2(540, 60, 200, 200), false)
	draw_string(font, Vector2(640, 320), "ROGUE JOKER POKER", HORIZONTAL_ALIGNMENT_CENTER, 1280, TITLE_FONT, Color(1, 0.82, 0.4))
	draw_string(font, Vector2(640, 370), "A surreal casino-arcade score chase", HORIZONTAL_ALIGNMENT_CENTER, 1280, 26, Color(0.8, 0.9, 1.0))
	draw_texture_rect(JOKER_TEX, Rect2(180, 400, 140, 182), false)
	draw_texture_rect(CHIP_TEX, Rect2(960, 400, 140, 140), false)
	var start_rect = Rect2(490, 440, 300, 80)
	title_rects["start"] = start_rect
	draw_rect(start_rect, Color(0.85, 0.25, 0.55))
	draw_rect(start_rect, Color(1, 0.82, 0.4), false, 4)
	draw_string(font, Vector2(640, 492), "PRESS ENTER TO PLAY", HORIZONTAL_ALIGNMENT_CENTER, 1280, 28, Color(1, 1, 1))
	draw_string(font, Vector2(640, 600), "Select cards with 1-8, SPACE to play, D to discard", HORIZONTAL_ALIGNMENT_CENTER, 1280, 22, Color(0.7, 0.8, 0.9))
	draw_string(font, Vector2(640, 640), "Beat 8 blinds. Build your joker engine.", HORIZONTAL_ALIGNMENT_CENTER, 1280, 22, Color(0.7, 0.8, 0.9))

func draw_play(font):
	# top bar
	draw_rect(Rect2(0, 0, 1280, 90), Color(0.05, 0.03, 0.1, 0.9))
	draw_rect(Rect2(0, 88, 1280, 4), Color(1, 0.82, 0.4))
	var b = BLINDS[blind_index]
	draw_string(font, Vector2(30, 40), b["name"], HORIZONTAL_ALIGNMENT_LEFT, 400, 28, Color(1, 0.82, 0.4))
	draw_string(font, Vector2(30, 72), "Target: %d" % target, HORIZONTAL_ALIGNMENT_LEFT, 400, 22, Color(0.9, 0.9, 1.0))
	draw_string(font, Vector2(500, 40), "Score: %d" % int(score_display), HORIZONTAL_ALIGNMENT_CENTER, 280, 32, Color(0.5, 0.95, 1.0))
	draw_string(font, Vector2(500, 72), "Hands: %d  Discards: %d" % [hands_left, discards_left], HORIZONTAL_ALIGNMENT_CENTER, 280, 22, Color(0.9, 0.9, 1.0))
	draw_string(font, Vector2(1000, 40), "Chips: %d" % money, HORIZONTAL_ALIGNMENT_LEFT, 260, 26, Color(1, 0.82, 0.4))
	if boss_rule != "":
		var rule_text = ""
		if boss_rule == "suit_lock":
			rule_text = "SUIT LOCK: %s disabled" % SUIT_SYMBOLS[disabled_suit]
		elif boss_rule == "discard_tax":
			rule_text = "DISCARD TAX: -1 chip per discard"
		elif boss_rule == "reversal":
			rule_text = "REVERSAL: jokers fire in reverse"
		draw_string(font, Vector2(640, 120), rule_text, HORIZONTAL_ALIGNMENT_CENTER, 1280, 24, Color(1, 0.4, 0.5))
	# joker row
	draw_string(font, Vector2(30, 160), "JOKERS", HORIZONTAL_ALIGNMENT_LEFT, 200, 22, Color(0.7, 0.8, 0.9))
	for i in range(jokers.size()):
		var jx = 30 + i * 110
		var jy = 175
		var pulse = 0.0
		if i < joker_pulse.size():
			pulse = joker_pulse[i]
		var jrect = Rect2(jx, jy, 100, 130)
		draw_texture_rect(JOKER_TEX, jrect, false)
		if pulse > 0:
			draw_rect(jrect, Color(1, 0.82, 0.4, pulse * 0.6))
		draw_string(font, Vector2(jx + 50, jy + 150), jokers[i]["name"].substr(0, 12), HORIZONTAL_ALIGNMENT_CENTER, 100, 14, Color(0.9, 0.9, 1.0))
	# hand cards
	card_rects = []
	var card_w = 110
	var card_h = 160
	var total_w = hand.size() * (card_w + 12)
	var start_x = (1280 - total_w) / 2
	var card_y = 380
	for i in range(hand.size()):
		var cx = start_x + i * (card_w + 12)
		var crect = Rect2(cx, card_y, card_w, card_h)
		card_rects.append(crect)
		var c = hand[i]
		var is_sel = selected[i]
		var card_color = Color(0.95, 0.95, 0.98)
		if is_sel:
			card_color = Color(1, 0.95, 0.7)
		draw_rect(crect, card_color)
		draw_rect(crect, Color(0.2, 0.15, 0.3), false, 3)
		if is_sel:
			draw_rect(crect, Color(1, 0.82, 0.4), false, 5)
		var sc = SUIT_COLORS[c["suit"]]
		draw_string(font, Vector2(cx + 10, card_y + 40), c["rank"], HORIZONTAL_ALIGNMENT_LEFT, 100, 32, sc)
		draw_string(font, Vector2(cx + 10, card_y + 80), SUIT_SYMBOLS[c["suit"]], HORIZONTAL_ALIGNMENT_LEFT, 100, 36, sc)
		draw_string(font, Vector2(cx + 55, card_y + 140), str(i + 1), HORIZONTAL_ALIGNMENT_CENTER, 50, 18, Color(0.5, 0.5, 0.6))
	# buttons
	var play_rect = Rect2(400, 580, 220, 70)
	var disc_rect = Rect2(660, 580, 220, 70)
	button_rects["play"] = play_rect
	button_rects["discard"] = disc_rect
	draw_rect(play_rect, Color(0.85, 0.25, 0.55))
	draw_rect(play_rect, Color(1, 0.82, 0.4), false, 3)
	draw_string(font, Vector2(510, 625), "PLAY HAND", HORIZONTAL_ALIGNMENT_CENTER, 220, 26, Color(1, 1, 1))
	draw_rect(disc_rect, Color(0.25, 0.55, 0.85))
	draw_rect(disc_rect, Color(1, 0.82, 0.4), false, 3)
	draw_string(font, Vector2(770, 625), "DISCARD (D)", HORIZONTAL_ALIGNMENT_CENTER, 220, 26, Color(1, 1, 1))
	# message
	if message != "":
		draw_rect(Rect2(440, 300, 400, 50), Color(0.1, 0.05, 0.15, 0.9))
		draw_string(font, Vector2(640, 335), message, HORIZONTAL_ALIGNMENT_CENTER, 400, 24, Color(1, 0.82, 0.4))
	# scoring overlay
	if state == "scoring":
		draw_scoring(font)

func draw_scoring(font):
	draw_rect(Rect2(0, 0, 1280, 720), Color(0.02, 0.02, 0.08, 0.7))
	var panel = Rect2(340, 200, 600, 320)
	draw_rect(panel, Color(0.08, 0.05, 0.15))
	draw_rect(panel, Color(1, 0.82, 0.4), false, 4)
	draw_string(font, Vector2(640, 260), anim_hand_name, HORIZONTAL_ALIGNMENT_CENTER, 600, 40, Color(1, 0.82, 0.4))
	var chips = anim_base_chips
	var mult = anim_base_mult
	if anim_phase >= 1:
		chips = anim_final_chips
		mult = anim_final_mult
	draw_string(font, Vector2(640, 340), "%d chips x %d mult" % [chips, mult], HORIZONTAL_ALIGNMENT_CENTER, 600, 32, Color(0.5, 0.95, 1.0))
	if anim_phase >= 2 and anim_joker_index < anim_joker_fired.size():
		var jf = anim_joker_fired[anim_joker_index]
		var jname = jokers[jf["index"]]["name"]
		var txt = jname + ": "
		if jf["bonus"] > 0:
			txt += "+%d chips " % jf["bonus"]
		if jf["mult"] > 0:
			txt += "+%d mult" % jf["mult"]
		draw_string(font, Vector2(640, 400), txt, HORIZONTAL_ALIGNMENT_CENTER, 600, 26, Color(1, 0.5, 0.7))
	if anim_phase >= 3:
		var total = anim_final_chips * anim_final_mult
		draw_string(font, Vector2(640, 470), "= %d" % total, HORIZONTAL_ALIGNMENT_CENTER, 600, 44, Color(1, 0.82, 0.4))

func draw_shop(font):
	draw_rect(Rect2(0, 0, 1280, 720), Color(0.02, 0.02, 0.08, 0.6))
	draw_string(font, Vector2(640, 70), "THE JOKER SHOP", HORIZONTAL_ALIGNMENT_CENTER, 1280, 48, Color(1, 0.82, 0.4))
	draw_string(font, Vector2(640, 110), "Chips: %d" % money, HORIZONTAL_ALIGNMENT_CENTER, 1280, 28, Color(0.5, 0.95, 1.0))
	shop_rects = []
	for i in range(shop_items.size()):
		var item = shop_items[i]
		var sx = 140 + i * 260
		var sy = 180
		var srect = Rect2(sx, sy, 220, 300)
		shop_rects.append(srect)
		draw_rect(srect, Color(0.1, 0.06, 0.18))
		draw_rect(srect, Color(1, 0.82, 0.4), false, 3)
		draw_texture_rect(JOKER_TEX, Rect2(sx + 40, sy + 20, 140, 182), false)
		draw_string(font, Vector2(sx + 110, sy + 230), item["name"], HORIZONTAL_ALIGNMENT_CENTER, 220, 20, Color(1, 0.82, 0.4))
		draw_string(font, Vector2(sx + 110, sy + 260), item["desc"], HORIZONTAL_ALIGNMENT_CENTER, 220, 16, Color(0.8, 0.9, 1.0))
		draw_string(font, Vector2(sx + 110, sy + 290), "Cost: %d" % item["cost"], HORIZONTAL_ALIGNMENT_CENTER, 220, 20, Color(0.5, 0.95, 1.0))
		draw_string(font, Vector2(sx + 110, sy + 320), "[%d]" % (i + 1), HORIZONTAL_ALIGNMENT_CENTER, 220, 18, Color(0.7, 0.7, 0.8))
	# owned jokers
	draw_string(font, Vector2(640, 520), "Your Jokers:", HORIZONTAL_ALIGNMENT_CENTER, 1280, 22, Color(0.7, 0.8, 0.9))
	for i in range(jokers.size()):
		var jx = 400 + i * 80
		draw_texture_rect(JOKER_TEX, Rect2(jx, 535, 70, 91), false)
	var next_rect = Rect2(490, 640, 300, 60)
	button_rects["next"] = next_rect
	draw_rect(next_rect, Color(0.85, 0.25, 0.55))
	draw_rect(next_rect, Color(1, 0.82, 0.4), false, 3)
	draw_string(font, Vector2(640, 678), "NEXT BLIND [ENTER]", HORIZONTAL_ALIGNMENT_CENTER, 300, 24, Color(1, 1, 1))
	if message != "":
		draw_string(font, Vector2(640, 160), message, HORIZONTAL_ALIGNMENT_CENTER, 1280, 24, Color(1, 0.82, 0.4))

func draw_result(font):
	draw_rect(Rect2(0, 0, 1280, 720), Color(0.02, 0.02, 0.08, 0.75))
	draw_texture_rect(BADGE_TEX, Rect2(540, 60, 200, 200), false)
	if run_won:
		draw_string(font, Vector2(640, 320), "VICTORY!", HORIZONTAL_ALIGNMENT_CENTER, 1280, TITLE_FONT, Color(1, 0.82, 0.4))
		draw_string(font, Vector2(640, 370), "You conquered the joker table.", HORIZONTAL_ALIGNMENT_CENTER, 1280, 28, Color(0.5, 0.95, 1.0))
	else:
		draw_string(font, Vector2(640, 320), "BUSTED", HORIZONTAL_ALIGNMENT_CENTER, 1280, TITLE_FONT, Color(1, 0.35, 0.45))
		draw_string(font, Vector2(640, 370), "The house always wins... this time.", HORIZONTAL_ALIGNMENT_CENTER, 1280, 28, Color(0.9, 0.7, 0.7))
	draw_string(font, Vector2(640, 430), "Final Score: %d" % score, HORIZONTAL_ALIGNMENT_CENTER, 1280, 32, Color(1, 1, 1))
	draw_string(font, Vector2(640, 470), "Blinds Beaten: %d / %d" % [blind_index, BLINDS.size()], HORIZONTAL_ALIGNMENT_CENTER, 1280, 24, Color(0.8, 0.9, 1.0))
	var retry_rect = Rect2(400, 520, 220, 70)
	var title_rect = Rect2(660, 520, 220, 70)
	result_rects["retry"] = retry_rect
	result_rects["title"] = title_rect
	draw_rect(retry_rect, Color(0.85, 0.25, 0.55))
	draw_rect(retry_rect, Color(1, 0.82, 0.4), false, 3)
	draw_string(font, Vector2(510, 565), "RETRY [ENTER]", HORIZONTAL_ALIGNMENT_CENTER, 220, 24, Color(1, 1, 1))
	draw_rect(title_rect, Color(0.25, 0.55, 0.85))
	draw_rect(title_rect, Color(1, 0.82, 0.4), false, 3)
	draw_string(font, Vector2(770, 565), "TITLE [ESC]", HORIZONTAL_ALIGNMENT_CENTER, 220, 24, Color(1, 1, 1))