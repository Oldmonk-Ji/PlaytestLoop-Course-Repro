extends Node2D

const FONT_SIZE = 24
const TITLE_SIZE = 56
const HUD_SIZE = 26

const CLINIC_HALL = preload("res://assets/authored/clinic_hall.svg")
const CREATURE = preload("res://assets/authored/creature_patient.svg")
const STATION_ICON = preload("res://assets/authored/station_icon.svg")
const SEAL = preload("res://assets/authored/reputation_seal.svg")

const STATIONS = ["WARD", "SURGERY", "HERBS"]
const STATION_COLORS = [Color("#7fd4c1"), Color("#ff9a7f"), Color("#bff0a8")]
const AILMENTS = ["Fever", "Wound", "Poison", "Fatigue", "Infection"]
const AILMENT_STATION = {"Fever": "HERBS", "Wound": "SURGERY", "Poison": "HERBS", "Fatigue": "WARD", "Infection": "SURGERY"}

var state = "title"
var shift_time = 0.0
var shift_length = 90.0
var spawn_timer = 0.0
var spawn_interval = 4.5
var patients = []
var next_id = 1
var reputation = 50
var healed = 0
var lost = 0
var selected_patient = -1
var station_capacity = {"WARD": 2, "SURGERY": 2, "HERBS": 2}
var station_load = {"WARD": 0, "SURGERY": 0, "HERBS": 0}
var station_supply = {"WARD": 100.0, "SURGERY": 100.0, "HERBS": 100.0}
var feedback = []
var rng = RandomNumberGenerator.new()
var scenario = ""
var title_pulse = 0.0
var result_shown = false
var result_timer = 0.0
var difficulty = 1

var station_rects = {}
var patient_rects = []
var button_rects = {}

func _ready():
    rng.seed = 12345
    var args = OS.get_cmdline_user_args()
    for i in range(args.size()):
        if args[i] == "--scenario" and i + 1 < args.size():
            scenario = args[i + 1]
    station_rects = {
        "WARD": Rect2(120, 300, 180, 170),
        "SURGERY": Rect2(980, 300, 180, 170),
        "HERBS": Rect2(540, 300, 200, 170),
    }
    if scenario == "shift":
        start_shift()
    elif scenario == "late_shift":
        start_shift()
        shift_time = 55.0
        for i in range(4):
            spawn_patient()
        difficulty = 2
    elif scenario == "result":
        start_shift()
        shift_time = shift_length - 0.1
        healed = 8
        lost = 2
        reputation = 72
    set_process(true)

func start_shift():
    state = "play"
    shift_time = 0.0
    spawn_timer = 0.0
    patients.clear()
    next_id = 1
    reputation = 50
    healed = 0
    lost = 0
    selected_patient = -1
    station_load = {"WARD": 0, "SURGERY": 0, "HERBS": 0}
    station_supply = {"WARD": 100.0, "SURGERY": 100.0, "HERBS": 100.0}
    feedback.clear()
    result_shown = false
    result_timer = 0.0
    difficulty = 1
    spawn_patient()

func spawn_patient():
    var ailment = AILMENTS[rng.randi() % AILMENTS.size()]
    if difficulty >= 2 and rng.randf() < 0.4:
        var second = AILMENTS[rng.randi() % AILMENTS.size()]
        if second != ailment:
            ailment = ailment + "+" + second
    var urgency = 1 + rng.randi() % 3
    if difficulty >= 2 and rng.randf() < 0.3:
        urgency = 3
    var p = {
        "id": next_id,
        "ailment": ailment,
        "urgency": urgency,
        "health": 100.0,
        "wait": 0.0,
        "x": 0.0,
        "y": 0.0,
        "target_x": 0.0,
        "target_y": 0.0,
        "state": "queue",
        "station": "",
        "heal_timer": 0.0,
        "flash": 0.0,
    }
    next_id += 1
    patients.append(p)
    layout_queue()

func layout_queue():
    var queue_patients = []
    for p in patients:
        if p.state == "queue":
            queue_patients.append(p)
    var start_x = 200.0
    var spacing = 130.0
    for i in range(queue_patients.size()):
        var p = queue_patients[i]
        p.target_x = start_x + i * spacing
        p.target_y = 560.0
        if p.x == 0.0 and p.y == 0.0:
            p.x = p.target_x
            p.y = 720.0

func _process(delta):
    title_pulse += delta
    if state == "play":
        shift_time += delta
        spawn_timer += delta
        var interval = max(2.0, spawn_interval - shift_time * 0.03)
        if shift_time > 30.0:
            difficulty = 2
        if spawn_timer >= interval:
            spawn_timer = 0.0
            spawn_patient()
        update_patients(delta)
        update_stations(delta)
        update_feedback(delta)
        if shift_time >= shift_length and not result_shown:
            end_shift()
    elif state == "result":
        result_timer += delta
    queue_redraw()

func update_patients(delta):
    for p in patients:
        p.x = lerp(p.x, p.target_x, delta * 4.0)
        p.y = lerp(p.y, p.target_y, delta * 4.0)
        if p.flash > 0:
            p.flash -= delta
        if p.state == "queue":
            p.wait += delta
            var decay = 0.4 * p.urgency * delta
            p.health -= decay
            if p.health <= 0:
                p.state = "lost"
                lost += 1
                reputation = max(0, reputation - 8)
                add_feedback("Patient lost!", Color("#ff6b6b"))
        elif p.state == "treating":
            p.heal_timer -= delta
            if p.heal_timer <= 0:
                p.state = "healed"
                healed += 1
                reputation = min(100, reputation + 5)
                station_load[p.station] = max(0, station_load[p.station] - 1)
                add_feedback("Healed!", Color("#7fd4c1"))
    patients = patients.filter(func(p): return p.state != "healed" and p.state != "lost")

func update_stations(delta):
    for s in STATIONS:
        station_supply[s] = max(0.0, station_supply[s] - delta * 0.5)
        if station_supply[s] <= 0:
            station_supply[s] = 0

func update_feedback(delta):
    for f in feedback:
        f.timer -= delta
    feedback = feedback.filter(func(f): return f.timer > 0)

func add_feedback(text, color):
    feedback.append({"text": text, "color": color, "timer": 1.5, "y": 200.0})

func end_shift():
    state = "result"
    result_shown = true
    result_timer = 0.0

func _input(event):
    if state == "title":
        if event is InputEventKey and event.pressed and event.keycode == KEY_ENTER:
            start_shift()
        elif event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
            var start_rect = Rect2(490, 480, 300, 80)
            if start_rect.has_point(event.position):
                start_shift()
    elif state == "play":
        if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
            handle_click(event.position)
        elif event is InputEventKey and event.pressed:
            if event.keycode == KEY_1:
                try_route("WARD")
            elif event.keycode == KEY_2:
                try_route("SURGERY")
            elif event.keycode == KEY_3:
                try_route("HERBS")
            elif event.keycode == KEY_ESCAPE:
                state = "title"
    elif state == "result":
        if event is InputEventKey and event.pressed and event.keycode == KEY_ENTER:
            start_shift()
        elif event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
            var again_rect = Rect2(490, 560, 300, 70)
            if again_rect.has_point(event.position):
                start_shift()

func handle_click(pos):
    for i in range(patients.size()):
        var p = patients[i]
        if p.state == "queue":
            var r = Rect2(p.x - 50, p.y - 70, 100, 100)
            if r.has_point(pos):
                selected_patient = i
                p.flash = 0.3
                return
    for s in STATIONS:
        if station_rects[s].has_point(pos):
            try_route(s)
            return

func try_route(station):
    if selected_patient < 0 or selected_patient >= patients.size():
        add_feedback("Select a patient first", Color("#ffd27f"))
        return
    var p = patients[selected_patient]
    if p.state != "queue":
        return
    if station_load[station] >= station_capacity[station]:
        add_feedback(station + " is full!", Color("#ff9a7f"))
        return
    if station_supply[station] <= 0:
        add_feedback(station + " out of supplies!", Color("#ff6b6b"))
        return
    var correct = false
    var ailments = p.ailment.split("+")
    for a in ailments:
        if AILMENT_STATION.get(a, "") == station:
            correct = true
    if correct:
        p.state = "treating"
        p.station = station
        p.heal_timer = 3.0
        p.target_x = station_rects[station].position.x + station_rects[station].size.x / 2
        p.target_y = station_rects[station].position.y + station_rects[station].size.y + 60
        station_load[station] += 1
        station_supply[station] = max(0, station_supply[station] - 15)
        add_feedback("Correct routing!", Color("#7fd4c1"))
    else:
        p.health -= 25
        p.flash = 0.5
        reputation = max(0, reputation - 5)
        add_feedback("Wrong station!", Color("#ff6b6b"))
        if p.health <= 0:
            p.state = "lost"
            lost += 1
    selected_patient = -1
    layout_queue()

func _draw():
    var font = ThemeDB.fallback_font
    if state == "title":
        draw_title(font)
    elif state == "play":
        draw_play(font)
    elif state == "result":
        draw_result(font)

func draw_title(font):
    draw_texture_rect(CLINIC_HALL, Rect2(0, 0, 1280, 720), false)
    draw_rect(Rect2(0, 0, 1280, 720), Color(0.1, 0.05, 0.15, 0.55))
    var pulse = 1.0 + sin(title_pulse * 2.0) * 0.03
    draw_set_transform(Vector2(640, 200), 0, Vector2(pulse, pulse))
    draw_string(font, Vector2(-300, 0), "CREATURE CLINIC", HORIZONTAL_ALIGNMENT_CENTER, 600, TITLE_SIZE, Color("#ffd27f"))
    draw_set_transform(Vector2.ZERO, 0, Vector2.ONE)
    draw_string(font, Vector2(340, 260), "TRIAGE", HORIZONTAL_ALIGNMENT_CENTER, 600, 40, Color("#7fd4c1"))
    draw_texture_rect(CREATURE, Rect2(540, 300, 200, 200), false)
    var start_rect = Rect2(490, 480, 300, 80)
    draw_rect(start_rect, Color("#4a3a5e"))
    draw_rect(start_rect, Color("#ffd27f"), false, 4)
    draw_string(font, Vector2(490, 530), "START SHIFT", HORIZONTAL_ALIGNMENT_CENTER, 300, 32, Color("#ffd27f"))
    draw_string(font, Vector2(340, 620), "Click patients, then route to the right station", HORIZONTAL_ALIGNMENT_CENTER, 600, 22, Color("#bff0e6"))
    draw_string(font, Vector2(340, 660), "Keys 1/2/3 route to Ward/Surgery/Herbs", HORIZONTAL_ALIGNMENT_CENTER, 600, 22, Color("#bff0e6"))

func draw_play(font):
    draw_texture_rect(CLINIC_HALL, Rect2(0, 0, 1280, 720), false)
    draw_rect(Rect2(0, 0, 1280, 720), Color(0.05, 0.02, 0.1, 0.35))
    draw_hud(font)
    for s in STATIONS:
        draw_station(s, font)
    for i in range(patients.size()):
        draw_patient(patients[i], i == selected_patient, font)
    draw_feedback(font)

func draw_hud(font):
    draw_rect(Rect2(0, 0, 1280, 70), Color(0.1, 0.06, 0.15, 0.9))
    draw_rect(Rect2(0, 68, 1280, 4), Color("#ffd27f"))
    draw_string(font, Vector2(20, 45), "Reputation: " + str(reputation), HORIZONTAL_ALIGNMENT_LEFT, 300, HUD_SIZE, Color("#ffd27f"))
    draw_string(font, Vector2(340, 45), "Healed: " + str(healed), HORIZONTAL_ALIGNMENT_LEFT, 200, HUD_SIZE, Color("#7fd4c1"))
    draw_string(font, Vector2(540, 45), "Lost: " + str(lost), HORIZONTAL_ALIGNMENT_LEFT, 200, HUD_SIZE, Color("#ff6b6b"))
    var time_left = max(0, shift_length - shift_time)
    draw_string(font, Vector2(900, 45), "Time: " + str(int(time_left)) + "s", HORIZONTAL_ALIGNMENT_LEFT, 300, HUD_SIZE, Color("#bff0e6"))
    var bar_rect = Rect2(20, 55, 300, 8)
    draw_rect(bar_rect, Color("#2a1f16"))
    draw_rect(Rect2(20, 55, 300 * reputation / 100.0, 8), Color("#ffd27f"))

func draw_station(s, font):
    var r = station_rects[s]
    var col = STATION_COLORS[STATIONS.find(s)]
    draw_rect(r, Color(0.15, 0.1, 0.2, 0.85))
    draw_rect(r, col, false, 4)
    draw_texture_rect(STATION_ICON, Rect2(r.position.x + 10, r.position.y + 10, 50, 50), false)
    draw_string(font, Vector2(r.position.x + 70, r.position.y + 45), s, HORIZONTAL_ALIGNMENT_LEFT, 120, 26, col)
    var load = station_load[s]
    var cap = station_capacity[s]
    draw_string(font, Vector2(r.position.x + 10, r.position.y + 90), "Load: " + str(load) + "/" + str(cap), HORIZONTAL_ALIGNMENT_LEFT, 160, 22, Color("#ffffff"))
    var supply = station_supply[s]
    var supply_rect = Rect2(r.position.x + 10, r.position.y + 110, 160, 14)
    draw_rect(supply_rect, Color("#2a1f16"))
    var supply_col = Color("#7fd4c1") if supply > 30 else Color("#ff6b6b")
    draw_rect(Rect2(supply_rect.position.x, supply_rect.position.y, 160 * supply / 100.0, 14), supply_col)
    draw_string(font, Vector2(r.position.x + 10, r.position.y + 150), "Supply: " + str(int(supply)) + "%", HORIZONTAL_ALIGNMENT_LEFT, 160, 20, Color("#ffffff"))

func draw_patient(p, selected, font):
    var col = Color("#ffd27f") if selected else Color("#ffffff")
    if p.flash > 0:
        col = Color("#ff6b6b")
    var urgency_col = [Color("#7fd4c1"), Color("#ffd27f"), Color("#ff6b6b")][p.urgency - 1]
    draw_circle(Vector2(p.x, p.y - 10), 55, Color(0.1, 0.06, 0.15, 0.7))
    draw_texture_rect(CREATURE, Rect2(p.x - 50, p.y - 70, 100, 100), false)
    draw_circle(Vector2(p.x + 40, p.y - 60), 14, urgency_col)
    draw_string(font, Vector2(p.x - 50, p.y + 50), p.ailment, HORIZONTAL_ALIGNMENT_CENTER, 100, 18, col)
    var health_rect = Rect2(p.x - 40, p.y + 58, 80, 8)
    draw_rect(health_rect, Color("#2a1f16"))
    var hcol = Color("#7fd4c1") if p.health > 50 else Color("#ff6b6b")
    draw_rect(Rect2(health_rect.position.x, health_rect.position.y, 80 * p.health / 100.0, 8), hcol)
    if selected:
        draw_rect(Rect2(p.x - 55, p.y - 75, 110, 150), Color("#ffd27f"), false, 3)

func draw_feedback(font):
    for f in feedback:
        var alpha = min(1.0, f.timer)
        var c = f.color
        c.a = alpha
        draw_string(font, Vector2(340, f.y), f.text, HORIZONTAL_ALIGNMENT_CENTER, 600, 32, c)

func draw_result(font):
    draw_texture_rect(CLINIC_HALL, Rect2(0, 0, 1280, 720), false)
    draw_rect(Rect2(0, 0, 1280, 720), Color(0.05, 0.02, 0.1, 0.7))
    draw_rect(Rect2(340, 100, 600, 520), Color(0.15, 0.1, 0.2, 0.95))
    draw_rect(Rect2(340, 100, 600, 520), Color("#ffd27f"), false, 4)
    draw_texture_rect(SEAL, Rect2(560, 120, 160, 160), false)
    draw_string(font, Vector2(340, 320), "SHIFT COMPLETE", HORIZONTAL_ALIGNMENT_CENTER, 600, 40, Color("#ffd27f"))
    draw_string(font, Vector2(340, 380), "Creatures Healed: " + str(healed), HORIZONTAL_ALIGNMENT_CENTER, 600, 28, Color("#7fd4c1"))
    draw_string(font, Vector2(340, 420), "Creatures Lost: " + str(lost), HORIZONTAL_ALIGNMENT_CENTER, 600, 28, Color("#ff6b6b"))
    draw_string(font, Vector2(340, 460), "Reputation: " + str(reputation), HORIZONTAL_ALIGNMENT_CENTER, 600, 28, Color("#ffd27f"))
    var rank = "Novice"
    if reputation >= 80:
        rank = "Master Healer"
    elif reputation >= 60:
        rank = "Skilled Vet"
    elif reputation >= 40:
        rank = "Apprentice"
    draw_string(font, Vector2(340, 510), "Rank: " + rank, HORIZONTAL_ALIGNMENT_CENTER, 600, 30, Color("#bff0e6"))
    var again_rect = Rect2(490, 560, 300, 70)
    draw_rect(again_rect, Color("#4a3a5e"))
    draw_rect(again_rect, Color("#ffd27f"), false, 4)
    draw_string(font, Vector2(490, 605), "PLAY AGAIN", HORIZONTAL_ALIGNMENT_CENTER, 300, 28, Color("#ffd27f"))