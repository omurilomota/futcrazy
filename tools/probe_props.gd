extends SceneTree

## Sonda descartável: confere quais propriedades existem nesta versão da engine.
## Uso: godot --headless --path . --script res://tools/probe_props.gd

func _init() -> void:
	var wanted := {
		"PanoramaSkyMaterial": ["panorama", "energy", "energy_multiplier", "filter"],
		"Environment": [
			"background_mode", "sky", "ambient_light_source", "ambient_light_color",
			"ambient_light_energy", "ambient_light_sky_contribution", "tonemap_mode",
			"tonemap_exposure", "tonemap_white", "glow_enabled", "fog_enabled",
			"fog_light_color", "fog_density", "fog_sky_affect", "fog_aerial_perspective",
			"ssao_enabled", "adjustment_enabled", "adjustment_saturation",
			"reflected_light_source", "sky_custom_fov",
		],
		"DirectionalLight3D": [
			"shadow_enabled", "shadow_blur", "shadow_bias", "shadow_normal_bias",
			"directional_shadow_mode", "directional_shadow_max_distance",
			"directional_shadow_split_1", "light_angular_distance", "light_energy",
			"light_color", "light_specular", "sky_mode", "shadow_opacity",
		],
		"MultiMesh": ["use_custom_data", "use_colors", "instance_count"],
	}
	for cls in wanted:
		var obj: Object = ClassDB.instantiate(cls)
		print("== ", cls)
		for prop in wanted[cls]:
			var has := false
			for p in obj.get_property_list():
				if p.name == prop:
					has = true
					break
			print("   ", prop, ": ", "OK" if has else "MISSING")
		if obj is Node:
			obj.free()
	print("== Environment enums")
	var e := Environment.new()
	print("   tonemap filmaic/ac: ", e.tonemap_mode)
	print("   bg sky: ", Environment.BG_SKY, " ambient sky: ", Environment.AMBIENT_SOURCE_SKY, " ambient color: ", Environment.AMBIENT_SOURCE_COLOR)
	e.free()
	quit()
