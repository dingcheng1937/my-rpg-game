extends RefCounted
## Small pixel stamps shared by the HUD and the battlefield. Tint and scale
## remain per draw. Only the shape is built once when the view is created.

static func diamond() -> Texture2D:
	var image := Image.create(16,16,false,Image.FORMAT_RGBA8)
	for y in 16:
		var inset := maxi(7-y,y-8)
		image.fill_rect(Rect2i(inset,y,16-inset*2,1),Color.WHITE)
	return ImageTexture.create_from_image(image)


static func mote(gold: Color) -> Texture2D:
	var image := Image.create(12,12,false,Image.FORMAT_RGBA8)
	for y in 12:
		for x in 12:
			if Vector2(x-5.5,y-5.5).length_squared()<=36:
				image.set_pixel(x,y,Color(gold,0.15))
	image.fill_rect(Rect2i(6,6,3,3),Color("fffab6",0.9))
	return ImageTexture.create_from_image(image)
