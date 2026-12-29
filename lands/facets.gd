## Batched flat-shaded facets. Every face has a single normal, palette swatch
## and optional pair of motion/material attributes. No per-prop nodes.
extends RefCounted

var vertices := PackedVector3Array()
var normals := PackedVector3Array()
var colors := PackedColorArray()
var attrs := PackedVector2Array()
var faces := PackedInt32Array()
var tag := Vector2.ZERO

func tri(a:Vector3,b:Vector3,c:Vector3,tint:Color,n:=Vector3.ZERO) -> void:
	var i := vertices.size()
	if n == Vector3.ZERO:
		n=(c-a).cross(b-a).normalized()
	vertices.append(a)
	vertices.append(b)
	vertices.append(c)
	for j in 3:
		normals.append(n)
		colors.append(tint)
		attrs.append(tag)
		faces.append(i+j)

func quad(a:Vector3,b:Vector3,c:Vector3,d:Vector3,tint:Color,n:=Vector3.ZERO) -> void:
	var i := vertices.size()
	if n == Vector3.ZERO:
		n=(d-b).cross(c-a).normalized()
	vertices.append(a)
	vertices.append(b)
	vertices.append(c)
	vertices.append(d)
	for j in 4:
		normals.append(n)
		colors.append(tint)
		attrs.append(tag)
		faces.append(i+j)
	faces.append(i)
	faces.append(i+2)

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
	if vertices.is_empty():
		return
	var batch := MeshInstance3D.new()
	batch.name=title
	batch.mesh=make_mesh()
	batch.material_override=mat
	if not casts:
		batch.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	root.add_child(batch)
