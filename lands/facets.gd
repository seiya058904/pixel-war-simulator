## Batched flat-shaded facets. Every face has a single normal, palette swatch
## and optional pair of motion/material attributes. No per-prop nodes.
extends RefCounted

var vertices := PackedVector3Array()
var normals := PackedVector3Array()
var colors := PackedColorArray()
var attrs := PackedVector2Array()
var faces := PackedInt32Array()
var tag := Vector2.ZERO
var _vlen := 0
var _vcap := 0
var _ilen := 0
var _icap := 0

func _ensure(add_v:int, add_i:int) -> void:
	if _vlen + add_v > _vcap:
		_vcap = maxi(2048, maxi(_vlen + add_v, _vcap * 2))
		vertices.resize(_vcap)
		normals.resize(_vcap)
		colors.resize(_vcap)
		attrs.resize(_vcap)
	if _ilen + add_i > _icap:
		_icap = maxi(3072, maxi(_ilen + add_i, _icap * 2))
		faces.resize(_icap)

func tri(a:Vector3,b:Vector3,c:Vector3,tint:Color,n:=Vector3.ZERO) -> void:
	var i := _vlen
	var fi := _ilen
	if i + 3 > _vcap or fi + 3 > _icap:
		_ensure(3, 3)
	if n == Vector3.ZERO:
		n=(c-a).cross(b-a).normalized()
	vertices[i] = a; vertices[i + 1] = b; vertices[i + 2] = c
	normals[i] = n; normals[i + 1] = n; normals[i + 2] = n
	colors[i] = tint; colors[i + 1] = tint; colors[i + 2] = tint
	attrs[i] = tag; attrs[i + 1] = tag; attrs[i + 2] = tag
	faces[fi] = i; faces[fi + 1] = i + 1; faces[fi + 2] = i + 2
	_vlen = i + 3
	_ilen = fi + 3

func quad(a:Vector3,b:Vector3,c:Vector3,d:Vector3,tint:Color,n:=Vector3.ZERO) -> void:
	var i := _vlen
	var fi := _ilen
	if i + 4 > _vcap or fi + 6 > _icap:
		_ensure(4, 6)
	if n == Vector3.ZERO:
		n=(d-b).cross(c-a).normalized()
	vertices[i] = a; vertices[i + 1] = b; vertices[i + 2] = c; vertices[i + 3] = d
	normals[i] = n; normals[i + 1] = n; normals[i + 2] = n; normals[i + 3] = n
	colors[i] = tint; colors[i + 1] = tint; colors[i + 2] = tint; colors[i + 3] = tint
	attrs[i] = tag; attrs[i + 1] = tag; attrs[i + 2] = tag; attrs[i + 3] = tag
	faces[fi] = i; faces[fi + 1] = i + 1; faces[fi + 2] = i + 2; faces[fi + 3] = i + 3
	faces[fi + 4] = i; faces[fi + 5] = i + 2
	_vlen = i + 4
	_ilen = fi + 6

## Polygon cut prisms tapered along a line. A radius in XZ scales both end rings.
func shaft(a:Vector3,b:Vector3,r:float,t:float,color:Color,sides:=7, caps:=true,aspect:=1.0,angle:=0.0) -> void:
	var norm := (b-a).normalized()
	var ref := Vector3.FORWARD if absf(norm.z)<.94 else Vector3.UP
	var u := ref.cross(norm).normalized()
	var v := u.cross(norm)*aspect
	var dir := u*cos(angle)+v*sin(angle)
	var l := a+r*dir
	var h := b+t*dir
	for k in range(1,sides+1):
		var p := angle+float(k)*TAU/sides
		dir = u*cos(p)+v*sin(p)
		var la := a+r*dir
		var ha := b+t*dir
		if t>0:
			quad(l,la,ha,h,color)
			if caps:
				tri(b,h,ha,color,norm)
		else:
			tri(l,la,h,color)
		if caps:
			tri(a,la,l,color,-norm)
		l=la
		h=ha

## Broad low polygon boulder / canopy with a chipped hem and sloping top.
func gem(o:Vector3,r:Vector3,tint:Color,seed_angle:=0.0,n:=7, ragged:=.11) -> void:
	var low := o-Vector3(0,r.y,0)
	var top := o+Vector3(.12*r.x,.98*r.y,.1*r.z)
	var l := Vector3.ZERO
	var h := Vector3.ZERO
	for k in range(n+1):
		var p := seed_angle+float(k)*TAU/n
		var ray := Vector3(r.x*cos(p),0,r.z*sin(p))*(1.+ragged*sin(p*5.+.4))
		var la := o+ray+Vector3.UP*r.y*(-.28+.13*cos(p*3.))
		var ha := o+ray*(.72+.11*sin(p*3.))+Vector3.UP*r.y*(.52+.15*sin(p*4.))
		if k>0:
			tri(low,la,l,tint*.76)
			quad(l,la,ha,h,tint)
			tri(top,h,ha,tint.lightened(.055+.04*sin(p*5.)))
		l=la
		h=ha

func block(o:Vector3,size:Vector3,tint:Color, angle:=0.) -> void:
	var x := Vector3(cos(angle),0,-sin(angle))*size.x*.5
	var z := Vector3(sin(angle),0,cos(angle))*size.z*.5
	var y := Vector3.UP*size.y*.5
	var a := o-x-z
	var b := o+x-z
	var c := o+x+z
	var d := o-x+z
	quad(a+y,b+y,c+y,d+y,tint)
	quad(d-y,c-y,b-y,a-y,tint)
	quad(a-y,b-y,b+y,a+y,tint)
	quad(b-y,c-y,c+y,b+y,tint)
	quad(c-y,d-y,d+y,c+y,tint)
	quad(d-y,a-y,a+y,d+y,tint)

func make_mesh()->ArrayMesh:
	if _vlen != vertices.size():
		vertices.resize(_vlen)
		normals.resize(_vlen)
		colors.resize(_vlen)
		attrs.resize(_vlen)
	if _ilen != faces.size():
		faces.resize(_ilen)
	var data := []
	data.resize(Mesh.ARRAY_MAX)
	data[Mesh.ARRAY_VERTEX]=vertices
	data[Mesh.ARRAY_COLOR]=colors
	data[Mesh.ARRAY_NORMAL]=normals
	data[Mesh.ARRAY_TEX_UV]=attrs
	data[Mesh.ARRAY_INDEX]=faces
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,data)
	return mesh

func attach(root:Node3D, mat:Material, title:String, casts:=true) -> void:
	if _vlen == 0:
		return
	var batch := MeshInstance3D.new()
	batch.name=title
	batch.mesh=make_mesh()
	batch.material_override=mat
	if not casts:
		batch.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	root.add_child(batch)
