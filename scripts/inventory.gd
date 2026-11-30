extends Node
## Player inventory: stackable resources/food plus a six-slot tool hotbar.

signal changed
signal selection_changed(index: int)

const HOTBAR_SIZE := 6

const ITEMS: Dictionary = {
	"wood": {
		"name": "Wood", "short": "WOOD", "type": "resource", "max_stack": 99,
		"desc": "Branches and logs. The backbone of every craft.",
	},
	"stone": {
		"name": "Stone", "short": "STONE", "type": "resource", "max_stack": 99,
		"desc": "Sharp island rock. Good for tools and walls.",
	},
	"fiber": {
		"name": "Fiber", "short": "FIBER", "type": "resource", "max_stack": 99,
		"desc": "Plant fibre for binding, bandages and doors.",
	},
	"flint": {
		"name": "Flint", "short": "FLINT", "type": "resource", "max_stack": 99,
		"desc": "A hard shard. Useful for edged tools.",
	},
	"crystal": {
		"name": "Crystal", "short": "CRYSTAL", "type": "resource", "max_stack": 99,
		"desc": "A cold blue shard that hums at night.",
	},
	"berries": {
		"name": "Berries", "short": "BERRY", "type": "food", "max_stack": 20,
		"hunger": 12.0, "thirst": 5.0, "health": 0.0,
		"desc": "Small and tart. Restores a little hunger and thirst.",
	},
	"coconut": {
		"name": "Coconut", "short": "COCO", "type": "food", "max_stack": 20,
		"hunger": 8.0, "thirst": 20.0, "health": 0.0,
		"desc": "Palm fruit. The best thirst quencher on the island.",
	},
	"raw_meat": {
		"name": "Raw Meat", "short": "RAW", "type": "food", "max_stack": 20,
		"hunger": 12.0, "thirst": 0.0, "health": -6.0,
		"desc": "Cook it at a campfire. Eating it raw is a bad idea.",
	},
	"cooked_meat": {
		"name": "Cooked Meat", "short": "MEAT", "type": "food", "max_stack": 20,
		"hunger": 34.0, "thirst": 2.0, "health": 8.0,
		"desc": "Hot, filling and safe. A night by the fire, earned.",
	},
	"bandage": {
		"name": "Bandage", "short": "BAND", "type": "consumable", "max_stack": 10,
		"health": 30.0,
		"desc": "Clean fibre wrapped tight. Restores 30 health.",
	},
	"hatchet": {
		"name": "Stone Hatchet", "short": "AXE", "type": "tool", "max_stack": 1,
		"damage": 16.0, "tool_kind": "hatchet", "model": "tool_hatchet",
		"desc": "Chops trees. Deals triple damage to wood nodes.",
	},
	"pickaxe": {
		"name": "Stone Pickaxe", "short": "PICK", "type": "tool", "max_stack": 1,
		"damage": 14.0, "tool_kind": "pickaxe", "model": "tool_pickaxe",
		"desc": "Mines rock and crystal. Deals triple damage to stone.",
	},
	"spear": {
		"name": "Hunting Spear", "short": "SPEAR", "type": "tool", "max_stack": 1,
		"damage": 30.0, "tool_kind": "spear", "model": "tool_spear",
		"desc": "Long reach, high damage. The wolf hunter's choice.",
	},
	"crystal_spear": {
		"name": "Crystal Spear", "short": "CSPEAR", "type": "tool", "max_stack": 1,
		"damage": 42.0, "tool_kind": "spear", "model": "tool_spear",
		"desc": "A humming blue shard lashed to a long shaft. The best wolf killer.",
	},
	"hammer": {
		"name": "Builder's Hammer", "short": "HAMMER", "type": "tool", "max_stack": 1,
		"damage": 10.0, "tool_kind": "hammer", "model": "tool_hammer",
		"desc": "Interact with a built piece to upgrade it to stone.",
	},
	"torch": {
		"name": "Torch", "short": "TORCH", "type": "tool", "max_stack": 1,
		"damage": 6.0, "tool_kind": "torch", "model": "torch",
		"desc": "A warm light. Slows warmth loss wherever you carry it.",
	},
}

var counts: Dictionary = {}
var hotbar: Array = ["", "", "", "", "", ""]
var selected: int = 0

func _ready() -> void:
	reset_to_start()

func reset_to_start() -> void:
	counts.clear()
	hotbar = ["", "", "", "", "", ""]
	selected = 0
	counts["berries"] = 3
	counts["bandage"] = 1
	add_item("hatchet", 1, false)
	changed.emit()
	selection_changed.emit(selected)

func get_def(id: String) -> Dictionary:
	var def: Variant = ITEMS.get(id, {})
	if def is Dictionary:
		return def
	return {}

func get_display_name(id: String) -> String:
	var def := get_def(id)
	if def.is_empty():
		return id.capitalize()
	return str(def.get("name", id))

func count(id: String) -> int:
	return int(counts.get(id, 0))

func has_item(id: String, qty: int = 1) -> bool:
	return count(id) >= qty

func add_item(id: String, qty: int = 1, announce: bool = true) -> bool:
	var def := get_def(id)
	if def.is_empty() or qty <= 0:
		return false
	var kind: String = str(def.get("type", "resource"))
	if kind == "tool":
		if count(id) >= 1:
			return false
		counts[id] = 1
		_auto_hotbar(id)
	else:
		counts[id] = count(id) + qty
	if announce:
		changed.emit()
	return true

func remove_item(id: String, qty: int = 1) -> bool:
	var have := count(id)
	if have < qty:
		return false
	var left := have - qty
	if left <= 0:
		counts.erase(id)
		_cleanup_hotbar()
	else:
		counts[id] = left
	changed.emit()
	return true

func has_items(costs: Dictionary) -> bool:
	for key in costs.keys():
		if count(str(key)) < int(costs[key]):
			return false
	return true

func pay(costs: Dictionary) -> bool:
	if not has_items(costs):
		return false
	for key in costs.keys():
		var id := str(key)
		var left := count(id) - int(costs[key])
		if left <= 0:
			counts.erase(id)
		else:
			counts[id] = left
	_cleanup_hotbar()
	changed.emit()
	return true

func refund(costs: Dictionary) -> void:
	for key in costs.keys():
		add_item(str(key), int(costs[key]), false)
	changed.emit()

func _auto_hotbar(id: String) -> void:
	for i in range(hotbar.size()):
		if str(hotbar[i]) == id:
			return
	for i in range(hotbar.size()):
		if str(hotbar[i]).is_empty():
			hotbar[i] = id
			if selected < 0 or selected >= hotbar.size():
				selected = i
			return

func _cleanup_hotbar() -> void:
	for i in range(hotbar.size()):
		var id := str(hotbar[i])
		if not id.is_empty() and count(id) <= 0:
			hotbar[i] = ""

func selected_id() -> String:
	if selected < 0 or selected >= hotbar.size():
		return ""
	return str(hotbar[selected])

func selected_def() -> Dictionary:
	return get_def(selected_id())

func select(index: int) -> void:
	if index < 0 or index >= hotbar.size():
		return
	selected = index
	selection_changed.emit(selected)

func select_next(step: int = 1) -> void:
	selected = wrapi(selected + step, 0, hotbar.size())
	selection_changed.emit(selected)

func get_save_data() -> Dictionary:
	return {
		"counts": counts.duplicate(),
		"hotbar": hotbar.duplicate(),
		"selected": selected,
	}

func apply_save_data(data: Dictionary) -> void:
	counts.clear()
	var saved_counts: Variant = data.get("counts", {})
	if saved_counts is Dictionary:
		var dict: Dictionary = saved_counts
		for key in dict.keys():
			var id := str(key)
			if ITEMS.has(id):
				var amount := int(dict[key])
				if amount > 0:
					counts[id] = amount
	hotbar = ["", "", "", "", "", ""]
	var saved_bar: Variant = data.get("hotbar", [])
	if saved_bar is Array:
		var arr: Array = saved_bar
		for i in range(mini(arr.size(), hotbar.size())):
			var id := str(arr[i])
			if not id.is_empty() and ITEMS.has(id) and count(id) > 0:
				hotbar[i] = id
	selected = clampi(int(data.get("selected", 0)), 0, hotbar.size() - 1)
	changed.emit()
	selection_changed.emit(selected)
