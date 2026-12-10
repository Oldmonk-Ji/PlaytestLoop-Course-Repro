extends Node2D

const RenderKit = preload("res://RenderKit.gd")
const BANNER = preload("res://assets/authored/banner.svg")
const CARD_FRAME = preload("res://assets/authored/card_frame.svg")
const ROW_ICON = preload("res://assets/authored/row_icon.svg")
const WAR_TABLE = preload("res://assets/authored/war_table.svg")

const ROWS = ["melee", "ranged", "siege"]
const ROW_LABELS = {"melee": "MELEE", "ranged": "RANGED", "siege": "SIEGE"}
const FACTIONS = ["northern", "monsters", "elves"]
const FACTION_NAMES = {"northern": "Northern Realms", "monsters": "Monsters", "elves": "Elves"}

var screen = "title"
var t = 0.0
var rng = RandomNumberGenerator.new()
var scenario = ""

var player_faction = "northern"
var player_deck = []
var player_hand = []
var player_board = {"melee": [], "ranged": [], "siege": []}
var player_discard = []
var player_passed = false
var player_score = 0

var ai_faction = "monsters"
var ai_deck = []
var ai_hand = []
var ai_board = {"melee": [], "ranged": [], "siege": []}
var ai_discard = []
var ai_passed = false
var ai_score = 0

var round_num = 1
var player_rounds = 0
var ai_rounds = 0
var turn = "player"
var selected_card = -1
var message = ""
var message_timer = 0.0
var round_over_timer = 0.0
var match_over = false
var match_winner = ""

var campaign_stage = 0
var campaign_stages = [
	{"name": "The Iron Ford", "faction": "monsters", "diff": 0},
	{"name": "Whispering Woods", "faction": "elves", "diff": 1},
	{"name": "Frostgate Keep", "faction": "northern", "diff": 2},
	{"name": "The Black Citadel", "faction": "monsters", "diff": 3},
]

var deck_builder_faction = "northern"
var deck_builder_selected = []
var deck_builder_scroll = 0

var buttons = []

func _ready():
	rng.seed = 12345
	var args = OS.get_cmdline_user_args()
	for i in range(args.size()):
		if args[i] == "--scenario" and i + 1 < args.size():
			scenario = args[i + 1]
	if scenario == "battle":
		start_quick_match()
	elif scenario == "campaign":
		screen = "campaign"
	elif scenario == "title_flow":
		screen = "title"
	elif scenario == "deck_builder":
		screen = "deck_builder"
		deck_builder_faction = "northern"
		deck_builder_selected = []
		deck_builder_scroll = 0
	elif scenario == "result":
		start_quick_match()
		player_rounds = 2
		ai_rounds = 0
		match_over = true
		match_winner = "player"
		screen = "result"

func _process(delta):
	t += delta
	if message_timer > 0:
		message_timer -= delta
		if message_timer <= 0:
			message = ""
	if round_over_timer > 0:
		round_over_timer -= delta
		if round_over_timer <= 0:
			advance_round()
	queue_redraw()

func make_card(name, strength, row, ability, faction):
	return {"name": name, "strength": strength, "row": row, "ability": ability, "faction": faction}

func build_faction_deck(faction):
	var cards = []
	if faction == "northern":
		cards = [
			make_card("Blue Stripes", 4, "melee", "", faction),
			make_card("Kaedweni Knight", 6, "melee", "", faction),
			make_card("Redanian Elite", 5, "melee", "", faction),
			make_card("Temerian Guard", 3, "melee", "", faction),
			make_card("Siege Tower", 6, "siege", "", faction),
			make_card("Ballista", 5, "siege", "", faction),
			make_card("Trebuchet", 7, "siege", "", faction),
			make_card("Catapult", 8, "siege", "", faction),
			make_card("Crinfrid Reaver", 4, "ranged", "", faction),
			make_card("Aedirnian Mauler", 5, "ranged", "", faction),
			make_card("Dun Banner", 3, "ranged", "", faction),
			make_card("Vernon Roche", 10, "melee", "commander", faction),
			make_card("Philippa", 10, "ranged", "medic", faction),
			make_card("John Natalis", 10, "melee", "horn", faction),
			make_card("Keira Metz", 5, "ranged", "weather", faction),
			make_card("Ves", 5, "melee", "spy", faction),
			make_card("Dandelion", 2, "ranged", "horn", faction),
			make_card("Sheala", 7, "ranged", "medic", faction),
		]
	elif faction == "monsters":
		cards = [
			make_card("Ghoul", 3, "melee", "", faction),
			make_card("Griffin", 5, "melee", "", faction),
			make_card("Fiend", 6, "melee", "", faction),
			make_card("Werewolf", 7, "melee", "", faction),
			make_card("Harpy", 4, "ranged", "", faction),
			make_card("Wyvern", 6, "ranged", "", faction),
			make_card("Cockatrice", 5, "ranged", "", faction),
			make_card("Basilisk", 7, "ranged", "", faction),
			make_card("Earth Elemental", 6, "siege", "", faction),
			make_card("Gargoyle", 4, "siege", "", faction),
			make_card("Frightener", 8, "siege", "", faction),
			make_card("Eredin", 12, "melee", "commander", faction),
			make_card("Imlerith", 10, "melee", "horn", faction),
			make_card("Carantir", 9, "ranged", "medic", faction),
			make_card("Nithral", 8, "siege", "weather", faction),
			make_card("Foglet", 3, "melee", "spy", faction),
			make_card("Nekker", 2, "melee", "", faction),
			make_card("Wraith", 5, "ranged", "medic", faction),
		]
	else:
		cards = [
			make_card("Elven Skirmisher", 3, "melee", "", faction),
			make_card("Dwarven Defender", 5, "melee", "", faction),
			make_card("Scoia'tael Archer", 4, "ranged", "", faction),
			make_card("Elven Wardancer", 6, "melee", "", faction),
			make_card("Mahakam Defender", 7, "melee", "", faction),
			make_card("Vrihedd Brigade", 5, "ranged", "", faction),
			make_card("Dol Blathanna", 6, "ranged", "", faction),
			make_card("Elven Sage", 4, "ranged", "medic", faction),
			make_card("Dwarven Bombardier", 6, "siege", "", faction),
			make_card("Elven Ballista", 5, "siege", "", faction),
			make_card("Trebuchet Elf", 7, "siege", "", faction),
			make_card("Iorveth", 10, "ranged", "commander", faction),
			make_card("Isengrim", 9, "melee", "horn", faction),
			make_card("Francesca", 10, "ranged", "medic", faction),
			make_card("Brouver", 8, "siege", "weather", faction),
			make_card("Yaevinn", 5, "ranged", "spy", faction),
			make_card("Toruviel", 4, "melee", "", faction),
			make_card("Ciaran", 6, "ranged", "", faction),
		]
	return cards

func build_neutral_cards():
	return [
		make_card("Geralt", 15, "melee", "", "neutral"),
		make_card("Ciri", 15, "ranged", "", "neutral"),
		make_card("Yennefer", 7, "ranged", "medic", "neutral"),
		make_card("Triss", 7, "ranged", "weather", "neutral"),
		make_card("Dijkstra", 4, "melee", "spy", "neutral"),
		make_card("Zoltan", 5, "melee", "", "neutral"),
		make_card("Regis", 10, "melee", "horn", "neutral"),
		make_card("Villentretenmerth", 7, "melee", "", "neutral"),
	]

func build_full_deck(faction):
	var cards = build_faction_deck(faction)
	var neutral = build_neutral_cards()
	var deck = []
	for c in cards:
		deck.append(c)
	for c in neutral:
		deck.append(c)
	while deck.size() < 25:
		deck.append(make_card("Foot Soldier", 3, "melee", "", faction))
	return deck

func start_quick_match():
	player_faction = "northern"
	ai_faction = "monsters"
	start_match()

func start_match():
	player_deck = build_full_deck(player_faction)
	ai_deck = build_full_deck(ai_faction)
	shuffle(player_deck)
	shuffle(ai_deck)
	player_hand = []
	ai_hand = []
	player_board = {"melee": [], "ranged": [], "siege": []}
	ai_board = {"melee": [], "ranged": [], "siege": []}
	player_discard = []
	ai_discard = []
	player_passed = false
	ai_passed = false
	player_rounds = 0
	ai_rounds = 0
	round_num = 1
	turn = "player"
	selected_card = -1
	match_over = false
	match_winner = ""
	message = ""
	message_timer = 0
	round_over_timer = 0
	for i in range(10):
		if player_deck.size() > 0:
			player_hand.append(player_deck.pop_back())
	for i in range(10):
		if ai_deck.size() > 0:
			ai_hand.append(ai_deck.pop_back())
	screen = "battle"

func shuffle(arr):
	for i in range(arr.size() - 1, 0, -1):
		var j = rng.randi_range(0, i)
		var tmp = arr[i]
		arr[i] = arr[j]
		arr[j] = tmp

func calc_score(board):
	var total = 0
	for row in ROWS:
		var row_total = 0
		var horn = false
		var weather = false
		for c in board[row]:
			if c["ability"] == "horn":
				horn = true
			if c["ability"] == "weather":
				weather = true
		for c in board[row]:
			var s = c["strength"]
			if weather and c["ability"] != "weather":
				s = 1
			row_total += s
		if horn:
			row_total *= 2
		total += row_total
	return total

func calc_row_score(board, row):
	var row_total = 0
	var horn = false
	var weather = false
	for c in board[row]:
		if c["ability"] == "horn":
			horn = true
		if c["ability"] == "weather":
			weather = true
	for c in board[row]:
		var s = c["strength"]
		if weather and c["ability"] != "weather":
			s = 1
		row_total += s
	if horn:
		row_total *= 2
	return row_total

func play_card(who, hand_idx, row):
	var hand = player_hand if who == "player" else ai_hand
	var board = player_board if who == "player" else ai_board
	var discard = player_discard if who == "player" else ai_discard
	if hand_idx < 0 or hand_idx >= hand.size():
		return
	var card = hand[hand_idx]
	if card["row"] != row:
		return
	hand.remove_at(hand_idx)
	if card["ability"] == "spy":
		var opp_board = ai_board if who == "player" else player_board
		opp_board[row].append(card)
		for i in range(2):
			var deck = player_deck if who == "player" else ai_deck
			if deck.size() > 0:
				hand.append(deck.pop_back())
		show_message("Spy deployed! Drew 2 cards.")
	elif card["ability"] == "medic":
		board[row].append(card)
		var d = discard
		if d.size() > 0:
			var revived = d.pop_back()
			hand.append(revived)
			show_message("Medic revived " + revived["name"] + "!")
	else:
		board[row].append(card)
		if card["ability"] == "weather":
			show_message("Weather! Row reduced to 1.")
		elif card["ability"] == "horn":
			show_message("Commander's Horn! Row doubled.")
		elif card["ability"] == "commander":
			show_message("Commander rallies the troops!")
	selected_card = -1

func show_message(msg):
	message = msg
	message_timer = 2.5

func end_turn():
	if turn == "player":
		turn = "ai"
		ai_turn()
	else:
		turn = "player"

func ai_turn():
	if ai_passed:
		return
	var ai_total = calc_score(ai_board)
	var player_total = calc_score(player_board)
	var rounds_left = 3 - round_num
	var should_pass = false
	if player_passed and ai_total > player_total:
		should_pass = true
	if ai_hand.size() == 0:
		should_pass = true
	if rounds_left > 0 and ai_hand.size() < 3 and ai_total < player_total:
		should_pass = true
	if ai_total > player_total + 15 and ai_hand.size() < 4:
		should_pass = true
	if should_pass:
		ai_passed = true
		show_message("Opponent passes.")
		check_round_end()
		return
	var best_idx = -1
	var best_val = -1
	for i in range(ai_hand.size()):
		var c = ai_hand[i]
		var val = c["strength"]
		if c["ability"] == "spy":
			val += 3
		if c["ability"] == "horn":
			val += 5
		if c["ability"] == "medic":
			val += 2
		if val > best_val:
			best_val = val
			best_idx = i
	if best_idx >= 0:
		var card = ai_hand[best_idx]
		play_card("ai", best_idx, card["row"])
	check_round_end()
	if not ai_passed and not player_passed:
		turn = "player"

func check_round_end():
	if player_passed and ai_passed:
		round_over_timer = 2.0
		var ps = calc_score(player_board)
		var local_score_value = calc_score(ai_board)
		if ps > local_score_value:
			player_rounds += 1
			show_message("You win the round!")
		elif local_score_value > ps:
			ai_rounds += 1
			show_message("Opponent wins the round.")
		else:
			show_message("Round is a draw.")
		if player_rounds >= 2 or ai_rounds >= 2:
			match_over = true
			match_winner = "player" if player_rounds >= 2 else "ai"

func advance_round():
	if match_over:
		screen = "result"
		return
	round_num += 1
	player_board = {"melee": [], "ranged": [], "siege": []}
	ai_board = {"melee": [], "ranged": [], "siege": []}
	player_passed = false
	ai_passed = false
	turn = "player"
	selected_card = -1
	show_message("Round " + str(round_num) + " begins!")

func player_pass():
	if player_passed:
		return
	player_passed = true
	show_message("You pass. Opponent must respond...")
	if ai_passed:
		check_round_end()
	else:
		turn = "ai"
		ai_turn()

func _input(event):
	if event is InputEventKey and event.pressed and not event.echo:
		if event.keycode == KEY_ESCAPE:
			if screen == "battle":
				screen = "title"
			elif screen == "deck_builder" or screen == "campaign" or screen == "result":
				screen = "title"
			return
		if screen == "battle":
			if event.keycode == KEY_SPACE:
				player_pass()
			elif event.keycode >= KEY_1 and event.keycode <= KEY_9:
				var idx = event.keycode - KEY_1
				if idx < player_hand.size():
					selected_card = idx
	if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
		handle_click(event.position)

func handle_click(pos):
	if screen == "title":
		if Rect2(490, 440, 300, 60).has_point(pos):
			start_quick_match()
		elif Rect2(490, 520, 300, 60).has_point(pos):
			screen = "campaign"
		elif Rect2(490, 600, 300, 60).has_point(pos):
			screen = "deck_builder"
			deck_builder_faction = "northern"
			deck_builder_selected = []
			deck_builder_scroll = 0
	elif screen == "campaign":
		for i in range(campaign_stages.size()):
			var r = Rect2(200 + i * 220, 280, 200, 160)
			if r.has_point(pos):
				campaign_stage = i
				player_faction = "northern"
				ai_faction = campaign_stages[i]["faction"]
				start_match()
		if Rect2(40, 640, 200, 50).has_point(pos):
			screen = "title"
	elif screen == "deck_builder":
		if Rect2(40, 640, 200, 50).has_point(pos):
			screen = "title"
		if Rect2(1040, 640, 200, 50).has_point(pos):
			if deck_builder_selected.size() == 25:
				player_faction = deck_builder_faction
				start_quick_match()
			else:
				show_message("Need exactly 25 cards!")
		for i in range(3):
			var r = Rect2(40 + i * 200, 100, 180, 50)
			if r.has_point(pos):
				deck_builder_faction = FACTIONS[i]
				deck_builder_selected = []
		var all_cards = build_faction_deck(deck_builder_faction) + build_neutral_cards()
		for i in range(all_cards.size()):
			var col = i % 5
			var row = i / 5
			var r = Rect2(60 + col * 230, 200 + row * 130 - deck_builder_scroll, 200, 110)
			if r.has_point(pos):
				if i in deck_builder_selected:
					deck_builder_selected.erase(i)
				elif deck_builder_selected.size() < 25:
					deck_builder_selected.append(i)
	elif screen == "battle":
		if match_over:
			if Rect2(490, 560, 300, 60).has_point(pos):
				screen = "title"
			return
		if round_over_timer > 0:
			return
		if turn != "player" or player_passed:
			return
		if Rect2(1100, 640, 160, 60).has_point(pos):
			player_pass()
			return
		for i in range(player_hand.size()):
			var r = Rect2(60 + i * 110, 620, 100, 90)
			if r.has_point(pos):
				selected_card = i
				return
		if selected_card >= 0 and selected_card < player_hand.size():
			var card = player_hand[selected_card]
			for ri in range(3):
				var row = ROWS[ri]
				var r = Rect2(200, 340 + ri * 90, 880, 80)
				if r.has_point(pos) and card["row"] == row:
					play_card("player", selected_card, row)
					check_round_end()
					if not player_passed and not ai_passed and not match_over:
						turn = "ai"
						ai_turn()
					return
	elif screen == "result":
		if Rect2(490, 560, 300, 60).has_point(pos):
			screen = "title"

func _draw():
	var font = ThemeDB.fallback_font
	if screen == "title":
		draw_title(font)
	elif screen == "campaign":
		draw_campaign(font)
	elif screen == "deck_builder":
		draw_deck_builder(font)
	elif screen == "battle":
		draw_battle(font)
	elif screen == "result":
		draw_result(font)

func draw_title(font):
	RenderKit.draw_title_backdrop(self, t)
	draw_texture_rect(WAR_TABLE, Rect2(0, 0, 1280, 720), false, Color(1, 1, 1, 0.3))
	draw_texture_rect(BANNER, Rect2(80, 180, 160, 288), false)
	draw_texture_rect(BANNER, Rect2(1040, 180, 160, 288), false, Color(0.6, 0.7, 1.0))
	var title = "GWENT WAR"
	draw_string(font, Vector2(640 - 200, 200), title, HORIZONTAL_ALIGNMENT_CENTER, 400, 64, Color(0.95, 0.82, 0.4))
	draw_string(font, Vector2(640 - 200, 250), "IRONBANNER", HORIZONTAL_ALIGNMENT_CENTER, 400, 32, Color(0.8, 0.7, 0.5))
	draw_string(font, Vector2(640 - 300, 320), "A row-based card battle of bluff and steel", HORIZONTAL_ALIGNMENT_CENTER, 600, 22, Color(0.85, 0.8, 0.7))
	draw_menu_button(font, Rect2(490, 440, 300, 60), "QUICK MATCH", true)
	draw_menu_button(font, Rect2(490, 520, 300, 60), "CAMPAIGN", true)
	draw_menu_button(font, Rect2(490, 600, 300, 60), "DECK BUILDER", true)
	draw_string(font, Vector2(640 - 200, 700), "ESC to quit  |  Click to select", HORIZONTAL_ALIGNMENT_CENTER, 400, 18, Color(0.6, 0.55, 0.45))

func draw_menu_button(font, rect, text, active):
	RenderKit.draw_button(self, rect, active)
	draw_string(font, Vector2(rect.position.x, rect.position.y + 40), text, HORIZONTAL_ALIGNMENT_CENTER, rect.size.x, 26, Color(0.95, 0.85, 0.6))

func draw_campaign(font):
	RenderKit.draw_result_backdrop(self, t)
	draw_texture_rect(WAR_TABLE, Rect2(0, 0, 1280, 720), false, Color(1, 1, 1, 0.2))
	draw_string(font, Vector2(0, 80), "CAMPAIGN MAP", HORIZONTAL_ALIGNMENT_CENTER, 1280, 48, Color(0.95, 0.82, 0.4))
	for i in range(campaign_stages.size()):
		var stage = campaign_stages[i]
		var r = Rect2(200 + i * 220, 280, 200, 160)
		var unlocked = i <= campaign_stage
		var col = Color(0.3, 0.25, 0.2) if not unlocked else Color(0.5, 0.4, 0.25)
		RenderKit.draw_panel(self, r)
		draw_rect(r, col, false, 3)
		draw_string(font, Vector2(r.position.x, r.position.y + 40), stage["name"], HORIZONTAL_ALIGNMENT_CENTER, r.size.x, 20, Color(0.95, 0.85, 0.6))
		draw_string(font, Vector2(r.position.x, r.position.y + 80), FACTION_NAMES[stage["faction"]], HORIZONTAL_ALIGNMENT_CENTER, r.size.x, 18, Color(0.8, 0.7, 0.5))
		draw_string(font, Vector2(r.position.x, r.position.y + 120), "Difficulty: " + str(stage["diff"] + 1), HORIZONTAL_ALIGNMENT_CENTER, r.size.x, 18, Color(0.7, 0.6, 0.4))
		if not unlocked:
			draw_string(font, Vector2(r.position.x, r.position.y + 150), "LOCKED", HORIZONTAL_ALIGNMENT_CENTER, r.size.x, 18, Color(0.6, 0.3, 0.3))
	draw_menu_button(font, Rect2(40, 640, 200, 50), "BACK", true)

func draw_deck_builder(font):
	RenderKit.draw_result_backdrop(self, t)
	draw_texture_rect(WAR_TABLE, Rect2(0, 0, 1280, 720), false, Color(1, 1, 1, 0.2))
	draw_string(font, Vector2(0, 60), "DECK BUILDER", HORIZONTAL_ALIGNMENT_CENTER, 1280, 40, Color(0.95, 0.82, 0.4))
	for i in range(3):
		var r = Rect2(40 + i * 200, 100, 180, 50)
		var active = FACTIONS[i] == deck_builder_faction
		RenderKit.draw_button(self, r, active)
		draw_string(font, Vector2(r.position.x, r.position.y + 34), FACTION_NAMES[FACTIONS[i]], HORIZONTAL_ALIGNMENT_CENTER, r.size.x, 20, Color(0.95, 0.85, 0.6))
	var all_cards = build_faction_deck(deck_builder_faction) + build_neutral_cards()
	for i in range(all_cards.size()):
		var col = i % 5
		var row = i / 5
		var r = Rect2(60 + col * 230, 200 + row * 130 - deck_builder_scroll, 200, 110)
		if r.position.y < 160 or r.position.y > 620:
			continue
		var card = all_cards[i]
		var sel = i in deck_builder_selected
		RenderKit.draw_card(self, r, sel)
		draw_string(font, Vector2(r.position.x + 10, r.position.y + 30), card["name"], HORIZONTAL_ALIGNMENT_LEFT, 180, 16, Color(0.2, 0.15, 0.1))
		draw_string(font, Vector2(r.position.x + 10, r.position.y + 55), ROW_LABELS[card["row"]], HORIZONTAL_ALIGNMENT_LEFT, 180, 14, Color(0.4, 0.3, 0.2))
		draw_string(font, Vector2(r.position.x + 10, r.position.y + 80), "STR: " + str(card["strength"]), HORIZONTAL_ALIGNMENT_LEFT, 180, 16, Color(0.3, 0.2, 0.1))
		if card["ability"] != "":
			draw_string(font, Vector2(r.position.x + 10, r.position.y + 100), card["ability"].to_upper(), HORIZONTAL_ALIGNMENT_LEFT, 180, 12, Color(0.5, 0.2, 0.1))
	draw_string(font, Vector2(0, 680), "Selected: " + str(deck_builder_selected.size()) + " / 25", HORIZONTAL_ALIGNMENT_CENTER, 1280, 22, Color(0.9, 0.8, 0.5))
	draw_menu_button(font, Rect2(40, 640, 200, 50), "BACK", true)
	draw_menu_button(font, Rect2(1040, 640, 200, 50), "START", deck_builder_selected.size() == 25)

func draw_battle(font):
	RenderKit.draw_facility(self, t, false)
	draw_texture_rect(WAR_TABLE, Rect2(0, 0, 1280, 720), false, Color(1, 1, 1, 0.15))
	RenderKit.draw_top_bar(self, "GWENT WAR - ROUND " + str(round_num))
	draw_string(font, Vector2(20, 40), "YOU: " + str(player_rounds), HORIZONTAL_ALIGNMENT_LEFT, 200, 24, Color(0.9, 0.8, 0.5))
	draw_string(font, Vector2(1060, 40), "AI: " + str(ai_rounds), HORIZONTAL_ALIGNMENT_RIGHT, 200, 24, Color(0.9, 0.5, 0.5))
	draw_string(font, Vector2(0, 40), "ROUND " + str(round_num) + " / 3", HORIZONTAL_ALIGNMENT_CENTER, 1280, 24, Color(0.95, 0.85, 0.6))
	draw_string(font, Vector2(20, 120), "OPPONENT", HORIZONTAL_ALIGNMENT_LEFT, 200, 22, Color(0.9, 0.5, 0.5))
	draw_string(font, Vector2(1160, 120), "STR: " + str(calc_score(ai_board)), HORIZONTAL_ALIGNMENT_RIGHT, 100, 22, Color(0.9, 0.5, 0.5))
	for ri in range(3):
		var row = ROWS[ri]
		var r = Rect2(200, 140 + ri * 70, 880, 60)
		RenderKit.draw_panel(self, r)
		draw_texture_rect(ROW_ICON, Rect2(210, 145 + ri * 70, 50, 50), false)
		draw_string(font, Vector2(270, 175 + ri * 70), ROW_LABELS[row], HORIZONTAL_ALIGNMENT_LEFT, 100, 18, Color(0.8, 0.7, 0.5))
		draw_string(font, Vector2(1000, 175 + ri * 70), str(calc_row_score(ai_board, row)), HORIZONTAL_ALIGNMENT_RIGHT, 60, 20, Color(0.9, 0.5, 0.5))
		for ci in range(ai_board[row].size()):
			var cx = 380 + ci * 70
			draw_texture_rect(CARD_FRAME, Rect2(cx, 145 + ri * 70, 60, 50), false)
			draw_string(font, Vector2(cx, 175 + ri * 70), str(ai_board[row][ci]["strength"]), HORIZONTAL_ALIGNMENT_CENTER, 60, 16, Color(0.1, 0.05, 0.0))
	draw_string(font, Vector2(20, 380), "YOU", HORIZONTAL_ALIGNMENT_LEFT, 200, 22, Color(0.5, 0.8, 0.5))
	draw_string(font, Vector2(1160, 380), "STR: " + str(calc_score(player_board)), HORIZONTAL_ALIGNMENT_RIGHT, 100, 22, Color(0.5, 0.8, 0.5))
	for ri in range(3):
		var row = ROWS[ri]
		var r = Rect2(200, 400 + ri * 70, 880, 60)
		RenderKit.draw_panel(self, r)
		draw_texture_rect(ROW_ICON, Rect2(210, 405 + ri * 70, 50, 50), false)
		draw_string(font, Vector2(270, 435 + ri * 70), ROW_LABELS[row], HORIZONTAL_ALIGNMENT_LEFT, 100, 18, Color(0.8, 0.7, 0.5))
		draw_string(font, Vector2(1000, 435 + ri * 70), str(calc_row_score(player_board, row)), HORIZONTAL_ALIGNMENT_RIGHT, 60, 20, Color(0.5, 0.8, 0.5))
		for ci in range(player_board[row].size()):
			var cx = 380 + ci * 70
			draw_texture_rect(CARD_FRAME, Rect2(cx, 405 + ri * 70, 60, 50), false)
			draw_string(font, Vector2(cx, 435 + ri * 70), str(player_board[row][ci]["strength"]), HORIZONTAL_ALIGNMENT_CENTER, 60, 16, Color(0.1, 0.05, 0.0))
	draw_string(font, Vector2(20, 620), "HAND (" + str(player_hand.size()) + ")", HORIZONTAL_ALIGNMENT_LEFT, 200, 20, Color(0.9, 0.8, 0.5))
	for i in range(player_hand.size()):
		var r = Rect2(60 + i * 110, 620, 100, 90)
		var sel = i == selected_card
		RenderKit.draw_card(self, r, sel)
		var card = player_hand[i]
		draw_string(font, Vector2(r.position.x + 5, r.position.y + 25), card["name"].substr(0, 12), HORIZONTAL_ALIGNMENT_LEFT, 90, 12, Color(0.15, 0.1, 0.05))
		draw_string(font, Vector2(r.position.x + 5, r.position.y + 50), ROW_LABELS[card["row"]], HORIZONTAL_ALIGNMENT_LEFT, 90, 12, Color(0.4, 0.3, 0.2))
		draw_string(font, Vector2(r.position.x + 5, r.position.y + 75), "STR " + str(card["strength"]), HORIZONTAL_ALIGNMENT_LEFT, 90, 14, Color(0.3, 0.2, 0.1))
	draw_menu_button(font, Rect2(1100, 640, 160, 60), "PASS", not player_passed)
	if message != "":
		RenderKit.draw_modal(self, Rect2(340, 300, 600, 80))
		draw_string(font, Vector2(340, 345), message, HORIZONTAL_ALIGNMENT_CENTER, 600, 22, Color(0.95, 0.85, 0.6))
	if player_passed:
		draw_string(font, Vector2(0, 600), "YOU HAVE PASSED", HORIZONTAL_ALIGNMENT_CENTER, 1280, 24, Color(0.9, 0.6, 0.3))
	if ai_passed:
		draw_string(font, Vector2(0, 130), "OPPONENT HAS PASSED", HORIZONTAL_ALIGNMENT_CENTER, 1280, 24, Color(0.9, 0.6, 0.3))
	if match_over:
		RenderKit.draw_modal(self, Rect2(340, 280, 600, 200))
		var txt = "VICTORY!" if match_winner == "player" else "DEFEAT"
		draw_string(font, Vector2(340, 360), txt, HORIZONTAL_ALIGNMENT_CENTER, 600, 48, Color(0.95, 0.82, 0.4))
		draw_menu_button(font, Rect2(490, 400, 300, 60), "CONTINUE", true)

func draw_result(font):
	RenderKit.draw_result_backdrop(self, t)
	draw_texture_rect(WAR_TABLE, Rect2(0, 0, 1280, 720), false, Color(1, 1, 1, 0.2))
	var win = match_winner == "player"
	RenderKit.draw_verdict(self, win)
	var txt = "VICTORY!" if win else "DEFEAT"
	draw_string(font, Vector2(0, 200), txt, HORIZONTAL_ALIGNMENT_CENTER, 1280, 72, Color(0.95, 0.82, 0.4) if win else Color(0.8, 0.3, 0.3))
	draw_string(font, Vector2(0, 280), "Rounds won: " + str(player_rounds) + " - " + str(ai_rounds), HORIZONTAL_ALIGNMENT_CENTER, 1280, 28, Color(0.85, 0.8, 0.7))
	draw_menu_button(font, Rect2(490, 560, 300, 60), "RETURN TO TITLE", true)