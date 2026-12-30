extends RefCounted
## Hunt's ranger. The four facings use a shared palette and the same shoulder
## pivot. The arms, nock and bow follow the exact shot direction between them.
const Book = preload("res://scenes/hunt/skill_book.gd")
const INK := Color("122333")
const GOLD := Color("ffd16b")
const SCARF := Color("ed4242")
const PALETTE := {
	"#":INK, "a":Color("314863"), "b":Color("286779"), "c":Color("4db79c"),
	"r":Color("8e2939"), "R":Color("d53a36"), "s":Color("ff7140"), "y":GOLD,
	"t":Color("a95a42"), "u":Color("f69761"), "v":Color("ffd195"),
	"w":Color("fff4cf"), "f":SCARF, "e":Color("45e1de"),
}
const FRONT := [
	"....#....#..##....",
	"...#s#..#s##sy#...",
	"...#Rs##ssRss#.#..",
	"..##RssRssRsR##s#.",
	".#sRRRsRRRRRRss#..",
	".#rrrRRrRRrRRRr#..",
	".#rrraa##y##arr#..",
	".##awwwyyeeywwa##.",
	".#r#uutvvyyvvu#r#.",
	".#t#v##vvvv##v#t#.",
	".#t#u##uvvu##u#t#.",
	"..#ruuuvvvvvuu##..",
	"...##tuuuuuutt#...",
	"..#RfffsffffffR#..",
	"...#rrRRffffRr#...",
	"....#bccyyccb#....",
	"....#bbaayabb#....",
	"....##aaaaaa##....",
]
const RIGHT := [
	"......#....##.....",
	".##..#s#..#ys#.#..",
	"..#s##Rs##ss###s#.",
	".##sssRRssRsRss#..",
	".#RRRssRRRRRRsr#..",
	"..#rrRRRRrrRRrr#..",
	".#srrrraa###ya##..",
	"..#rrrawwwwyeyw#..",
	".#rrr#rRruuuyvv#..",
	".#rrr#tr#uvv##v#..",
	"..#rr#tu#uuv##u#..",
	".#rRrr#t#uuuvvv#..",
	"..##rRrrtuuuuu#...",
	"..#RffsffffffR#...",
	"...#rRRRffRRr#....",
	"....#abcccyb#.....",
	"....#abbbyab#.....",
	"....##aaaaa##.....",
]
const BACK := [
	"......#..#..#.....",
	"...#.#s##s##s#....",
	"..#s##RsRssRs#....",
	"...#ssRsRRRsRR##..",
	".##RRssRRRRRRRs#..",
	".#RrRRRRRrRRRrr#..",
	".#rrRRrRRRrrRrr#..",
	".#aawwwwwwwwwaa#..",
	".#rraaabyybaaar#..",
	".#rrrr#ayya#rrr#..",
	".#rRrrr#rr#rrRr#..",
	"..#rRrrrrrrrRr#...",
	"...##rrrrrrrr##...",
	"..#RfffffffffR#...",
	"...#rrRfffRRr#....",
	"....#bbcccybb#....",
	"....#abbayabb#....",
	"....##aaaaaa##....",
]
const FOLLOW_THROUGH := 0.20
var _sheet: Texture2D
var _flash: Texture2D
var _released := -1.0
var _shot_dir := Vector2.RIGHT


func _init() -> void:
	var atlas := Image.create_empty(72,18,false,Image.FORMAT_RGBA8)
	var mask := Image.create_empty(72,18,false,Image.FORMAT_RGBA8)
	for face in 4:
		var rows: Array = [FRONT,BACK,RIGHT,RIGHT][face]
		for y in 18:
			for x in 18:
				var key: String = rows[y][17-x if face == 2 else x]
				if key == ".": continue
				atlas.set_pixel(face*18+x,y,PALETTE[key])
				mask.set_pixel(face*18+x,y,Color.WHITE)
	_sheet = ImageTexture.create_from_image(atlas)
	_flash = ImageTexture.create_from_image(mask)


func reset() -> void:
	_released = -1.0


func release(clock: float, direction: Vector2) -> void:
	_released = clock
	_shot_dir = direction.normalized()


func follow_through(clock: float) -> float:
	return clampf(1.0-(clock-_released)/FOLLOW_THROUGH,0.0,1.0)


static func draw_strength(b) -> float:
	var u: Dictionary = b.hero
	if u.stun > 0: return -1.0
	if u.cast == "": return u.windup
	var id: int = b.skill_id(b.SPELL_KEYS.find(u.cast))
	if id not in [Book.ARROW,Book.STAR]: return -1.0
	return 1.0-u.cast_left/u.cast_time


func paint(view, feet: Vector2, jump: float) -> void:
	var b = view.b
	var u: Dictionary = b.hero
	var draw := draw_strength(b)
	var recoil := follow_through(b.clock) if draw < 0 and u.cast == "" and u.stun <= 0 else 0.0
	var face: Vector2 = _shot_dir if recoil > 0 else u.dir
	if u.cast_id > 0 and draw >= 0: face = u.pos.direction_to(u.aim)
	if face.is_zero_approx() or b.phase == "ready": face = Vector2.DOWN
	var column := 1 if face.y < 0 else 0
	if absf(face.x) > 0.55: column = 2 if face.x < 0 else 3
	var side := -1.0 if face.x < -0.2 else 1.0
	var walking: bool = u.moving and jump <= 0
	var stride := sin(view._time*17.0) if walking else 0.0
	var bob := absf(stride)*3.0 if walking else sin(view._time*3.8)*1.2
	var p := (feet + Vector2.UP*(jump+bob) - face*(2.0*maxf(draw,0.0)+3.0*recoil)).round()
	var neck := p + Vector2.UP*20.0
	var pivot := neck + Vector2.DOWN*2.0
	var pulling := draw >= 0 or recoil > 0
	var aim := face if pulling else Vector2(side,0.32).normalized()
	# A northward shot is foreshortened. Raise the bow beside the shoulder
	# instead of letting the entire weapon disappear behind the head.
	if pulling: pivot.x += side*23.0*maxf(0,-aim.y)
	var grip := pivot + aim*(22.0+4.0*maxf(draw,recoil)) if pulling else pivot+Vector2(side*24,0)
	var nock := grip - aim*(8.0+21.0*maxf(draw,0.0))

	# Two moving tails keep the silhouette visible even when facing vertically.
	for i in 2:
		var end := neck + Vector2(-side*(39+10*i),1+12*i+sin(view._time*6.0+i)*4)
		var fold := (neck+end)*0.5+Vector2.UP*(9-5*i)
		var points := PackedVector2Array([neck,fold.round(),end.round()])
		view.draw_polyline(points,INK,10)
		view.draw_polyline(points,SCARF if i == 1 else Color("a52636"),6)
		view.draw_line(end,end.move_toward(fold,5),GOLD,5)
	for sign_x in [-1,1]:
		var toe := feet + Vector2(sign_x*8,-5-jump-5*maxf(0.0,sign_x*stride))
		toe += face*stride*sign_x*5.0
		view.draw_rect(Rect2(toe.round()-Vector2(7,6),Vector2(14,11)),INK)
		view.draw_rect(Rect2(toe.round()-Vector2(4,4),Vector2(8,6)),Color("885345"))
		view.draw_rect(Rect2(toe.round()-Vector2(4,4),Vector2(8,2)),GOLD)
	var behind := (aim.y < -0.6 and pulling) or (not pulling and column == 1)
	if behind: _weapon(view,pivot,grip,nock,aim,draw,recoil)
	var body := Rect2(p-Vector2(27,60),Vector2(54,54))
	var src := Rect2(column*18,0,18,18)
	view.draw_texture_rect_region(_sheet,body,src,Color("aaa7d7") if u.stun>0 else Color.WHITE)
	if u.flash > 0: view.draw_texture_rect_region(_flash,body,src,Color(Color.WHITE,u.flash*5.0))
	if not behind: _weapon(view,pivot,grip,nock,aim,draw,recoil)


func _weapon(view, pivot: Vector2, grip: Vector2, nock: Vector2, aim: Vector2, draw: float, recoil: float) -> void:
	# Use one moving grip for both the forearm and bent limbs. The drawing
	# hand follows the string until the simulation actually releases the shot.
	var normal := aim.orthogonal()
	var bend := maxf(draw,0.0)
	var hand := nock if draw >= 0 else pivot-normal*3.0-aim*(12.0*recoil)
	if draw < 0 and recoil <= 0: hand = pivot+Vector2(-signf(aim.x)*13,2)
	var limb := PackedVector2Array()
	for i in range(-4,5):
		var u := i/4.0
		var offset := normal*u*(22.0-3.0*bend)-aim*u*u*(9.0+2.0*bend)
		if absi(i)==4: offset += aim*3.0
		limb.append((grip+offset).round())
	view.draw_polyline(PackedVector2Array([limb[0],nock,limb[-1]]),Color("fff1cb"),1.5)
	view.draw_line(pivot,grip,INK,11.0)
	view.draw_line(pivot,grip,Color("328984"),6.0)
	view.draw_polyline(limb,INK,8)
	view.draw_polyline(limb,Color("a7522f"),5)
	view.draw_polyline(limb,GOLD,2)
	for tip in [limb[0],limb[-1]]: view._gem(tip,3,GOLD)
	for pos in [grip,hand]:
		view.draw_rect(Rect2(pos.round()-Vector2(5,5),Vector2(10,10)),INK)
		view.draw_rect(Rect2(pos.round()-Vector2(3,3),Vector2(6,6)),Color("ffc685"))
	if draw < 0: return
	var point := nock+aim*39.0
	view.draw_line(nock,point,INK,4)
	view.draw_line(nock,point,Color.WHITE,2)
	view.draw_colored_polygon(PackedVector2Array([point+aim*6,point-aim*4+normal*4,point-aim*4-normal*4]),Color("a3ffff"))
