extends Node
## Recipe database. Crafting is data-driven so the HUD can build every row.

signal crafted(recipe_id: String)

const CATEGORIES: Array = ["Tools", "Survival", "Build"]

const RECIPES: Dictionary = {
	"hatchet": {
		"name": "Stone Hatchet", "category": "Tools", "action": "craft", "result": "hatchet",
		"costs": {"wood": 3, "stone": 2, "fiber": 2},
		"desc": "Chop trees three times faster.",
	},
	"pickaxe": {
		"name": "Stone Pickaxe", "category": "Tools", "action": "craft", "result": "pickaxe",
		"costs": {"wood": 3, "stone": 3, "flint": 2, "fiber": 1},
		"desc": "Break rock and crystal nodes.",
	},
	"spear": {
		"name": "Hunting Spear", "category": "Tools", "action": "craft", "result": "spear",
		"costs": {"wood": 4, "stone": 2, "flint": 2, "fiber": 2},
		"desc": "High damage. Keep the wolves at arm's length.",
	},
	"crystal_spear": {
		"name": "Crystal Spear", "category": "Tools", "action": "craft", "result": "crystal_spear",
		"costs": {"wood": 4, "crystal": 3, "fiber": 2},
		"desc": "A late-game spear built from crystal shards. Hits harder than flint.",
	},
	"hammer": {
		"name": "Builder's Hammer", "category": "Tools", "action": "craft", "result": "hammer",
		"costs": {"wood": 4, "stone": 3},
		"desc": "Upgrade finished walls and doors with stone.",
	},
	"torch": {
		"name": "Torch", "category": "Tools", "action": "craft", "result": "torch",
		"costs": {"wood": 2, "fiber": 2},
		"desc": "A portable light for the walk home.",
	},
	"bandage": {
		"name": "Bandage", "category": "Survival", "action": "craft", "result": "bandage",
		"costs": {"fiber": 4},
		"desc": "Restores 30 health when used.",
	},
	"build_campfire": {
		"name": "Campfire", "category": "Build", "action": "build", "piece": "campfire",
		"costs": {"wood": 6, "stone": 8},
		"desc": "Warmth, light and a place to cook raw meat.",
	},
	"build_wall": {
		"name": "Wooden Wall", "category": "Build", "action": "build", "piece": "wall",
		"costs": {"wood": 8},
		"desc": "A solid 2 m wall. Upgrade it later with a hammer.",
	},
	"build_door": {
		"name": "Doorway", "category": "Build", "action": "build", "piece": "door",
		"costs": {"wood": 6, "fiber": 2},
		"desc": "A hinged door. Interact to open or close it.",
	},
	"build_floor": {
		"name": "Wooden Floor", "category": "Build", "action": "build", "piece": "floor",
		"costs": {"wood": 4},
		"desc": "A raised 2 m platform. Good for uneven ground.",
	},
}

func get_recipe(id: String) -> Dictionary:
	var recipe: Variant = RECIPES.get(id, {})
	if recipe is Dictionary:
		return recipe
	return {}

func recipes_in(category: String) -> Array:
	var result: Array = []
	for id in RECIPES.keys():
		var recipe := get_recipe(str(id))
		if str(recipe.get("category", "")) == category:
			result.append(str(id))
	return result

func can_craft(id: String) -> bool:
	var recipe := get_recipe(id)
	if recipe.is_empty():
		return false
	if str(recipe.get("action", "craft")) == "build":
		return Inventory.has_items(_costs(recipe))
	var result := str(recipe.get("result", id))
	var def: Dictionary = Inventory.get_def(result)
	if str(def.get("type", "")) == "tool" and Inventory.count(result) >= 1:
		return false
	return Inventory.has_items(_costs(recipe))

func craft(id: String) -> bool:
	var recipe := get_recipe(id)
	if recipe.is_empty() or str(recipe.get("action", "craft")) != "craft":
		return false
	if not can_craft(id):
		return false
	var result := str(recipe.get("result", id))
	var costs := _costs(recipe)
	if not Inventory.pay(costs):
		return false
	if not Inventory.add_item(result, 1):
		Inventory.refund(costs)
		return false
	AudioManager.play("craft", -2.0)
	crafted.emit(id)
	return true

func build_piece_for(id: String) -> String:
	var recipe := get_recipe(id)
	if str(recipe.get("action", "")) != "build":
		return ""
	return str(recipe.get("piece", ""))

func _costs(recipe: Dictionary) -> Dictionary:
	var value: Variant = recipe.get("costs", {})
	if value is Dictionary:
		return value
	return {}

func format_costs(costs: Dictionary) -> String:
	var parts: Array = []
	for key in costs.keys():
		var id := str(key)
		parts.append("%s x%d" % [Inventory.get_display_name(id), int(costs[key])])
	return ", ".join(parts)
