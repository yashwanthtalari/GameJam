extends RefCounted

## Central registry of functional buildings, floor layouts, unlock rules, NPC assignments, and the single accessible Rooftop.

const BUILDINGS := {
	"apex_tower": {
		"id": "apex_tower",
		"name": "Apex Tower",
		"subtitle": "Multi-Floor Corporate Hub & Skyline Terrace",
		"has_rooftop": true, # ONLY accessible rooftop building in the game
		"exit_pos": Vector3(1.2, 1.0, -3.6),
		"req": {},
		"floors": [
			{
				"id": "floor_1",
				"label": "Floor 1 · Lobby & Reception",
				"room_name": "Main Atrium",
				"req": {},
				"npcs": ["elena"],
				"stations": [],
			},
			{
				"id": "floor_2",
				"label": "Floor 2 · Product & Dev Studio",
				"room_name": "Studio Floor",
				"req": {},
				"npcs": ["marcus", "clara", "devon"],
				"stations": ["design_station", "circuit_bench"],
			},
			{
				"id": "floor_3",
				"label": "Floor 3 · Executive Venture Suite",
				"room_name": "Executive Boardroom",
				"req": {"min_level": 3, "min_rep": 12, "min_money": 350},
				"npcs": ["victor"],
				"stations": ["sliding_terminal"],
			},
			{
				"id": "rooftop",
				"label": "Rooftop · Skyline Terrace",
				"room_name": "Panoramic Roof Deck",
				"req": {},
				"is_rooftop": true,
				"npcs": [],
				"stations": [],
			},
		],
	},
	"stock_exchange": {
		"id": "stock_exchange",
		"name": "Horizon Stock Exchange",
		"subtitle": "Simulated Market Hall & Financial Education Center",
		"has_rooftop": false,
		"exit_pos": Vector3(13.5, 1.0, -3.2),
		"req": {"any_stage3": true},
		"floors": [
			{
				"id": "floor_1",
				"label": "Floor 1 · Trading Floor & Advisory",
				"room_name": "Main Trading Hall",
				"req": {"any_stage3": true},
				"npcs": ["nadia", "arthur"],
				"stations": ["market_terminal", "portfolio_terminal"],
			},
		],
	},
	"boutique_studio": {
		"id": "boutique_studio",
		"name": "Alex's Boutique Studio",
		"subtitle": "Showroom & Retail Design Workspace",
		"has_rooftop": false,
		"exit_pos": Vector3(-12.0, 1.0, -3.2),
		"req": {},
		"floors": [
			{
				"id": "floor_1",
				"label": "Floor 1 · Boutique Showroom",
				"room_name": "Showroom Floor",
				"req": {},
				"npcs": [],
				"stations": ["pattern_practice"],
			},
		],
	},
	"tech_hub_studio": {
		"id": "tech_hub_studio",
		"name": "Tech Hub Studio",
		"subtitle": "Engineering & Prototyping Lab",
		"has_rooftop": false,
		"exit_pos": Vector3(20.2, 1.0, 6.2),
		"req": {},
		"floors": [
			{
				"id": "floor_1",
				"label": "Floor 1 · Engineering Lab",
				"room_name": "Main Lab",
				"req": {},
				"npcs": [],
				"stations": ["circuit_practice", "reaction_practice"],
			},
		],
	},
}

const NPCS := {
	"elena": {
		"name": "Elena", "role": "Lobby Concierge",
		"model": "Casual2_Female.glb", "building": "apex_tower", "floor": "floor_1", "room": "Main Atrium"
	},
	"marcus": {
		"name": "Marcus", "role": "Product Manager",
		"model": "Casual2_Male.glb", "building": "apex_tower", "floor": "floor_2", "room": "Studio Floor"
	},
	"clara": {
		"name": "Clara", "role": "UI/UX Designer",
		"model": "Casual3_Female.glb", "building": "apex_tower", "floor": "floor_2", "room": "Studio Floor"
	},
	"devon": {
		"name": "Devon", "role": "Lead Developer",
		"model": "Casual3_Male.glb", "building": "apex_tower", "floor": "floor_2", "room": "Studio Floor"
	},
	"victor": {
		"name": "Victor", "role": "Managing Director",
		"model": "Doctor_Male_Young.glb", "building": "apex_tower", "floor": "floor_3", "room": "Executive Boardroom"
	},
	"nadia": {
		"name": "Nadia", "role": "Market Specialist",
		"model": "Casual_Female.glb", "building": "stock_exchange", "floor": "floor_1", "room": "Main Trading Hall"
	},
	"arthur": {
		"name": "Arthur", "role": "Financial Advisor",
		"model": "Doctor_Female_Young.glb", "building": "stock_exchange", "floor": "floor_1", "room": "Main Trading Hall"
	},
}

static func get_building(building_id: String) -> Dictionary:
	return BUILDINGS.get(building_id, {})

static func get_floor(building_id: String, floor_id: String) -> Dictionary:
	var b := get_building(building_id)
	for f in b.get("floors", []):
		if str(f.get("id", "")) == floor_id:
			return f
	return {}

static func get_npc(npc_id: String) -> Dictionary:
	return NPCS.get(npc_id, {})
