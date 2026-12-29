extends RefCounted
## Procedural 10x10 pixel-art UI icon factory for RPG stat, gold, and weight readouts.
## Keeps menus crisp at 639x270 without requiring extra imported texture files.

const COIN_SHEET_PATH := "res://assets/art/items/coin_16x16.png"

static var _cache: Dictionary = {}


static func get_icon(icon_name: StringName) -> ImageTexture:
	if _cache.has(icon_name):
		return _cache[icon_name] as ImageTexture

	if icon_name == &"gold":
		var sheet := load(COIN_SHEET_PATH) as Texture2D
		if sheet != null:
			var sheet_img: Image = sheet.get_image()
			if sheet_img != null and sheet_img.get_width() >= 16 and sheet_img.get_height() >= 16:
				var frame_img: Image = sheet_img.get_region(Rect2i(0, 0, 16, 16))
				var coin_tex := ImageTexture.create_from_image(frame_img)
				_cache[icon_name] = coin_tex
				return coin_tex

	var pattern: PackedStringArray
	var palette: Dictionary
	match icon_name:
		&"gold":
			pattern = PackedStringArray([
				"..XXXXXX..",
				".XYYYYYYX.",
				"XYYWWYYDYX",
				"XYYWYYDDYX",
				"XYYYYYDDYX",
				"XYYYYYDDYX",
				"XYYDDDYDYX",
				"XYYDDDDYYX",
				".XDDDDDDX.",
				"..XXXXXX..",
			])
			palette = {
				"X": Color(0.28, 0.16, 0.04, 1.0),
				"Y": Color(0.98, 0.80, 0.24, 1.0),
				"W": Color(1.00, 0.96, 0.68, 1.0),
				"D": Color(0.76, 0.50, 0.12, 1.0),
			}
		&"weight":
			pattern = PackedStringArray([
				"...XXXX...",
				"..XSSSSX..",
				"..X.XX.X..",
				".XXXXXXXX.",
				"XMMLLLLMMX",
				"XMMLLMMMMX",
				"XMMMMMMMMX",
				"XDDDDDDDDX",
				"XDDDDDDDDX",
				".XXXXXXXX.",
			])
			palette = {
				"X": Color(0.10, 0.12, 0.18, 1.0),
				"S": Color(0.68, 0.74, 0.86, 1.0),
				"L": Color(0.76, 0.82, 0.94, 1.0),
				"M": Color(0.48, 0.54, 0.68, 1.0),
				"D": Color(0.32, 0.36, 0.48, 1.0),
			}
		&"atk":
			pattern = PackedStringArray([
				".......XX.",
				"......XWWX",
				".....XWWLX",
				"....XWWLX.",
				"...XWWLX..",
				".X.XWLX...",
				"..XXLX....",
				"..XGX.....",
				".XGGXX....",
				"XX..X.....",
			])
			palette = {
				"X": Color(0.12, 0.10, 0.14, 1.0),
				"W": Color(0.95, 0.97, 1.00, 1.0),
				"L": Color(0.64, 0.72, 0.86, 1.0),
				"G": Color(0.96, 0.76, 0.30, 1.0),
			}
		&"def":
			pattern = PackedStringArray([
				".XXXXXXXX.",
				"XBBBBBBBBX",
				"XBWBBBBBBX",
				"XBWBBBDBBX",
				"XBBBBBDBBX",
				".XBBBBDBX.",
				".XBBBDDBX.",
				"..XBDDDX..",
				"...XDDX...",
				"....XX....",
			])
			palette = {
				"X": Color(0.10, 0.13, 0.20, 1.0),
				"B": Color(0.44, 0.70, 0.96, 1.0),
				"W": Color(0.84, 0.94, 1.00, 1.0),
				"D": Color(0.24, 0.44, 0.74, 1.0),
			}
		&"spd":
			pattern = PackedStringArray([
				"....XXX...",
				"...XGGX...",
				"..XGGX....",
				".XGGXXXXX.",
				"XWWWWGGGGX",
				"XGGGGDDDDX",
				".XGGXXXX..",
				"..XGGX....",
				"...XGGX...",
				"....XXX...",
			])
			palette = {
				"X": Color(0.08, 0.16, 0.14, 1.0),
				"G": Color(0.42, 0.90, 0.64, 1.0),
				"W": Color(0.82, 1.00, 0.88, 1.0),
				"D": Color(0.22, 0.62, 0.44, 1.0),
			}
		&"crit":
			pattern = PackedStringArray([
				"....XX....",
				"....XYX...",
				"...XYYX...",
				"...XYYX...",
				"XXXXWWXXXX",
				"XYYWWWWYYX",
				"...XYYX...",
				"...XYYX...",
				"...XYX....",
				"....XX....",
			])
			palette = {
				"X": Color(0.26, 0.14, 0.04, 1.0),
				"Y": Color(1.00, 0.78, 0.24, 1.0),
				"W": Color(1.00, 0.97, 0.75, 1.0),
			}
		_:
			return null

	var h: int = pattern.size()
	var w: int = pattern[0].length()
	var img := Image.create(w, h, false, Image.FORMAT_RGBA8)
	img.fill(Color(0, 0, 0, 0))
	for y in range(h):
		var row: String = pattern[y]
		for x in range(w):
			var ch: String = row[x]
			if palette.has(ch):
				img.set_pixel(x, y, palette[ch])

	var tex := ImageTexture.create_from_image(img)
	_cache[icon_name] = tex
	return tex
