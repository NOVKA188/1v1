extends SceneTree
## Collects the licences of everything inside the exported program in one file,
## to hand out along with it:
##   godot --headless -s tools/write_licenses.gd -- build/Licenses.txt


func _initialize() -> void:
	var text := _heading("Godot Engine") + Engine.get_license_text()

	text += _heading("Parts of Godot made by others")
	for component in Engine.get_copyright_info():
		text += "%s\n" % component.name
		for part: Dictionary in component.parts:
			for holder: String in part.copyright:
				text += "    (c) %s\n" % holder
			text += "    License: %s\n" % part.license

	var licenses := Engine.get_license_info()
	for title: String in licenses:
		text += _heading(title) + licenses[title]

	text += _heading("Barlow, the font") + FileAccess.get_file_as_string("res://fonts/OFL.txt")

	var path := "".join(OS.get_cmdline_user_args())
	var file := FileAccess.open(path, FileAccess.WRITE)
	if file == null:
		printerr("Cannot write to '%s'" % path)
		quit(1)
		return
	file.store_string(text.strip_edges() + "\n")
	quit()


func _heading(title: String) -> String:
	return "\n\n==== %s ====\n\n" % title
