class_name Grip
extends RefCounted
## Lets a floating card be carried by mouse or finger, from any spot that is not a button;
## `moved` is told when the player has carried it, so its owner stops placing it.

static func attach(c: Control, moved: Callable) -> void:
	var st := {"on": false, "at": Vector2.ZERO, "id": -1}
	c.mouse_default_cursor_shape = Control.CURSOR_MOVE
	c.gui_input.connect(func(ev: InputEvent) -> void:
		var press: bool = (ev is InputEventMouseButton and ev.button_index == MOUSE_BUTTON_LEFT) or ev is InputEventScreenTouch
		if press:
			if ev.is_pressed() and not st.on:
				st.on = true
				st.at = ev.position   # from the card's corner
				st.id = ev.index if ev is InputEventScreenTouch else -1
			elif not ev.is_pressed():
				st.on = false
			c.accept_event()
		elif st.on and (ev is InputEventMouseMotion or (ev is InputEventScreenDrag and ev.index == st.id)):
			var parent := c.get_parent_control()
			var room := parent.size if parent else c.get_viewport_rect().size
			var to: Vector2 = c.global_position + ev.position - st.at
			if parent:
				to -= parent.global_position
			c.position = to.clamp(Vector2.ZERO, (room - c.size).max(Vector2.ZERO)).round()
			moved.call()
			c.accept_event())
