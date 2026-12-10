extends RefCounted

class Libcourtroom:

    # Authored-vector render kit. Pure drawing: no file, network, reflection or state.

    static func nine(node: CanvasItem, texture: Texture2D, source: Rect2, target: Rect2, margin: float) -> void:
        if target.size.x <= 1.0 or target.size.y <= 1.0:
            return
        var outer = min(margin, min(target.size.x, target.size.y) * 0.45)
        var sx = source.size.x
        var sy = source.size.y
        var cols = [0.0, margin, sx - margin, sx]
        var rows = [0.0, margin, sy - margin, sy]
        var dcols = [0.0, outer, target.size.x - outer, target.size.x]
        var drows = [0.0, outer, target.size.y - outer, target.size.y]
        for i in range(3):
            for j in range(3):
                var sw = cols[i + 1] - cols[i]
                var sh = rows[j + 1] - rows[j]
                if sw <= 0.0 or sh <= 0.0:
                    continue
                var src = Rect2(source.position + Vector2(cols[i], rows[j]), Vector2(sw, sh))
                var dst = Rect2(target.position + Vector2(dcols[i], drows[j]),
                                Vector2(dcols[i + 1] - dcols[i], drows[j + 1] - drows[j]))
                node.draw_texture_rect_region(texture, dst, src)


    static func region(node: CanvasItem, texture: Texture2D, source: Rect2, target: Rect2,
                       tint: Color = Color.WHITE) -> void:
        node.draw_texture_rect_region(texture, target, source, tint)


    static func shadow_ellipse(node: CanvasItem, center: Vector2, radius: Vector2, alpha: float = 0.28) -> void:
        node.draw_set_transform(center, 0.0, Vector2(1.0, radius.y / max(radius.x, 1.0)))
        node.draw_circle(Vector2.ZERO, radius.x, Color(0.02, 0.08, 0.1, alpha))
        node.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)


    static func fluid_color(code: String) -> Color:
        if code == "R":
            return Color("#ef5d45")
        if code == "B":
            return Color("#4f9df0")
        return Color("#efc75e")
    const TEX_ROOM = preload("res://assets/authored/rt_court_room.svg")
    const TEX_PEOPLE = preload("res://assets/authored/rt_court_people.svg")
    const TEX_UI = preload("res://assets/authored/rt_court_ui.svg")
    const TEX_EVIDENCE = preload("res://assets/authored/rt_court_evidence.svg")

    const R_SEAL = Rect2(0, 0, 192, 192)
    const R_CARD = Rect2(192, 0, 256, 160)
    const R_BUTTON = Rect2(448, 0, 256, 96)
    const R_PANEL = Rect2(0, 192, 512, 192)
    const R_BANNER = Rect2(512, 192, 256, 192)
    const R_JUDGE = Rect2(0, 0, 256, 320)
    const R_WITNESS = Rect2(256, 0, 256, 320)
    const R_LAWYER = Rect2(512, 0, 256, 320)
    const R_EVIDENCE = [
        Rect2(0, 0, 128, 128), Rect2(128, 0, 128, 128), Rect2(256, 0, 128, 128),
        Rect2(384, 0, 128, 128), Rect2(512, 0, 128, 128),
    ]


    static func draw_courtroom(node: CanvasItem, t: float) -> void:
        node.draw_texture_rect(TEX_ROOM, Rect2(0, 0, 1280, 720), false)
        node.draw_rect(Rect2(0, 90, 1280, 440), Color(0.55, 0.30, 0.12, 0.06))
        var flicker = 0.72 + 0.06 * sin(t * 2.3) + 0.03 * sin(t * 9.1)
        node.draw_circle(Vector2(640, 96), 18.0, Color(1.0, 0.9, 0.62, flicker))
        node.draw_circle(Vector2(380, 116), 12.0, Color(1.0, 0.9, 0.62, flicker * 0.8))
        node.draw_circle(Vector2(900, 116), 12.0, Color(1.0, 0.9, 0.62, flicker * 0.8))
        for i in range(12):
            var x = fmod(t * 7.0 + float(i) * 107.0, 1280.0)
            var y = 150.0 + fmod(float(i) * 53.0 + t * 9.0, 420.0)
            node.draw_circle(Vector2(x, y), 1.6, Color(1.0, 0.9, 0.65, 0.18))


    static func draw_top_bar(node: CanvasItem, title: String = "") -> void:
        nine(node, TEX_UI, R_PANEL, Rect2(0, 0, 1280, 90), 32.0)
        node.draw_rect(Rect2(0, 84, 1280, 6), Color(0.66, 0.47, 0.2, 0.9))
        node.draw_line(Vector2(0, 92), Vector2(1280, 92), Color(0.05, 0.04, 0.05, 0.7), 2.0)
        if title != "":
            var font: Font = ThemeDB.fallback_font
            node.draw_string(font, Vector2(26, 58), title, HORIZONTAL_ALIGNMENT_LEFT, -1, 30,
                    Color(0.96, 0.89, 0.74))


    static func draw_panel(node: CanvasItem, rect: Rect2) -> void:
        nine(node, TEX_UI, R_PANEL, rect, 32.0)


    static func draw_card(node: CanvasItem, rect: Rect2, selected: bool = false) -> void:
        nine(node, TEX_UI, R_CARD, rect, 18.0)
        if selected:
            node.draw_rect(rect, Color(0.98, 0.78, 0.32, 0.16))
            node.draw_rect(rect, Color(0.98, 0.82, 0.42, 0.95), false, 3.0)


    static func draw_button(node: CanvasItem, rect: Rect2, active: bool = true) -> void:
        nine(node, TEX_UI, R_BUTTON, rect, 20.0)
        if not active:
            node.draw_rect(rect, Color(0.05, 0.04, 0.06, 0.45))


    static func draw_seal(node: CanvasItem, rect: Rect2, tint: Color = Color.WHITE) -> void:
        region(node, TEX_UI, R_SEAL, rect, tint)


    static func draw_character(node: CanvasItem, who: String, rect: Rect2, tint: Color = Color.WHITE) -> void:
        var source = R_WITNESS
        if who == "judge":
            source = R_JUDGE
        elif who == "lawyer":
            source = R_LAWYER
        node.draw_rect(Rect2(rect.position + Vector2(4, 6), rect.size), Color(0.02, 0.02, 0.03, 0.35))
        region(node, TEX_PEOPLE, source, rect, tint)


    static func draw_evidence_icon(node: CanvasItem, index: int, rect: Rect2) -> void:
        var safe = clampi(index, 0, R_EVIDENCE.size() - 1)
        region(node, TEX_EVIDENCE, R_EVIDENCE[safe], rect)


    static func draw_objection(node: CanvasItem, t: float) -> void:
        var glow = 0.75 + 0.25 * sin(t * 12.0)
        node.draw_rect(Rect2(0, 268, 1280, 132), Color(0.85, 0.16, 0.1, 0.22))
        nine(node, TEX_UI, R_BANNER, Rect2(80, 272, 1120, 116), 28.0)
        node.draw_rect(Rect2(80, 272, 1120, 116), Color(1.0, 0.55, 0.35, 0.22 * glow), false, 4.0)


    static func draw_verdict(node: CanvasItem, win: bool) -> void:
        var tint = Color(0.02, 0.12, 0.06, 0.78) if win else Color(0.15, 0.03, 0.03, 0.8)
        node.draw_rect(Rect2(0, 0, 1280, 720), tint)
        nine(node, TEX_UI, R_PANEL, Rect2(240, 110, 800, 500), 32.0)
        if win:
            draw_seal(node, Rect2(560, 130, 160, 160))
        else:
            draw_seal(node, Rect2(560, 130, 160, 160), Color(0.85, 0.45, 0.4))


    static func draw_result_backdrop(node: CanvasItem, t: float) -> void:
        draw_courtroom(node, t)
        node.draw_rect(Rect2(0, 0, 1280, 720), Color(0.06, 0.04, 0.08, 0.75))


    static func draw_title_backdrop(node: CanvasItem, t: float) -> void:
        draw_courtroom(node, t)
        node.draw_rect(Rect2(0, 0, 1280, 720), Color(0.03, 0.02, 0.03, 0.58))
        node.draw_rect(Rect2(0, 0, 1280, 10), Color(0.72, 0.5, 0.2, 0.9))



static func draw_button(node: CanvasItem, rect: Rect2, active: bool = true) -> void:
    Libcourtroom.draw_button(node, rect, active)

static func draw_panel(node: CanvasItem, rect: Rect2) -> void:
    Libcourtroom.draw_panel(node, rect)

static func draw_result_backdrop(node: CanvasItem, t: float) -> void:
    Libcourtroom.draw_result_backdrop(node, t)

static func draw_top_bar(node: CanvasItem, title: String = "") -> void:
    Libcourtroom.draw_top_bar(node, title)
