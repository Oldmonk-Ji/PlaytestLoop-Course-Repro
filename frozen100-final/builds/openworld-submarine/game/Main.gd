extends Node2D

const SUB_SVG = preload("res://assets/authored/submarine.svg")
const WRECK_SVG = preload("res://assets/authored/wreck.svg")
const CREATURE_SVG = preload("res://assets/authored/creature.svg")
const CAVE_SVG = preload("res://assets/authored/cave.svg")
const UPGRADE_SVG = preload("res://assets/authored/upgrade_icon.svg")

const WORLD_W = 3200.0
const WORLD_H = 4000.0
const SURFACE_Y = 0.0
const VIEW_W = 1280.0
const VIEW_H = 720.0

enum State { TITLE, PLAY, UPGRADE, RESULT }

var state: int = State.TITLE
var t: float = 0.0
var scenario: String = ""

var sub_pos: Vector2 = Vector2(1600, 200)
var sub_vel: Vector2 = Vector2.ZERO
var sub_angle: float = 0.0
var cam_pos: Vector2 = Vector2(1600, 200)

var oxygen: float = 100.0
var oxygen_max: float = 100.0
var hull: float = 100.0
var hull_max: float = 100.0
var depth_rating: float = 1200.0
var sonar_range: float = 420.0
var cargo_max: int = 4
var cargo: int = 0
var funds: int = 0
var has_headlight: bool = false
var headlight_on: bool = false

var sonar_pulses: Array = []
var sonar_cooldown: float = 0.0
var revealed: Dictionary = {}
var reveal_timer: float = 0.0

var wrecks: Array = []
var caves: Array = []
var creatures: Array = []
var minerals: Array = []

var bubbles: Array = []
var particles: Array = []
var message: String = ""
var message_timer: float = 0.0
var blackout: bool = false
var blackout_timer: float = 0.0
var imploded: bool = false
var result_reason: String = ""
var result_funds: int = 0

var upgrade_rects: Array = []
var upgrade_defs: Array = []
var play_button_rect: Rect2 = Rect2(540, 440, 200, 70)
var continue_rect: Rect2 = Rect2(540, 560, 200, 60)

var rng: RandomNumberGenerator = RandomNumberGenerator.new()

func _ready() -> void:
    rng.seed = 1337
    _setup_upgrades()
    _build_world()
    _init_bubbles()
    var args: PackedStringArray = OS.get_cmdline_user_args()
    for i in range(args.size()):
        if args[i] == "--scenario" and i + 1 < args.size():
            scenario = args[i + 1]
    if scenario != "":
        _apply_scenario(scenario)
    else:
        state = State.TITLE

func _setup_upgrades() -> void:
    upgrade_defs = [
        {"id": "hull", "name": "Hull Plating", "desc": "+400m depth rating", "cost": 120, "icon": "hull"},
        {"id": "oxygen", "name": "O2 Tank", "desc": "+40 oxygen capacity", "cost": 100, "icon": "oxygen"},
        {"id": "sonar", "name": "Sonar Array", "desc": "+120 sonar range", "cost": 90, "icon": "sonar"},
        {"id": "cargo", "name": "Cargo Hold", "desc": "+2 cargo slots", "cost": 80, "icon": "cargo"},
        {"id": "light", "name": "Headlight", "desc": "Toggle with L", "cost": 150, "icon": "light"},
    ]

func _build_world() -> void:
    wrecks = [
        {"pos": Vector2(900, 700), "salvaged": false, "value": 60},
        {"pos": Vector2(2400, 1100), "salvaged": false, "value": 90},
        {"pos": Vector2(1400, 1800), "salvaged": false, "value": 140},
        {"pos": Vector2(2600, 2400), "salvaged": false, "value": 200},
        {"pos": Vector2(700, 3000), "salvaged": false, "value": 260},
    ]
    caves = [
        {"pos": Vector2(1800, 900), "air": true, "used": false},
        {"pos": Vector2(600, 1600), "air": true, "used": false},
        {"pos": Vector2(2200, 2800), "air": true, "used": false},
    ]
    creatures = [
        {"pos": Vector2(1200, 500), "photo": false, "value": 40, "phase": 0.0},
        {"pos": Vector2(2000, 1400), "photo": false, "value": 70, "phase": 1.5},
        {"pos": Vector2(1000, 2200), "photo": false, "value": 110, "phase": 3.0},
        {"pos": Vector2(2800, 3200), "photo": false, "value": 160, "phase": 4.5},
    ]
    minerals = [
        {"pos": Vector2(1500, 1200), "taken": false, "value": 50},
        {"pos": Vector2(800, 2500), "taken": false, "value": 80},
        {"pos": Vector2(2500, 3400), "taken": false, "value": 130},
    ]

func _init_bubbles() -> void:
    bubbles.clear()
    for i in range(40):
        bubbles.append({
            "x": rng.randf_range(0, VIEW_W),
            "y": rng.randf_range(0, VIEW_H),
            "r": rng.randf_range(2, 6),
            "spd": rng.randf_range(20, 60),
        })

func _apply_scenario(id: String) -> void:
    if id == "dive":
        state = State.PLAY
        sub_pos = Vector2(1600, 400)
        cam_pos = sub_pos
        oxygen = 100.0
        funds = 0
    elif id == "upgrade":
        state = State.UPGRADE
        funds = 400
        cargo = 3
        oxygen = 80.0
    elif id == "deep":
        state = State.PLAY
        sub_pos = Vector2(1600, 2600)
        cam_pos = sub_pos
        depth_rating = 3000.0
        oxygen = 90.0
        funds = 200
    else:
        state = State.TITLE

func _process(delta: float) -> void:
    t += delta
    if message_timer > 0:
        message_timer -= delta
    if state == State.PLAY:
        _update_play(delta)
    elif state == State.TITLE:
        _update_bubbles(delta)
    elif state == State.UPGRADE:
        _update_bubbles(delta)
    elif state == State.RESULT:
        _update_bubbles(delta)
    queue_redraw()

func _update_bubbles(delta: float) -> void:
    for b in bubbles:
        b.y -= b.spd * delta
        if b.y < -10:
            b.y = VIEW_H + 10
            b.x = rng.randf_range(0, VIEW_W)

func _update_play(delta: float) -> void:
    if blackout:
        blackout_timer -= delta
        sub_pos.y -= 120.0 * delta
        sub_pos.x += sin(t * 2.0) * 30.0 * delta
        if blackout_timer <= 0:
            blackout = false
            oxygen = oxygen_max * 0.5
            cargo = 0
            _say("Blackout! Cargo lost. Surfaced.")
        cam_pos = cam_pos.lerp(sub_pos, delta * 3.0)
        _update_bubbles(delta)
        return

    var move = Vector2.ZERO
    if Input.is_key_pressed(KEY_LEFT) or Input.is_key_pressed(KEY_A):
        move.x -= 1
    if Input.is_key_pressed(KEY_RIGHT) or Input.is_key_pressed(KEY_D):
        move.x += 1
    if Input.is_key_pressed(KEY_UP) or Input.is_key_pressed(KEY_W):
        move.y -= 1
    if Input.is_key_pressed(KEY_DOWN) or Input.is_key_pressed(KEY_S):
        move.y += 1
    if move.length() > 0:
        move = move.normalized()
    var speed = 260.0
    sub_vel = sub_vel.lerp(move * speed, delta * 4.0)
    sub_pos += sub_vel * delta
    sub_pos.x = clamp(sub_pos.x, 40, WORLD_W - 40)
    sub_pos.y = clamp(sub_pos.y, 20, WORLD_H - 40)
    if sub_vel.length() > 10:
        sub_angle = lerp_angle(sub_angle, sub_vel.angle(), delta * 5.0)
    cam_pos = cam_pos.lerp(sub_pos, delta * 4.0)
    cam_pos.x = clamp(cam_pos.x, VIEW_W * 0.5, WORLD_W - VIEW_W * 0.5)
    cam_pos.y = clamp(cam_pos.y, VIEW_H * 0.5, WORLD_H - VIEW_H * 0.5)

    var depth = sub_pos.y
    var o2_rate = 1.2 + depth / 2000.0
    oxygen -= o2_rate * delta
    if oxygen <= 0:
        oxygen = 0
        blackout = true
        blackout_timer = 2.5
        _say("Oxygen depleted!")

    if depth > depth_rating:
        var over = (depth - depth_rating) / 1000.0
        hull -= (8.0 + over * 20.0) * delta
        if hull <= 0:
            hull = 0
            imploded = true
            result_reason = "Hull imploded at %dm" % int(depth)
            result_funds = funds
            state = State.RESULT
            return
    else:
        hull = min(hull_max, hull + 2.0 * delta)

    if sonar_cooldown > 0:
        sonar_cooldown -= delta
    if reveal_timer > 0:
        reveal_timer -= delta
        if reveal_timer <= 0:
            revealed.clear()

    for p in sonar_pulses:
        p.r += 600.0 * delta
        p.life -= delta
    sonar_pulses = sonar_pulses.filter(func(p): return p.life > 0)

    for c in creatures:
        c.phase += delta
        c.pos.x += sin(c.phase) * 20.0 * delta
        c.pos.y += cos(c.phase * 0.7) * 15.0 * delta

    _update_bubbles(delta)
    _update_particles(delta)

func _update_particles(delta: float) -> void:
    for p in particles:
        p.pos += p.vel * delta
        p.life -= delta
    particles = particles.filter(func(p): return p.life > 0)

func _say(msg: String) -> void:
    message = msg
    message_timer = 2.5

func _input(event: InputEvent) -> void:
    if event is InputEventKey and event.pressed and not event.echo:
        _handle_key(event.keycode)
    elif event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
        _handle_click(event.position)

func _handle_key(kc: int) -> void:
    if state == State.TITLE:
        if kc == KEY_ENTER or kc == KEY_SPACE:
            _start_game()
    elif state == State.PLAY:
        if kc == KEY_SPACE:
            _ping_sonar()
        elif kc == KEY_E:
            _interact()
        elif kc == KEY_L:
            if has_headlight:
                headlight_on = not headlight_on
                _say("Headlight " + ("ON" if headlight_on else "OFF"))
            else:
                _say("No headlight installed")
        elif kc == KEY_U:
            _open_upgrade()
        elif kc == KEY_ESCAPE:
            state = State.TITLE
    elif state == State.UPGRADE:
        if kc == KEY_ESCAPE or kc == KEY_ENTER:
            state = State.PLAY
    elif state == State.RESULT:
        if kc == KEY_ENTER or kc == KEY_SPACE:
            _reset_game()

func _handle_click(pos: Vector2) -> void:
    if state == State.TITLE:
        if play_button_rect.has_point(pos):
            _start_game()
    elif state == State.PLAY:
        if pos.y > VIEW_H - 90:
            _open_upgrade()
    elif state == State.UPGRADE:
        for i in range(upgrade_rects.size()):
            if upgrade_rects[i].has_point(pos):
                _buy_upgrade(i)
                return
        if continue_rect.has_point(pos):
            state = State.PLAY
    elif state == State.RESULT:
        if continue_rect.has_point(pos):
            _reset_game()

func _start_game() -> void:
    state = State.PLAY
    sub_pos = Vector2(1600, 200)
    cam_pos = sub_pos
    oxygen = oxygen_max
    hull = hull_max
    _say("Dive! SPACE=sonar  E=interact  U=upgrades")

func _reset_game() -> void:
    oxygen = oxygen_max
    hull = hull_max
    cargo = 0
    funds = 0
    imploded = false
    blackout = false
    sub_pos = Vector2(1600, 200)
    cam_pos = sub_pos
    _build_world()
    state = State.TITLE

func _open_upgrade() -> void:
    state = State.UPGRADE
    _say("")

func _ping_sonar() -> void:
    if sonar_cooldown > 0:
        return
    sonar_cooldown = 1.2
    sonar_pulses.append({"pos": sub_pos, "r": 20.0, "life": 1.5, "max": sonar_range})
    reveal_timer = 3.0
    for w in wrecks:
        if sub_pos.distance_to(w.pos) < sonar_range:
            revealed["w_" + str(w.pos)] = true
    for c in caves:
        if sub_pos.distance_to(c.pos) < sonar_range:
            revealed["c_" + str(c.pos)] = true
    for cr in creatures:
        if sub_pos.distance_to(cr.pos) < sonar_range:
            revealed["cr_" + str(cr.pos)] = true
    for m in minerals:
        if sub_pos.distance_to(m.pos) < sonar_range:
            revealed["m_" + str(m.pos)] = true

func _interact() -> void:
    for w in wrecks:
        if not w.salvaged and sub_pos.distance_to(w.pos) < 90:
            if cargo >= cargo_max:
                _say("Cargo full! Visit upgrades.")
                return
            w.salvaged = true
            cargo += 1
            funds += w.value
            _say("Salvaged wreck! +%d credits" % w.value)
            _spawn_particles(w.pos, Color(0.9, 0.75, 0.3))
            return
    for c in caves:
        if sub_pos.distance_to(c.pos) < 100:
            if not c.used:
                c.used = true
                oxygen = min(oxygen_max, oxygen + 50.0)
                _say("Air pocket! +50 oxygen")
                _spawn_particles(c.pos, Color(0.6, 0.95, 1.0))
            else:
                _say("Cave already explored")
            return
    for cr in creatures:
        if not cr.photo and sub_pos.distance_to(cr.pos) < 110:
            cr.photo = true
            funds += cr.value
            _say("Photographed creature! +%d credits" % cr.value)
            _spawn_particles(cr.pos, Color(1.0, 0.6, 0.85))
            return
    for m in minerals:
        if not m.taken and sub_pos.distance_to(m.pos) < 80:
            if cargo >= cargo_max:
                _say("Cargo full!")
                return
            m.taken = true
            cargo += 1
            funds += m.value
            _say("Mined mineral! +%d credits" % m.value)
            _spawn_particles(m.pos, Color(0.7, 0.9, 1.0))
            return
    _say("Nothing nearby to interact with")

func _spawn_particles(pos: Vector2, col: Color) -> void:
    for i in range(12):
        var ang = rng.randf_range(0, TAU)
        var spd = rng.randf_range(60, 180)
        particles.append({
            "pos": pos,
            "vel": Vector2(cos(ang), sin(ang)) * spd,
            "life": 0.8,
            "col": col,
        })

func _buy_upgrade(i: int) -> void:
    var u = upgrade_defs[i]
    if u.id == "light" and has_headlight:
        _say("Already installed")
        return
    if funds < u.cost:
        _say("Not enough credits (%d needed)" % u.cost)
        return
    funds -= u.cost
    if u.id == "hull":
        depth_rating += 400.0
        hull_max += 20.0
        hull = hull_max
    elif u.id == "oxygen":
        oxygen_max += 40.0
        oxygen = oxygen_max
    elif u.id == "sonar":
        sonar_range += 120.0
    elif u.id == "cargo":
        cargo_max += 2
    elif u.id == "light":
        has_headlight = true
        headlight_on = true
    _say("Upgraded: " + u.name)

func _draw() -> void:
    if state == State.TITLE:
        _draw_title()
    elif state == State.PLAY:
        _draw_play()
    elif state == State.UPGRADE:
        _draw_upgrade()
    elif state == State.RESULT:
        _draw_result()

func _draw_title() -> void:
    var font = ThemeDB.fallback_font
    for i in range(12):
        var y = (i * 60 + t * 30) as float
        y = fmod(y, VIEW_H + 60)
        var alpha = 0.15 + 0.1 * sin(t + i)
        draw_rect(Rect2(0, y, VIEW_W, 60), Color(0.02, 0.08, 0.18, alpha))
    for b in bubbles:
        draw_circle(Vector2(b.x, b.y), b.r, Color(0.5, 0.85, 1.0, 0.4))
    var glow = 0.5 + 0.5 * sin(t * 1.5)
    draw_circle(Vector2(640, 200), 180 + glow * 20, Color(0.2, 0.7, 0.9, 0.08))
    draw_string(font, Vector2(0, 220), "ABYSSAL ECHO", HORIZONTAL_ALIGNMENT_CENTER, VIEW_W, 84, Color(0.55, 0.95, 1.0))
    draw_string(font, Vector2(0, 280), "Sonar of the Deep", HORIZONTAL_ALIGNMENT_CENTER, VIEW_W, 32, Color(0.7, 0.85, 0.95))
    draw_texture_rect(SUB_SVG, Rect2(540, 320, 200, 100), false)
    var btn_col = Color(0.15, 0.45, 0.6) if play_button_rect.has_point(get_local_mouse_position()) else Color(0.1, 0.3, 0.45)
    draw_rect(play_button_rect, btn_col)
    draw_rect(play_button_rect, Color(0.55, 0.95, 1.0), false, 3.0)
    draw_string(font, Vector2(play_button_rect.position.x, play_button_rect.position.y + 46), "DIVE", HORIZONTAL_ALIGNMENT_CENTER, play_button_rect.size.x, 36, Color(0.9, 1.0, 1.0))
    draw_string(font, Vector2(0, 620), "Arrows/WASD move  SPACE sonar  E interact  U upgrades  L light", HORIZONTAL_ALIGNMENT_CENTER, VIEW_W, 22, Color(0.6, 0.75, 0.85))
    draw_string(font, Vector2(0, 660), "Press ENTER or click DIVE", HORIZONTAL_ALIGNMENT_CENTER, VIEW_W, 22, Color(0.5, 0.65, 0.75))

func _draw_play() -> void:
    var font = ThemeDB.fallback_font
    var cam_off = cam_pos - Vector2(VIEW_W * 0.5, VIEW_H * 0.5)
    _draw_ocean(cam_off)
    _draw_entities(cam_off)
    _draw_sonar(cam_off)
    _draw_particles(cam_off)
    _draw_sub(cam_off)
    _draw_hud()
    if message_timer > 0:
        draw_rect(Rect2(340, 100, 600, 50), Color(0.05, 0.15, 0.25, 0.85))
        draw_rect(Rect2(340, 100, 600, 50), Color(0.55, 0.95, 1.0), false, 2.0)
        draw_string(font, Vector2(340, 134), message, HORIZONTAL_ALIGNMENT_CENTER, 600, 24, Color(0.9, 1.0, 1.0))
    if blackout:
        draw_rect(Rect2(0, 0, VIEW_W, VIEW_H), Color(0, 0, 0, 0.7))
        draw_string(font, Vector2(0, 360), "BLACKOUT", HORIZONTAL_ALIGNMENT_CENTER, VIEW_W, 64, Color(1, 0.4, 0.4))

func _draw_ocean(cam_off: Vector2) -> void:
    var bands = 8
    for i in range(bands):
        var y0 = i * (VIEW_H / bands)
        var depth_world = cam_off.y + y0
        var frac = clamp(depth_world / WORLD_H, 0.0, 1.0)
        var col = Color(0.1, 0.35, 0.55).lerp(Color(0.01, 0.02, 0.06), frac)
        draw_rect(Rect2(0, y0, VIEW_W, VIEW_H / bands + 1), col)
    var surf_screen = SURFACE_Y - cam_off.y
    if surf_screen > -50 and surf_screen < VIEW_H:
        draw_rect(Rect2(0, surf_screen - 40, VIEW_W, 40), Color(0.3, 0.7, 0.9, 0.5))
        for i in range(20):
            var wx = i * 70 + fmod(t * 40, 70)
            draw_circle(Vector2(wx, surf_screen - 20 + sin(t * 2 + i) * 6), 8, Color(0.6, 0.9, 1.0, 0.4))
    var depth_zone_y = depth_rating - cam_off.y
    if depth_zone_y > 0 and depth_zone_y < VIEW_H:
        draw_rect(Rect2(0, depth_zone_y, VIEW_W, 4), Color(1.0, 0.4, 0.3, 0.6))
        draw_string(ThemeDB.fallback_font, Vector2(20, depth_zone_y - 10), "HULL LIMIT %dm" % int(depth_rating), HORIZONTAL_ALIGNMENT_LEFT, -1, 22, Color(1.0, 0.5, 0.4))
    for b in bubbles:
        draw_circle(Vector2(b.x, b.y), b.r, Color(0.5, 0.85, 1.0, 0.25))

func _draw_entities(cam_off: Vector2) -> void:
    for w in wrecks:
        var sp = w.pos - cam_off
        if sp.x < -200 or sp.x > VIEW_W + 200 or sp.y < -200 or sp.y > VIEW_H + 200:
            continue
        var vis = revealed.has("w_" + str(w.pos)) or sub_pos.distance_to(w.pos) < 200
        if vis:
            var alpha = 1.0 if not w.salvaged else 0.4
            draw_texture_rect(WRECK_SVG, Rect2(sp.x - 70, sp.y - 50, 140, 100), false, Color(1, 1, 1, alpha))
            if not w.salvaged:
                draw_circle(sp + Vector2(0, -60), 8, Color(1.0, 0.85, 0.3, 0.8 + 0.2 * sin(t * 3)))
    for c in caves:
        var sp = c.pos - cam_off
        if sp.x < -200 or sp.x > VIEW_W + 200 or sp.y < -200 or sp.y > VIEW_H + 200:
            continue
        var vis = revealed.has("c_" + str(c.pos)) or sub_pos.distance_to(c.pos) < 200
        if vis:
            draw_texture_rect(CAVE_SVG, Rect2(sp.x - 75, sp.y - 55, 150, 110), false)
    for cr in creatures:
        var sp = cr.pos - cam_off
        if sp.x < -200 or sp.x > VIEW_W + 200 or sp.y < -200 or sp.y > VIEW_H + 200:
            continue
        var vis = revealed.has("cr_" + str(cr.pos)) or sub_pos.distance_to(cr.pos) < 200
        if vis:
            var alpha = 1.0 if not cr.photo else 0.5
            draw_texture_rect(CREATURE_SVG, Rect2(sp.x - 50, sp.y - 40, 100, 80), false, Color(1, 1, 1, alpha))
    for m in minerals:
        var sp = m.pos - cam_off
        if sp.x < -100 or sp.x > VIEW_W + 100 or sp.y < -100 or sp.y > VIEW_H + 100:
            continue
        var vis = revealed.has("m_" + str(m.pos)) or sub_pos.distance_to(m.pos) < 150
        if vis and not m.taken:
            draw_circle(sp, 14, Color(0.7, 0.9, 1.0, 0.8))
            draw_circle(sp, 8, Color(1.0, 1.0, 1.0, 0.9))

func _draw_sonar(cam_off: Vector2) -> void:
    for p in sonar_pulses:
        var sp = p.pos - cam_off
        var alpha = clamp(p.life / 1.5, 0.0, 1.0) * 0.6
        draw_arc(sp, p.r, 0, TAU, 64, Color(0.5, 0.95, 1.0, alpha), 3.0)
        draw_arc(sp, p.r * 0.7, 0, TAU, 48, Color(0.5, 0.95, 1.0, alpha * 0.5), 2.0)

func _draw_particles(cam_off: Vector2) -> void:
    for p in particles:
        var sp = p.pos - cam_off
        var alpha = clamp(p.life / 0.8, 0.0, 1.0)
        draw_circle(sp, 5, Color(p.col.r, p.col.g, p.col.b, alpha))

func _draw_sub(cam_off: Vector2) -> void:
    var sp = sub_pos - cam_off
    if has_headlight and headlight_on:
        var dir = Vector2(cos(sub_angle), sin(sub_angle))
        var cone = PackedVector2Array()
        cone.append(sp)
        cone.append(sp + dir.rotated(-0.5) * 260)
        cone.append(sp + dir.rotated(0.5) * 260)
        draw_colored_polygon(cone, Color(1.0, 0.95, 0.7, 0.15))
    draw_set_transform(sp, sub_angle, Vector2.ONE)
    draw_texture_rect(SUB_SVG, Rect2(-60, -30, 120, 60), false)
    draw_set_transform(Vector2.ZERO, 0, Vector2.ONE)

func _draw_hud() -> void:
    var font = ThemeDB.fallback_font
    draw_rect(Rect2(0, 0, VIEW_W, 70), Color(0.02, 0.08, 0.15, 0.85))
    draw_rect(Rect2(0, 70, VIEW_W, 3), Color(0.4, 0.8, 0.95))
    draw_string(font, Vector2(20, 30), "DEPTH %dm" % int(sub_pos.y), HORIZONTAL_ALIGNMENT_LEFT, -1, 24, Color(0.7, 0.95, 1.0))
    draw_string(font, Vector2(20, 58), "LIMIT %dm" % int(depth_rating), HORIZONTAL_ALIGNMENT_LEFT, -1, 20, Color(1.0, 0.6, 0.5))
    var ox_rect = Rect2(280, 18, 260, 34)
    draw_rect(ox_rect, Color(0.05, 0.1, 0.15))
    var ox_ratio = oxygen / oxygen_max
    var ox_col = Color(0.3, 0.85, 1.0) if ox_ratio > 0.3 else Color(1.0, 0.4, 0.3)
    draw_rect(Rect2(ox_rect.position, Vector2(ox_rect.size.x * ox_ratio, ox_rect.size.y)), ox_col)
    draw_rect(ox_rect, Color(0.5, 0.9, 1.0), false, 2.0)
    draw_string(font, Vector2(290, 42), "O2 %d%%" % int(oxygen), HORIZONTAL_ALIGNMENT_LEFT, -1, 22, Color(1, 1, 1))
    var hull_rect = Rect2(580, 18, 260, 34)
    draw_rect(hull_rect, Color(0.05, 0.1, 0.15))
    var hull_ratio = hull / hull_max
    var hull_col = Color(0.4, 0.9, 0.5) if hull_ratio > 0.4 else Color(1.0, 0.4, 0.3)
    draw_rect(Rect2(hull_rect.position, Vector2(hull_rect.size.x * hull_ratio, hull_rect.size.y)), hull_col)
    draw_rect(hull_rect, Color(0.5, 0.9, 1.0), false, 2.0)
    draw_string(font, Vector2(590, 42), "HULL %d%%" % int(hull), HORIZONTAL_ALIGNMENT_LEFT, -1, 22, Color(1, 1, 1))
    draw_string(font, Vector2(880, 30), "CARGO %d/%d" % [cargo, cargo_max], HORIZONTAL_ALIGNMENT_LEFT, -1, 22, Color(0.9, 0.85, 0.5))
    draw_string(font, Vector2(880, 58), "CREDITS %d" % funds, HORIZONTAL_ALIGNMENT_LEFT, -1, 22, Color(0.9, 0.85, 0.5))
    var up_rect = Rect2(VIEW_W - 200, 18, 180, 34)
    draw_rect(up_rect, Color(0.15, 0.35, 0.5))
    draw_rect(up_rect, Color(0.5, 0.9, 1.0), false, 2.0)
    draw_string(font, Vector2(up_rect.position.x, up_rect.position.y + 24), "UPGRADES [U]", HORIZONTAL_ALIGNMENT_CENTER, up_rect.size.x, 20, Color(0.9, 1.0, 1.0))
    if sonar_cooldown > 0:
        draw_string(font, Vector2(VIEW_W - 200, 90), "SONAR RECHARGING", HORIZONTAL_ALIGNMENT_LEFT, -1, 20, Color(1.0, 0.7, 0.4))
    else:
        draw_string(font, Vector2(VIEW_W - 200, 90), "SONAR READY [SPACE]", HORIZONTAL_ALIGNMENT_LEFT, -1, 20, Color(0.5, 0.95, 1.0))

func _draw_upgrade() -> void:
    var font = ThemeDB.fallback_font
    draw_rect(Rect2(0, 0, VIEW_W, VIEW_H), Color(0.02, 0.05, 0.1, 0.95))
    for b in bubbles:
        draw_circle(Vector2(b.x, b.y), b.r, Color(0.5, 0.85, 1.0, 0.2))
    draw_string(font, Vector2(0, 70), "SALVAGE STATION", HORIZONTAL_ALIGNMENT_CENTER, VIEW_W, 48, Color(0.55, 0.95, 1.0))
    draw_string(font, Vector2(0, 110), "Credits: %d" % funds, HORIZONTAL_ALIGNMENT_CENTER, VIEW_W, 28, Color(0.9, 0.85, 0.5))
    upgrade_rects.clear()
    var card_w = 220
    var card_h = 280
    var gap = 20
    var total = upgrade_defs.size() * card_w + (upgrade_defs.size() - 1) * gap
    var start_x = (VIEW_W - total) * 0.5
    for i in range(upgrade_defs.size()):
        var u = upgrade_defs[i]
        var r = Rect2(start_x + i * (card_w + gap), 160, card_w, card_h)
        upgrade_rects.append(r)
        var hover = r.has_point(get_local_mouse_position())
        var can = funds >= u.cost
        var bg = Color(0.1, 0.25, 0.35) if hover else Color(0.06, 0.15, 0.22)
        draw_rect(r, bg)
        draw_rect(r, Color(0.5, 0.9, 1.0) if can else Color(0.4, 0.4, 0.4), false, 3.0)
        draw_texture_rect(UPGRADE_SVG, Rect2(r.position.x + 50, r.position.y + 20, 120, 120), false)
        draw_string(font, Vector2(r.position.x, r.position.y + 170), u.name, HORIZONTAL_ALIGNMENT_CENTER, card_w, 24, Color(0.9, 1.0, 1.0))
        draw_string(font, Vector2(r.position.x, r.position.y + 205), u.desc, HORIZONTAL_ALIGNMENT_CENTER, card_w, 20, Color(0.7, 0.85, 0.95))
        var cost_col = Color(0.9, 0.85, 0.5) if can else Color(0.8, 0.4, 0.4)
        draw_string(font, Vector2(r.position.x, r.position.y + 250), "%d CR" % u.cost, HORIZONTAL_ALIGNMENT_CENTER, card_w, 26, cost_col)
    draw_rect(continue_rect, Color(0.15, 0.35, 0.5))
    draw_rect(continue_rect, Color(0.5, 0.9, 1.0), false, 3.0)
    draw_string(font, Vector2(continue_rect.position.x, continue_rect.position.y + 40), "CONTINUE", HORIZONTAL_ALIGNMENT_CENTER, continue_rect.size.x, 28, Color(0.9, 1.0, 1.0))
    if message_timer > 0:
        draw_string(font, Vector2(0, 500), message, HORIZONTAL_ALIGNMENT_CENTER, VIEW_W, 24, Color(1.0, 0.8, 0.5))

func _draw_result() -> void:
    var font = ThemeDB.fallback_font
    draw_rect(Rect2(0, 0, VIEW_W, VIEW_H), Color(0.02, 0.03, 0.06, 0.97))
    for b in bubbles:
        draw_circle(Vector2(b.x, b.y), b.r, Color(0.5, 0.85, 1.0, 0.2))
    draw_string(font, Vector2(0, 200), "LOST TO THE ABYSS", HORIZONTAL_ALIGNMENT_CENTER, VIEW_W, 64, Color(1.0, 0.4, 0.4))
    draw_string(font, Vector2(0, 280), result_reason, HORIZONTAL_ALIGNMENT_CENTER, VIEW_W, 32, Color(0.8, 0.85, 0.9))
    draw_string(font, Vector2(0, 360), "Credits salvaged: %d" % result_funds, HORIZONTAL_ALIGNMENT_CENTER, VIEW_W, 32, Color(0.9, 0.85, 0.5))
    draw_texture_rect(SUB_SVG, Rect2(540, 400, 200, 100), false, Color(0.5, 0.5, 0.5, 0.6))
    draw_rect(continue_rect, Color(0.15, 0.35, 0.5))
    draw_rect(continue_rect, Color(0.5, 0.9, 1.0), false, 3.0)
    draw_string(font, Vector2(continue_rect.position.x, continue_rect.position.y + 40), "RETURN", HORIZONTAL_ALIGNMENT_CENTER, continue_rect.size.x, 28, Color(0.9, 1.0, 1.0))