extends Node2D

const RenderKit = preload("res://RenderKit.gd")
const CASTLE_SVG = preload("res://assets/authored/castle.svg")
const FARM_SVG = preload("res://assets/authored/farm.svg")
const BARRACKS_SVG = preload("res://assets/authored/barracks.svg")
const MARKET_SVG = preload("res://assets/authored/market.svg")
const RIVAL_SVG = preload("res://assets/authored/rival.svg")

const VIEW_W = 1280.0
const VIEW_H = 720.0

const C_PARCH = Color(0.93, 0.87, 0.72)
const C_PARCH_D = Color(0.82, 0.74, 0.56)
const C_INK = Color(0.18, 0.12, 0.06)
const C_INK_SOFT = Color(0.32, 0.24, 0.14)
const C_GOLD = Color(0.85, 0.68, 0.24)
const C_GOLD_D = Color(0.62, 0.46, 0.12)
const C_WAX = Color(0.72, 0.18, 0.14)
const C_WAX_D = Color(0.48, 0.10, 0.08)
const C_GREEN = Color(0.32, 0.52, 0.24)
const C_BLUE = Color(0.24, 0.36, 0.58)
const C_PURPLE = Color(0.42, 0.28, 0.52)
const C_DARK = Color(0.10, 0.07, 0.04)

const CARD_W = 170.0
const CARD_H = 220.0
const HAND_Y = 470.0
const HAND_X0 = 300.0
const HAND_GAP = 180.0

const MAP_X = 40.0
const MAP_Y = 90.0
const MAP_W = 760.0
const MAP_H = 360.0

const SIDE_X = 830.0
const SIDE_Y = 90.0
const SIDE_W = 410.0

const CARD_DEFS = {
	"farm": {"name": "Farm", "cost": 2, "kind": "build", "desc": "Build a farm. +1 food each turn.", "color": C_GREEN},
	"barracks": {"name": "Barracks", "cost": 3, "kind": "build", "desc": "Build barracks. +1 troop each turn.", "color": C_BLUE},
	"market": {"name": "Market", "cost": 2, "kind": "build", "desc": "Build a market. +1 gold each turn.", "color": C_GOLD_D},
	"recruit": {"name": "Recruit", "cost": 1, "kind": "recruit", "desc": "Recruit 2 soldiers.", "color": C_WAX},
	"attack": {"name": "Attack", "cost": 2, "kind": "attack", "desc": "Send army at a rival. Needs 3 troops.", "color": C_WAX_D},
	"diplomacy": {"name": "Diplomacy", "cost": 1, "kind": "diplomacy", "desc": "Truce with a rival for 2 turns.", "color": C_PURPLE},
	"levy": {"name": "Levy", "cost": 0, "kind": "resource", "desc": "Gain 1 gold.", "color": C_INK_SOFT},
	"muster": {"name": "Muster", "cost": 0, "kind": "resource", "desc": "Gain 1 troop.", "color": C_INK_SOFT},
	"harvest": {"name": "Harvest", "cost": 0, "kind": "resource", "desc": "Gain 1 food.", "color": C_INK_SOFT},
	"upgrade": {"name": "Royal Decree", "cost": 3, "kind": "upgrade", "desc": "Trash a card, draw a stronger one.", "color": C_GOLD},
}

var state = "title"
var font = null
var t = 0.0
var rng = RandomNumberGenerator.new()

var gold = 3
var food = 3
var troops = 2
var turn = 1
var max_turns = 12
var plays_left = 3
var hand = []
var deck = []
var discard = []
var selected_card = -1
var hover_card = -1
var message = ""
var message_timer = 0.0
var log_lines = []
var territories = []
var rivals = []
var history = []
var result_win = false
var result_reason = ""
var flash = 0.0
var flash_color = Color.WHITE
var attack_target = -1
var diplomacy_target = -1
var pending_action = ""
var buttons = []
var title_buttons = []
var result_buttons = []
var scenario = ""

func _ready():
	font = ThemeDB.fallback_font
	rng.seed = 12345
	var args = OS.get_cmdline_user_args()
	for i in range(args.size()):
		if args[i] == "--scenario" and i + 1 < args.size():
			scenario = args[i + 1]
	if scenario == "":
		state = "title"
	else:
		start_campaign()
		if scenario == "battle":
			gold = 6
			food = 5
			troops = 6
			turn = 4
			plays_left = 3
			draw_hand()
			message = "War council: rivals mass at the border."
		elif scenario == "near_victory":
			gold = 10
			food = 8
			troops = 9
			turn = 10
			plays_left = 3
			for r in rivals:
				r["alive"] = false
			rivals[0]["alive"] = true
			rivals[0]["troops"] = 1
			draw_hand()
			message = "One rival lord remains. Finish it."
		elif scenario == "defeat":
			gold = 0
			food = 0
			troops = 0
			turn = 8
			plays_left = 3
			draw_hand()
			message = "The kingdom is besieged."
	queue_redraw()

func start_campaign():
	state = "play"
	gold = 3
	food = 3
	troops = 2
	turn = 1
	plays_left = 3
	selected_card = -1
	hover_card = -1
	message = "A new kingdom rises. Play up to 3 cards per turn."
	message_timer = 3.0
	log_lines = []
	history = []
	result_win = false
	result_reason = ""
	deck = []
	discard = []
	hand = []
	for i in range(5):
		deck.append("levy")
	for i in range(3):
		deck.append("muster")
	for i in range(3):
		deck.append("harvest")
	for i in range(2):
		deck.append("farm")
	for i in range(2):
		deck.append("market")
	deck.append("barracks")
	deck.append("recruit")
	deck.append("attack")
	deck.append("diplomacy")
	shuffle_deck()
	territories = [
		{"name": "Crown Keep", "owner": "player", "x": 0.5, "y": 0.5, "kind": "castle"},
	]
	rivals = [
		{"name": "Lord Vex", "alive": true, "troops": 3, "color": C_PURPLE, "x": 0.18, "y": 0.22},
		{"name": "Baroness Ash", "alive": true, "troops": 3, "color": C_WAX, "x": 0.82, "y": 0.22},
		{"name": "Duke Morrow", "alive": true, "troops": 3, "color": C_BLUE, "x": 0.5, "y": 0.85},
	]
	draw_hand()
	queue_redraw()

func shuffle_deck():
	for i in range(deck.size() - 1, 0, -1):
		var j = rng.randi_range(0, i)
		var tmp = deck[i]
		deck[i] = deck[j]
		deck[j] = tmp

func draw_hand():
	hand = []
	for i in range(5):
		if deck.size() == 0:
			if discard.size() == 0:
				break
			deck = discard.duplicate()
			discard = []
			shuffle_deck()
		if deck.size() > 0:
			hand.append(deck.pop_back())

func play_card(idx):
	if idx < 0 or idx >= hand.size():
		return
	if plays_left <= 0:
		message = "No plays left this turn. End turn to continue."
		message_timer = 2.0
		return
	var cid = hand[idx]
	var def = CARD_DEFS[cid]
	var cost = def["cost"]
	if gold < cost:
		message = "Not enough gold (%d needed)." % cost
		message_timer = 2.0
		return
	if def["kind"] == "attack":
		if troops < 3:
			message = "Need 3 troops to attack."
			message_timer = 2.0
			return
		var target = -1
		for i in range(rivals.size()):
			if rivals[i]["alive"]:
				target = i
				break
		if target < 0:
			message = "No rivals remain."
			message_timer = 2.0
			return
		gold -= cost
		troops -= 3
		var r = rivals[target]
		var roll = rng.randi_range(1, 6) + troops
		var def_roll = rng.randi_range(1, 6) + r["troops"]
		if roll >= def_roll:
			r["alive"] = false
			message = "Victory! %s's territory falls." % r["name"]
			flash = 0.6
			flash_color = C_GOLD
			deck.append("upgrade")
			history.append("Turn %d: Conquered %s" % [turn, r["name"]])
		else:
			r["troops"] = max(1, r["troops"] - 1)
			message = "Attack repelled. %s loses a troop." % r["name"]
			flash = 0.4
			flash_color = C_WAX
			history.append("Turn %d: Failed attack on %s" % [turn, r["name"]])
		hand.remove_at(idx)
		discard.append(cid)
		plays_left -= 1
		check_end()
		queue_redraw()
		return
	if def["kind"] == "diplomacy":
		gold -= cost
		var target = -1
		for i in range(rivals.size()):
			if rivals[i]["alive"]:
				target = i
				break
		if target >= 0:
			rivals[target]["truce"] = 2
			message = "Truce with %s for 2 turns." % rivals[target]["name"]
			history.append("Turn %d: Truce with %s" % [turn, rivals[target]["name"]])
		hand.remove_at(idx)
		discard.append(cid)
		plays_left -= 1
		queue_redraw()
		return
	if def["kind"] == "build":
		gold -= cost
		var kind = cid
		var px = 0.5
		var py = 0.5
		var count = 0
		for tt in territories:
			if tt["owner"] == "player":
				count += 1
		var angle = count * 1.2
		px = 0.5 + cos(angle) * 0.22
		py = 0.5 + sin(angle) * 0.22
		territories.append({"name": def["name"], "owner": "player", "x": px, "y": py, "kind": kind})
		message = "Built %s." % def["name"]
		history.append("Turn %d: Built %s" % [turn, def["name"]])
		hand.remove_at(idx)
		discard.append(cid)
		plays_left -= 1
		queue_redraw()
		return
	if def["kind"] == "recruit":
		gold -= cost
		troops += 2
		message = "Recruited 2 soldiers."
		history.append("Turn %d: Recruited soldiers" % turn)
		hand.remove_at(idx)
		discard.append(cid)
		plays_left -= 1
		queue_redraw()
		return
	if def["kind"] == "resource":
		gold -= cost
		if cid == "levy":
			gold += 1
			message = "Levy collected: +1 gold."
		elif cid == "muster":
			troops += 1
			message = "Muster: +1 troop."
		elif cid == "harvest":
			food += 1
			message = "Harvest: +1 food."
		hand.remove_at(idx)
		discard.append(cid)
		plays_left -= 1
		queue_redraw()
		return
	if def["kind"] == "upgrade":
		gold -= cost
		message = "Royal Decree: deck strengthened."
		deck.append("upgrade")
		hand.remove_at(idx)
		discard.append(cid)
		plays_left -= 1
		queue_redraw()
		return

func end_turn():
	if state != "play":
		return
	# income
	var farms = 0
	var barracks = 0
	var markets = 0
	for tt in territories:
		if tt["owner"] == "player":
			if tt["kind"] == "farm":
				farms += 1
			elif tt["kind"] == "barracks":
				barracks += 1
			elif tt["kind"] == "market":
				markets += 1
	gold += 1 + markets
	food += 1 + farms
	troops += barracks
	# rivals act
	for r in rivals:
		if not r["alive"]:
			continue
		if r.has("truce") and r["truce"] > 0:
			r["truce"] -= 1
			continue
		r["troops"] += 1
		if r["troops"] >= 5 and rng.randf() < 0.5:
			# attack player
			if troops > 0:
				troops -= 1
				r["troops"] -= 2
				message = "%s raids your lands! -1 troop." % r["name"]
				flash = 0.4
				flash_color = C_WAX
			else:
				# lose a territory
				var lost = false
				for i in range(territories.size() - 1, -1, -1):
					if territories[i]["owner"] == "player" and territories[i]["kind"] != "castle":
						territories.remove_at(i)
						lost = true
						break
				if lost:
					message = "%s seizes a territory!" % r["name"]
					flash = 0.5
					flash_color = C_WAX
				else:
					message = "%s besieges the Crown Keep!" % r["name"]
	# discard hand
	for c in hand:
		discard.append(c)
	hand = []
	turn += 1
	plays_left = 3
	selected_card = -1
	hover_card = -1
	draw_hand()
	message_timer = 2.5
	check_end()
	queue_redraw()

func check_end():
	if state != "play":
		return
	var alive_rivals = 0
	for r in rivals:
		if r["alive"]:
			alive_rivals += 1
	if alive_rivals == 0:
		state = "result"
		result_win = true
		result_reason = "All rival lords have been conquered. The kingdom is united!"
		return
	var player_terr = 0
	for tt in territories:
		if tt["owner"] == "player":
			player_terr += 1
	if player_terr == 0:
		state = "result"
		result_win = false
		result_reason = "All your territories have fallen. The kingdom is lost."
		return
	if turn > max_turns:
		state = "result"
		result_win = alive_rivals <= 1
		if result_win:
			result_reason = "The campaign ends. Your kingdom stands strong."
		else:
			result_reason = "The campaign ends. Rivals still hold the field."

func _process(delta):
	t += delta
	if message_timer > 0:
		message_timer -= delta
	if flash > 0:
		flash -= delta
	queue_redraw()

func _input(event):
	if event is InputEventKey and event.pressed and not event.echo:
		if event.keycode == KEY_SPACE:
			if state == "play":
				end_turn()
			elif state == "title":
				start_campaign()
			elif state == "result":
				state = "title"
		elif event.keycode == KEY_ESCAPE:
			if state == "play":
				state = "title"
			elif state == "result":
				state = "title"
		elif event.keycode >= KEY_1 and event.keycode <= KEY_5:
			if state == "play":
				var idx = event.keycode - KEY_1
				play_card(idx)
	elif event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
		handle_click(event.position)
	elif event is InputEventMouseMotion:
		handle_hover(event.position)

func handle_hover(pos):
	hover_card = -1
	if state == "play":
		for i in range(hand.size()):
			var r = card_rect(i)
			if r.has_point(pos):
				hover_card = i
				break

func card_rect(i):
	var n = hand.size()
	var total_w = n * CARD_W + (n - 1) * (HAND_GAP - CARD_W)
	var start_x = (VIEW_W - total_w) * 0.5
	return Rect2(start_x + i * HAND_GAP, HAND_Y, CARD_W, CARD_H)

func handle_click(pos):
	if state == "title":
		var btn = Rect2(VIEW_W * 0.5 - 160, 440, 320, 70)
		if btn.has_point(pos):
			start_campaign()
		return
	if state == "result":
		var btn = Rect2(VIEW_W * 0.5 - 160, 560, 320, 70)
		if btn.has_point(pos):
			state = "title"
		return
	if state == "play":
		for i in range(hand.size()):
			var r = card_rect(i)
			if r.has_point(pos):
				play_card(i)
				return
		var end_btn = Rect2(VIEW_W - 220, 640, 190, 60)
		if end_btn.has_point(pos):
			end_turn()
			return

func _draw():
	if font == null:
		font = ThemeDB.fallback_font
	if state == "title":
		draw_title()
	elif state == "play":
		draw_play()
	elif state == "result":
		draw_result()

func draw_title():
	RenderKit.draw_title_backdrop(self, t)
	# castle illustration
	var castle_pos = Vector2(VIEW_W * 0.5 - 110, 120)
	draw_texture_rect(CASTLE_SVG, Rect2(castle_pos, Vector2(220, 220)), false)
	# title text
	draw_string(font, Vector2(VIEW_W * 0.5 - 260, 400), "KINGDOM CARDS", HORIZONTAL_ALIGNMENT_CENTER, 520, 64, C_INK)
	draw_string(font, Vector2(VIEW_W * 0.5 - 260, 430), "A Card-Driven Kingdom", HORIZONTAL_ALIGNMENT_CENTER, 520, 24, C_INK_SOFT)
	# start button
	var btn = Rect2(VIEW_W * 0.5 - 160, 440, 320, 70)
	RenderKit.draw_button(self, btn, true)
	draw_string(font, Vector2(btn.position.x, btn.position.y + 46), "BEGIN CAMPAIGN", HORIZONTAL_ALIGNMENT_CENTER, btn.size.x, 28, C_INK)
	# instructions
	draw_string(font, Vector2(VIEW_W * 0.5 - 300, 560), "Play up to 3 cards per turn. Build, recruit, attack, negotiate.", HORIZONTAL_ALIGNMENT_CENTER, 600, 22, C_INK_SOFT)
	draw_string(font, Vector2(VIEW_W * 0.5 - 300, 590), "Click cards or press 1-5. SPACE ends turn. Conquer all rivals to win.", HORIZONTAL_ALIGNMENT_CENTER, 600, 22, C_INK_SOFT)
	# rival illustrations
	draw_texture_rect(RIVAL_SVG, Rect2(80, 480, 120, 120), false)
	draw_texture_rect(RIVAL_SVG, Rect2(VIEW_W - 200, 480, 120, 120), false)

func draw_play():
	RenderKit.draw_map(self, t)
	# map panel
	var map_rect = Rect2(MAP_X, MAP_Y, MAP_W, MAP_H)
	RenderKit.draw_panel(self, map_rect)
	draw_string(font, Vector2(MAP_X + 16, MAP_Y + 30), "THE REALM", HORIZONTAL_ALIGNMENT_LEFT, 300, 24, C_INK)
	# draw territories
	for tt in territories:
		var px = MAP_X + 40 + tt["x"] * (MAP_W - 80)
		var py = MAP_Y + 50 + tt["y"] * (MAP_H - 100)
		var tex = CASTLE_SVG
		if tt["kind"] == "farm":
			tex = FARM_SVG
		elif tt["kind"] == "barracks":
			tex = BARRACKS_SVG
		elif tt["kind"] == "market":
			tex = MARKET_SVG
		draw_texture_rect(tex, Rect2(px - 30, py - 30, 60, 60), false)
	# draw rivals
	for r in rivals:
		if not r["alive"]:
			continue
		var px = MAP_X + 40 + r["x"] * (MAP_W - 80)
		var py = MAP_Y + 50 + r["y"] * (MAP_H - 100)
		draw_texture_rect(RIVAL_SVG, Rect2(px - 30, py - 30, 60, 60), false)
		draw_string(font, Vector2(px - 60, py + 50), r["name"], HORIZONTAL_ALIGNMENT_CENTER, 120, 18, C_INK)
		draw_string(font, Vector2(px - 60, py + 68), "Troops: %d" % r["troops"], HORIZONTAL_ALIGNMENT_CENTER, 120, 16, C_INK_SOFT)
		if r.has("truce") and r["truce"] > 0:
			draw_string(font, Vector2(px - 60, py + 84), "Truce: %d" % r["truce"], HORIZONTAL_ALIGNMENT_CENTER, 120, 16, C_BLUE)
	# side panel
	var side_rect = Rect2(SIDE_X, SIDE_Y, SIDE_W, MAP_H)
	RenderKit.draw_panel(self, side_rect)
	draw_string(font, Vector2(SIDE_X + 16, SIDE_Y + 30), "ROYAL LEDGER", HORIZONTAL_ALIGNMENT_LEFT, 300, 24, C_INK)
	draw_string(font, Vector2(SIDE_X + 16, SIDE_Y + 70), "Turn %d / %d" % [turn, max_turns], HORIZONTAL_ALIGNMENT_LEFT, 300, 22, C_INK)
	draw_string(font, Vector2(SIDE_X + 16, SIDE_Y + 100), "Plays left: %d" % plays_left, HORIZONTAL_ALIGNMENT_LEFT, 300, 22, C_INK)
	# resources
	draw_string(font, Vector2(SIDE_X + 16, SIDE_Y + 140), "Gold: %d" % gold, HORIZONTAL_ALIGNMENT_LEFT, 300, 22, C_GOLD_D)
	draw_string(font, Vector2(SIDE_X + 16, SIDE_Y + 170), "Food: %d" % food, HORIZONTAL_ALIGNMENT_LEFT, 300, 22, C_GREEN)
	draw_string(font, Vector2(SIDE_X + 16, SIDE_Y + 200), "Troops: %d" % troops, HORIZONTAL_ALIGNMENT_LEFT, 300, 22, C_WAX)
	# log
	draw_string(font, Vector2(SIDE_X + 16, SIDE_Y + 240), "CHRONICLE", HORIZONTAL_ALIGNMENT_LEFT, 300, 20, C_INK)
	var ly = SIDE_Y + 270
	var start = max(0, history.size() - 4)
	for i in range(start, history.size()):
		draw_string(font, Vector2(SIDE_X + 16, ly), history[i], HORIZONTAL_ALIGNMENT_LEFT, SIDE_W - 32, 16, C_INK_SOFT)
		ly += 22
	# message
	if message_timer > 0 and message != "":
		var msg_rect = Rect2(MAP_X, MAP_Y + MAP_H + 10, MAP_W, 40)
		RenderKit.draw_panel(self, msg_rect)
		draw_string(font, Vector2(MAP_X + 16, MAP_Y + MAP_H + 38), message, HORIZONTAL_ALIGNMENT_LEFT, MAP_W - 32, 20, C_INK)
	# hand
	for i in range(hand.size()):
		draw_card(i)
	# end turn button
	var end_btn = Rect2(VIEW_W - 220, 640, 190, 60)
	RenderKit.draw_button(self, end_btn, plays_left == 0)
	draw_string(font, Vector2(end_btn.position.x, end_btn.position.y + 40), "END TURN", HORIZONTAL_ALIGNMENT_CENTER, end_btn.size.x, 24, C_INK)
	# flash
	if flash > 0:
		var a = flash * 0.5
		draw_rect(Rect2(0, 0, VIEW_W, VIEW_H), Color(flash_color.r, flash_color.g, flash_color.b, a))

func draw_card(i):
	var r = card_rect(i)
	var cid = hand[i]
	var def = CARD_DEFS[cid]
	var active = i == hover_card
	RenderKit.draw_upgrade_card(self, r, "boat", active)
	# card color band
	var band = Rect2(r.position.x + 8, r.position.y + 8, r.size.x - 16, 40)
	draw_rect(band, def["color"])
	draw_string(font, Vector2(r.position.x + 12, r.position.y + 36), def["name"], HORIZONTAL_ALIGNMENT_LEFT, r.size.x - 24, 22, C_PARCH)
	# cost
	draw_circle(Vector2(r.position.x + r.size.x - 24, r.position.y + 28), 16, C_GOLD)
	draw_string(font, Vector2(r.position.x + r.size.x - 40, r.position.y + 36), str(def["cost"]), HORIZONTAL_ALIGNMENT_CENTER, 32, 20, C_INK)
	# description
	draw_multiline_string(font, Vector2(r.position.x + 12, r.position.y + 80), def["desc"], HORIZONTAL_ALIGNMENT_LEFT, r.size.x - 24, 18, 4, C_INK)
	# key hint
	draw_string(font, Vector2(r.position.x + 12, r.position.y + r.size.y - 16), "[%d]" % (i + 1), HORIZONTAL_ALIGNMENT_LEFT, 60, 18, C_INK_SOFT)

func draw_result():
	RenderKit.draw_result_backdrop(self, t)
	var win = result_win
	var title = "VICTORY" if win else "DEFEAT"
	var col = C_GOLD if win else C_WAX
	draw_string(font, Vector2(VIEW_W * 0.5 - 300, 200), title, HORIZONTAL_ALIGNMENT_CENTER, 600, 72, col)
	draw_string(font, Vector2(VIEW_W * 0.5 - 400, 260), result_reason, HORIZONTAL_ALIGNMENT_CENTER, 800, 26, C_INK)
	# stats
	var panel = Rect2(VIEW_W * 0.5 - 300, 300, 600, 220)
	RenderKit.draw_panel(self, panel)
	draw_string(font, Vector2(panel.position.x + 20, panel.position.y + 40), "Campaign Summary", HORIZONTAL_ALIGNMENT_LEFT, 400, 26, C_INK)
	draw_string(font, Vector2(panel.position.x + 20, panel.position.y + 80), "Turns survived: %d" % (turn - 1), HORIZONTAL_ALIGNMENT_LEFT, 400, 22, C_INK_SOFT)
	var alive = 0
	for r in rivals:
		if r["alive"]:
			alive += 1
	draw_string(font, Vector2(panel.position.x + 20, panel.position.y + 110), "Rivals remaining: %d" % alive, HORIZONTAL_ALIGNMENT_LEFT, 400, 22, C_INK_SOFT)
	var terr = 0
	for tt in territories:
		if tt["owner"] == "player":
			terr += 1
	draw_string(font, Vector2(panel.position.x + 20, panel.position.y + 140), "Territories held: %d" % terr, HORIZONTAL_ALIGNMENT_LEFT, 400, 22, C_INK_SOFT)
	draw_string(font, Vector2(panel.position.x + 20, panel.position.y + 170), "Deck size: %d" % (deck.size() + discard.size() + hand.size()), HORIZONTAL_ALIGNMENT_LEFT, 400, 22, C_INK_SOFT)
	# history
	var hy = panel.position.y + 200
	for i in range(min(3, history.size())):
		draw_string(font, Vector2(panel.position.x + 20, hy), history[history.size() - 1 - i], HORIZONTAL_ALIGNMENT_LEFT, 560, 16, C_INK_SOFT)
		hy += 20
	# button
	var btn = Rect2(VIEW_W * 0.5 - 160, 560, 320, 70)
	RenderKit.draw_button(self, btn, true)
	draw_string(font, Vector2(btn.position.x, btn.position.y + 46), "NEW CAMPAIGN", HORIZONTAL_ALIGNMENT_CENTER, btn.size.x, 28, C_INK)
	# castle illustration
	draw_texture_rect(CASTLE_SVG, Rect2(VIEW_W * 0.5 - 60, 60, 120, 120), false)