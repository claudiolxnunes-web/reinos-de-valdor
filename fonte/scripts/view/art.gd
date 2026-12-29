extends RefCounted
## Artes feitas no Blender (pasta arte/ do repositorio). Carrega uma vez e guarda.

static var _cache: Dictionary = { }


static func tex(name: String) -> Texture2D:
	if _cache.has(name):
		return _cache[name]
	var out: Texture2D = null
	var bytes := FileAccess.get_file_as_bytes("res://extra/%s.webp" % name)
	if not bytes.is_empty():
		var img := Image.new()
		if img.load_webp_from_buffer(bytes) == OK:
			img.generate_mipmaps()
			out = ImageTexture.create_from_image(img)
	_cache[name] = out
	return out
