extends Node
const HOME = preload("res://assets/harbor.wav")
const F=preload("res://lands/field.gd")
const RALLY=preload("res://assets/rally.wav")
var phrase:=0
var blend:=0.
var listener:=Vector3.ZERO
var muffled:=0
var peak:=-1.
var changes:=0
var last_cue:=0.
var accent:=0.
var contacts:Dictionary={}
var played:Dictionary={}
const WAR = preload("res://assets/war.wav")
const SEA = preload("res://assets/sea.wav")
const MAP := {"smash":"drum","charge":"drum","summon":"heal","bell":"ring","death":"place","tide":"ring"}
var players:Array[AudioStreamPlayer]=[]
var clips:Dictionary={}
var sea:AudioStreamPlayer
var tunes:Array[AudioStreamPlayer]=[]
var target:=0
var gain:=0.
var fx:=.7
var vol:=.6
var index:=0
var spatial:Array[AudioStreamPlayer3D]=[]
var counter:=0
var region:=0
var chimes:AudioStreamPlayer
var ranks:AudioStreamPlayer
var pressure:=0.
var slash_space:=0.
var noise:=RandomNumberGenerator.new()
var audio_clock:=0.
var next_voice:Dictionary={}
const SPACING:={"place":.052,"click":.045,"blast":.23,"drum":.29,"ring":.55,"slash":.147,"shoot":.21,"heal":.275,"block":.24,"bolt":.23,"win":.4}
const CHIME_PITCH := [1.,1.33,.67,1.12,.76,.89]
const CONTACT_CUES := {"repel":"rebound","slash":"slash","block":"armor","brace":"armor"}
const BIG_EVENTS := {"charge":true,"smash":true,"throw":true,"blast":true,"crash":true,"drum":true}
const QUIET_EVENTS := {"shoot":true,"death":true,"land":true}
const DRUM_EVENTS := {"smash":true,"throw":true,"charge":true}
const SKID_EVENTS := {"blast":true,"crash":true}
const HIT_LEVEL := {"armor":.49,"ground":.8,"rebound":.89,"slash":.39,"skid":.28}

func track(s:AudioStream,loop:bool=false) -> AudioStreamPlayer:
	var p:=AudioStreamPlayer.new()
	p.stream=s
	add_child(p)
	if loop:
		p.volume_db=-80
		p.finished.connect(p.play)
		p.play()
	return p

func _ready() -> void:
	for key in ["click","place","slash","block","shoot","bolt","heal","drum","blast","ring","win"]:
		clips[key]=load("res://assets/"+key+".wav")
	for sound in ["anchor","foot","dart","shards","skid","wicks","wall","roll","rebound","armor","ground","breaker","undertow"]:
		clips[sound]=load("res://assets/"+sound+".wav")
	for i in 26:
		var voice:=AudioStreamPlayer3D.new()
		voice.max_db=0.
		voice.unit_size=13.
		voice.panning_strength=1.65
		voice.attenuation_filter_cutoff_hz=11500.
		add_child(voice)
		spatial.append(voice)
	for i in 18:
		players.append(track(null))
	tunes=[track(HOME,true),track(RALLY),track(WAR)]
	sea=track(SEA,true)
	chimes=track(preload("res://assets/chime.wav"),true)
	ranks=track(preload("res://assets/ranks.wav"),true)

func switch(battle:bool) -> void:
	target=1 if battle else 0
	if battle and gain<.01:new_phrase()

func new_phrase()->void:
	phrase=1 if phrase!=1 else 2
	var incoming:=tunes[phrase]
	incoming.volume_db=-80.
	incoming.play()
	changes+=1

func _process(delta:float) -> void:
	audio_clock+=delta
	gain=move_toward(gain,float(target),delta*1.5)
	tunes[0].volume_db=linear_to_db(maxf(.00001,vol*(1.-gain)*.75))
	if target>0 and phrase:
		var p:=tunes[phrase]
		if not p.playing or p.stream.get_length()-p.get_playback_position()<1.65:new_phrase()
	blend=move_toward(blend,1. if phrase==2 else 0.,delta*.69)
	accent=move_toward(accent,0.,delta*.96)
	var bed:=vol*gain*(1.-accent)*(.84-.14*pressure-.17*maxf(.0,last_cue-audio_clock))
	for i in range(1,3):
		if gain<=0. and tunes[i].playing:tunes[i].stop()
		var weight:=sqrt(blend if i==2 else 1.-blend)
		tunes[i].volume_db=linear_to_db(maxf(.00001,bed*weight*(.96 if i==2 else .81)))
	sea.volume_db=linear_to_db(maxf(.00001,fx*(.16 if (region==2 or region==4) else .228)))
	chimes.pitch_scale=CHIME_PITCH[region]
	chimes.volume_db=linear_to_db(maxf(.00001,fx*(1.-gain*.8)*(.22 if (region==1 or region==3 or region==5) else .114)))
	ranks.volume_db=linear_to_db(maxf(.00001,fx*gain*pressure*.29*(1.-slash_space)))
	slash_space=move_toward(slash_space,.0,delta*3.)
	pressure=move_toward(pressure,.0,delta*.5)

func play(key:String,weight:float=1.,pitch:float=1.) -> void:
	if fx<.01: return
	var clip:String=MAP.get(key,key)
	if not clips.has(clip): return
	if audio_clock<next_voice.get(clip,-1.):return
	next_voice[clip]=audio_clock+SPACING.get(clip,.15)*noise.randf_range(.85,1.3)
	var p:=players[index]
	index=(index+1)%players.size()
	p.stream=clips[clip]
	p.volume_db=linear_to_db(maxf(.0001,weight*fx))
	p.pitch_scale=pitch*noise.randf_range(.86,1.11)
	p.play()

# Music and interface stay centered. Contacts, fire and ability transients are
# emitted at their actual world position and attenuated relative to the camera.
const VOICES := {
	"grab":"roll","throw":"dart","dash":"dart","crash":"wall","smash":"wall","hook":"anchor",
	"brace":"block","land":"skid","drum":"roll","charge":"foot","frost":"shards",
	"fuse":"wicks","summon":"heal","death":"foot"
}
const PAUSES := {"armor":.12,"ground":.24,"rebound":.15,"breaker":.31,"undertow":.31,"wall":.217,"anchor":.24,"dart":.17,"foot":.16,"skid":.19,"wicks":.4,"roll":.59,"shards":.34}
func emit(clip:String,p:Vector2,volume:float,tone:float,zoom:float)->void:
	if not clips.has(clip) or audio_clock<next_voice.get(clip,-1.):return
	next_voice[clip]=audio_clock+PAUSES.get(clip,SPACING.get(clip,.16))*noise.randf_range(.84,1.14)
	var voice:=spatial[counter]
	counter=(counter+1)%spatial.size()
	voice.position=Vector3(p.x,.8,p.y)
	voice.unit_size=clampf(zoom*.77,7.,29.)
	voice.pitch_scale=tone*noise.randf_range(.87,1.09)
	# Only trace accepted transients. A high camera can look and hear over a rock.
	var blocked:=false
	var axis:=Vector2(listener.x,listener.z)-p
	if axis.length_squared()>1.:
		for stone in F.rocks(region):
			var where:float=clampf((stone-p).dot(axis)/axis.length_squared(),0.,1.)
			if lerpf(.8,listener.y,where)<2.9 and stone.distance_squared_to(p+axis*where)<2.56:
				blocked=true
				break
	if blocked:muffled+=1
	voice.attenuation_filter_cutoff_hz=2450. if blocked else 11500.
	voice.attenuation_filter_db=-21. if blocked else -7.
	voice.volume_db=linear_to_db(maxf(.0001,volume*fx*(.52 if blocked else 1.)))
	played[clip]=played.get(clip,0)+1
	voice.stream=clips[clip]
	voice.play()

func field(e:Dictionary,lens,n:int,speed:int)->void:
	if fx<.01:return
	listener=lens.position
	pressure=clampf(n/145.,.25,1.)
	var etype:String=e.type
	if etype=="order":
		if int(e.value)>=2:
			play("roll",.24,1.33 if e.team==0 else .94)
			last_cue=audio_clock+.64
		return
	if etype=="bell" or etype=="tide":
		last_cue=audio_clock+.94
		play("ring",.53,1. if etype=="bell" else 1.48)
		return
	if etype=="surge":
		accent=.65
		emit("breaker" if e.value>0. else "undertow",e.pos,.79,1.,lens.zoom*1.29)
		return
	if etype=="land" or CONTACT_CUES.has(etype):
		var cue:String=("ground" if e.value>=4.55 else "skid") if etype=="land" else CONTACT_CUES[etype]
		if audio_clock<next_voice.get(cue,-1.):return
		var dist:float=Vector2(lens.at.x,lens.at.z).distance_to(e.pos)
		var power:=1.-.7*smoothstep(2.,19.,dist)
		var important:bool=e.actor in lens.duet or e.victim in lens.duet
		if important:power*=1.26
		if cue=="ground":power*=clampf(e.value/6.,.71,1.15)
		if n>180:
			# Preserve the small-battle transient only near the point of focus.
			power*=lerpf(.96,.72,smoothstep(2.,7.,dist)) if cue=="slash" else .72
		if not contacts.has(cue) or power>contacts[cue].power:contacts[cue]={"pos":e.pos,"power":power,"tone":.81 if speed<2 else 1.}
		return
	var clip:String=VOICES.get(etype,etype)
	if not clips.has(clip):return
	var has_extra:bool=DRUM_EVENTS.has(etype) or SKID_EVENTS.has(etype)
	if not has_extra and audio_clock<next_voice.get(clip,-1.):return
	var tone:=.75 if speed<2 else 1.
	var big:bool=BIG_EVENTS.has(etype)
	var volume:=.58 if big else (.134 if QUIET_EVENTS.has(etype) else .31)
	volume*=.71 if n>220 else 1.
	var focus:=Vector2(lens.at.x,lens.at.z)
	volume*=lerpf(1.,.45,smoothstep(4.,23.,focus.distance_to(e.pos)))
	emit(clip,e.pos,volume,tone,lens.zoom)
	if DRUM_EVENTS.has(etype):
		emit("drum",e.pos,volume*.66,tone*.85,lens.zoom)
	if SKID_EVENTS.has(etype):
		emit("skid",e.pos,volume*.6,tone*.8,lens.zoom)

# Decide among simultaneous hits before taking a voice. An offscreen arrow
# cannot spend the whole timing window ahead of a foreground block.
func flush_hits(lens)->void:
	if contacts.is_empty():return
	for cue in contacts:
		var hit:Dictionary=contacts[cue]
		var volume:float=hit.power*HIT_LEVEL[cue]
		emit(cue,hit.pos,volume,hit.tone,lens.zoom*1.16)
		if cue=="slash" and pressure>.8 and hit.power>.76:
			slash_space=.46
		accent=maxf(accent,minf(.39,volume*.49))
	contacts.clear()
