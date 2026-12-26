extends SceneTree
## Draws the icon of the game from the real model: godot --path . --windowed -s source/installer/make_icon.gd, then python source/installer/pack_icon.py
const BIG := 1024
func _initialize() -> void: _go.call_deferred()
func _go() -> void:
	var v := SubViewport.new(); v.size = Vector2i(BIG, BIG); v.own_world_3d = true; v.transparent_bg = true; v.msaa_3d = Viewport.MSAA_8X; v.msaa_2d = Viewport.MSAA_8X; v.render_target_update_mode = SubViewport.UPDATE_ALWAYS; root.add_child(v)
	var env := Environment.new(); env.background_mode = Environment.BG_COLOR; env.background_color = Color(0, 0, 0, 0); env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR; env.ambient_light_color = Color(0.85, 0.9, 1.0); env.ambient_light_energy = 0.75
	var back := SubViewport.new(); back.size = v.size; back.transparent_bg = true; back.msaa_2d = Viewport.MSAA_8X; back.render_target_update_mode = SubViewport.UPDATE_ALWAYS; root.add_child(back); var tile := Panel.new(); tile.size = Vector2(BIG, BIG); var look := StyleBoxFlat.new(); look.bg_color = Color(0.115, 0.12, 0.135); look.set_corner_radius_all(190); look.corner_detail = 24; look.set_border_width_all(44); look.border_color = Color(0.86, 0.17, 0.14); tile.add_theme_stylebox_override("panel", look); back.add_child(tile)
	var rig := SabotRig.new(); v.add_child(rig); rig.load_skin("camo"); rig.set_attachment(false); rig.set_gun(12.0)
	var c := Camera3D.new(); c.fov = 22.0; c.environment = env; v.add_child(c)
	var sun := DirectionalLight3D.new(); sun.rotation_degrees = Vector3(-42, 205, 0); sun.light_energy = 1.9; v.add_child(sun)
	var box := AABB(); var first := true
	for m: MeshInstance3D in rig.find_children("*", "MeshInstance3D", true, false): if m.is_visible_in_tree(): var a: AABB = m.global_transform * m.get_aabb(); box = a if first else box.merge(a); first = false
	c.look_at_from_position(box.get_center() + Vector3(-0.62, 0.42, -1.0).normalized() * box.size.length() * 2.15, box.get_center() + Vector3(0, -0.12, 0)); c.make_current()
	for i in 20: await process_frame
	var full := back.get_texture().get_image(); full.convert(Image.FORMAT_RGBA8); var bot := v.get_texture().get_image(); bot.convert(Image.FORMAT_RGBA8); full.blend_rect(bot, Rect2i(0, 0, BIG, BIG), Vector2i.ZERO); full.fix_alpha_edges(); DirAccess.make_dir_recursive_absolute("res://build/icon")
	for s: int in [256, 128, 64, 48, 32, 24, 16]:
		var m: Image = full.duplicate(); m.resize(s, s, Image.INTERPOLATE_LANCZOS); m.save_png("res://build/icon/%d.png" % s); var f := FileAccess.open("res://build/icon/%d.rgba" % s, FileAccess.WRITE); f.store_buffer(m.get_data()); f.close()
	quit()
