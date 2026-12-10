extends Node2D

const RenderKit = preload("res://RenderKit.gd")
const SVG_BACKDROP = preload("res://assets/authored/lab_backdrop.svg")
const SVG_CORE = preload("res://assets/authored/core_orb.svg")
const SVG_CRATE = preload("res://assets/authored/magnet_crate.svg")
const SVG_EXIT = preload("res://assets/authored/exit_gate.svg")
const SVG_PLAYER = preload("res://assets/authored/player_rig.svg")

const CELL = 84
const GRID_ORIGIN = Vector2(300, 150)
const GRID_W = 8
const GRID_H = 6

const TILE_EMPTY = 0
const TILE_WALL = 1
const TILE_HAZARD = 2
const TILE_PLATE = 3
const TILE_GATE = 4
const TILE_EXIT = 5

const POL_POS = 1
const POL_NEG = -1

var state = "title"
var level_index = 0
var moves = 0
var player_pos = Vector2i(1, 1)
var player_pol = POL_POS
var crates = []
var tiles = []
var gate_open = false
var message = ""
var message_timer = 0.0
var anim_t = 0.0
var shake = 0.0
var win_flash = 0.0
var levels = []
var buttons = {}
var hover_button = ""
var scenario = ""

func _ready():
    _build_levels()
    var args = OS.get_cmdline_user_args()
    for i in range(args.size()):
        if args[i] == "--scenario" and i + 1 < args.size():
            scenario = args[i + 1]
    if scenario != "":
        _apply_scenario(scenario)
    else:
        state = "title"
    set_process(true)

func _apply_scenario(id):
    if id == "level1":
        _load_level(0)
        state = "play"
    elif id == "level2":
        _load_level(1)
        state = "play"
    elif id == "level3":
        _load_level(2)
        state = "play"
    elif id == "near_victory":
        _load_level(0)
        state = "play"
        player_pos = Vector2i(5, 3)
        player_pol = POL_POS
        crates = [{"pos": Vector2i(6, 3), "pol": POL_NEG}]
    elif id == "win":
        _load_level(0)
        state = "win"
    else:
        state = "title"

func _build_levels():
    levels = []
    # Level 1: push a same-polarity crate off the path
    var l1 = {
        "name": "Chamber 01 - Repulsion",
        "hint": "Same polarity repels. Push the crate aside, then reach the core.",
        "tiles": _make_tiles([
            "########",
            "#......#",
            "#..C...#",
            "#..P...#",
            "#.....E#",
            "########"
        ]),
        "player": Vector2i(3, 3),
        "pol": POL_POS,
        "crates": [{"pos": Vector2i(3, 2), "pol": POL_POS}]
    }
    levels.append(l1)
    # Level 2: pull opposite crate onto plate
    var l2 = {
        "name": "Chamber 02 - Attraction",
        "hint": "Opposite polarity attracts. Pull the crate onto the plate to open the gate.",
        "tiles": _make_tiles([
            "########",
            "#......#",
            "#.C..G.#",
            "#.P..E.#",
            "#..O...#",
            "########"
        ]),
        "player": Vector2i(2, 3),
        "pol": POL_POS,
        "crates": [{"pos": Vector2i(2, 2), "pol": POL_NEG}]
    }
    levels.append(l2)
    # Level 3: swap polarity + hazard
    var l3 = {
        "name": "Chamber 03 - Inversion",
        "hint": "Step on the swap pad to invert your field. Avoid the hazard.",
        "tiles": _make_tiles([
            "########",
            "#......#",
            "#.C..G.#",
            "#.P.S..#",
            "#..O..E#",
            "########"
        ]),
        "player": Vector2i(2, 3),
        "pol": POL_POS,
        "crates": [{"pos": Vector2i(2, 2), "pol": POL_NEG}]
    }
    levels.append(l3)

func _make_tiles(rows):
    var out = []
    for y in range(rows.size()):
        var row = []
        for x in range(rows[y].length()):
            var ch = rows[y][x]
            var t = TILE_EMPTY
            if ch == "#":
                t = TILE_WALL
            elif ch == "O":
                t = TILE_HAZARD
            elif ch == "G":
                t = TILE_GATE
            elif ch == "E":
                t = TILE_EXIT
            elif ch == "S":
                t = TILE_PLATE
            row.append(t)
        out.append(row)
    return out

func _load_level(idx):
    level_index = idx
    var lv = levels[idx]
    tiles = []
    for y in range(lv["tiles"].size()):
        var row = []
        for x in range(lv["tiles"][y].size()):
            row.append(lv["tiles"][y][x])
        tiles.append(row)
    player_pos = lv["player"]
    player_pol = lv["pol"]
    crates = []
    for c in lv["crates"]:
        crates.append({"pos": c["pos"], "pol": c["pol"]})
    moves = 0
    gate_open = false
    message = lv["hint"]
    message_timer = 4.0
    win_flash = 0.0
    _check_plates()

func _check_plates():
    var any_plate = false
    var all_covered = true
    for y in range(GRID_H):
        for x in range(GRID_W):
            if tiles[y][x] == TILE_PLATE:
                any_plate = true
                var covered = false
                for c in crates:
                    if c["pos"] == Vector2i(x, y):
                        covered = true
                if not covered:
                    all_covered = false
    if any_plate:
        gate_open = all_covered
    else:
        gate_open = true

func _process(delta):
    anim_t += delta
    if message_timer > 0:
        message_timer -= delta
    if shake > 0:
        shake = max(0.0, shake - delta * 4.0)
    if win_flash > 0:
        win_flash = max(0.0, win_flash - delta)
    queue_redraw()

func _input(event):
    if event is InputEventKey and event.pressed and not event.echo:
        var k = event.keycode
        if state == "title":
            if k == KEY_ENTER or k == KEY_SPACE:
                _start_game()
        elif state == "play":
            if k == KEY_UP or k == KEY_W:
                _try_move(Vector2i(0, -1))
            elif k == KEY_DOWN or k == KEY_S:
                _try_move(Vector2i(0, 1))
            elif k == KEY_LEFT or k == KEY_A:
                _try_move(Vector2i(-1, 0))
            elif k == KEY_RIGHT or k == KEY_D:
                _try_move(Vector2i(1, 0))
            elif k == KEY_R:
                _load_level(level_index)
            elif k == KEY_Z:
                _load_level(level_index)
            elif k == KEY_ESCAPE:
                state = "title"
        elif state == "win":
            if k == KEY_ENTER or k == KEY_SPACE:
                if level_index + 1 < levels.size():
                    _load_level(level_index + 1)
                    state = "play"
                else:
                    state = "title"
            elif k == KEY_ESCAPE:
                state = "title"
    elif event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
        _handle_click(event.position)
    elif event is InputEventMouseMotion:
        _update_hover(event.position)

func _update_hover(pos):
    hover_button = ""
    for name in buttons:
        if buttons[name].has_point(pos):
            hover_button = name

func _handle_click(pos):
    if state == "title":
        if buttons.has("start") and buttons["start"].has_point(pos):
            _start_game()
    elif state == "play":
        if buttons.has("reset") and buttons["reset"].has_point(pos):
            _load_level(level_index)
        elif buttons.has("undo") and buttons["undo"].has_point(pos):
            _load_level(level_index)
        elif buttons.has("menu") and buttons["menu"].has_point(pos):
            state = "title"
    elif state == "win":
        if buttons.has("next") and buttons["next"].has_point(pos):
            if level_index + 1 < levels.size():
                _load_level(level_index + 1)
                state = "play"
            else:
                state = "title"
        elif buttons.has("menu") and buttons["menu"].has_point(pos):
            state = "title"

func _start_game():
    _load_level(0)
    state = "play"

func _try_move(dir):
    var target = player_pos + dir
    if target.x < 0 or target.y < 0 or target.x >= GRID_W or target.y >= GRID_H:
        return
    var t = tiles[target.y][target.x]
    if t == TILE_WALL:
        return
    if t == TILE_GATE and not gate_open:
        message = "The gate is sealed. Cover the plate."
        message_timer = 2.0
        return
    # Check crate at target
    var crate_idx = -1
    for i in range(crates.size()):
        if crates[i]["pos"] == target:
            crate_idx = i
            break
    if crate_idx >= 0:
        var c = crates[crate_idx]
        var push_dir = dir
        if c["pol"] == player_pol:
            # same polarity: push away
            push_dir = dir
        else:
            # opposite: pull toward player (crate moves opposite of dir)
            push_dir = -dir
        var new_crate = c["pos"] + push_dir
        if not _can_crate_move(new_crate):
            message = "The crate is blocked."
            message_timer = 1.5
            return
        c["pos"] = new_crate
        if tiles[new_crate.y][new_crate.x] == TILE_HAZARD:
            crates.remove_at(crate_idx)
            message = "Crate destroyed by hazard!"
            message_timer = 2.0
            shake = 1.0
        elif tiles[new_crate.y][new_crate.x] == TILE_EXIT:
            message = "Crate blocked the exit."
            message_timer = 1.5
            c["pos"] = target
            return
    player_pos = target
    moves += 1
    if t == TILE_PLATE:
        player_pol = -player_pol
        message = "Polarity inverted!"
        message_timer = 1.5
    if t == TILE_HAZARD:
        message = "Hazard! Resetting chamber."
        message_timer = 2.0
        shake = 1.0
        _load_level(level_index)
        return
    _check_plates()
    if player_pos == _find_exit():
        state = "win"
        win_flash = 1.0

func _can_crate_move(pos):
    if pos.x < 0 or pos.y < 0 or pos.x >= GRID_W or pos.y >= GRID_H:
        return false
    var t = tiles[pos.y][pos.x]
    if t == TILE_WALL:
        return false
    if t == TILE_GATE and not gate_open:
        return false
    for c in crates:
        if c["pos"] == pos:
            return false
    if pos == player_pos:
        return false
    return true

func _find_exit():
    for y in range(GRID_H):
        for x in range(GRID_W):
            if tiles[y][x] == TILE_EXIT:
                return Vector2i(x, y)
    return Vector2i(-1, -1)

func _draw():
    var font = ThemeDB.fallback_font
    var offset = Vector2.ZERO
    if shake > 0:
        offset = Vector2(randf_range(-4, 4) * shake, randf_range(-4, 4) * shake)
    draw_set_transform(offset)
    if state == "title":
        _draw_title(font)
    elif state == "play":
        _draw_play(font)
    elif state == "win":
        _draw_win(font)
    draw_set_transform(Vector2.ZERO)

func _draw_title(font):
    RenderKit.draw_title_backdrop(self, anim_t)
    draw_texture_rect(SVG_BACKDROP, Rect2(0, 0, 1280, 720), false, Color(1, 1, 1, 0.35))
    # Title panel
    var panel = Rect2(340, 120, 600, 480)
    RenderKit.draw_panel(self, panel)
    draw_texture_rect(SVG_CORE, Rect2(560, 150, 160, 160), false)
    draw_string(font, Vector2(400, 360), "PUZZLE MAGNET LAB", HORIZONTAL_ALIGNMENT_CENTER, 480, 44, Color("#eafffb"))
    draw_string(font, Vector2(400, 410), "A magnetic logic puzzle", HORIZONTAL_ALIGNMENT_CENTER, 480, 24, Color("#9fb4c4"))
    var start_rect = Rect2(490, 450, 300, 70)
    buttons["start"] = start_rect
    RenderKit.draw_button(self, start_rect, hover_button == "start")
    draw_string(font, Vector2(490, 495), "BEGIN EXPERIMENT", HORIZONTAL_ALIGNMENT_CENTER, 300, 26, Color("#0d1620"))
    draw_string(font, Vector2(400, 560), "Arrow keys / WASD to move  |  R to reset", HORIZONTAL_ALIGNMENT_CENTER, 480, 20, Color("#7d94a8"))

func _draw_play(font):
    RenderKit.draw_facility(self, anim_t, false)
    draw_texture_rect(SVG_BACKDROP, Rect2(0, 0, 1280, 720), false, Color(1, 1, 1, 0.25))
    # Grid panel
    var grid_rect = Rect2(GRID_ORIGIN.x - 20, GRID_ORIGIN.y - 20, GRID_W * CELL + 40, GRID_H * CELL + 40)
    RenderKit.draw_grid_panel(self, GRID_ORIGIN, CELL, GRID_W, GRID_H)
    # Draw tiles
    for y in range(GRID_H):
        for x in range(GRID_W):
            var t = tiles[y][x]
            var pos = GRID_ORIGIN + Vector2(x * CELL, y * CELL)
            var center = pos + Vector2(CELL / 2, CELL / 2)
            if t == TILE_WALL:
                draw_rect(Rect2(pos, Vector2(CELL, CELL)), Color("#1b2a3a"))
                draw_rect(Rect2(pos + Vector2(4, 4), Vector2(CELL - 8, CELL - 8)), Color("#2f4a63"))
            elif t == TILE_HAZARD:
                draw_rect(Rect2(pos, Vector2(CELL, CELL)), Color("#3a1a1a"))
                draw_circle(center, 26, Color("#e86a5c"))
                draw_circle(center, 14, Color("#ffb0a0"))
            elif t == TILE_PLATE:
                draw_rect(Rect2(pos, Vector2(CELL, CELL)), Color("#1a2a3a"))
                draw_rect(Rect2(pos + Vector2(10, 10), Vector2(CELL - 20, CELL - 20)), Color("#3fd0c9"))
                draw_circle(center, 12, Color("#eafffb"))
            elif t == TILE_GATE:
                var col = Color("#7dffb0") if gate_open else Color("#e86a5c")
                draw_rect(Rect2(pos, Vector2(CELL, CELL)), Color("#1a2a1e"))
                draw_rect(Rect2(pos + Vector2(8, 8), Vector2(CELL - 16, CELL - 16)), col)
                if not gate_open:
                    draw_line(pos + Vector2(16, 16), pos + Vector2(CELL - 16, CELL - 16), Color("#0d1620"), 6)
                    draw_line(pos + Vector2(CELL - 16, 16), pos + Vector2(16, CELL - 16), Color("#0d1620"), 6)
            elif t == TILE_EXIT:
                draw_texture_rect(SVG_EXIT, Rect2(pos, Vector2(CELL, CELL)), false)
            else:
                draw_rect(Rect2(pos, Vector2(CELL, CELL)), Color("#16232f"))
                draw_rect(Rect2(pos + Vector2(2, 2), Vector2(CELL - 4, CELL - 4)), Color("#1e2f3e"))
    # Draw crates
    for c in crates:
        var pos = GRID_ORIGIN + Vector2(c["pos"].x * CELL, c["pos"].y * CELL)
        draw_texture_rect(SVG_CRATE, Rect2(pos, Vector2(CELL, CELL)), false)
        var pol_col = Color("#e86a5c") if c["pol"] == POL_POS else Color("#3fd0c9")
        draw_circle(pos + Vector2(CELL / 2, CELL - 14), 8, pol_col)
    # Draw player
    var ppos = GRID_ORIGIN + Vector2(player_pos.x * CELL, player_pos.y * CELL)
    draw_texture_rect(SVG_PLAYER, Rect2(ppos, Vector2(CELL, CELL)), false)
    var pcol = Color("#e86a5c") if player_pol == POL_POS else Color("#3fd0c9")
    draw_circle(ppos + Vector2(CELL / 2, CELL - 12), 10, pcol)
    # HUD
    RenderKit.draw_hud(self, level_index + 1, moves, 0, 0, false)
    var lv = levels[level_index]
    draw_string(font, Vector2(40, 60), lv["name"], HORIZONTAL_ALIGNMENT_LEFT, 600, 28, Color("#eafffb"))
    draw_string(font, Vector2(40, 100), "Moves: %d" % moves, HORIZONTAL_ALIGNMENT_LEFT, 300, 24, Color("#9fb4c4"))
    var pol_text = "POSITIVE" if player_pol == POL_POS else "NEGATIVE"
    draw_string(font, Vector2(40, 140), "Field: " + pol_text, HORIZONTAL_ALIGNMENT_LEFT, 300, 24, pcol)
    # Buttons
    var reset_rect = Rect2(40, 620, 160, 60)
    var menu_rect = Rect2(220, 620, 160, 60)
    buttons["reset"] = reset_rect
    buttons["menu"] = menu_rect
    RenderKit.draw_button(self, reset_rect, hover_button == "reset")
    RenderKit.draw_button(self, menu_rect, hover_button == "menu")
    draw_string(font, Vector2(40, 658), "RESET (R)", HORIZONTAL_ALIGNMENT_CENTER, 160, 22, Color("#0d1620"))
    draw_string(font, Vector2(220, 658), "MENU", HORIZONTAL_ALIGNMENT_CENTER, 160, 22, Color("#0d1620"))
    # Message
    if message_timer > 0:
        var msg_rect = Rect2(340, 660, 600, 50)
        RenderKit.draw_panel(self, msg_rect)
        draw_string(font, Vector2(340, 692), message, HORIZONTAL_ALIGNMENT_CENTER, 600, 22, Color("#eafffb"))

func _draw_win(font):
    RenderKit.draw_result_backdrop(self, anim_t)
    draw_texture_rect(SVG_BACKDROP, Rect2(0, 0, 1280, 720), false, Color(1, 1, 1, 0.3))
    var panel = Rect2(340, 140, 600, 440)
    RenderKit.draw_panel(self, panel)
    draw_texture_rect(SVG_CORE, Rect2(560, 170, 160, 160), false)
    draw_string(font, Vector2(400, 380), "CORE SECURED!", HORIZONTAL_ALIGNMENT_CENTER, 480, 40, Color("#7dffb0"))
    draw_string(font, Vector2(400, 430), "Solved in %d moves" % moves, HORIZONTAL_ALIGNMENT_CENTER, 480, 26, Color("#eafffb"))
    var next_rect = Rect2(490, 470, 300, 70)
    buttons["next"] = next_rect
    RenderKit.draw_button(self, next_rect, hover_button == "next")
    var label = "NEXT CHAMBER" if level_index + 1 < levels.size() else "RETURN TO TITLE"
    draw_string(font, Vector2(490, 515), label, HORIZONTAL_ALIGNMENT_CENTER, 300, 24, Color("#0d1620"))
    var menu_rect = Rect2(540, 550, 200, 40)
    buttons["menu"] = menu_rect
    draw_string(font, Vector2(540, 578), "Back to menu (ESC)", HORIZONTAL_ALIGNMENT_CENTER, 200, 20, Color("#9fb4c4"))