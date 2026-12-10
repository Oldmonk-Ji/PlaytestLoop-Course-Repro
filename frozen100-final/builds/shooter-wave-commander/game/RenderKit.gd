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



class Libharbor:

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
    const TEX_MAP = preload("res://assets/authored/rt_harbor_map.svg")
    const TEX_PROPS = preload("res://assets/authored/rt_harbor_props.svg")
    const TEX_UI = preload("res://assets/authored/rt_harbor_ui.svg")

    const R_BOAT = Rect2(0, 0, 128, 128)
    const R_CRATE = Rect2(128, 0, 128, 128)
    const R_GUEST = Rect2(256, 0, 128, 128)
    const R_BUOY = Rect2(384, 0, 128, 128)
    const R_PANEL = Rect2(0, 0, 256, 128)
    const R_BUTTON = Rect2(0, 128, 256, 64)
    const R_METER = Rect2(0, 192, 256, 32)
    const R_BADGE = Rect2(256, 128, 128, 128)


    static func draw_map(node: CanvasItem, t: float) -> void:
        node.draw_texture_rect(TEX_MAP, Rect2(0, 0, 1280, 720), false)
        for i in range(9):
            var x = fmod(t * 26.0 + i * 173.0, 1520.0) - 120.0
            var y = 118.0 + float(i) * 71.0
            node.draw_line(Vector2(x, y), Vector2(x + 52.0, y), Color(1, 1, 1, 0.10), 2.0)
            node.draw_circle(Vector2(x + 58.0, y), 2.0, Color(1, 1, 1, 0.14))
        for i in range(3):
            var gx = fmod(t * 11.0 + i * 360.0, 1500.0) - 100.0
            var gy = 96.0 + float(i) * 42.0
            node.draw_line(Vector2(gx, gy), Vector2(gx + 10.0, gy - 5.0), Color(1, 1, 1, 0.4), 2.0)
            node.draw_line(Vector2(gx + 10.0, gy - 5.0), Vector2(gx + 20.0, gy), Color(1, 1, 1, 0.4), 2.0)


    static func draw_boat(node: CanvasItem, pos: Vector2, angle: float, t: float) -> void:
        var bob = pos + Vector2(0.0, sin(t * 2.4) * 1.4)
        shadow_ellipse(node, pos + Vector2(2.0, 8.0), Vector2(34.0, 16.0), 0.3)
        node.draw_set_transform(bob, angle, Vector2.ONE)
        region(node, TEX_PROPS, R_BOAT, Rect2(-64, -64, 128, 128))
        node.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
        var back = pos - Vector2(cos(angle), sin(angle)) * 38.0
        for i in range(3):
            var wake = back - Vector2(cos(angle), sin(angle)) * float(i * 12)
            node.draw_arc(wake, 18.0 + float(i) * 9.0, 0.2, 2.94, 16,
                          Color(0.9, 0.98, 1.0, 0.22 - float(i) * 0.05), 2.0)


    static func draw_crate(node: CanvasItem, pos: Vector2, t: float) -> void:
        var lift = sin(t * 3.0 + pos.x * 0.02) * 1.5
        shadow_ellipse(node, pos + Vector2(0, 18), Vector2(20.0, 7.0), 0.3)
        region(node, TEX_PROPS, R_CRATE, Rect2(pos.x - 24.0, pos.y - 26.0 + lift, 48.0, 48.0))


    static func draw_customer(node: CanvasItem, pos: Vector2, carried: bool, t: float) -> void:
        var lift = sin(t * 2.2 + pos.x * 0.03) * 2.0
        shadow_ellipse(node, pos + Vector2(0, 34), Vector2(24.0, 8.0), 0.32)
        region(node, TEX_PROPS, R_GUEST, Rect2(pos.x - 38.0, pos.y - 62.0 + lift, 76.0, 76.0))
        if carried:
            node.draw_arc(pos + Vector2(0, 2), 40.0 + sin(t * 4.0) * 2.0, 0.0, TAU, 32,
                          Color(0.55, 0.95, 0.6, 0.65), 3.0)
        else:
            node.draw_circle(pos + Vector2(0, -64), 5.0, Color(1.0, 0.88, 0.35, 0.9))


    static func draw_buoy(node: CanvasItem, pos: Vector2, t: float) -> void:
        var bob = pos + Vector2(0, sin(t * 2.8 + pos.x) * 2.0)
        shadow_ellipse(node, pos + Vector2(0, 16), Vector2(16.0, 6.0), 0.24)
        region(node, TEX_PROPS, R_BUOY, Rect2(bob.x - 22.0, bob.y - 34.0, 44.0, 44.0))


    static func draw_top_bar(node: CanvasItem) -> void:
        nine(node, TEX_UI, R_PANEL, Rect2(0, 0, 1280, 76), 24.0)
        node.draw_rect(Rect2(0, 70, 1280, 5), Color(0.92, 0.71, 0.30, 0.9))
        node.draw_line(Vector2(0, 78), Vector2(1280, 78), Color(0.02, 0.08, 0.1, 0.65), 2.0)


    static func draw_panel(node: CanvasItem, rect: Rect2) -> void:
        nine(node, TEX_UI, R_PANEL, rect, 24.0)


    static func draw_button(node: CanvasItem, rect: Rect2, active: bool = true) -> void:
        var tint = Color.WHITE if active else Color(0.65, 0.7, 0.72, 0.85)
        nine(node, TEX_UI, R_BUTTON, rect, 20.0)
        if not active:
            node.draw_rect(rect, Color(0.05, 0.12, 0.15, 0.35))


    static func draw_meter(node: CanvasItem, rect: Rect2, ratio: float, danger: bool) -> void:
        nine(node, TEX_UI, R_METER, rect, 10.0)
        var inner = Rect2(rect.position + Vector2(8, 8), Vector2(max(0.0, rect.size.x - 16.0) * clamp(ratio, 0.0, 1.0),
                                                             rect.size.y - 16.0))
        var fill = Color(0.62, 0.16, 0.14) if danger else Color(0.34, 0.78, 0.52)
        node.draw_rect(inner, fill)
        node.draw_rect(Rect2(inner.position, Vector2(inner.size.x, 4.0)), Color(1, 1, 1, 0.35))
        for i in range(1, 5):
            var x = rect.position.x + rect.size.x * float(i) / 5.0
            node.draw_line(Vector2(x, rect.position.y + 6), Vector2(x, rect.position.y + rect.size.y - 6),
                           Color(0, 0, 0, 0.28), 2.0)


    static func draw_title(node: CanvasItem, t: float) -> void:
        draw_map(node, t)
        node.draw_rect(Rect2(0, 0, 1280, 720), Color(0.02, 0.09, 0.13, 0.48))
        draw_panel(node, Rect2(250, 96, 780, 210))
        draw_panel(node, Rect2(370, 556, 540, 80))
        draw_boat(node, Vector2(640, 400), -0.08, t)
        draw_buoy(node, Vector2(842, 468), t)


    static func draw_result_backdrop(node: CanvasItem, t: float) -> void:
        draw_map(node, t)
        node.draw_rect(Rect2(0, 0, 1280, 720), Color(0.02, 0.08, 0.12, 0.62))
        draw_panel(node, Rect2(220, 100, 840, 520))


    static func draw_upgrade_card(node: CanvasItem, rect: Rect2, icon: String, active: bool) -> void:
        draw_panel(node, rect)
        if active:
            node.draw_rect(rect, Color(0.98, 0.78, 0.32, 0.12))
            node.draw_rect(rect, Color(0.98, 0.78, 0.32, 0.85), false, 3.0)
        var source = R_BOAT
        if icon == "crate":
            source = R_CRATE
        elif icon == "buoy":
            source = R_BUOY
        region(node, TEX_PROPS, source, Rect2(rect.position.x + rect.size.x * 0.5 - 42.0,
                                             rect.position.y + 24.0, 84.0, 84.0))


    static func draw_badge(node: CanvasItem, center: Vector2, size: float, kind: String = "star") -> void:
        region(node, TEX_UI, R_BADGE, Rect2(center.x - size * 0.5, center.y - size * 0.5, size, size))
        if kind == "rating":
            node.draw_arc(center, size * 0.56, 0.0, TAU, 48, Color(0.99, 0.86, 0.45, 0.8), 3.0)




class Libpipe:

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
    const TEX_BG = preload("res://assets/authored/rt_pipe_facility.svg")
    const TEX_PARTS = preload("res://assets/authored/rt_pipe_parts.svg")
    const TEX_UI = preload("res://assets/authored/rt_pipe_ui.svg")

    const R_PANEL = Rect2(0, 0, 256, 128)
    const R_BUTTON = Rect2(0, 128, 256, 64)
    const R_SLOT = Rect2(256, 0, 128, 128)
    const R_GAUGE = Rect2(384, 0, 128, 128)
    const R_BAR = Rect2(0, 192, 256, 32)
    const R_WARNING = Rect2(256, 128, 128, 128)
    const R_STRAIGHT = Rect2(0, 0, 128, 128)
    const R_CORNER = Rect2(128, 0, 128, 128)
    const R_CROSS = Rect2(256, 0, 128, 128)
    const R_SOURCE = Rect2(384, 0, 128, 128)
    const R_DRAIN = Rect2(512, 0, 128, 128)
    const R_OBSTACLE = Rect2(640, 0, 128, 128)


    static func draw_facility(node: CanvasItem, t: float, dim: bool = false) -> void:
        node.draw_texture_rect(TEX_BG, Rect2(0, 0, 1280, 720), false)
        var pulse = 0.4 + 0.35 * sin(t * 3.1)
        node.draw_circle(Vector2(1190, 112), 12.0, Color(1.0, 0.42, 0.18, pulse))
        node.draw_circle(Vector2(1190, 112), 26.0, Color(1.0, 0.42, 0.18, pulse * 0.18))
        for i in range(3):
            var rise = fmod(t * 22.0 + i * 43.0, 120.0)
            var x = 120.0 + i * 88.0
            var y = 620.0 - rise
            node.draw_circle(Vector2(x + sin(t + i) * 8.0, y), 18.0 + float(i) * 5.0,
                             Color(0.75, 0.85, 0.9, 0.05))
        if dim:
            node.draw_rect(Rect2(0, 0, 1280, 720), Color(0.01, 0.04, 0.06, 0.62))


    static func draw_grid_panel(node: CanvasItem, origin: Vector2, cell: float, w: int, h: int) -> void:
        var frame = Rect2(origin - Vector2(24, 24), Vector2(float(w) * cell + 48.0, float(h) * cell + 48.0))
        nine(node, TEX_UI, R_PANEL, frame, 24.0)
        for y in range(h):
            for x in range(w):
                var r = Rect2(origin + Vector2(float(x) * cell + 3.0, float(y) * cell + 3.0),
                              Vector2(cell - 6.0, cell - 6.0))
                node.draw_rect(r, Color(0.045, 0.075, 0.10))
                node.draw_rect(r, Color(0.20, 0.27, 0.32), false, 2.0)
                node.draw_line(r.position + Vector2(4, 4), r.position + Vector2(r.size.x - 4, 4),
                               Color(0.36, 0.44, 0.49, 0.35), 1.0)
                node.draw_circle(r.position + Vector2(7, 7), 2.0, Color(0.55, 0.62, 0.68, 0.6))
                node.draw_circle(r.position + Vector2(r.size.x - 7, r.size.y - 7), 2.0,
                                 Color(0.55, 0.62, 0.68, 0.6))


    static func _direction(index: int) -> Vector2:
        if index == 0:
            return Vector2(1, 0)
        if index == 1:
            return Vector2(0, 1)
        if index == 2:
            return Vector2(-1, 0)
        return Vector2(0, -1)


    static func _directions(kind: String, rot: int) -> Array:
        if kind == "straight":
            return [rot % 4, (rot + 2) % 4]
        if kind == "corner":
            return [rot % 4, (rot + 1) % 4]
        if kind == "cross":
            return [0, 1, 2, 3]
        return [0, 1, 2, 3]


    static func draw_pipe(node: CanvasItem, center: Vector2, size: float, kind: String, rot: int,
                          fluid: String, lit: bool, t: float) -> void:
        var source = R_STRAIGHT
        if kind == "corner":
            source = R_CORNER
        elif kind == "cross":
            source = R_CROSS
        elif kind == "source":
            source = R_SOURCE
        elif kind == "drain":
            source = R_DRAIN
        elif kind == "obstacle":
            source = R_OBSTACLE
        var angle = 0.0
        if kind == "straight" or kind == "corner":
            angle = float(rot) * PI * 0.5
        node.draw_set_transform(center, angle, Vector2.ONE)
        node.draw_texture_rect_region(TEX_PARTS, Rect2(-size * 0.5 + 3.0, -size * 0.5 + 4.0, size, size),
                                      source, Color(0, 0, 0, 0.32))
        node.draw_texture_rect_region(TEX_PARTS, Rect2(-size * 0.5, -size * 0.5, size, size), source)
        node.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
        if lit:
            var color = fluid_color(fluid)
            for d in _directions(kind, rot):
                var dir = _direction(int(d))
                var to = center + dir * size * 0.5
                node.draw_line(center, to, Color(color.r, color.g, color.b, 0.42), max(3.0, size * 0.09))
                for k in range(2):
                    var phase = fmod(t * 1.7 + float(d) * 0.21 + float(k) * 0.5, 1.0)
                    var p = center.lerp(to, phase)
                    node.draw_circle(p, max(2.0, size * 0.055), Color(color.r, color.g, color.b, 0.95))
                    node.draw_circle(p, max(4.0, size * 0.1), Color(color.r, color.g, color.b, 0.18))


    static func draw_source(node: CanvasItem, center: Vector2, size: float, fluid: String, t: float) -> void:
        draw_pipe(node, center, size, "source", 0, fluid, false, t)
        var color = fluid_color(fluid)
        var ring = 0.55 + 0.25 * sin(t * 3.4)
        node.draw_arc(center, size * 0.38, 0.0, TAU, 40, Color(color.r, color.g, color.b, ring), 3.0)


    static func draw_drain(node: CanvasItem, center: Vector2, size: float, fluid: String, t: float) -> void:
        draw_pipe(node, center, size, "drain", 0, fluid, false, t)
        var color = fluid_color(fluid)
        for i in range(3):
            var r = size * (0.18 + 0.09 * fmod(t * 0.9 + float(i) * 0.33, 1.0))
            node.draw_arc(center, r, 0.0, TAU, 28, Color(color.r, color.g, color.b, 0.45 - float(i) * 0.1), 2.0)


    static func draw_obstacle(node: CanvasItem, center: Vector2, size: float, t: float) -> void:
        draw_pipe(node, center, size, "obstacle", 0, "", false, t)


    static func draw_queue_item(node: CanvasItem, rect: Rect2, kind: String, selected: bool, t: float) -> void:
        nine(node, TEX_UI, R_SLOT, rect, 16.0)
        var icon = min(rect.size.x, rect.size.y) * 0.62
        draw_pipe(node, rect.get_center(), icon, kind, 0, "", false, t)
        if selected:
            node.draw_rect(rect, Color(1.0, 0.72, 0.26, 0.22))
            node.draw_rect(rect, Color(1.0, 0.78, 0.3, 0.95), false, 3.0)


    static func draw_hud(node: CanvasItem, level: int, count: int, timer: float, max_timer: float,
                         flowing: bool) -> void:
        nine(node, TEX_UI, R_PANEL, Rect2(0, 0, 1280, 92), 24.0)
        node.draw_rect(Rect2(0, 86, 1280, 5), Color(0.79, 0.63, 0.23, 0.9))
        var ratio = clamp(timer / max(max_timer, 0.001), 0.0, 1.0)
        var gauge_rect = Rect2(1160, 8, 76, 76)
        region(node, TEX_UI, R_GAUGE, gauge_rect)
        var center = gauge_rect.get_center()
        var angle = 2.4 + (1.0 - ratio) * 2.5
        node.draw_line(center, center + Vector2(cos(angle), sin(angle)) * 34.0,
                       Color(0.95, 0.35, 0.25), 4.0)
        var bar = Rect2(930, 34, 200, 28)
        nine(node, TEX_UI, R_BAR, bar, 10.0)
        var inner = Rect2(bar.position + Vector2(8, 8), Vector2((bar.size.x - 16.0) * ratio, bar.size.y - 16.0))
        node.draw_rect(inner, Color(0.35, 0.8, 0.52) if ratio > 0.35 else Color(0.86, 0.32, 0.24))
        if flowing:
            var pulse = 0.45 + 0.4 * sin(Time.get_ticks_msec() * 0.008)
            node.draw_circle(Vector2(895, 50), 8.0, Color(1.0, 0.8, 0.25, pulse))


    static func draw_modal(node: CanvasItem, rect: Rect2) -> void:
        node.draw_rect(rect.grow(24.0), Color(0.02, 0.05, 0.07, 0.55))
        nine(node, TEX_UI, R_PANEL, rect, 24.0)


    static func draw_panel(node: CanvasItem, rect: Rect2) -> void:
        draw_modal(node, rect)


    static func draw_button(node: CanvasItem, rect: Rect2, active: bool = true) -> void:
        nine(node, TEX_UI, R_BUTTON, rect, 18.0)
        if not active:
            node.draw_rect(rect, Color(0.04, 0.08, 0.1, 0.42))




static func draw_button(node: CanvasItem, rect: Rect2, active: bool = true) -> void:
    Libharbor.draw_button(node, rect, active)

static func draw_facility(node: CanvasItem, t: float, dim: bool = false) -> void:
    Libpipe.draw_facility(node, t, dim)

static func draw_meter(node: CanvasItem, rect: Rect2, ratio: float, danger: bool) -> void:
    Libharbor.draw_meter(node, rect, ratio, danger)

static func draw_result_backdrop(node: CanvasItem, t: float) -> void:
    Libharbor.draw_result_backdrop(node, t)

static func draw_title_backdrop(node: CanvasItem, t: float) -> void:
    Libcourtroom.draw_title_backdrop(node, t)

static func draw_top_bar(node: CanvasItem) -> void:
    Libharbor.draw_top_bar(node)

static func draw_upgrade_card(node: CanvasItem, rect: Rect2, icon: String, active: bool) -> void:
    Libharbor.draw_upgrade_card(node, rect, icon, active)
