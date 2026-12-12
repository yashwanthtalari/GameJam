extends RefCounted

## Restores the Quaternius Ultimate Animated Character pack's per-part colours,
## which the Blender GLB export flattened to white (baseColorFactor lost).
## Palettes are hue-matched to the source .blend files. The pack's "Skin" slot
## ships near-black as a recolour placeholder, so natural varied tones are used
## here (brief: "natural-looking variation in skin tones").
##
## Usage:  CharacterColors.apply(model_root, "Casual_Male.glb")

const CharacterColorsRef := preload("res://scripts/character_colors.gd")

const PALETTES := {
	"Casual_Male": { # protagonist
		"Skin": Color("#e2a878"), "Face": Color("#fff3e2"), "Hair": Color("#3a2a16"),
		"Shirt": Color("#2b4a7a"), "Pants": Color("#23283a"), "Belt": Color("#3a2415"),
	},
	"Casual_Female": { # Maya
		"Skin": Color("#b8825a"), "Face": Color("#fff3e2"), "Hair": Color("#2e1e10"),
		"Shirt": Color("#2f5d8c"), "Pants": Color("#1d2330"), "Belt": Color("#3a2415"),
	},
	"Casual2_Male": { # Sam
		"Skin": Color("#ecbf9a"), "Face": Color("#fff3e2"), "Hair": Color("#6b4f22"),
		"Shirt": Color("#5a5490"), "Pants": Color("#141a33"), "Belt": Color("#3a2415"),
	},
	"Casual2_Female": { # Priya
		"Skin": Color("#c6946a"), "Face": Color("#fff3e2"), "Hair": Color("#5e1c1c"),
		"Shirt": Color("#4a3f78"), "Pants": Color("#1a2038"), "Belt": Color("#3a2415"),
	},
	"Casual3_Male": { # Alex
		"Skin": Color("#e6c39a"), "Face": Color("#fff3e2"), "Hair": Color("#241f12"),
		"Shirt": Color("#565f3a"), "Pants": Color("#4e5527"), "Belt": Color("#3a2415"),
	},
	"Casual3_Female": { # Barista
		"Skin": Color("#7a4e34"), "Face": Color("#fff3e2"), "Hair": Color("#241f12"),
		"Shirt": Color("#8a4a38"), "Pants": Color("#4e5527"), "Belt": Color("#3a2415"),
	},
	"Casual_Bald": { # Leo (no Hair material slot)
		"Skin": Color("#9c6b46"), "Face": Color("#fff3e2"),
		"Shirt": Color("#5c2a52"), "Pants": Color("#1d2330"), "Belt": Color("#3a2415"),
	},
	"Chef_Female": { # Cafe Owner
		"Skin": Color("#b3814f"), "Face": Color("#fff3e2"), "Hair": Color("#4a3c1c"),
		"Clothes": Color("#e8e8e8"), "DarkClothes": Color("#3f3f45"),
		"Band": Color("#7a1a14"), "Hat": Color("#ece2cf"),
	},
	"Doctor_Female_Young": { # Arthur / Advisor
		"Skin": Color("#cfa076"), "Face": Color("#fff3e2"), "Hair": Color("#4c3322"),
		"Clothes": Color("#2a425e"), "Shirt": Color("#dce6f2"), "Pants": Color("#1d2636"), "Belt": Color("#3a2415"),
	},
	"Doctor_Male_Young": { # Victor / Executive Director
		"Skin": Color("#deb188"), "Face": Color("#fff3e2"), "Hair": Color("#26221e"),
		"Clothes": Color("#1f2838"), "Shirt": Color("#e6edf5"), "Pants": Color("#161b26"), "Belt": Color("#3a2415"),
	},
}

static func apply(model_root: Node, model_file: String, outfit_tint: Color = Color.WHITE) -> void:
	var pal: Dictionary = PALETTES.get(String(model_file.get_basename()), {})
	if pal.is_empty():
		push_warning("No colour palette for character model: " + model_file)
		return
	_apply(model_root, pal, outfit_tint)

## Player customization: apply the built-in palette with per-slot overrides and an
## optional extra shirt/pants tint (downtown outfit). Overrides use hex strings or
## Color values, e.g. {"Shirt": "#e74c3c", "Hair": "#222222"}.
static func apply_custom(model_root: Node, model_file: String, overrides: Dictionary, shirt_tint: Color = Color.WHITE) -> void:
	var pal: Dictionary = (PALETTES.get(String(model_file.get_basename()), {}) as Dictionary).duplicate()
	if pal.is_empty():
		push_warning("No colour palette for character model: " + model_file)
		return
	for slot in overrides.keys():
		var v = overrides[slot]
		pal[slot] = Color(str(v)) if v is String else v
	_apply(model_root, pal, shirt_tint)

static func _apply(node: Node, pal: Dictionary, tint: Color) -> void:
	if node is MeshInstance3D:
		var mi := node as MeshInstance3D
		if mi.mesh:
			for i in mi.mesh.get_surface_count():
				var src: Material = mi.get_active_material(i)
				if src == null or not pal.has(src.resource_name):
					continue
				var mat := src.duplicate() as StandardMaterial3D
				if mat == null:
					continue
				var col: Color = pal[src.resource_name]
				if src.resource_name == "Shirt" or src.resource_name == "Pants":
					col = Color(col.r * tint.r, col.g * tint.g, col.b * tint.b)
				mat.albedo_color = col
				mi.set_surface_override_material(i, mat)
	for c in node.get_children():
		_apply(c, pal, tint)
