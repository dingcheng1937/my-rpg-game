extends RefCounted
## Shared pixel canvas for hero costumes, temporary units and spell symbols.

const INK := Color("151326")
const EDGE := Color("2e2341")
const PEARL := Color("fff3ce")
const METAL := Color("a4b8d4")
const LEATHER := Color("935135")
const BRASS := Color("efb951")
const SIZE := 40
var pixels: Image


func dot(x:int,y:int,c:Color) -> void:
	if x>=0 and x<SIZE and y>=0 and y<SIZE: pixels.set_pixel(x,y,c)


func rect(x:int,y:int,w:int,h:int,c:Color) -> void:
	for j in h:
		for i in w: dot(x+i,y+j,c)


func stroke(x:int,y:int,a:int,b:int,w:int,c:Color) -> void:
	var steps := maxi(1,maxi(absi(a-x),absi(b-y)))
	for i in range(steps+1):
		var t := float(i)/steps
		rect(roundi(lerpf(x,a,t))-w/2,roundi(lerpf(y,b,t))-w/2,w,w,c)


func ball(x:int,y:int,w:int,h:int,c:Color) -> void:
	var dark := c.lerp(INK,0.48)
	var light := c.lerp(PEARL,0.37)
	for j in range(-h,h+1):
		for i in range(-w,w+1):
			var d := pow(i/(w+0.35),2.0)+pow(j/(h+0.35),2.0)
			if d>1: continue
			var shade := float(i)/w+1.25*j/h
			var tint := dark if shade>0.52 else (light if shade< -0.84 else c)
			dot(x+i,y+j,INK if d>0.85 and w>2 and h>2 else tint)


func outline() -> void:
	var fill := []
	for y in SIZE:
		for x in SIZE:
			if pixels.get_pixel(x,y).a>0: continue
			for delta in [Vector2i.UP,Vector2i.DOWN,Vector2i.LEFT,Vector2i.RIGHT]:
				var p: Vector2i = Vector2i(x,y)+delta
				if p.x>=0 and p.x<SIZE and p.y>=0 and p.y<SIZE and pixels.get_pixelv(p).a>0:
					fill.append(Vector2i(x,y))
					break
	for p in fill: pixels.set_pixelv(p,INK)
