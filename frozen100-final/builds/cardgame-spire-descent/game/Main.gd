extends Node2D

const FONT_SIZE = 24
const CARD_W = 150
const CARD_H = 200
const HAND_Y = 560
const ENERGY_MAX = 3
const DRAW_PER_TURN = 5

var font: Font
var state = "title"
var t = 0.0
var rng = RandomNumberGenerator.new()

var spire_tex: Texture2D
var warrior_tex: Texture2D
var rogue_tex: Texture2D
var mage_tex: Texture2D
var enemy_tex: Texture2D

var player_class = ""
var player_hp = 80
var player_max_hp = 80
var player_block = 0
var player_energy = 3
var player_strength = 0
var player_dex = 0
var relics = []
var deck = []
var hand = []
var discard = []
var draw_pile = []
var floor_num = 1
var act = 1
var gold = 50
var enemies = []
var turn = 0
var combat_over = false
var reward_cards = []
var map_nodes = []
var current_node = -1
var message = ""
var message_timer = 0.0
var stats = {"kills": 0, "cards_played": 0, "damage_dealt": 0, "floors": 0}
var shivs_created = 0
var orbs_channeled = 0
var selected_card = -1
var hover_card = -1
var buttons = []
var scenario = ""

func _ready():
    font = ThemeDB.fallback_font
    rng.seed = 12345
    spire_tex = preload("res://assets/authored/spire.svg")
    warrior_tex = preload("res://assets/authored/warrior.svg")
    rogue_tex = preload("res://assets/authored/rogue.svg")
    mage_tex = preload("res://assets/authored/mage.svg")
    enemy_tex = preload("res://assets/authored/enemy.svg")
    var args = OS.get_cmdline_user_args()
    for i in range(args.size()):
        if args[i] == "--scenario" and i + 1 < args.size():
            scenario = args[i + 1]
    if scenario == "combat":
        start_run("Warrior")
        start_combat()
    elif scenario == "reward":
        start_run("Rogue")
        start_combat()
        for e in enemies:
            e["hp"] = 0
        combat_over = true
        generate_rewards()
        state = "reward"
    elif scenario == "map":
        start_run("Mage")
        state = "map"
        generate_map()
    elif scenario == "victory":
        start_run("Warrior")
        state = "victory"
    else:
        state = "title"

func start_run(cls):
    player_class = cls
    player_max_hp = 80
    player_hp = 80
    player_block = 0
    player_energy = ENERGY_MAX
    player_strength = 0
    player_dex = 0
    relics = []
    gold = 50
    floor_num = 1
    act = 1
    stats = {"kills": 0, "cards_played": 0, "damage_dealt": 0, "floors": 0}
    shivs_created = 0
    orbs_channeled = 0
    deck = []
    if cls == "Warrior":
        deck = [make_card("Strike", "attack", 6, 1, "common"), make_card("Strike", "attack", 6, 1, "common"), make_card("Strike", "attack", 6, 1, "common"), make_card("Strike", "attack", 6, 1, "common"), make_card("Strike", "attack", 6, 1, "common"), make_card("Defend", "skill", 5, 1, "common"), make_card("Defend", "skill", 5, 1, "common"), make_card("Defend", "skill", 5, 1, "common"), make_card("Defend", "skill", 5, 1, "common"), make_card("Bash", "attack", 8, 2, "uncommon")]
    elif cls == "Rogue":
        deck = [make_card("Strike", "attack", 6, 1, "common"), make_card("Strike", "attack", 6, 1, "common"), make_card("Strike", "attack", 6, 1, "common"), make_card("Strike", "attack", 6, 1, "common"), make_card("Strike", "attack", 6, 1, "common"), make_card("Defend", "skill", 5, 1, "common"), make_card("Defend", "skill", 5, 1, "common"), make_card("Defend", "skill", 5, 1, "common"), make_card("Defend", "skill", 5, 1, "common"), make_card("Shiv", "attack", 4, 0, "common")]
    else:
        deck = [make_card("Strike", "attack", 6, 1, "common"), make_card("Strike", "attack", 6, 1, "common"), make_card("Strike", "attack", 6, 1, "common"), make_card("Strike", "attack", 6, 1, "common"), make_card("Defend", "skill", 5, 1, "common"), make_card("Defend", "skill", 5, 1, "common"), make_card("Defend", "skill", 5, 1, "common"), make_card("Zap", "skill", 0, 1, "uncommon"), make_card("Dualcast", "attack", 8, 1, "uncommon"), make_card("Orb", "power", 0, 1, "rare")]

func make_card(nm, tp, val, cost, rarity):
    return {"name": nm, "type": tp, "value": val, "cost": cost, "rarity": rarity}

func start_combat():
    state = "combat"
    combat_over = false
    turn = 0
    player_block = 0
    player_energy = ENERGY_MAX
    draw_pile = deck.duplicate()
    draw_pile.shuffle()
    hand = []
    discard = []
    enemies = []
    var ehp = 30 + floor_num * 8
    if floor_num % 5 == 0:
        ehp = 60 + floor_num * 10
        enemies.append({"name": "Spire Warden", "hp": ehp, "max_hp": ehp, "intent": "attack", "intent_val": 14, "block": 0, "phase": 1})
    else:
        enemies.append({"name": "Ember Wraith", "hp": ehp, "max_hp": ehp, "intent": "attack", "intent_val": 8, "block": 0, "phase": 1})
        if floor_num >= 3:
            enemies.append({"name": "Cinder Imp", "hp": 18, "max_hp": 18, "intent": "attack", "intent_val": 5, "block": 0, "phase": 1})
    start_turn()

func start_turn():
    turn += 1
    player_block = 0
    player_energy = ENERGY_MAX
    if "Ember Heart" in relics:
        player_energy += 1
    var draw_count = DRAW_PER_TURN
    if turn == 1 and "Storm Lens" in relics:
        draw_count += 2
    for i in range(draw_count):
        draw_card()
    for e in enemies:
        if e["hp"] > 0:
            e["intent"] = "attack"
            e["intent_val"] = 6 + floor_num * 2 + rng.randi_range(0, 4)
            if rng.randf() < 0.25:
                e["intent"] = "buff"
                e["intent_val"] = 3

func draw_card():
    if draw_pile.size() == 0:
        if discard.size() == 0:
            return
        draw_pile = discard.duplicate()
        discard = []
        draw_pile.shuffle()
    if hand.size() < 10:
        hand.append(draw_pile.pop_back())

func play_card(idx):
    if idx < 0 or idx >= hand.size():
        return
    var c = hand[idx]
    if c["cost"] > player_energy:
        message = "Not enough energy!"
        message_timer = 1.0
        return
    player_energy -= c["cost"]
    stats["cards_played"] += 1
    if c["type"] == "attack":
        var dmg = c["value"] + player_strength
        if c["name"] == "Shiv":
            shivs_created += 1
        if c["name"] == "Dualcast":
            dmg += orbs_channeled * 4
        var target = -1
        for i in range(enemies.size()):
            if enemies[i]["hp"] > 0:
                target = i
                break
        if target >= 0:
            var e = enemies[target]
            var actual = dmg
            if e["block"] > 0:
                var absorbed = min(e["block"], actual)
                e["block"] -= absorbed
                actual -= absorbed
            e["hp"] -= actual
            stats["damage_dealt"] += actual
            message = "%s hits for %d!" % [c["name"], actual]
            message_timer = 0.8
    elif c["type"] == "skill":
        if c["name"] == "Defend":
            player_block += c["value"] + player_dex
        elif c["name"] == "Zap":
            orbs_channeled += 1
            message = "Orb channelled!"
            message_timer = 0.8
        else:
            player_block += c["value"]
    elif c["type"] == "power":
        if c["name"] == "Orb":
            orbs_channeled += 1
            player_strength += 2
            message = "Power surges!"
            message_timer = 0.8
    hand.remove_at(idx)
    discard.append(c)
    check_combat_end()

func check_combat_end():
    var all_dead = true
    for e in enemies:
        if e["hp"] > 0:
            all_dead = false
    if all_dead:
        combat_over = true
        stats["kills"] += enemies.size()
        stats["floors"] += 1
        generate_rewards()
        state = "reward"

func end_turn():
    if combat_over:
        return
    for e in enemies:
        if e["hp"] <= 0:
            continue
        if e["intent"] == "attack":
            var dmg = e["intent_val"]
            if player_block > 0:
                var absorbed = min(player_block, dmg)
                player_block -= absorbed
                dmg -= absorbed
            player_hp -= dmg
            message = "%s strikes for %d!" % [e["name"], dmg]
            message_timer = 0.8
        elif e["intent"] == "buff":
            e["intent_val"] += 2
            message = "%s grows stronger!" % e["name"]
            message_timer = 0.8
    if player_hp <= 0:
        player_hp = 0
        state = "gameover"
        return
    start_turn()

func generate_rewards():
    reward_cards = []
    var pool = []
    if player_class == "Warrior":
        pool = [make_card("Cleave", "attack", 8, 1, "common"), make_card("Iron Wave", "attack", 5, 1, "uncommon"), make_card("Bash", "attack", 10, 2, "uncommon"), make_card("Shrug", "skill", 8, 1, "common"), make_card("Inflame", "power", 0, 1, "rare")]
    elif player_class == "Rogue":
        pool = [make_card("Shiv", "attack", 4, 0, "common"), make_card("Backstab", "attack", 11, 1, "uncommon"), make_card("Blade Dance", "attack", 6, 1, "common"), make_card("Dodge", "skill", 8, 1, "common"), make_card("Footwork", "power", 0, 1, "rare")]
    else:
        pool = [make_card("Zap", "skill", 0, 1, "common"), make_card("Dualcast", "attack", 8, 1, "uncommon"), make_card("Ball Lightning", "attack", 7, 1, "common"), make_card("Glacier", "skill", 10, 2, "uncommon"), make_card("Electrodynamics", "power", 0, 2, "rare")]
    pool.shuffle()
    for i in range(3):
        if i < pool.size():
            reward_cards.append(pool[i])

func pick_reward(idx):
    if idx >= 0 and idx < reward_cards.size():
        deck.append(reward_cards[idx])
    if floor_num % 5 == 0:
        relics.append("Ember Heart")
    elif floor_num % 3 == 0:
        relics.append("Storm Lens")
    floor_num += 1
    if floor_num > 15:
        state = "victory"
    else:
        state = "map"
        generate_map()

func generate_map():
    map_nodes = []
    var cols = 5
    for c in range(cols):
        var count = 2 if c < cols - 1 else 1
        for r in range(count):
            var x = 200 + c * 220
            var y = 200 + r * 180 + (c % 2) * 60
            var tp = "combat"
            if c == cols - 1:
                tp = "boss"
            elif rng.randf() < 0.2:
                tp = "shop"
            elif rng.randf() < 0.2:
                tp = "rest"
            elif rng.randf() < 0.15:
                tp = "elite"
            map_nodes.append({"x": x, "y": y, "type": tp, "col": c, "row": r, "visited": false})

func enter_node(idx):
    if idx < 0 or idx >= map_nodes.size():
        return
    var node = map_nodes[idx]
    if node["type"] == "shop":
        state = "shop"
    elif node["type"] == "rest":
        player_hp = min(player_max_hp, player_hp + 20)
        message = "Rested. +20 HP"
        message_timer = 1.5
        floor_num += 1
        state = "map"
        generate_map()
    else:
        start_combat()

func _input(event):
    if event is InputEventKey and event.pressed and not event.echo:
        if event.keycode == KEY_SPACE:
            if state == "combat":
                end_turn()
            elif state == "reward":
                pick_reward(-1)
            elif state == "title":
                state = "class_select"
        elif event.keycode == KEY_ESCAPE:
            if state == "combat" or state == "map" or state == "reward":
                state = "title"
    if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
        handle_click(event.position)
    if event is InputEventMouseMotion:
        hover_card = -1
        if state == "combat":
            for i in range(hand.size()):
                var cx = 640 - (hand.size() * (CARD_W + 10)) / 2 + i * (CARD_W + 10)
                if Rect2(cx, HAND_Y, CARD_W, CARD_H).has_point(event.position):
                    hover_card = i

func handle_click(pos):
    if state == "title":
        if Rect2(490, 440, 300, 70).has_point(pos):
            state = "class_select"
        elif Rect2(490, 530, 300, 70).has_point(pos):
            state = "class_select"
    elif state == "class_select":
        if Rect2(140, 200, 300, 360).has_point(pos):
            start_run("Warrior")
            state = "map"
            generate_map()
        elif Rect2(490, 200, 300, 360).has_point(pos):
            start_run("Rogue")
            state = "map"
            generate_map()
        elif Rect2(840, 200, 300, 360).has_point(pos):
            start_run("Mage")
            state = "map"
            generate_map()
    elif state == "map":
        for i in range(map_nodes.size()):
            var n = map_nodes[i]
            if Vector2(n["x"], n["y"]).distance_to(pos) < 40:
                enter_node(i)
                return
    elif state == "combat":
        for i in range(hand.size()):
            var cx = 640 - (hand.size() * (CARD_W + 10)) / 2 + i * (CARD_W + 10)
            if Rect2(cx, HAND_Y, CARD_W, CARD_H).has_point(pos):
                play_card(i)
                return
        if Rect2(1080, 620, 160, 60).has_point(pos):
            end_turn()
    elif state == "reward":
        for i in range(reward_cards.size()):
            var cx = 340 + i * 220
            if Rect2(cx, 260, CARD_W, CARD_H).has_point(pos):
                pick_reward(i)
                return
        if Rect2(540, 560, 200, 60).has_point(pos):
            pick_reward(-1)
    elif state == "shop":
        if Rect2(540, 560, 200, 60).has_point(pos):
            state = "map"
            generate_map()
    elif state == "gameover" or state == "victory":
        if Rect2(540, 560, 200, 60).has_point(pos):
            state = "title"

func _process(delta):
    t += delta
    if message_timer > 0:
        message_timer -= delta

func _draw():
    if state == "title":
        draw_title()
    elif state == "class_select":
        draw_class_select()
    elif state == "map":
        draw_map()
    elif state == "combat":
        draw_combat()
    elif state == "reward":
        draw_reward()
    elif state == "shop":
        draw_shop()
    elif state == "gameover":
        draw_gameover()
    elif state == "victory":
        draw_victory()

func draw_panel(rect, col = Color(0.12, 0.1, 0.18, 0.95)):
    draw_rect(rect, col)
    draw_rect(rect, Color(0.6, 0.45, 0.2), false, 3)

func draw_button(rect, label, active = true):
    var col = Color(0.35, 0.2, 0.15) if active else Color(0.2, 0.15, 0.15)
    draw_rect(rect, col)
    draw_rect(rect, Color(0.85, 0.65, 0.3), false, 3)
    var tw = font.get_string_size(label, HORIZONTAL_ALIGNMENT_LEFT, -1, FONT_SIZE).x
    draw_string(font, Vector2(rect.position.x + (rect.size.x - tw) / 2, rect.position.y + rect.size.y / 2 + 8), label, HORIZONTAL_ALIGNMENT_LEFT, -1, FONT_SIZE, Color(1, 0.95, 0.85))

func draw_title():
    draw_texture_rect(spire_tex, Rect2(0, 0, 1280, 720), false)
    var title = "SPIRE OF EMBERLIGHT"
    var tw = font.get_string_size(title, HORIZONTAL_ALIGNMENT_LEFT, -1, 56).x
    draw_string(font, Vector2((1280 - tw) / 2, 180), title, HORIZONTAL_ALIGNMENT_LEFT, -1, 56, Color(1, 0.85, 0.4))
    var sub = "Ascend. Draft. Conquer."
    var sw = font.get_string_size(sub, HORIZONTAL_ALIGNMENT_LEFT, -1, 28).x
    draw_string(font, Vector2((1280 - sw) / 2, 230), sub, HORIZONTAL_ALIGNMENT_LEFT, -1, 28, Color(0.8, 0.7, 0.9))
    draw_button(Rect2(490, 440, 300, 70), "NEW RUN")
    draw_button(Rect2(490, 530, 300, 70), "CONTINUE")

func draw_class_select():
    draw_rect(Rect2(0, 0, 1280, 720), Color(0.08, 0.06, 0.14))
    var title = "CHOOSE YOUR PATH"
    var tw = font.get_string_size(title, HORIZONTAL_ALIGNMENT_LEFT, -1, 44).x
    draw_string(font, Vector2((1280 - tw) / 2, 100), title, HORIZONTAL_ALIGNMENT_LEFT, -1, 44, Color(1, 0.85, 0.4))
    var classes = [["Warrior", warrior_tex, "Strength scaling", "Strike hard, grow stronger"], ["Rogue", rogue_tex, "Shiv generation", "Fast blades, deadly combos"], ["Mage", mage_tex, "Orb channelling", "Channel power, unleash chaos"]]
    for i in range(3):
        var x = 140 + i * 350
        draw_panel(Rect2(x, 200, 300, 360))
        draw_texture_rect(classes[i][1], Rect2(x + 50, 220, 200, 240), false)
        var nm = classes[i][0]
        var nw = font.get_string_size(nm, HORIZONTAL_ALIGNMENT_LEFT, -1, 32).x
        draw_string(font, Vector2(x + (300 - nw) / 2, 500), nm, HORIZONTAL_ALIGNMENT_LEFT, -1, 32, Color(1, 0.85, 0.4))
        var mech = classes[i][2]
        var mw = font.get_string_size(mech, HORIZONTAL_ALIGNMENT_LEFT, -1, 22).x
        draw_string(font, Vector2(x + (300 - mw) / 2, 535), mech, HORIZONTAL_ALIGNMENT_LEFT, -1, 22, Color(0.7, 0.9, 1))
        var desc = classes[i][3]
        var dw = font.get_string_size(desc, HORIZONTAL_ALIGNMENT_LEFT, -1, 20).x
        draw_string(font, Vector2(x + (300 - dw) / 2, 565), desc, HORIZONTAL_ALIGNMENT_LEFT, -1, 20, Color(0.8, 0.8, 0.9))

func draw_map():
    draw_rect(Rect2(0, 0, 1280, 720), Color(0.08, 0.06, 0.14))
    var title = "ACT %d - FLOOR %d" % [act, floor_num]
    draw_string(font, Vector2(40, 60), title, HORIZONTAL_ALIGNMENT_LEFT, -1, 36, Color(1, 0.85, 0.4))
    draw_string(font, Vector2(40, 100), "HP: %d/%d  Gold: %d" % [player_hp, player_max_hp, gold], HORIZONTAL_ALIGNMENT_LEFT, -1, 24, Color(0.9, 0.9, 0.9))
    for i in range(map_nodes.size()):
        var n = map_nodes[i]
        var col = Color(0.5, 0.3, 0.2)
        if n["type"] == "elite":
            col = Color(0.8, 0.2, 0.2)
        elif n["type"] == "shop":
            col = Color(0.2, 0.6, 0.8)
        elif n["type"] == "rest":
            col = Color(0.2, 0.8, 0.3)
        elif n["type"] == "boss":
            col = Color(0.9, 0.1, 0.5)
        draw_circle(Vector2(n["x"], n["y"]), 36, col)
        draw_circle(Vector2(n["x"], n["y"]), 36, Color(1, 0.85, 0.4), false, 3)
        var lbl = n["type"].substr(0, 1).to_upper()
        draw_string(font, Vector2(n["x"] - 8, n["y"] + 8), lbl, HORIZONTAL_ALIGNMENT_LEFT, -1, 24, Color(1, 1, 1))
    if relics.size() > 0:
        draw_string(font, Vector2(40, 680), "Relics: " + ", ".join(relics), HORIZONTAL_ALIGNMENT_LEFT, -1, 22, Color(1, 0.85, 0.4))

func draw_combat():
    draw_rect(Rect2(0, 0, 1280, 720), Color(0.1, 0.08, 0.16))
    draw_rect(Rect2(0, 0, 1280, 80), Color(0.15, 0.1, 0.2))
    draw_string(font, Vector2(30, 50), "HP: %d/%d" % [player_hp, player_max_hp], HORIZONTAL_ALIGNMENT_LEFT, -1, 28, Color(0.9, 0.3, 0.3))
    draw_string(font, Vector2(250, 50), "Block: %d" % player_block, HORIZONTAL_ALIGNMENT_LEFT, -1, 28, Color(0.3, 0.6, 0.9))
    draw_string(font, Vector2(450, 50), "Energy: %d/%d" % [player_energy, ENERGY_MAX], HORIZONTAL_ALIGNMENT_LEFT, -1, 28, Color(1, 0.85, 0.3))
    draw_string(font, Vector2(700, 50), "Turn %d" % turn, HORIZONTAL_ALIGNMENT_LEFT, -1, 28, Color(0.8, 0.8, 0.9))
    if relics.size() > 0:
        draw_string(font, Vector2(900, 50), "Relics: " + ", ".join(relics), HORIZONTAL_ALIGNMENT_LEFT, -1, 20, Color(1, 0.85, 0.4))
    for i in range(enemies.size()):
        var e = enemies[i]
        if e["hp"] <= 0:
            continue
        var ex = 400 + i * 300
        draw_texture_rect(enemy_tex, Rect2(ex, 120, 200, 220), false)
        draw_string(font, Vector2(ex + 20, 370), e["name"], HORIZONTAL_ALIGNMENT_LEFT, -1, 24, Color(1, 0.6, 0.5))
        draw_string(font, Vector2(ex + 20, 400), "HP: %d/%d" % [e["hp"], e["max_hp"]], HORIZONTAL_ALIGNMENT_LEFT, -1, 22, Color(0.9, 0.9, 0.9))
        var intent = "ATK %d" % e["intent_val"] if e["intent"] == "attack" else "BUFF"
        draw_string(font, Vector2(ex + 20, 430), "Intent: " + intent, HORIZONTAL_ALIGNMENT_LEFT, -1, 22, Color(1, 0.85, 0.3))
    for i in range(hand.size()):
        var c = hand[i]
        var cx = 640 - (hand.size() * (CARD_W + 10)) / 2 + i * (CARD_W + 10)
        var cy = HAND_Y
        if i == hover_card:
            cy -= 20
        var border = Color(0.6, 0.6, 0.6)
        if c["rarity"] == "uncommon":
            border = Color(0.3, 0.7, 1)
        elif c["rarity"] == "rare":
            border = Color(1, 0.8, 0.2)
        draw_rect(Rect2(cx, cy, CARD_W, CARD_H), Color(0.15, 0.12, 0.22))
        draw_rect(Rect2(cx, cy, CARD_W, CARD_H), border, false, 4)
        draw_string(font, Vector2(cx + 10, cy + 30), c["name"], HORIZONTAL_ALIGNMENT_LEFT, -1, 20, Color(1, 0.95, 0.85))
        draw_string(font, Vector2(cx + 10, cy + 60), c["type"].to_upper(), HORIZONTAL_ALIGNMENT_LEFT, -1, 16, Color(0.7, 0.7, 0.8))
        draw_string(font, Vector2(cx + 10, cy + 100), "Value: %d" % c["value"], HORIZONTAL_ALIGNMENT_LEFT, -1, 18, Color(0.9, 0.9, 0.9))
        draw_circle(Vector2(cx + CARD_W - 25, cy + 25), 18, Color(0.3, 0.5, 0.9))
        draw_string(font, Vector2(cx + CARD_W - 32, cy + 33), str(c["cost"]), HORIZONTAL_ALIGNMENT_LEFT, -1, 22, Color(1, 1, 1))
    draw_button(Rect2(1080, 620, 160, 60), "END TURN")
    if message_timer > 0:
        draw_string(font, Vector2(400, 520), message, HORIZONTAL_ALIGNMENT_LEFT, -1, 26, Color(1, 0.9, 0.5))

func draw_reward():
    draw_rect(Rect2(0, 0, 1280, 720), Color(0.08, 0.06, 0.14))
    var title = "CHOOSE A CARD"
    var tw = font.get_string_size(title, HORIZONTAL_ALIGNMENT_LEFT, -1, 44).x
    draw_string(font, Vector2((1280 - tw) / 2, 120), title, HORIZONTAL_ALIGNMENT_LEFT, -1, 44, Color(1, 0.85, 0.4))
    for i in range(reward_cards.size()):
        var c = reward_cards[i]
        var cx = 340 + i * 220
        var border = Color(0.6, 0.6, 0.6)
        if c["rarity"] == "uncommon":
            border = Color(0.3, 0.7, 1)
        elif c["rarity"] == "rare":
            border = Color(1, 0.8, 0.2)
        draw_rect(Rect2(cx, 260, CARD_W, CARD_H), Color(0.15, 0.12, 0.22))
        draw_rect(Rect2(cx, 260, CARD_W, CARD_H), border, false, 4)
        draw_string(font, Vector2(cx + 10, 290), c["name"], HORIZONTAL_ALIGNMENT_LEFT, -1, 20, Color(1, 0.95, 0.85))
        draw_string(font, Vector2(cx + 10, 320), c["type"].to_upper(), HORIZONTAL_ALIGNMENT_LEFT, -1, 16, Color(0.7, 0.7, 0.8))
        draw_string(font, Vector2(cx + 10, 360), "Value: %d" % c["value"], HORIZONTAL_ALIGNMENT_LEFT, -1, 18, Color(0.9, 0.9, 0.9))
        draw_string(font, Vector2(cx + 10, 390), c["rarity"].to_upper(), HORIZONTAL_ALIGNMENT_LEFT, -1, 16, border)
        draw_circle(Vector2(cx + CARD_W - 25, 285), 18, Color(0.3, 0.5, 0.9))
        draw_string(font, Vector2(cx + CARD_W - 32, 293), str(c["cost"]), HORIZONTAL_ALIGNMENT_LEFT, -1, 22, Color(1, 1, 1))
    draw_button(Rect2(540, 560, 200, 60), "SKIP")

func draw_shop():
    draw_rect(Rect2(0, 0, 1280, 720), Color(0.08, 0.06, 0.14))
    var title = "THE WANDERING MERCHANT"
    var tw = font.get_string_size(title, HORIZONTAL_ALIGNMENT_LEFT, -1, 40).x
    draw_string(font, Vector2((1280 - tw) / 2, 120), title, HORIZONTAL_ALIGNMENT_LEFT, -1, 40, Color(1, 0.85, 0.4))
    draw_string(font, Vector2(540, 200), "Gold: %d" % gold, HORIZONTAL_ALIGNMENT_LEFT, -1, 28, Color(1, 0.85, 0.3))
    draw_button(Rect2(540, 560, 200, 60), "LEAVE")

func draw_gameover():
    draw_rect(Rect2(0, 0, 1280, 720), Color(0.1, 0.02, 0.02))
    var title = "YOU HAVE FALLEN"
    var tw = font.get_string_size(title, HORIZONTAL_ALIGNMENT_LEFT, -1, 56).x
    draw_string(font, Vector2((1280 - tw) / 2, 280), title, HORIZONTAL_ALIGNMENT_LEFT, -1, 56, Color(0.9, 0.2, 0.2))
    draw_string(font, Vector2(440, 360), "Floors climbed: %d" % stats["floors"], HORIZONTAL_ALIGNMENT_LEFT, -1, 28, Color(0.9, 0.9, 0.9))
    draw_string(font, Vector2(440, 400), "Enemies slain: %d" % stats["kills"], HORIZONTAL_ALIGNMENT_LEFT, -1, 28, Color(0.9, 0.9, 0.9))
    draw_button(Rect2(540, 560, 200, 60), "RETURN")

func draw_victory():
    draw_rect(Rect2(0, 0, 1280, 720), Color(0.05, 0.08, 0.12))
    draw_texture_rect(spire_tex, Rect2(0, 0, 1280, 720), false, Color(1, 1, 1, 0.3))
    var title = "THE SPIRE IS CONQUERED"
    var tw = font.get_string_size(title, HORIZONTAL_ALIGNMENT_LEFT, -1, 52).x
    draw_string(font, Vector2((1280 - tw) / 2, 240), title, HORIZONTAL_ALIGNMENT_LEFT, -1, 52, Color(1, 0.85, 0.3))
    draw_string(font, Vector2(440, 340), "Floors climbed: %d" % stats["floors"], HORIZONTAL_ALIGNMENT_LEFT, -1, 28, Color(0.9, 0.9, 0.9))
    draw_string(font, Vector2(440, 380), "Enemies slain: %d" % stats["kills"], HORIZONTAL_ALIGNMENT_LEFT, -1, 28, Color(0.9, 0.9, 0.9))
    draw_string(font, Vector2(440, 420), "Cards played: %d" % stats["cards_played"], HORIZONTAL_ALIGNMENT_LEFT, -1, 28, Color(0.9, 0.9, 0.9))
    draw_string(font, Vector2(440, 460), "Damage dealt: %d" % stats["damage_dealt"], HORIZONTAL_ALIGNMENT_LEFT, -1, 28, Color(0.9, 0.9, 0.9))
    draw_button(Rect2(540, 560, 200, 60), "RETURN")