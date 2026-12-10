extends Node2D

const STARFIELD = preload("res://assets/authored/starfield.svg")
const STATION_HULL = preload("res://assets/authored/station_hull.svg")
const CREW_PORTRAIT = preload("res://assets/authored/crew_portrait.svg")
const EVENT_ALERT = preload("res://assets/authored/event_alert.svg")
const MODULE_ICON = preload("res://assets/authored/module_icon.svg")

const VIEW_W = 1280.0
const VIEW_H = 720.0
const MAX_CYCLES = 30

const COL_BG = Color("#070b14")
const COL_PANEL = Color("#16202e")
const COL_PANEL_LIGHT = Color("#22303f")
const COL_BORDER = Color("#3a4a63")
const COL_ACCENT = Color("#7fe3ff")
const COL_WARN = Color("#ffd166")
const COL_DANGER = Color("#ff5a3d")
const COL_GOOD = Color("#6ee7a8")
const COL_TEXT = Color("#e8f4ff")
const COL_DIM = Color("#8fb4d6")

enum Screen { TITLE, PLAY, EVENT, RESULT }

var screen: int = Screen.TITLE
var font: Font
var t: float = 0.0
var rng: RandomNumberGenerator = RandomNumberGenerator.new()

var cycle: int = 1
var resources: int = 40
var research: int = 0
var morale: float = 80.0
var hull: float = 100.0
var power_capacity: int = 6
var power_used: int = 0
var game_over: bool = false
var victory: bool = false
var result_reason: String = ""

var modules: Array = []
var crew: Array = []
var selected_crew: int = -1
var drag_pos: Vector2 = Vector2.ZERO
var dragging: bool = false

var event_active: bool = false
var event_title: String = ""
var event_body: String = ""
var event_options: Array = []
var event_kind: String = ""

var log_lines: Array = []
var flash_timer: float = 0.0
var flash_color: Color = COL_ACCENT

var buttons: Array = []

func _ready() -> void:
    font = ThemeDB.fallback_font
    rng.seed = 1337
    _setup_station()
    var args = OS.get_cmdline_user_args()
    var scenario = ""
    for i in range(args.size()):
        if args[i] == "--scenario" and i + 1 < args.size():
            scenario = args[i + 1]
    if scenario == "event_choice":
        screen = Screen.PLAY
        _trigger_event("pirate")
    elif scenario == "build_phase":
        screen = Screen.PLAY
        resources = 120
        _add_log("Build phase scenario ready.")
    elif scenario == "near_victory":
        screen = Screen.PLAY
        cycle = MAX_CYCLES - 1
        resources = 200
        _add_log("Final approach.")
    else:
        screen = Screen.TITLE

func _setup_station() -> void:
    modules = [
        {"name": "Bridge", "kind": "bridge", "power": 1, "integrity": 100.0, "staffed": false, "x": 120.0, "y": 200.0, "w": 150.0, "h": 120.0},
        {"name": "Life Support", "kind": "life", "power": 2, "integrity": 100.0, "staffed": false, "x": 300.0, "y": 170.0, "w": 170.0, "h": 180.0},
        {"name": "Power Core", "kind": "power", "power": 0, "integrity": 100.0, "staffed": false, "x": 500.0, "y": 140.0, "w": 180.0, "h": 240.0},
        {"name": "Crew Quarters", "kind": "quarters", "power": 1, "integrity": 100.0, "staffed": false, "x": 710.0, "y": 180.0, "w": 150.0, "h": 160.0},
        {"name": "Cargo Bay", "kind": "cargo", "power": 1, "integrity": 100.0, "staffed": false, "x": 890.0, "y": 220.0, "w": 140.0, "h": 120.0},
        {"name": "Docking Port", "kind": "dock", "power": 1, "integrity": 100.0, "staffed": false, "x": 1060.0, "y": 240.0, "w": 120.0, "h": 100.0},
    ]
    crew = [
        {"name": "Cmdr. Vale", "skill": "Command", "fatigue": 10.0, "assigned": -1, "color": Color("#7fe3ff")},
        {"name": "Eng. Rook", "skill": "Engineering", "fatigue": 20.0, "assigned": -1, "color": Color("#ffd166")},
        {"name": "Dr. Sable", "skill": "Medical", "fatigue": 15.0, "assigned": -1, "color": Color("#6ee7a8")},
        {"name": "Tac. Ivo", "skill": "Weapons", "fatigue": 25.0, "assigned": -1, "color": Color("#ff7b3d")},
    ]
    _recalc_power()

func _recalc_power() -> void:
    power_used = 0
    for m in modules:
        if m["staffed"]:
            power_used += int(m["power"])

func _add_log(s: String) -> void:
    log_lines.append(s)
    if log_lines.size() > 5:
        log_lines.pop_front()

func _process(delta: float) -> void:
    t += delta
    if flash_timer > 0.0:
        flash_timer -= delta
    queue_redraw()

func _input(event: InputEvent) -> void:
    if event is InputEventKey and event.pressed and not event.echo:
        _handle_key(event.keycode)
    elif event is InputEventMouseButton:
        if event.button_index == MOUSE_BUTTON_LEFT:
            if event.pressed:
                _handle_mouse_down(event.position)
            else:
                _handle_mouse_up(event.position)
    elif event is InputEventMouseMotion:
        if dragging:
            drag_pos = event.position

func _handle_key(kc: int) -> void:
    if screen == Screen.TITLE:
        if kc == KEY_ENTER or kc == KEY_SPACE:
            screen = Screen.PLAY
            _add_log("Station online. Cycle 1.")
        return
    if screen == Screen.RESULT:
        if kc == KEY_ENTER or kc == KEY_SPACE:
            _reset_game()
        return
    if screen == Screen.EVENT:
        if kc >= KEY_1 and kc <= KEY_9:
            var idx = kc - KEY_1
            if idx < event_options.size():
                _resolve_event(idx)
        return
    if screen == Screen.PLAY:
        if kc == KEY_SPACE:
            _advance_cycle()
        elif kc == KEY_B:
            _try_build()
        elif kc == KEY_R:
            _rest_crew()
        elif kc == KEY_ESCAPE:
            screen = Screen.TITLE

func _handle_mouse_down(pos: Vector2) -> void:
    if screen == Screen.TITLE:
        if Rect2(490, 430, 300, 80).has_point(pos):
            screen = Screen.PLAY
            _add_log("Station online. Cycle 1.")
        return
    if screen == Screen.RESULT:
        if Rect2(490, 560, 300, 70).has_point(pos):
            _reset_game()
        return
    if screen == Screen.EVENT:
        for i in range(event_options.size()):
            var r = Rect2(340, 380 + i * 80, 600, 64)
            if r.has_point(pos):
                _resolve_event(i)
                return
        return
    if screen == Screen.PLAY:
        if Rect2(1080, 640, 180, 60).has_point(pos):
            _advance_cycle()
            return
        if Rect2(880, 640, 180, 60).has_point(pos):
            _try_build()
            return
        if Rect2(680, 640, 180, 60).has_point(pos):
            _rest_crew()
            return
        for i in range(crew.size()):
            var cr = Rect2(40 + i * 150, 600, 130, 100)
            if cr.has_point(pos):
                selected_crew = i
                dragging = true
                drag_pos = pos
                return
        for i in range(modules.size()):
            var m = modules[i]
            var mr = Rect2(m["x"], m["y"], m["w"], m["h"])
            if mr.has_point(pos):
                if selected_crew >= 0:
                    _assign_crew(selected_crew, i)
                    selected_crew = -1
                    dragging = false
                return

func _handle_mouse_up(pos: Vector2) -> void:
    if dragging and selected_crew >= 0:
        for i in range(modules.size()):
            var m = modules[i]
            var mr = Rect2(m["x"], m["y"], m["w"], m["h"])
            if mr.has_point(pos):
                _assign_crew(selected_crew, i)
                break
    dragging = false
    selected_crew = -1

func _assign_crew(ci: int, mi: int) -> void:
    var c = crew[ci]
    var m = modules[mi]
    if c["assigned"] == mi:
        c["assigned"] = -1
        m["staffed"] = false
        _add_log("%s left %s." % [c["name"], m["name"]])
    else:
        if c["assigned"] >= 0:
            modules[c["assigned"]]["staffed"] = false
        c["assigned"] = mi
        m["staffed"] = true
        _add_log("%s assigned to %s." % [c["name"], m["name"]])
        flash_timer = 0.4
        flash_color = COL_ACCENT
    _recalc_power()

func _try_build() -> void:
    if resources < 30:
        _add_log("Not enough resources to build (need 30).")
        return
    resources -= 30
    var names = ["Hydroponics", "Shield Array", "Sensor Pod", "Med Bay"]
    var nm = names[rng.randi() % names.size()]
    var new_m = {"name": nm, "kind": "extra", "power": 1, "integrity": 100.0, "staffed": false,
        "x": 200.0 + rng.randf() * 700.0, "y": 420.0, "w": 120.0, "h": 90.0}
    modules.append(new_m)
    _add_log("Built %s." % nm)
    flash_timer = 0.5
    flash_color = COL_GOOD

func _rest_crew() -> void:
    for c in crew:
        c["fatigue"] = max(0.0, c["fatigue"] - 25.0)
    morale = min(100.0, morale + 5.0)
    _add_log("Crew rested. Morale up.")
    flash_timer = 0.4
    flash_color = COL_GOOD

func _advance_cycle() -> void:
    if game_over:
        return
    cycle += 1
    resources += 8
    research += 2
    for c in crew:
        c["fatigue"] = min(100.0, c["fatigue"] + 6.0)
    for m in modules:
        if m["staffed"]:
            m["integrity"] = max(0.0, m["integrity"] - 2.0)
        else:
            m["integrity"] = max(0.0, m["integrity"] - 5.0)
    var life = modules[1]
    if life["integrity"] <= 0.0:
        _end_game(false, "Life support failed.")
        return
    if morale <= 0.0:
        _end_game(false, "Crew morale collapsed.")
        return
    if cycle > MAX_CYCLES:
        _end_game(true, "Station survived %d cycles." % MAX_CYCLES)
        return
    if rng.randf() < 0.55:
        var kinds = ["pirate", "supply", "malfunction", "distress"]
        _trigger_event(kinds[rng.randi() % kinds.size()])
    else:
        _add_log("Cycle %d: quiet shift." % cycle)

func _trigger_event(kind: String) -> void:
    event_kind = kind
    event_active = true
    screen = Screen.EVENT
    if kind == "pirate":
        event_title = "Pirate Raid"
        event_body = "Raiders are closing in. Weapons must be manned and shields powered."
        event_options = [
            {"label": "1. Man weapons (Tac. Ivo)", "effect": "weapons"},
            {"label": "2. Power shields (Eng. Rook)", "effect": "shields"},
            {"label": "3. Evade (lose resources)", "effect": "evade"},
        ]
    elif kind == "supply":
        event_title = "Supply Ship"
        event_body = "A trader offers supplies for resources."
        event_options = [
            {"label": "1. Buy supplies (-20 res, +hull)", "effect": "buy"},
            {"label": "2. Decline", "effect": "decline"},
        ]
    elif kind == "malfunction":
        event_title = "System Malfunction"
        event_body = "The oxygen recycler is leaking. Someone must fix it."
        event_options = [
            {"label": "1. Send engineer", "effect": "fix"},
            {"label": "2. Ignore (hull damage)", "effect": "ignore"},
        ]
    else:
        event_title = "Distress Signal"
        event_body = "A civilian ship is adrift. Rescue or ignore?"
        event_options = [
            {"label": "1. Rescue (+morale, -res)", "effect": "rescue"},
            {"label": "2. Ignore (-morale)", "effect": "ignore"},
        ]

func _resolve_event(idx: int) -> void:
    if idx >= event_options.size():
        return
    var eff = event_options[idx]["effect"]
    if eff == "weapons":
        var ivo = _find_crew("Tac. Ivo")
        if ivo >= 0 and crew[ivo]["assigned"] >= 0:
            _add_log("Weapons fired. Pirates repelled.")
            morale = min(100.0, morale + 5.0)
        else:
            hull = max(0.0, hull - 15.0)
            _add_log("No one on weapons. Hull damaged.")
    elif eff == "shields":
        var rook = _find_crew("Eng. Rook")
        if rook >= 0 and crew[rook]["assigned"] >= 0:
            _add_log("Shields raised. Damage absorbed.")
        else:
            hull = max(0.0, hull - 10.0)
            _add_log("Shields unpowered. Hull hit.")
    elif eff == "evade":
        resources = max(0, resources - 15)
        _add_log("Evaded. Lost resources.")
    elif eff == "buy":
        if resources >= 20:
            resources -= 20
            hull = min(100.0, hull + 15.0)
            _add_log("Supplies bought. Hull repaired.")
        else:
            _add_log("Cannot afford supplies.")
    elif eff == "fix":
        var rook = _find_crew("Eng. Rook")
        if rook >= 0 and crew[rook]["assigned"] >= 0:
            modules[1]["integrity"] = min(100.0, modules[1]["integrity"] + 20.0)
            _add_log("Recycler fixed.")
        else:
            modules[1]["integrity"] = max(0.0, modules[1]["integrity"] - 15.0)
            _add_log("No engineer. Leak worsens.")
    elif eff == "rescue":
        resources = max(0, resources - 10)
        morale = min(100.0, morale + 15.0)
        _add_log("Civilians rescued. Morale up.")
    elif eff == "ignore":
        morale = max(0.0, morale - 10.0)
        _add_log("Distress ignored. Morale down.")
    elif eff == "decline":
        _add_log("Trade declined.")
    event_active = false
    screen = Screen.PLAY
    flash_timer = 0.5
    flash_color = COL_WARN
    if hull <= 0.0:
        _end_game(false, "Hull breached.")
    elif morale <= 0.0:
        _end_game(false, "Crew morale collapsed.")

func _find_crew(nm: String) -> int:
    for i in range(crew.size()):
        if crew[i]["name"] == nm:
            return i
    return -1

func _end_game(win: bool, reason: String) -> void:
    game_over = true
    victory = win
    result_reason = reason
    screen = Screen.RESULT

func _reset_game() -> void:
    cycle = 1
    resources = 40
    research = 0
    morale = 80.0
    hull = 100.0
    game_over = false
    victory = false
    result_reason = ""
    log_lines.clear()
    _setup_station()
    screen = Screen.TITLE

func _draw() -> void:
    draw_texture_rect(STARFIELD, Rect2(0, 0, VIEW_W, VIEW_H), false)
    if screen == Screen.TITLE:
        _draw_title()
    elif screen == Screen.PLAY:
        _draw_play()
    elif screen == Screen.EVENT:
        _draw_play()
        _draw_event()
    elif screen == Screen.RESULT:
        _draw_result()

func _draw_title() -> void:
    var pulse = 0.5 + 0.5 * sin(t * 2.0)
    draw_texture_rect(STATION_HULL, Rect2(190, 120, 900, 420), false)
    draw_rect(Rect2(0, 0, VIEW_W, VIEW_H), Color(0, 0, 0, 0.25))
    draw_string(font, Vector2(0, 90), "SPACE STATION", HORIZONTAL_ALIGNMENT_CENTER, VIEW_W, 64, COL_ACCENT)
    draw_string(font, Vector2(0, 150), "LAST LIGHT", HORIZONTAL_ALIGNMENT_CENTER, VIEW_W, 40, COL_WARN)
    var btn = Rect2(490, 430, 300, 80)
    draw_rect(btn, COL_PANEL_LIGHT)
    draw_rect(btn, COL_ACCENT, false, 3.0)
    draw_string(font, Vector2(btn.position.x, btn.position.y + 52), "BEGIN SHIFT", HORIZONTAL_ALIGNMENT_CENTER, btn.size.x, 32, COL_TEXT)
    draw_string(font, Vector2(0, 600), "Assign crew. Manage power. Survive 30 cycles.", HORIZONTAL_ALIGNMENT_CENTER, VIEW_W, 24, COL_DIM)
    draw_string(font, Vector2(0, 660), "Click or press ENTER", HORIZONTAL_ALIGNMENT_CENTER, VIEW_W, 22, Color(COL_DIM, 0.5 + 0.5 * pulse))

func _draw_play() -> void:
    draw_rect(Rect2(0, 0, VIEW_W, 60), Color(0.05, 0.08, 0.12, 0.9))
    draw_string(font, Vector2(20, 40), "CYCLE %d / %d" % [cycle, MAX_CYCLES], HORIZONTAL_ALIGNMENT_LEFT, 300, 28, COL_ACCENT)
    draw_string(font, Vector2(340, 40), "RES %d" % resources, HORIZONTAL_ALIGNMENT_LEFT, 200, 26, COL_WARN)
    draw_string(font, Vector2(520, 40), "MORALE %d" % int(morale), HORIZONTAL_ALIGNMENT_LEFT, 200, 26, COL_GOOD)
    draw_string(font, Vector2(720, 40), "HULL %d" % int(hull), HORIZONTAL_ALIGNMENT_LEFT, 200, 26, COL_DANGER)
    draw_string(font, Vector2(920, 40), "POWER %d/%d" % [power_used, power_capacity], HORIZONTAL_ALIGNMENT_LEFT, 300, 26, COL_ACCENT)
    for i in range(modules.size()):
        _draw_module(modules[i], i)
    for i in range(crew.size()):
        _draw_crew_card(crew[i], i)
    _draw_button(Rect2(680, 640, 180, 60), "REST [R]", true)
    _draw_button(Rect2(880, 640, 180, 60), "BUILD [B]", resources >= 30)
    _draw_button(Rect2(1080, 640, 180, 60), "NEXT [SPACE]", true)
    var ly = 100
    for line in log_lines:
        draw_string(font, Vector2(20, ly), line, HORIZONTAL_ALIGNMENT_LEFT, 500, 20, COL_DIM)
        ly += 24
    if dragging and selected_crew >= 0:
        draw_circle(drag_pos, 30, Color(COL_ACCENT, 0.5))
        draw_string(font, drag_pos + Vector2(-40, -40), crew[selected_crew]["name"], HORIZONTAL_ALIGNMENT_LEFT, 200, 20, COL_TEXT)
    if flash_timer > 0.0:
        draw_rect(Rect2(0, 0, VIEW_W, VIEW_H), Color(flash_color, flash_timer * 0.3))

func _draw_module(m: Dictionary, idx: int) -> void:
    var r = Rect2(m["x"], m["y"], m["w"], m["h"])
    var base = COL_PANEL
    if m["staffed"]:
        base = Color("#1e3a4f")
    draw_rect(r, base)
    draw_rect(r, COL_BORDER, false, 3.0)
    draw_texture_rect(MODULE_ICON, Rect2(r.position.x + 8, r.position.y + 8, 40, 40), false)
    draw_string(font, Vector2(r.position.x + 54, r.position.y + 34), m["name"], HORIZONTAL_ALIGNMENT_LEFT, r.size.x - 60, 20, COL_TEXT)
    var integ = m["integrity"] / 100.0
    var bar = Rect2(r.position.x + 10, r.position.y + r.size.y - 30, r.size.x - 20, 14)
    draw_rect(bar, Color(0, 0, 0, 0.5))
    var col = COL_GOOD if integ > 0.5 else (COL_WARN if integ > 0.25 else COL_DANGER)
    draw_rect(Rect2(bar.position.x, bar.position.y, bar.size.x * integ, bar.size.y), col)
    if m["staffed"]:
        draw_circle(Vector2(r.position.x + r.size.x - 20, r.position.y + 20), 10, COL_ACCENT)
    draw_string(font, Vector2(r.position.x + 10, r.position.y + r.size.y - 40), "PWR %d" % int(m["power"]), HORIZONTAL_ALIGNMENT_LEFT, 100, 18, COL_DIM)

func _draw_crew_card(c: Dictionary, idx: int) -> void:
    var r = Rect2(40 + idx * 150, 600, 130, 100)
    var sel = idx == selected_crew
    draw_rect(r, COL_PANEL_LIGHT if sel else COL_PANEL)
    draw_rect(r, COL_ACCENT if sel else COL_BORDER, false, 3.0)
    draw_texture_rect(CREW_PORTRAIT, Rect2(r.position.x + 8, r.position.y + 8, 50, 50), false)
    draw_string(font, Vector2(r.position.x + 62, r.position.y + 30), c["name"], HORIZONTAL_ALIGNMENT_LEFT, 70, 16, COL_TEXT)
    draw_string(font, Vector2(r.position.x + 62, r.position.y + 50), c["skill"], HORIZONTAL_ALIGNMENT_LEFT, 70, 14, c["color"])
    var fat = c["fatigue"] / 100.0
    var bar = Rect2(r.position.x + 8, r.position.y + 70, 114, 10)
    draw_rect(bar, Color(0, 0, 0, 0.5))
    draw_rect(Rect2(bar.position.x, bar.position.y, bar.size.x * fat, bar.size.y), COL_DANGER if fat > 0.7 else COL_WARN)
    if c["assigned"] >= 0:
        draw_string(font, Vector2(r.position.x + 8, r.position.y + 96), "ON DUTY", HORIZONTAL_ALIGNMENT_LEFT, 114, 14, COL_GOOD)

func _draw_button(r: Rect2, label: String, active: bool) -> void:
    draw_rect(r, COL_PANEL_LIGHT if active else Color("#1a1a1a"))
    draw_rect(r, COL_ACCENT if active else COL_BORDER, false, 3.0)
    draw_string(font, Vector2(r.position.x, r.position.y + 40), label, HORIZONTAL_ALIGNMENT_CENTER, r.size.x, 24, COL_TEXT if active else COL_DIM)

func _draw_event() -> void:
    draw_rect(Rect2(0, 0, VIEW_W, VIEW_H), Color(0, 0, 0, 0.7))
    var panel = Rect2(280, 120, 720, 480)
    draw_rect(panel, COL_PANEL)
    draw_rect(panel, COL_WARN, false, 4.0)
    draw_texture_rect(EVENT_ALERT, Rect2(600, 140, 80, 80), false)
    draw_string(font, Vector2(panel.position.x, panel.position.y + 60), event_title, HORIZONTAL_ALIGNMENT_CENTER, panel.size.x, 36, COL_WARN)
    draw_multiline_string(font, Vector2(panel.position.x + 40, panel.position.y + 130), event_body, HORIZONTAL_ALIGNMENT_LEFT, panel.size.x - 80, 24, 3, COL_TEXT)
    for i in range(event_options.size()):
        var r = Rect2(340, 380 + i * 80, 600, 64)
        draw_rect(r, COL_PANEL_LIGHT)
        draw_rect(r, COL_ACCENT, false, 2.0)
        draw_string(font, Vector2(r.position.x + 20, r.position.y + 42), event_options[i]["label"], HORIZONTAL_ALIGNMENT_LEFT, r.size.x - 40, 24, COL_TEXT)

func _draw_result() -> void:
    draw_rect(Rect2(0, 0, VIEW_W, VIEW_H), Color(0, 0, 0, 0.6))
    var panel = Rect2(340, 160, 600, 400)
    draw_rect(panel, COL_PANEL)
    draw_rect(panel, COL_GOOD if victory else COL_DANGER, false, 5.0)
    var title = "VICTORY" if victory else "STATION LOST"
    var col = COL_GOOD if victory else COL_DANGER
    draw_string(font, Vector2(panel.position.x, panel.position.y + 80), title, HORIZONTAL_ALIGNMENT_CENTER, panel.size.x, 48, col)
    draw_string(font, Vector2(panel.position.x, panel.position.y + 160), result_reason, HORIZONTAL_ALIGNMENT_CENTER, panel.size.x, 26, COL_TEXT)
    draw_string(font, Vector2(panel.position.x, panel.position.y + 220), "Cycles survived: %d" % (cycle - 1), HORIZONTAL_ALIGNMENT_CENTER, panel.size.x, 24, COL_DIM)
    var btn = Rect2(490, 560, 300, 70)
    draw_rect(btn, COL_PANEL_LIGHT)
    draw_rect(btn, COL_ACCENT, false, 3.0)
    draw_string(font, Vector2(btn.position.x, btn.position.y + 46), "PLAY AGAIN", HORIZONTAL_ALIGNMENT_CENTER, btn.size.x, 28, COL_TEXT)