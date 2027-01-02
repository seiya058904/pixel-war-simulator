# Shared lathe, plate and curved taper tools for the lacquer figurines.
# The joint, lacquer pigment, occlusion and cloth weights live in UV / UV2.
extends RefCounted

const BLACK = 0
const INK = 1
const CLOTH = 2
const IRON = 3
const SILVER = 4
const PEARL = 5
const BONE = 6
const WHITE = 7
const LEATHER = 8
const COPPER = 9
const GOLD = 10
const SUN = 11
const DEEP = 12
const SHADE = 13
const PAINT = 14
const BRIGHT = 15
const TINT = 16
const ACCENT = 17
const EYE = 18
const CORE = 19
const HIDE = 20
const WOOD = 21
const FUR = 22
const SNOUT = 23
const GLOW = 24
const RUNE = 25
const ROPE = 26
const JADE = 27
const GEM = 28
const INLAY = 29
const IVORY = 30
const HOOD = 31
const PINE = 32
const MOSS = 33
const BAMBOO = 34
const LIME = 35
const FROST = 36
const ICICLE = 37
const SNOW = 38
const LILAC = 39
const CORAL = 40
const ROSE = 41
const COAL = 42
const FIRE = 43
const HONEY = 44
const BARK = 45
const CERISE = 46
const TEAL = 47

const PIGMENTS = [
	"090f1d", "172034", "28344a", "4a5463", "92a7bc", "c2d4d8", "e6cb91", "fff8e1",
	"573339", "b26b32", "f0b747", "ffe599",
	"4e1724", "94231f", "e73821", "fa5326", "ff9a48", "ffc352", "ff9223", "ffe461",
	"393043", "87483b", "9a6351", "c27e6b", "f65424", "ffd650", "d48f43", "24817e",
	"35ead5", "ebe7c8", "f9edce", "413349",
	"184e41", "509038", "91c24e", "e0ff8a", "459fc5", "80daf4", "dcfeff", "9782c0",
	"ed7968", "ffc9a1", "2c1920", "f95618", "ffa71f", "6d3e2a", "ab323a", "1e646a",
]
const BLUE = [
	"061d37", "073f64", "007fa1", "0eb3c4", "64e2df", "cff8ed", "0ed6eb", "a1fffb",
]

const BODY = 0
const HEAD = 1
const SWORD = 2
const SHIELD = 3
const LEFT_BOOT = 4
const RIGHT_BOOT = 5
const LEFT_LAME = 6
const RIGHT_LAME = 7
const RIBBON = 8
const CLOAK = 9
const MOUNT = 10
const TROT_A = 11
const TROT_B = 12
const TROT_C = 13
const TROT_D = 14
const BROW = 15
const WING_L = 16
const WING_R = 17
const RING = 18
const EYES = 19
const DRAW = 20
const SHAFT = 21
const CHIME = 22
const FEELER = 23
const SAIL_L = 24
const SAIL_R = 25
const FUSE = 26
const BARREL = 29
const BEAR_L = 30
const BEAR_R = 31
const KNOT = 32

static func palette() -> ImageTexture:
	var img := Image.create(48, 2, false, Image.FORMAT_RGBA8)
	for i in PIGMENTS.size():
		img.set_pixel(i, 0, Color(PIGMENTS[i]))
		img.set_pixel(i, 1, Color(PIGMENTS[i]))
	for i in BLUE.size():
		img.set_pixel(12 + i, 1, Color(BLUE[i]))
	img.set_pixel(24, 1, Color("14cdee"))
	img.set_pixel(25, 1, Color("93fffa"))
	img.set_pixel(28, 1, Color("ff8058"))
	return ImageTexture.create_from_image(img)

var points := PackedVector3Array()
var normals := PackedVector3Array()
var codes := PackedVector2Array()
var weights := PackedVector2Array()
var indices := PackedInt32Array()
var _vlen := 0
var _vcap := 0
var _ilen := 0
var _icap := 0
var joint := BODY
var offset := Vector3.ZERO
var frame := Transform3D.IDENTITY
var shade := 1.0
var bend := 1.0
var near_detail := true

func _ensure_v(add_v: int) -> void:
	if _vlen + add_v > _vcap:
		_vcap = maxi(1024, maxi(_vlen + add_v, _vcap * 2))
		points.resize(_vcap)
		normals.resize(_vcap)
		codes.resize(_vcap)
		weights.resize(_vcap)

func _ensure_i(add_i: int) -> void:
	if _ilen + add_i > _icap:
		_icap = maxi(2048, maxi(_ilen + add_i, _icap * 2))
		indices.resize(_icap)

func finish() -> ArrayMesh:
	if _vlen != points.size():
		points.resize(_vlen)
		normals.resize(_vlen)
		codes.resize(_vlen)
		weights.resize(_vlen)
	if _ilen != indices.size():
		indices.resize(_ilen)
	var output := []
	output.resize(Mesh.ARRAY_MAX)
	output[Mesh.ARRAY_VERTEX] = points
	output[Mesh.ARRAY_NORMAL] = normals
	output[Mesh.ARRAY_TEX_UV] = codes
	output[Mesh.ARRAY_TEX_UV2] = weights
	output[Mesh.ARRAY_INDEX] = indices
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, output)
	return mesh

func _vertex(position: Vector3, normal: Vector3, code: Vector2) -> void:
	var idx := _vlen
	if idx >= _vcap:
		_ensure_v(1)
	var p := offset + frame * position
	points[idx] = p
	normals[idx] = frame.basis * normal
	codes[idx] = code
	var weight := bend
	if bend < 0.0:
		# Sleeves stretch between a fixed shoulder, a leading elbow and a
		# rigid glove. Geometry after the elbow follows the weapon exactly.
		weight = smoothstep(.015, .227, -p.z)
	elif joint == RIBBON or joint == CLOAK:
		weight *= smoothstep(.17, .715, p.z)
	weights[idx] = Vector2(shade, weight)
	_vlen = idx + 1

func tri(a: Vector3, b: Vector3, c: Vector3, color: int, outside := Vector3.ZERO) -> void:
	var n := (c - a).cross(b - a).normalized()
	if n == Vector3.ZERO:
		return
	var first := _vlen
	if first + 3 > _vcap: _ensure_v(3)
	var fi := _ilen
	if fi + 3 > _icap: _ensure_i(3)
	var flip := n.dot(outside) < 0.0
	if flip:
		n = -n
	var tag := Vector2(joint, color)
	_vertex(a, n, tag)
	_vertex(b, n, tag)
	_vertex(c, n, tag)
	indices[fi] = first
	indices[fi + 1] = first + (2 if flip else 1)
	indices[fi + 2] = first + (1 if flip else 2)
	_ilen = fi + 3

func quad(a: Vector3, b: Vector3, c: Vector3, d: Vector3, color: int, outside := Vector3.ZERO) -> void:
	var n := (c - a).cross(b - d).normalized()
	if n == Vector3.ZERO:
		return
	var first := _vlen
	if first + 4 > _vcap: _ensure_v(4)
	var fi := _ilen
	if fi + 6 > _icap: _ensure_i(6)
	var flip := n.dot(outside) < 0.0
	if flip:
		n = -n
	var tag := Vector2(joint, color)
	_vertex(a, n, tag)
	_vertex(b, n, tag)
	_vertex(c, n, tag)
	_vertex(d, n, tag)
	var i1 := first + (3 if flip else 1)
	var i3 := first + (1 if flip else 3)
	indices[fi] = first
	indices[fi + 1] = i1
	indices[fi + 2] = first + 2
	indices[fi + 3] = first + 2
	indices[fi + 4] = i3
	indices[fi + 5] = first
	_ilen = fi + 6

# A solid planar cap owns one normal and one pigment. Preserve the centre
# sample on near meshes for cloth deformation. Distant and shadow meshes
# can triangulate the same convex outline directly from a perimeter point.
func _cap(ring_points: PackedVector3Array, mid: Vector3, dye: int, top: bool) -> void:
	var count:=ring_points.size()
	var first:=_vlen
	if count<3:return
	var normal:=(ring_points[0]-mid).cross(ring_points[1]-mid).normalized()
	if normal==Vector3.ZERO:return
	if top:normal=-normal
	if first + count + 1 > _vcap: _ensure_v(count + 1)
	var tag:=Vector2(joint,dye)
	for p in ring_points:
		_vertex(p,normal,tag)
	if near_detail:
		_vertex(mid,normal,tag)
	var anchor:=first+count if near_detail else first
	var start_i := 0 if near_detail else 1
	var stop_i := count if near_detail else count - 1
	var tri_n := stop_i - start_i
	if tri_n <= 0: return
	var fi := _ilen
	if fi + tri_n * 3 > _icap: _ensure_i(tri_n * 3)
	for i in range(start_i, stop_i):
		var a:=first+i
		var b:=first+(i+1)%count
		indices[fi] = anchor
		indices[fi + 1] = a if top else b
		indices[fi + 2] = b if top else a
		fi += 3
	_ilen = fi

# Each cross section is [height, radius_x, radius_z, optional front/back shift].
func lathe(p: Vector3, rows: Array, dyes: Array, count := 10, caps := true, phase := 0.5) -> void:
	if not near_detail:
		count = mini(count,6)
	var last := PackedVector3Array()
	for j in rows.size():
		var row: Array = rows[j]
		var band := PackedVector3Array()
		var mid := p + Vector3(0, row[0], row[3] if row.size() > 3 else 0.0)
		for i in count:
			var angle := TAU * (i + phase) / count
			band.append(mid + Vector3(sin(angle) * row[1], 0, -cos(angle) * row[2]))
		for i in count:
			var nxt := (i + 1) % count
			if j > 0:
				quad(last[i], last[nxt], band[nxt], band[i], dyes[(j - 1) % dyes.size()])
		if caps and j==0:_cap(band,mid,dyes[0],false)
		if caps and j==rows.size()-1:_cap(band,mid,dyes[-1],true)
		last = band

func squash(p: Vector3, r: Vector3, dye: int, n := 8) -> void:
	if not near_detail:
		lathe(p,[[-r.y,.61*r.x,.61*r.z],[.02*r.y,r.x,r.z],[r.y,.59*r.x,.59*r.z]],[dye],5)
		return
	lathe(p, [
		[-r.y, .54*r.x, .54*r.z],
		[-.18*r.y, r.x, r.z],
		[.55*r.y, .89*r.x, .89*r.z],
		[r.y, .49*r.x, .49*r.z],
	], [dye], n)

# Sweep an arbitrary, changing radius. Transport a local frame along the curve.
func sweep(path: Array, radii: Array, dyes: Array, facets := 6, flat := 1.0, up := Vector3.BACK, caps := true) -> void:
	if not near_detail:
		facets = mini(facets,4 if float(radii.max()) < .146 else 7)
	var prev := PackedVector3Array()
	var x_axis := Vector3.ZERO
	for j in path.size():
		var dir: Vector3 = (path[mini(j + 1, path.size() - 1)] - path[maxi(j - 1, 0)]).normalized()
		if j == 0:
			x_axis = up.cross(dir)
			if x_axis.length_squared() < .0001:
				x_axis = Vector3.UP.cross(dir)
				if x_axis.length_squared() < .0001:
					x_axis = Vector3.RIGHT
		var z_axis := x_axis.cross(dir).normalized()
		x_axis = dir.cross(z_axis).normalized()
		var band := PackedVector3Array()
		var radius: float = radii[j % radii.size()]
		for i in facets:
			var angle := TAU * (i + .5) / facets
			band.append(path[j] + (x_axis * sin(angle) - z_axis * cos(angle) * flat) * radius)
		for i in facets:
			var nxt := (i + 1) % facets
			if j > 0:
				quad(prev[i], prev[nxt], band[nxt], band[i], dyes[(j - 1) % dyes.size()])
		if caps and j==0:_cap(band,path[j],dyes[0],false)
		if caps and j==path.size()-1:_cap(band,path[j],dyes[-1],true)
		prev = band

func rod(a: Vector3, b: Vector3, r: float, color: int, facets := 7, r2 := -1.0) -> void:
	sweep([a, b], [r, r2 if r2 > 0.0 else r], [color], facets)

# Raised ridged plates. Front view along +Z. The fan origin can be displaced
# from the geometric centre for blades, embossed ornament and cut stones.
func plate(p: Vector3, xy: Array, face: int, rim: int, depth := .016, crown := .024, hub := Vector2.ZERO) -> void:
	var front := p + Vector3(hub.x, hub.y, -crown)
	var back := p + Vector3.BACK * depth
	for i in xy.size():
		var j := (i + 1) % xy.size()
		var a := p + Vector3(xy[i][0], xy[i][1], 0)
		var b := p + Vector3(xy[j][0], xy[j][1], 0)
		tri(front, a, b, face, Vector3.FORWARD)
		if depth > 0.0:
			var c := b + Vector3.BACK * depth
			var d := a + Vector3.BACK * depth
			quad(a, b, c, d, rim, (a + b) * .5 - p)
			tri(back, d, c, rim, Vector3.BACK)

func gem(p: Vector3, w: float, h: float, color: int, height := .022) -> void:
	plate(p, [[0, h], [w, 0], [0, -h], [-w, 0]], color, INK, 0.0, height)

func ring(p: Vector3, r: float, radius: float, color: int, count := 12) -> void:
	var path := []
	for i in count + 1:
		path.append(p + Vector3(sin(TAU * i / count), cos(TAU * i / count), 0) * r)
	sweep(path, [radius], [color], 5, 1.0, Vector3.BACK, false)

# A stack of chamfered courses. The landing at each change of width
# catches the directional light even on a steeply pitched camera.
func course(center: Vector3, size: Vector3, paint: int, bevel := .0, cap := -1, trim := -1) -> void:
	var x := size.x * .5
	var z := size.z * .5
	var h := Vector3.UP * size.y
	var foot := center - h*.5
	var cut := minf(bevel,minf(x,z)*.84)
	if not near_detail and cut<.059:
		cut = .0
	var plan: Array[Vector3] = [
		Vector3(-x+cut,0,-z),Vector3(x-cut,0,-z),Vector3(x,0,-z+cut),Vector3(x,0,z-cut),
		Vector3(x-cut,0,z),Vector3(-x+cut,0,z),Vector3(-x,0,z-cut),Vector3(-x,0,-z+cut)
	]
	if cut <= .0:
		plan = [plan[0],plan[2],plan[4],plan[6]]
	for i in plan.size():
		var a := foot + plan[i-1]
		var b := foot + plan[i]
		var rim := trim if trim >= 0 and i%2==0 and cut > 0. else paint
		quad(a,b,b+h,a+h,rim,(a+b)*.5-foot)
	if cut > .0:
		var band:=PackedVector3Array()
		for p in plan:band.append(foot+p)
		_cap(band,foot,paint,false)
		for i in band.size():band[i]+=h
		_cap(band,foot+h,paint if cap<0 else cap,true)
	else:
		quad(foot+plan[0],foot+plan[1],foot+plan[2],foot+plan[3],paint,Vector3.DOWN)
		quad(foot+plan[0]+h,foot+plan[1]+h,foot+plan[2]+h,foot+plan[3]+h,paint if cap<0 else cap,Vector3.UP)

# Hand-authored pixel inlays with real thickness. Only boundary walls
# become faces. Adjacent same-pigment pixels share a horizontal strip.
func stamp(p: Vector3, side: float, depth: float, design: Array, ink: Array, mirror := false, edge := -1) -> void:
	var rows := design.size()
	var cols: int = design[0].length()
	if not near_detail and maxf(rows,cols)*side<.168 and depth<.046:
		return
	var u := Vector3.RIGHT * (-side if mirror else side)
	var v := Vector3.DOWN * side
	var w := Vector3.BACK * depth
	var origin := p-(u*cols+v*rows+w)*.5
	var row: String
	var displacement := 1. if mirror else -1.
	for j in rows:
		row = design[j]
		assert(row.length()==cols)
		var x := 0
		while x < cols:
			if row[x]==".":
				x+=1
				continue
			var a := origin+v*j+u*x
			var token := row[x]
			var color: int = ink["123456789abcdef".find(token)]
			var rim: int = color if edge<0 else edge
			var end := x+1
			while end<cols and row[end]==token:
				end+=1
			var b := origin+v*j+u*end
			quad(a,b,b+v,a+v,color,Vector3.FORWARD)
			quad(a+w,a+v+w,b+v+w,b+w,rim,Vector3.BACK)
			if x==0 or row[x-1]==".":
				quad(a,a+w,a+v+w,a+v,rim,Vector3.RIGHT*displacement)
			if end==cols or row[end]==".":
				quad(b,b+w,b+v+w,b+v,rim,Vector3.LEFT*displacement)
			# Merge both ledges as well, including runs next to holes.
			var upper := -1
			var lower := -1
			for k in range(x,end+1):
				if k!=end and (j==0 or design[j-1][k]=="."):
					if upper<0:upper=k
				elif upper>=0:
					var start := origin+v*j+u*upper
					var stop := origin+v*j+u*k
					quad(start,stop,stop+w,start+w,rim,Vector3.UP)
					upper=-1
				if k!=end and (j==rows-1 or design[j+1][k]=="."):
					if lower<0:lower=k
				elif lower>=0:
					var start := origin+v*(j+1)+u*lower
					var stop := origin+v*(j+1)+u*k
					quad(start,stop,stop+w,start+w,rim,Vector3.DOWN)
					lower=-1
			x=end

# Two narrow, tapered strips. Every row starts along a physical blade, then
# dance.gdshader evaluates that weapon's pose a few moments in the past.
# The strips share the opaque batch with the figure and never write alpha.
func edge_arc(tip: Vector3, base: Vector3, width := .13) -> void:
	if not near_detail:
		return
	var arc_joint := 28 if joint == SHIELD else 27
	var axis := (base-tip).normalized()
	var segments := 8
	for stripe in 2:
		var first := _vlen
		var tag := Vector2(arc_joint,IVORY if stripe == 0 else RUNE)
		_ensure_v((segments + 1) * 2)
		_ensure_i(segments * 12)
		for j in segments+1:
			var lag := float(j)/segments
			var span := width * (1.-lag*lag)
			var a := tip+axis*(.01 if stripe==0 else width*.59)
			var b := a+axis*span*(.32 if stripe==0 else .163)
			_vertex(a,Vector3.UP,tag)
			weights[_vlen - 1]=Vector2(lag,1.)
			_vertex(b,Vector3.UP,tag)
			weights[_vlen - 1]=Vector2(lag,1.)
			if j<segments:
				var q := first+j*2
				var fi := _ilen
				indices[fi] = q; indices[fi + 1] = q + 1; indices[fi + 2] = q + 2
				indices[fi + 3] = q + 1; indices[fi + 4] = q + 3; indices[fi + 5] = q + 2
				indices[fi + 6] = q + 2; indices[fi + 7] = q + 1; indices[fi + 8] = q
				indices[fi + 9] = q + 2; indices[fi + 10] = q + 3; indices[fi + 11] = q + 1
				_ilen = fi + 12



