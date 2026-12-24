extends Node2D

const G := preload("res://street.gd")
var shift := false
var finale := false
const PAL := [Color("#8fc8ef"),Color("#e79d89"),Color("#83e4d3"),Color("#b09bd3"),Color("#f5ba88")]

func slab(r: Rect2, h: float, col: Color) -> void:
	var p := r.position
	var q := r.end
	var roof := Rect2(p + Vector2(8,-h),r.size)
	draw_rect(Rect2(p+Vector2(12,9),r.size),Color("#0c112388"))
	draw_colored_polygon(PackedVector2Array([p,roof.position,Vector2(roof.position.x,roof.end.y),Vector2(p.x,q.y)]),Color("#273247"))
	draw_colored_polygon(PackedVector2Array([Vector2(p.x,q.y),Vector2(roof.position.x,roof.end.y),roof.end,q]),Color("#262a40"))
	draw_rect(roof,Color("#263449").lerp(col,0.12))
	draw_rect(roof,Color(col,0.60),false,1.4)
	draw_rect(roof.grow(-5),Color("#142132"),false,1)
	var texture := ThemeDB.fallback_font
	for j in range(int(r.size.x/25)-1):
		var x := p.x+16+j*25
		draw_rect(Rect2(x,q.y-13,12,4),col.lightened(0.13) if j%3 != 1 else Color("#526681"))
	for j in range(int(r.size.x/87)+1):
		var x := p.x+25+j*54
		var y := p.y-h+14+(j%2)*11
		draw_rect(Rect2(x+4,y+4,35,23),Color("#151c2d"))
		draw_rect(Rect2(x,y,35,23),Color("#465875"))
		for k in range(4):
			draw_line(Vector2(x+5,y+5+k*4),Vector2(x+29,y+5+k*4),Color("#28354c"),1)
	if r.position.x > 1000 and r.position.y < 100:
		draw_rect(Rect2(r.get_center()+Vector2(-13,-49),Vector2(26,8)),col)
		draw_rect(Rect2(r.get_center()+Vector2(-4,-58),Vector2(8,26)),col)
		draw_string(texture,Vector2(p.x+65,q.y-25),"KLINIK 06",HORIZONTAL_ALIGNMENT_LEFT,-1,18,col)
	elif r.position.x == 34:
		draw_string(texture,Vector2(p.x+50,q.y-25),"DEPOT 06" if shift else "NACHTMARKT",HORIZONTAL_ALIGNMENT_LEFT,-1,18,col)
	elif r.position.x == 760:
		draw_string(texture,Vector2(p.x+69,q.y-25),"VEKTOR",HORIZONTAL_ALIGNMENT_LEFT,-1,18,col)

func _draw() -> void:
	draw_set_transform(Vector2(0,66))
	draw_rect(Rect2(Vector2.ZERO,G.AREA),Color("#252638") if finale else (Color("#292a39") if shift else Color("#192238")))
	var rng := RandomNumberGenerator.new()
	rng.seed = 6117
	if shift:
		for j in range(8):
			draw_line(Vector2(0,j*67),Vector2(1280,j*67),Color("#f5ba8810"),2)
	var ways := [
		PackedVector2Array([Vector2(0,181), Vector2(314,181),Vector2(549,180),Vector2(740,176),Vector2(1280,176)]),
		PackedVector2Array([Vector2(0,386), Vector2(602,386),Vector2(1280,386)]),
		PackedVector2Array([Vector2(601,0),Vector2(601,540)]),
		PackedVector2Array([Vector2(993,0),Vector2(993,540)]),
		PackedVector2Array([Vector2(304,142),Vector2(304,521)])
	]
	for road in ways:
		draw_polyline(road,Color("#4a5a70"),45,true)
		draw_polyline(road,Color("#151e2f"),41,true)
		draw_polyline(road,Color("#3a4860"),1,true)
	for j in range(1000):
		var p := Vector2(rng.randf_range(0,1280),rng.randf_range(4,536))
		draw_rect(Rect2(p,Vector2(rng.randf_range(1,8),1)),Color("#566987") if j%8==0 else Color("#293247"))
	draw_rect(Rect2(0,329,1280,53),Color("#20283c"))
	for j in range(75):
		draw_rect(Rect2(j*18,346,9,23),Color("#435064"))
	for y in [343,372]:
		draw_line(Vector2(0,y),Vector2(1280,y),Color("#8297a7"),2)
		draw_line(Vector2(0,y+3),Vector2(1280,y+3),Color("#121a2b"),2)
	for x in [589,972]:
		for j in range(8):
			draw_rect(Rect2(x-8+j*4,329,2.4,55),Color("#9ab6c25d"))
	for j in range(G.WALLS.size()):
		slab(G.WALLS[j],18.0 + (j%3)*3.0,PAL[j%PAL.size()])
	var lamplights := [Vector2(120,390),Vector2(295,372),Vector2(588,185),Vector2(998,194),Vector2(670,393),Vector2(678,108),Vector2(1181,380)]
	for j in range(lamplights.size()):
		var p: Vector2 = lamplights[j]
		var col: Color = PAL[(j+1)%PAL.size()]
		for k in range(7,0,-1):
			draw_circle(p,6.0*k,Color(col,0.025),true,-1,true)
		for k in range(19):
			var q := p+Vector2(rng.randf_range(-32,32),rng.randf_range(0,17))
			draw_rect(Rect2(q,Vector2(rng.randf_range(2,7),1)),Color(col,0.29))
		draw_line(p+Vector2(-4,7),p+Vector2(-4,-25),Color("#6b7b91"),2)
		draw_rect(Rect2(p+Vector2(-5,-27),Vector2(10,4)),col)
	draw_rect(Rect2(7,6,1266,527),Color("#465870"),false,1)
