extends RefCounted
## Small PSD v1 writer for the guard atlas. Layers are full-canvas, bottom to top.
## https://www.adobe.com/devnet-apps/photoshop/fileformatashtml/
const SIZE := Vector2i(64, 96)
const PIXELS := SIZE.x * SIZE.y
const CHANNELS := [0, 1, 2, -1] # RGB and layer transparency


static func write(path: String, layers: Dictionary, merged: Image) -> Error:
	if not _valid(merged) or layers.is_empty() or layers.size() > 32767:
		return ERR_INVALID_PARAMETER
	var info := StreamPeerBuffer.new()
	info.big_endian = true
	# A negative count identifies the composite's fourth channel as transparency.
	info.put_16(-layers.size())
	for key in layers:
		if not key is String or key.is_empty() or key.length() > 255:
			return ERR_INVALID_PARAMETER
		for i in key.length():
			if key.unicode_at(i) < 32 or key.unicode_at(i) > 126:
				return ERR_INVALID_PARAMETER
		if not layers[key] is Image or not _valid(layers[key]):
			return ERR_INVALID_PARAMETER
		_record(info, key.to_ascii_buffer())
	# PSD groups all records first, then all channel data in the same order.
	for key in layers:
		_planes(info, layers[key], true)

	var psd := StreamPeerBuffer.new()
	psd.big_endian = true
	psd.put_data("8BPS".to_ascii_buffer())
	psd.put_u16(1)
	psd.put_u32(0) # Six reserved bytes
	psd.put_u16(0)
	psd.put_u16(CHANNELS.size())
	psd.put_u32(SIZE.y)
	psd.put_u32(SIZE.x)
	psd.put_u16(8) # Bits per channel
	psd.put_u16(3) # RGB
	psd.put_u32(0) # Color mode data
	psd.put_u32(0) # Image resources
	psd.put_u32(4 + info.get_size() + 4)
	psd.put_u32(info.get_size())
	psd.put_data(info.data_array)
	psd.put_u32(0) # Global layer mask
	_planes(psd, merged, false)

	var file := FileAccess.open(path, FileAccess.WRITE)
	if file == null: return FileAccess.get_open_error()
	if not file.store_buffer(psd.data_array): return ERR_FILE_CANT_WRITE
	file.flush()
	var result := file.get_error()
	file.close()
	return result


static func _valid(image: Image) -> bool:
	return image != null and image.get_size() == SIZE and image.get_format() == Image.FORMAT_RGBA8


static func _record(info: StreamPeerBuffer, label: PackedByteArray) -> void:
	info.put_u32(0) # Top
	info.put_u32(0) # Left
	info.put_u32(SIZE.y)
	info.put_u32(SIZE.x)
	info.put_u16(CHANNELS.size())
	for channel in CHANNELS:
		info.put_16(channel)
		info.put_u32(2 + PIXELS) # Compression code plus one byte per pixel
	info.put_data("8BIMnorm".to_ascii_buffer())
	info.put_u8(255) # Opaque layer, per-pixel transparency
	info.put_u8(0) # No clipping
	info.put_u8(0) # Visible, editable
	info.put_u8(0) # Reserved
	# Two empty fields and a Pascal string padded to a four-byte boundary.
	var padding := 3 - label.size() % 4
	info.put_u32(8 + 1 + label.size() + padding)
	info.put_u32(0) # Layer mask
	info.put_u32(0) # Blending ranges
	info.put_u8(label.size())
	info.put_data(label)
	for i in padding: info.put_u8(0)


static func _planes(stream: StreamPeerBuffer, image: Image, layer: bool) -> void:
	var rgba := image.get_data()
	var plane := PackedByteArray()
	plane.resize(PIXELS)
	# Raw compression is declared once per layer channel, once for the composite.
	if not layer: stream.put_u16(0)
	for c in CHANNELS.size():
		if layer: stream.put_u16(0)
		for i in PIXELS:
			plane[i] = rgba[i * 4 + c]
		stream.put_data(plane)
