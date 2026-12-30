extends SceneTree
## 64 x 96 editable master, top to bottom: Idle, Walk x 4, Attack.
## Default is read-only. --write rebuilds only owned output files.
const PSD = preload("res://tools/hunt/guard_psd.gd")
const SRC := "res://design/hunt/guard/"
const DST := "res://Sprites/Hunt/Guard/"
const QA := "res://build/guard-art-qa/"
const SLICES := {"Idle":Rect2i(0,0,64,16), "Walk":Rect2i(0,16,64,64), "Attack":Rect2i(0,80,64,16)}
const SIZE := Vector2i(64,96)
var layers := {}
var palette := {}
var parts := {}
var error := ""
var origin := Vector2i.ZERO
var flipped := false


func _initialize() -> void:
	var args := OS.get_cmdline_user_args()
	if not args.is_empty() and not (args.size()==1 and args[0] in ["--write","--recolor","--from-png"]):
		printerr("Use no option to check, --write to render, --from-png to slice edit.png, --recolor to proof.")
		quit(2)
		return
	if not _run(args):
		printerr("Guard export failed: ",error)
		quit(1)
		return
	print("Guard art OK | 4 directions x 6 poses | ", "check" if args.is_empty() else args[0])
	quit()


func _run(args: PackedStringArray) -> bool:
	var proof := args.has("--recolor")
	var manual := args.has("--from-png")
	var out := QA+"recolor/" if proof else DST
	var source := SRC+"edit.png"
	if FileAccess.file_exists(source) and (proof or args.has("--write")):
		return _fail("edit.png present. Use --from-png or archive edit.png before rendering the pixel source.")
	var merged := Image.create_empty(SIZE.x,SIZE.y,false,Image.FORMAT_RGBA8)
	if manual or (args.is_empty() and FileAccess.file_exists(source)):
		if merged.load_png_from_buffer(FileAccess.get_file_as_bytes(source))!=OK or merged.get_size()!=SIZE: return _fail("Expected a transparent 64 x 96 edit.png")
		merged.convert(Image.FORMAT_RGBA8)
	else:
		if not _build(merged,proof): return false
	if not _validate(merged): return false
	if not args.is_empty():
		if DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(out))!=OK: return _fail(out)
		if not manual:
			var folder := out if proof else SRC
			if PSD.write(folder+"guard.generated.psd",layers,merged)!=OK: return _fail("PSD")
			if merged.save_png(folder+"atlas.png")!=OK: return _fail("atlas")
			var enlarged := merged.duplicate() as Image
			enlarged.resize(512,768,Image.INTERPOLATE_NEAREST)
			if enlarged.save_png(folder+"proof.png")!=OK: return _fail("proof")
	for key in SLICES:
		var part := merged.get_region(SLICES[key])
		var path: String = out+key+".png"
		if not args.is_empty() and part.save_png(path)!=OK: return _fail(path)
		var saved := Image.new()
		if saved.load_png_from_buffer(FileAccess.get_file_as_bytes(path))!=OK or saved.get_size()!=part.get_size() or saved.get_data()!=part.get_data(): return _fail("Out of sync: "+path)
		if proof:
			var original := Image.new()
			if original.load_png_from_buffer(FileAccess.get_file_as_bytes(DST+key+".png"))!=OK or original.get_size()!=saved.get_size() or original.get_data()==saved.get_data(): return _fail("Missing base or identical palette")
			for y in saved.get_height():
				for x in saved.get_width():
					if saved.get_pixel(x,y).a!=original.get_pixel(x,y).a: return _fail("Silhouette shifted")
	return true


func _fail(reason: String) -> bool:
	error = reason
	return false


func _build(merged: Image, proof: bool) -> bool:
	for line in FileAccess.get_file_as_string("res://design/hunt/Emberwood.gpl").split("\n"):
		var f := line.strip_edges().split(" ",false)
		if f.size()<4 or not f[0].is_valid_int(): continue
		if f[3] in palette: return _fail("Duplicate key "+f[3])
		palette[f[3]] = Color8(int(f[0]),int(f[1]),int(f[2]))
	if proof:
		palette["c"] = Color("916147")
		palette["d"] = Color("d79a5a")
	var data = JSON.parse_string(FileAccess.get_file_as_string(SRC+"parts.json"))
	if not data is Dictionary: return _fail("Invalid parts.json")
	parts = data
	for layer in ["Boots","Tail","Plate","Arms","Cowl","Helm"]:
		layers[layer] = Image.create_empty(SIZE.x,SIZE.y,false,Image.FORMAT_RGBA8)
	for row in 6:
		for col in 4:
			origin = Vector2i(col,row)*16
			flipped = col==2
			_pose(col,row)
			if not error.is_empty(): return false
	for layer in layers.values():
		merged.blend_rect(layer,Rect2i(Vector2i.ZERO,SIZE),Vector2i.ZERO)
	return true


func _stamp(layer: String, part: String, x: int, y: int, mirror:=false) -> void:
	if not parts.has(part):
		error = "Missing part "+part
		return
	var rows: Array = parts[part]
	for j in rows.size():
		var line: String = rows[j]
		if line.length()!=rows[0].length():
			error = part+" has ragged rows"
			return
		for i in line.length():
			var code := line[i]
			if code==".": continue
			var px := x+(line.length()-1-i if mirror else i)
			if px<0 or px>15 or y+j<0 or y+j>15 or not palette.has(code):
				error = "%s %s @ %d,%d" % [part,code,px,y+j]
				return
			var point := origin+Vector2i(15-px if flipped else px,y+j)
			layers[layer].set_pixelv(point,palette[code])


func _pose(face: int, row: int) -> void:
	# The two contact frames alternate with two passing frames. Drop the
	# shoulders one pixel on contact. Shield, body outline and flash stay live.
	var attack := row==5
	var step: int = [0,1,0,-1,0,0][row]
	var dip := 1 if step!=0 or attack else 0
	var passing := 1 if row==2 else (-1 if row==4 else 0)
	if face<2:
		var back := face==1
		if back: step = -step
		var spread := 1 if attack or step!=0 else 0
		_stamp("Boots","boot",4-spread,12-maxi(0,step))
		_stamp("Boots","foot",8+spread,12+mini(0,step))
		_stamp("Plate","torsoUp" if back else "torsoDown",3,6+dip)
		_stamp("Arms","braced" if attack else "arm",1,8+step+passing)
		_stamp("Arms","fist" if attack else "arm",10 if attack else 11,7 if attack else 8-step-passing,true)
		_stamp("Cowl","neckUp" if back else "neckDown",3,7+dip)
		_stamp("Helm","helmUp" if back else "helmDown",1,dip)
	else:
		var stride := 3 if attack else absi(step)*2
		_stamp("Boots","sideUp",5-stride,12-maxi(0,passing))
		_stamp("Boots","sideBoot",7+stride,12+mini(0,passing))
		_stamp("Tail","tail",1+passing,7+dip)
		_stamp("Plate","torsoRight",4,6+dip)
		_stamp("Cowl","neckRight",3,7+dip)
		_stamp("Arms","fist" if attack else "arm",10 if attack else 6+step*2,8 if attack else 9+passing)
		_stamp("Helm","helmRight",2 if attack else 1,dip)


func _validate(sheet: Image) -> bool:
	for col in 4:
		var frames := []
		for row in 6:
			var cell := sheet.get_region(Rect2i(col*16,row*16,16,16))
			var used := cell.get_used_rect()
			if used.size.x<7 or used.end.y!=16: return _fail("Empty or floating cell %d,%d"%[col,row])
			if cell.get_data() in frames: return _fail("Repeated pose %d,%d"%[col,row])
			frames.append(cell.get_data())
	for y in SIZE.y:
		for x in SIZE.x:
			if sheet.get_pixel(x,y).a not in [0.0,1.0]: return _fail("Soft alpha at %d,%d"%[x,y])
	return true
