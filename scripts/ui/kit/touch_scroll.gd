class_name TouchScroll
extends RefCounted
## Phone: a finger sliding over a button, or any control that stops the mouse, inside a
## ScrollContainer scrolls it. A control that stops the mouse also stops the touch and the
## drag, so the list never saw them; letting them pass up keeps the press (buttons let go
## by themselves once the list starts to scroll).


## To call on every node that enters the tree.
static func open_up(n: Node) -> void:
	var c := n as Control
	if c == null or c.mouse_filter != Control.MOUSE_FILTER_STOP or not Platform.mobile():
		return
	if c is Range or c is LineEdit or c is TextEdit or c is RichTextLabel or c is ItemList or c is Tree:
		return   # they use the slide themselves
	var p := c.get_parent()
	while p:
		if p is ScrollContainer:
			c.mouse_filter = Control.MOUSE_FILTER_PASS
			return
		p = p.get_parent()
