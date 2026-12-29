## Canonical tactical terrain. Horizontal axes in metres, Vector2(x, z).
## Combat uses the binary boundaries, ground uses the same rectangles with a
## shallow bevel. Map 5 shears its ford, hence the inverse shear for sampling.
extends RefCounted

const BLOCKS := [
	[Vector2(0,8),Vector2(0,-8)],
	[Vector2(-5,0),Vector2(5,0)],
	[Vector2(-4,-6),Vector2(4,6)],
	[Vector2(-3.5,-4.5),Vector2(-3.5,4.5),Vector2(3.5,-4.5),Vector2(3.5,4.5)],
	[Vector2(0,6),Vector2(0,-6)],
	[Vector2(-5,0),Vector2(5,0),Vector2(0,-9),Vector2(0,9)]
]
# abs(x - z*shear), abs(z) are reflected into the positive quadrant;
# each row holds its ford's left, right, bottom and top boundaries.
# Both simulation and shader use the single-precision Vector4 dimensions.
const FORDS := [
	Vector4(-30,1.8,3.0,30),
	Vector4(-30,1.8,3.0,30),
	Vector4(-30,1.8,3.0,30),
	Vector4(-30,2.5,-30,5),
	Vector4(3.5,6.5,3.5,30),
	Vector4(-30,1.65,-30,30)
]
const SHEAR := [0.,0.,0.,0.,0.,.5]
const DRIVE := Vector2(15.,2.5)
const RINK := Vector2(11.,8.)

static func rocks(which:int)->Array[Vector2]:
	var out:Array[Vector2]=[]
	out.assign(BLOCKS[which])
	return out

static func wet(which:int, pos:Vector2)->bool:
	var bounds:Vector4=FORDS[which]
	var x:=absf(pos.x-pos.y*float(SHEAR[which]))
	var z:=absf(pos.y)
	return x>=bounds.x and x<=bounds.y and z<=bounds.w and (z>bounds.z or (which==4 and z==bounds.z))

static func road(which:int, pos:Vector2)->bool:
	return which==4 and absf(pos.x)<=DRIVE.x and absf(pos.y)<DRIVE.y

static func ice(which:int, pos:Vector2)->bool:
	return which==5 and absf(pos.x)<=RINK.x and absf(pos.y)<=RINK.y and not wet(which,pos)

static func shore(which:int,x:float,z:float)->float:
	var bounds:Vector4=FORDS[which]
	var dx:=absf(x-z*float(SHEAR[which]))
	var dz:=absf(z)
	return maxf(maxf(bounds.x-dx,dx-bounds.y),maxf(bounds.z-dz,dz-bounds.w))
