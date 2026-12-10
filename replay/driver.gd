extends SceneTree

func _initialize() -> void:
    call_deferred("replay")

func replay() -> void:
    var game = load("res://Main.tscn").instantiate()
    root.add_child(game)
    await process_frame
    var trace = JSON.parse_string(FileAccess.get_file_as_string("res://demo_outputs/title_to_play.json"))
    var cursor = 0
    var delivered = 0
    var transitions = [int(game.state)]
    for frame in range(int(trace.duration_frames)):
        while cursor < trace.events.size() and int(trace.events[cursor].frame) == frame:
            var event = trace.events[cursor]
            cursor += 1
            if event.type == "wait":
                continue
            if event.type != "key_press":
                push_error("unexpected trace event")
                quit(2)
                return
            var input = InputEventKey.new()
            input.keycode = KEY_ENTER if event.keycode == "ENTER" else OS.find_keycode_from_string(event.keycode)
            if input.keycode == KEY_NONE:
                push_error("unknown declared key")
                quit(2)
                return
            input.pressed = true
            Input.parse_input_event(input)
            var release = input.duplicate()
            release.pressed = false
            Input.parse_input_event(release)
            Input.flush_buffered_events()
            delivered += 1
        if int(game.state) != transitions[-1]:
            transitions.append(int(game.state))
        await process_frame
    var passed = delivered > 2 and cursor == trace.events.size() and transitions.slice(0,3) == [0,1,2] and game.song_time > 0
    print("RSI_REPLAY ", JSON.stringify({"events_consumed":cursor,"keys_delivered":delivered,
        "states":transitions,"passed":passed}))
    quit(0 if passed else 2)
