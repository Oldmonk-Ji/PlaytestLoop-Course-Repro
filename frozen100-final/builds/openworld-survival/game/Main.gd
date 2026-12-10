extends Node2D

const TITLE_VISTA = preload("res://assets/authored/title_vista.svg")
const PLAYER_SPRITE = preload("res://assets/authored/player_sprite.svg")
const TREE_PROP = preload("res://assets/authored/tree_prop.svg")
const ROCK_PROP = preload("res://assets/authored/rock_prop.svg")
const BERRY_BUSH = preload("res://assets/authored/berry_bush.svg")

const WORLD_W = 2400.0
const WORLD_H = 1800.0
const DAY_LENGTH = 90.0
const PLAYER_SPEED = 220.0
const INTERACT_RANGE = 90.0

enum State { TITLE, PLAYING, CRAFTING, PLACING, WIN, LOSE }

var state = State.TITLE
var font = null
var t = 0.0
var day_time = 0.0
var day_count = 1

var player_pos = Vector2(1200, 900)
var player_vel = Vector2.ZERO
var facing = 1.0

var hunger = 100.0
var thirst = 100.0
var warmth = 100.0
var health = 100.0

var wood = 0
var stone = 0
var berries = 0
var has_axe = false

var resources = []
var structures = []
var particles = []
var floaters = []
var placing_kind = ""
var message = ""
var message_timer = 0.0
var near_resource = -1
var near_fire = false
var shake = 0.0

var recipes = [
    {"name": "Axe", "wood": 3, "stone": 2, "berry": 0, "kind": "axe", "desc": "Faster gathering"},
    {"name": "Campfire", "wood": 4, "stone": 3, "berry": 0, "kind": "fire", "desc": "Warmth & light"},
    {"name": "Shelter", "wood": 8, "stone": 4, "berry": 0, "kind": "shelter", "desc": "Restores health"},
]

var craft_rects = []
var title_play_rect = Rect2(540, 440, 200, 64)

func _ready():
    font = ThemeDB.fallback_font
    var args = OS.get_cmdline_user_args()
    var scenario = ""
    for i in range(args.size()):
        if args[i] == "--scenario" and i + 1 < args.size():
            scenario = args[i + 1]
    _setup_world()
    if scenario == "camp":
        state = State.PLAYING
        wood = 10
        stone = 8
        berries = 3
        day_time = 0.15
    elif scenario == "night":
        state = State.PLAYING
        wood = 6
        stone = 4
        berries = 2
        day_time = 0.72
    elif scenario == "title_flow":
        state = State.TITLE
    else:
        state = State.TITLE

func _setup_world():
    resources.clear()
    structures.clear()
    var rng = RandomNumberGenerator.new()
    rng.seed = 12345
    for i in range(28):
        var kind = "tree"
        var r = rng.randf()
        if r < 0.4:
            kind = "tree"
        elif r < 0.7:
            kind = "rock"
        else:
            kind = "berry"
        var pos = Vector2(rng.randf_range(200, WORLD_W - 200), rng.randf_range(200, WORLD_H - 200))
        if pos.distance_to(Vector2(1200, 900)) < 150:
            pos += Vector2(200, 200)
        resources.append({"kind": kind, "pos": pos, "alive": true, "bob": rng.randf() * 6.28})

func _process(delta):
    t += delta
    if message_timer > 0:
        message_timer -= delta
    if shake > 0:
        shake = max(0.0, shake - delta * 4.0)
    for p in particles:
        p.life -= delta
        p.pos += p.vel * delta
        p.vel.y += 200 * delta
    particles = particles.filter(func(p): return p.life > 0)
    for f in floaters:
        f.life -= delta
        f.pos.y -= 40 * delta
    floaters = floaters.filter(func(f): return f.life > 0)

    if state == State.PLAYING:
        _update_playing(delta)
    elif state == State.PLACING:
        _update_playing(delta)
    queue_redraw()

func _update_playing(delta):
    day_time += delta / DAY_LENGTH
    if day_time >= 1.0:
        day_time -= 1.0
        day_count += 1
        if day_count > 1:
            state = State.WIN
            return

    var is_night = day_time > 0.6
    var drain_mult = 1.0 if not is_night else 1.8

    hunger = max(0.0, hunger - delta * 1.2 * drain_mult)
    thirst = max(0.0, thirst - delta * 1.5 * drain_mult)
    warmth = max(0.0, warmth - delta * (0.8 if not is_night else 2.5))

    near_fire = false
    for s in structures:
        if s.kind == "fire" and player_pos.distance_to(s.pos) < 160:
            near_fire = true
            warmth = min(100.0, warmth + delta * 8.0)
    if near_fire:
        warmth = min(100.0, warmth + delta * 4.0)

    if hunger <= 0 or thirst <= 0 or warmth <= 0:
        health = max(0.0, health - delta * 6.0)
    if health <= 0:
        state = State.LOSE
        return

    var speed = PLAYER_SPEED
    if hunger < 25 or thirst < 25:
        speed *= 0.6
    if has_axe:
        speed *= 1.05

    var dir = Vector2.ZERO
    if Input.is_key_pressed(KEY_W) or Input.is_key_pressed(KEY_UP):
        dir.y -= 1
    if Input.is_key_pressed(KEY_S) or Input.is_key_pressed(KEY_DOWN):
        dir.y += 1
    if Input.is_key_pressed(KEY_A) or Input.is_key_pressed(KEY_LEFT):
        dir.x -= 1
    if Input.is_key_pressed(KEY_D) or Input.is_key_pressed(KEY_RIGHT):
        dir.x += 1
    if dir.length() > 0:
        dir = dir.normalized()
        if dir.x != 0:
            facing = sign(dir.x)
    player_pos += dir * speed * delta
    player_pos.x = clamp(player_pos.x, 60, WORLD_W - 60)
    player_pos.y = clamp(player_pos.y, 60, WORLD_H - 60)

    near_resource = -1
    var best = INTERACT_RANGE
    for i in range(resources.size()):
        var r = resources[i]
        if not r.alive:
            continue
        var d = player_pos.distance_to(r.pos)
        if d < best:
            best = d
            near_resource = i

func _input(event):
    if event is InputEventKey and event.pressed and not event.echo:
        var k = event.keycode
        if state == State.TITLE:
            if k == KEY_ENTER or k == KEY_SPACE:
                state = State.PLAYING
        elif state == State.PLAYING:
            if k == KEY_E:
                _interact()
            elif k == KEY_C:
                state = State.CRAFTING
            elif k == KEY_ESCAPE:
                state = State.TITLE
        elif state == State.CRAFTING:
            if k == KEY_C or k == KEY_ESCAPE:
                state = State.PLAYING
            elif k == KEY_1:
                _try_craft(0)
            elif k == KEY_2:
                _try_craft(1)
            elif k == KEY_3:
                _try_craft(2)
        elif state == State.PLACING:
            if k == KEY_ESCAPE:
                state = State.PLAYING
                placing_kind = ""
        elif state == State.WIN or state == State.LOSE:
            if k == KEY_ENTER or k == KEY_SPACE:
                _restart()
    if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
        var mp = event.position
        if state == State.TITLE:
            if title_play_rect.has_point(mp):
                state = State.PLAYING
        elif state == State.CRAFTING:
            for i in range(craft_rects.size()):
                if craft_rects[i].has_point(mp):
                    _try_craft(i)
        elif state == State.PLACING:
            _place_structure(mp)
        elif state == State.WIN or state == State.LOSE:
            _restart()

func _interact():
    if near_resource < 0:
        _say("Nothing to gather here")
        return
    var r = resources[near_resource]
    r.alive = false
    var amount = 1
    if has_axe and r.kind == "tree":
        amount = 2
    if r.kind == "tree":
        wood += amount
        _say("+%d Wood" % amount)
    elif r.kind == "rock":
        stone += amount
        _say("+%d Stone" % amount)
    else:
        berries += amount
        _say("+%d Berries" % amount)
    for i in range(10):
        var ang = randf() * TAU
        particles.append({"pos": r.pos, "vel": Vector2(cos(ang), sin(ang)) * 120, "life": 0.6, "color": Color(0.6, 0.8, 0.4)})
    floaters.append({"pos": r.pos + Vector2(0, -40), "text": "+%d" % amount, "life": 1.0, "color": Color(1, 0.9, 0.5)})
    shake = 0.3

func _try_craft(idx):
    var rec = recipes[idx]
    if wood < rec.wood or stone < rec.stone or berries < rec.berry:
        _say("Not enough materials")
        return
    wood -= rec.wood
    stone -= rec.stone
    berries -= rec.berry
    if rec.kind == "axe":
        has_axe = true
        _say("Crafted Axe!")
        state = State.PLAYING
    else:
        placing_kind = rec.kind
        state = State.PLACING
        _say("Click to place %s" % rec.name)

func _place_structure(mp):
    var world_pos = mp + _camera_offset()
    if world_pos.x < 60 or world_pos.x > WORLD_W - 60 or world_pos.y < 60 or world_pos.y > WORLD_H - 60:
        _say("Can't place there")
        return
    structures.append({"kind": placing_kind, "pos": world_pos})
    _say("Placed %s" % placing_kind)
    placing_kind = ""
    state = State.PLAYING

func _camera_offset():
    var cam = player_pos - Vector2(640, 360)
    cam.x = clamp(cam.x, 0, WORLD_W - 1280)
    cam.y = clamp(cam.y, 0, WORLD_H - 720)
    return cam

func _say(msg):
    message = msg
    message_timer = 2.0

func _restart():
    hunger = 100.0
    thirst = 100.0
    warmth = 100.0
    health = 100.0
    wood = 0
    stone = 0
    berries = 0
    has_axe = false
    day_time = 0.0
    day_count = 1
    player_pos = Vector2(1200, 900)
    _setup_world()
    state = State.TITLE

func _draw():
    if state == State.TITLE:
        _draw_title()
    elif state == State.WIN:
        _draw_result(true)
    elif state == State.LOSE:
        _draw_result(false)
    else:
        _draw_world()
        _draw_hud()
        if state == State.CRAFTING:
            _draw_crafting()
        if state == State.PLACING:
            _draw_placing()

func _draw_title():
    draw_texture_rect(TITLE_VISTA, Rect2(0, 0, 1280, 720), false)
    var f = font
    draw_string(f, Vector2(0, 200), "EMBERWOOD", HORIZONTAL_ALIGNMENT_CENTER, 1280, 96, Color(1, 0.92, 0.75))
    draw_string(f, Vector2(0, 260), "A Night to Survive", HORIZONTAL_ALIGNMENT_CENTER, 1280, 36, Color(0.9, 0.8, 0.6))
    var pr = title_play_rect
    draw_rect(pr, Color(0.15, 0.1, 0.05, 0.85))
    draw_rect(pr, Color(0.9, 0.7, 0.4), false, 3.0)
    draw_string(f, Vector2(pr.position.x, pr.position.y + 44), "PLAY", HORIZONTAL_ALIGNMENT_CENTER, pr.size.x, 36, Color(1, 0.9, 0.7))
    draw_string(f, Vector2(0, 620), "WASD move  •  E gather  •  C craft  •  Survive the night", HORIZONTAL_ALIGNMENT_CENTER, 1280, 24, Color(0.85, 0.8, 0.7))

func _draw_world():
    var cam = _camera_offset()
    var shake_off = Vector2(randf_range(-shake, shake) * 8, randf_range(-shake, shake) * 8) if shake > 0 else Vector2.ZERO
    var is_night = day_time > 0.6
    var night_amt = 0.0
    if day_time > 0.55:
        night_amt = clamp((day_time - 0.55) / 0.15, 0.0, 1.0)
    if day_time > 0.85:
        night_amt = clamp(1.0 - (day_time - 0.85) / 0.15, 0.0, 1.0)

    var base_col = Color(0.35, 0.5, 0.28).lerp(Color(0.08, 0.1, 0.18), night_amt)
    draw_rect(Rect2(0, 0, 1280, 720), base_col)

    var tile = 120
    var start_x = int(cam.x / tile) * tile
    var start_y = int(cam.y / tile) * tile
    for gx in range(start_x, int(cam.x + 1280) + tile, tile):
        for gy in range(start_y, int(cam.y + 720) + tile, tile):
            var sx = gx - cam.x
            var sy = gy - cam.y
            var shade = 0.05 if ((gx / tile + gy / tile) as int) % 2 == 0 else 0.0
            var c = base_col.lightened(shade)
            draw_rect(Rect2(sx, sy, tile, tile), c)

    for s in structures:
        var sp = s.pos - cam
        if s.kind == "fire":
            draw_circle(sp, 40, Color(0.3, 0.2, 0.1))
            draw_circle(sp, 24, Color(1, 0.5, 0.2, 0.9))
            draw_circle(sp, 12, Color(1, 0.9, 0.5))
            draw_circle(sp, 160, Color(1, 0.6, 0.2, 0.08))
        elif s.kind == "shelter":
            draw_rect(Rect2(sp.x - 50, sp.y - 40, 100, 80), Color(0.4, 0.3, 0.2))
            draw_colored_polygon(PackedVector2Array([sp + Vector2(-60, -40), sp + Vector2(0, -90), sp + Vector2(60, -40)]), Color(0.5, 0.35, 0.2))

    for r in resources:
        if not r.alive:
            continue
        var rp = r.pos - cam
        if rp.x < -100 or rp.x > 1380 or rp.y < -100 or rp.y > 820:
            continue
        var bob = sin(t * 2 + r.bob) * 3
        var tex = TREE_PROP
        var sz = Vector2(128, 160)
        if r.kind == "rock":
            tex = ROCK_PROP
            sz = Vector2(128, 112)
        elif r.kind == "berry":
            tex = BERRY_BUSH
            sz = Vector2(112, 96)
        draw_texture_rect(tex, Rect2(rp.x - sz.x / 2, rp.y - sz.y + bob, sz.x, sz.y), false)
        if near_resource >= 0 and resources[near_resource] == r:
            draw_arc(rp, 60, 0, TAU, 32, Color(1, 0.9, 0.4), 3.0)

    var pp = player_pos - cam + shake_off
    draw_texture_rect(PLAYER_SPRITE, Rect2(pp.x - 48, pp.y - 100, 96, 128), false, Color(1, 1, 1, 1), false)
    if facing < 0:
        pass

    for p in particles:
        var pc = p.pos - cam
        draw_circle(pc, 4, Color(p.color.r, p.color.g, p.color.b, p.life))
    for f in floaters:
        var fc = f.pos - cam
        draw_string(font, fc, f.text, HORIZONTAL_ALIGNMENT_CENTER, 100, 24, Color(f.color.r, f.color.g, f.color.b, f.life))

    if night_amt > 0.1:
        var vig = Color(0, 0, 0, night_amt * 0.5)
        draw_rect(Rect2(0, 0, 1280, 720), vig)
        if near_fire:
            draw_circle(Vector2(640, 360), 300, Color(1, 0.7, 0.3, 0.06))

func _draw_hud():
    var f = font
    draw_rect(Rect2(0, 0, 1280, 90), Color(0.1, 0.08, 0.05, 0.85))
    draw_rect(Rect2(0, 88, 1280, 3), Color(0.6, 0.45, 0.25))
    _draw_bar(Rect2(30, 20, 240, 22), hunger / 100.0, Color(0.9, 0.5, 0.2), "Hunger")
    _draw_bar(Rect2(30, 52, 240, 22), thirst / 100.0, Color(0.3, 0.6, 0.9), "Thirst")
    _draw_bar(Rect2(300, 20, 240, 22), warmth / 100.0, Color(0.9, 0.3, 0.3), "Warmth")
    _draw_bar(Rect2(300, 52, 240, 22), health / 100.0, Color(0.4, 0.9, 0.4), "Health")

    draw_string(f, Vector2(600, 40), "Wood: %d" % wood, HORIZONTAL_ALIGNMENT_LEFT, 200, 24, Color(0.9, 0.8, 0.6))
    draw_string(f, Vector2(600, 70), "Stone: %d" % stone, HORIZONTAL_ALIGNMENT_LEFT, 200, 24, Color(0.8, 0.8, 0.85))
    draw_string(f, Vector2(800, 40), "Berries: %d" % berries, HORIZONTAL_ALIGNMENT_LEFT, 200, 24, Color(0.9, 0.5, 0.5))
    draw_string(f, Vector2(800, 70), "Day %d" % day_count, HORIZONTAL_ALIGNMENT_LEFT, 200, 24, Color(1, 0.9, 0.6))

    var phase = "Day"
    if day_time > 0.6:
        phase = "Night"
    elif day_time > 0.45:
        phase = "Dusk"
    draw_string(f, Vector2(1000, 40), phase, HORIZONTAL_ALIGNMENT_LEFT, 200, 28, Color(1, 0.9, 0.6))
    var clock = int(day_time * 24)
    draw_string(f, Vector2(1000, 70), "%02d:00" % clock, HORIZONTAL_ALIGNMENT_LEFT, 200, 22, Color(0.8, 0.8, 0.7))

    if message_timer > 0:
        draw_rect(Rect2(440, 620, 400, 50), Color(0.1, 0.08, 0.05, 0.9))
        draw_rect(Rect2(440, 620, 400, 50), Color(0.9, 0.7, 0.4), false, 2.0)
        draw_string(f, Vector2(440, 652), message, HORIZONTAL_ALIGNMENT_CENTER, 400, 24, Color(1, 0.9, 0.7))

    draw_string(f, Vector2(30, 700), "WASD Move  E Gather  C Craft", HORIZONTAL_ALIGNMENT_LEFT, 600, 22, Color(0.8, 0.75, 0.65))

func _draw_bar(rect, ratio, col, label):
    draw_rect(rect, Color(0.05, 0.05, 0.05, 0.8))
    var fill = Rect2(rect.position, Vector2(rect.size.x * clamp(ratio, 0, 1), rect.size.y))
    draw_rect(fill, col)
    draw_rect(rect, Color(0.6, 0.5, 0.35), false, 2.0)
    draw_string(font, rect.position + Vector2(6, 18), label, HORIZONTAL_ALIGNMENT_LEFT, rect.size.x, 18, Color(1, 1, 1, 0.9))

func _draw_crafting():
    draw_rect(Rect2(0, 0, 1280, 720), Color(0, 0, 0, 0.6))
    var panel = Rect2(340, 120, 600, 480)
    draw_rect(panel, Color(0.12, 0.1, 0.07, 0.98))
    draw_rect(panel, Color(0.9, 0.7, 0.4), false, 4.0)
    draw_string(font, Vector2(340, 180), "CRAFTING", HORIZONTAL_ALIGNMENT_CENTER, 600, 40, Color(1, 0.9, 0.7))
    craft_rects.clear()
    for i in range(recipes.size()):
        var rec = recipes[i]
        var ry = 210 + i * 120
        var rr = Rect2(370, ry, 540, 100)
        craft_rects.append(rr)
        var can = wood >= rec.wood and stone >= rec.stone and berries >= rec.berry
        draw_rect(rr, Color(0.2, 0.16, 0.1) if can else Color(0.15, 0.12, 0.1))
        draw_rect(rr, Color(0.9, 0.7, 0.4) if can else Color(0.4, 0.35, 0.3), false, 2.0)
        draw_string(font, Vector2(rr.position.x + 20, rr.position.y + 40), "[%d] %s" % [i + 1, rec.name], HORIZONTAL_ALIGNMENT_LEFT, 400, 30, Color(1, 0.9, 0.7) if can else Color(0.6, 0.55, 0.5))
        draw_string(font, Vector2(rr.position.x + 20, rr.position.y + 75), rec.desc, HORIZONTAL_ALIGNMENT_LEFT, 400, 20, Color(0.8, 0.75, 0.65))
        var cost = "W:%d S:%d" % [rec.wood, rec.stone]
        draw_string(font, Vector2(rr.position.x + 340, rr.position.y + 55), cost, HORIZONTAL_ALIGNMENT_LEFT, 200, 22, Color(0.9, 0.8, 0.6) if can else Color(0.6, 0.4, 0.4))
    draw_string(font, Vector2(340, 580), "Press C or ESC to close", HORIZONTAL_ALIGNMENT_CENTER, 600, 22, Color(0.8, 0.75, 0.65))

func _draw_placing():
    draw_rect(Rect2(0, 0, 1280, 720), Color(0, 0, 0, 0.3))
    draw_string(font, Vector2(0, 60), "Click to place %s  (ESC to cancel)" % placing_kind, HORIZONTAL_ALIGNMENT_CENTER, 1280, 32, Color(1, 0.9, 0.6))

func _draw_result(win):
    draw_rect(Rect2(0, 0, 1280, 720), Color(0.05, 0.08, 0.12) if win else Color(0.15, 0.05, 0.05))
    var title = "YOU SURVIVED THE NIGHT" if win else "YOU PERISHED"
    var col = Color(1, 0.9, 0.6) if win else Color(1, 0.5, 0.4)
    draw_string(font, Vector2(0, 300), title, HORIZONTAL_ALIGNMENT_CENTER, 1280, 64, col)
    draw_string(font, Vector2(0, 380), "Days survived: %d" % (day_count - 1 if win else day_count - 1), HORIZONTAL_ALIGNMENT_CENTER, 1280, 32, Color(0.9, 0.85, 0.75))
    draw_string(font, Vector2(0, 480), "Press ENTER to return to title", HORIZONTAL_ALIGNMENT_CENTER, 1280, 28, Color(0.8, 0.75, 0.65))