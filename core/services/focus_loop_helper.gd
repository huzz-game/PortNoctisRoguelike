class_name FocusLoopHelper
extends RefCounted
## Wave 4 Gamepad / Steam Deck Closed-Loop UI Focus Helper.
## Eliminates dead focus nodes by wiring deterministic wrap-around focus neighbors
## across horizontal bars, vertical lists, and multi-column grids.


static func collect_focusable_controls(root: Node) -> Array[Control]:
	var out: Array[Control] = []
	_collect_recursive(root, out)
	return out


static func _collect_recursive(node: Node, out: Array[Control]) -> void:
	if node == null:
		return
	for ch: Node in node.get_children():
		if ch is Control:
			var ctrl: Control = ch as Control
			if ctrl.visible and ctrl is BaseButton:
				var btn: BaseButton = ctrl as BaseButton
				if not btn.disabled:
					if btn.focus_mode == Control.FOCUS_NONE:
						btn.focus_mode = Control.FOCUS_ALL
					out.append(btn)
		_collect_recursive(ch, out)


static func wire_closed_loop(controls: Array[Control], columns: int = 1) -> int:
	var active: Array[Control] = []
	for c: Control in controls:
		if c != null and is_instance_valid(c) and c.visible:
			if c is BaseButton and (c as BaseButton).disabled:
				continue
			if c.focus_mode == Control.FOCUS_NONE:
				c.focus_mode = Control.FOCUS_ALL
			active.append(c)
	var n: int = active.size()
	if n == 0:
		return 0
	var cols: int = maxi(1, columns)
	for i: int in range(n):
		var cur: Control = active[i]
		var prev_c: Control = active[posmod(i - 1, n)]
		var next_c: Control = active[posmod(i + 1, n)]
		var up_c: Control = active[posmod(i - cols, n)]
		var down_c: Control = active[posmod(i + cols, n)]
		cur.focus_neighbor_left = cur.get_path_to(prev_c)
		cur.focus_neighbor_right = cur.get_path_to(next_c)
		cur.focus_neighbor_top = cur.get_path_to(up_c)
		cur.focus_neighbor_bottom = cur.get_path_to(down_c)
		cur.focus_previous = cur.get_path_to(prev_c)
		cur.focus_next = cur.get_path_to(next_c)
	return n


static func wire_overlay_tree(root: Control, columns: int = 1, grab_first: bool = false) -> int:
	var ctrls: Array[Control] = collect_focusable_controls(root)
	var count: int = wire_closed_loop(ctrls, columns)
	if grab_first and count > 0 and ctrls[0].is_inside_tree():
		ctrls[0].grab_focus()
	return count


static func has_zero_dead_focus_nodes(controls: Array[Control]) -> bool:
	for c: Control in controls:
		if c == null or not is_instance_valid(c):
			continue
		if c.focus_mode == Control.FOCUS_NONE:
			return false
		if c.focus_neighbor_left.is_empty() or c.focus_neighbor_right.is_empty():
			return false
		if c.focus_neighbor_top.is_empty() or c.focus_neighbor_bottom.is_empty():
			return false
	return true
