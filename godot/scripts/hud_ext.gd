extends RefCounted
# OpenAirfix Rozszerzona • instruments in a 1920 x 1080 reference frame.
# Etap 313 [rozszerzenie]: nowy HUD w locie z projektu Referencje/HUD (prototyp przekazany przez użytkownika),
# wpięty łatką w OaMissionGame.HudDraw; stary HUD: OA_CLASSIC_HUD=1. Classic (classic/godot) bez zmian.
const FACES = [preload("res://assets/rozszerzenie/czcionki/Oswald-SemiBold.ttf"),preload("res://assets/rozszerzenie/czcionki/Barlow-SemiBold.ttf")]
const DARK := Color("0d1b20f2")
const INK := Color("061115")
const EDGE := Color("83938b")
const WHT := Color("fff7de")
const GOLD := Color("ffbf43")
const MINT := Color("68e1be")
const RED := Color("ff6852")
const SUB := Color("c1cfc7")
const WEAP := {"MGun":["KARABIN","MACHINE GUN"],"Cannon":["DZIAŁKO","CANNON"],"Bomb":["BOMBY","BOMBS"],"Rocket":["RAKIETY","ROCKETS"],"Missile":["KIEROWANE","MISSILES"],"ParaMine":["MINY","MINES"],"ABomb":["BOMBA A","A-BOMB"],"ParticleBeam":["WIĄZKA","BEAM"],"Teslacoil":["TESLA","TESLA"],"":["DODATKOWA","SECONDARY"]}
var cv: Control
var origin := Vector2.ZERO
var k := 1.0
var lang := 0
var prev := Vector2(0,-1)
var mode_name := ""
var title := ""

func L(pl:String,en:String) -> String:
	return pl if lang==0 else en

func pt(p:Vector2) -> Vector2:
	return origin+p*k

func line(a:Vector2,b:Vector2,c:Color,w:=1.0):
	cv.draw_line(pt(a),pt(b),c,maxf(1,w*k),true)

func poly(ps:Array,c:Color):
	var verts:=PackedVector2Array()
	for p in ps: verts.append(pt(p))
	cv.draw_colored_polygon(verts,c)

func dot(p:Vector2,r:float,c:Color):
	cv.draw_circle(pt(p),r*k,c,true,-1,true)

func arc(p:Vector2,r:float,a:float,b:float,c:Color,w:float):
	if absf(b-a)<.0001:return
	cv.draw_arc(pt(p),r*k,a,b,maxi(4,ceili(absf(b-a)*r*.45)),c,maxf(1,k*w),true)

func txt(p:Vector2,s:String,sz:int,c:Color,align:=0,f:=0,mw:=500.0,outline:=false):
	var face:Font=FACES[f]
	var z:=maxi(8,roundi(k*sz))
	var width:=face.get_string_size(s,HORIZONTAL_ALIGNMENT_LEFT,-1,z).x
	if width>mw*k:
		z=maxi(8,floori(z*mw*k/width))
		width=face.get_string_size(s,HORIZONTAL_ALIGNMENT_LEFT,-1,z).x
	if width>mw*k+1:
		while s.length()>1 and face.get_string_size(s+"…",HORIZONTAL_ALIGNMENT_LEFT,-1,z).x>mw*k:
			s=s.left(-1)
		s+="…"
		width=face.get_string_size(s,HORIZONTAL_ALIGNMENT_LEFT,-1,z).x
	var pos:=(pt(p)-Vector2(width*align*.5,0)).round()
	if outline:cv.draw_string_outline(face,pos,s,HORIZONTAL_ALIGNMENT_LEFT,-1,z,maxi(2,roundi(5*k)),Color("081419c9"))
	cv.draw_string(face,pos,s,HORIZONTAL_ALIGNMENT_LEFT,-1,z,c)

func radial(p:Vector2,r:float,a:float) -> Vector2:
	return p+Vector2.from_angle(a)*r

func plate(p:Vector2,w:float,h:float,cut:=12.0,fill:=DARK):
	var a:=[p+Vector2(cut,0),p+Vector2(w,0),p+Vector2(w,h-cut),p+Vector2(w-cut,h),p+Vector2(0,h),p+Vector2(0,cut)]
	poly(a,fill)
	for i in 6:
		line(a[i],a[(i+1)%6],Color("030b0ed9"),4)
		line(a[i],a[(i+1)%6],Color(EDGE,.78),1.25)

# Strona gracza ma pierwszeństwo. W trybie każdy na każdego team to numer gracza + 10.
# Warianty Rozszerzonej spoza TYPE_TEAM dostają wyłącznie wizualny przydział.
const EXT_BADGES := {"AcHoverfly":1,"AcKolibri":3,"AcF16":1}

static func faction(team:int,kind:String,duel,mission:String) -> int:
	if team in [1,2]:return 1
	if team==3:return 3
	if duel!=null:
		if duel.TYPE_TEAM.has(kind):return int(duel.TYPE_TEAM[kind])
	else:
		var key:=mission.to_lower()
		if key.begins_with("alliedmission"):return 1
		if key.begins_with("axismission"):return 3
	return int(EXT_BADGES.get(kind,0))

func stripe(p:Vector2,half_w:float,half_h:float,c:Color):
	poly([p+Vector2(-half_w,-half_h),p+Vector2(half_w,-half_h),
		p+Vector2(half_w,half_h),p+Vector2(-half_w,half_h)],c)

func badge(p:Vector2,side:int):
	var enamel:=Color("faf3de")
	if side==1:
		# Gwiazda i belki • Alianci
		var navy:=Color("1e4469")
		stripe(p,39,10,enamel)
		stripe(p,37,8,navy)
		stripe(p,34,5,enamel)
		dot(p,25,enamel)
		dot(p,22.7,navy)
		var star:=[]
		for j in 10:
			star.append(radial(p,20.5 if j%2==0 else 7.83,j*PI/5-PI/2))
		poly(star,enamel)
	elif side==3:
		# Krzyż belkowy • Oś
		var black:=Color("080b0c")
		stripe(p,25,9.5,enamel)
		stripe(p,9.5,25,enamel)
		stripe(p,25,5.6,black)
		stripe(p,5.6,25,black)
	else:
		# Brak rozpoznanej strony
		arc(p,20,0,TAU,SUB,2.4)
		stripe(p,10,2.5,SUB)

func watch(p:Vector2):
	arc(p,12,0,TAU,GOLD,2.4)
	line(p+Vector2(-4,-16),p+Vector2(4,-16),GOLD,3)
	line(p,p+Vector2(0,-8),WHT,2)
	line(p,p+Vector2(6,3),WHT,2)

func cross(p:Vector2,r:float,c:Color):
	arc(p,r*.75,0,TAU,c,2)
	for i in 4:line(radial(p,r*.49,i*PI/2),radial(p,r*1.1,i*PI/2),c,2)
	dot(p,2,c)

func top(W:float,d:Dictionary):
	var y:=38.0
	plate(Vector2(38,y),340,78)
	badge(Vector2(91,y+39),d.faction)
	line(Vector2(141,y+14),Vector2(141,y+64),Color(EDGE,.56),1)
	txt(Vector2(160,y+28),d.mode,18,GOLD,0,1,204)
	txt(Vector2(159,y+60),String(d.title).to_upper(),26,WHT,0,0,206)
	line(Vector2(51,y),Vector2(130,y),GOLD,3)
	var match_mode:bool=d.duel
	var w:=282.0 if match_mode else 155.0
	var p:=Vector2(W-38-w,y)
	plate(p,w,64)
	if match_mode:
		cross(p+Vector2(34,32),15,GOLD)
		txt(p+Vector2(61,42),d.score,29,WHT,0,0,74)
		line(p+Vector2(148,12),p+Vector2(148,52),Color(EDGE,.53),1)
		p.x+=143
	watch(p+Vector2(32,33))
	var t:=maxi(0,int(d.clock))
	txt(p+Vector2(56,42),"%02d:%02d" % [t/60,t%60],29,RED if d.deadline and t<30 else WHT,0,0,75)
	# Map bearing, centred on the horizontal projection of the nose.
	var cx:=W*.5
	var yaw:float=d.course
	for i in range(floori(yaw/5)-9,floori(yaw/5)+11):
		var degs:=i*5
		var dx:=(degs-yaw)*5.8
		if absf(dx)<50 or absf(dx)>255:continue
		var a:=clampf((264-absf(dx))/56,.08,1)
		var x:=cx+dx
		var len_tick:=15 if degs%15==0 else 8
		var f:=Vector2(x,y+24)
		line(f,f+Vector2(0,len_tick),Color(INK,.84*a),4)
		line(f,f+Vector2(0,len_tick),Color(WHT,a),2)
		if degs%15==0 and absf(dx)>64 and absf(dx)<239:
			var ang:=posmod(degs,360)
			var label:=str(ang) if ang%45!=0 else String(["N","NE","E","SE","S","SW","W","NW"][ang/45])
			txt(Vector2(x,y+15),label,19,Color(WHT,a),1,0,46,true)
	plate(Vector2(cx-43,y-5),86,47,8)
	txt(Vector2(cx,y+29),"%03d°"%posmod(roundi(yaw),360),29,WHT,1)
	poly([Vector2(cx-9,y+42),Vector2(cx+9,y+42),Vector2(cx,y+52)],GOLD)

func meter(p:Vector2,value:float,is_fuel:bool):
	var low:=value<=(.15 if is_fuel else .25)
	var col:=RED if low else (GOLD if is_fuel else MINT)
	if is_fuel:
		poly([p+Vector2(-20,-8),p+Vector2(-11,5),p+Vector2(-29,5)],col)
		dot(p+Vector2(-20,6),9,col)
		line(p+Vector2(-25,6),p+Vector2(-22,11),INK,1.8)
	else:
		poly([p+Vector2(-30,-5),p+Vector2(-20,-9),p+Vector2(-10,-5),p+Vector2(-12,9),p+Vector2(-20,16),p+Vector2(-28,9)],col)
		line(p+Vector2(-20,-4),p+Vector2(-20,10),INK,1.8)
	txt(p,L("PALIWO","FUEL") if is_fuel else L("KADŁUB","HULL"),18,SUB,0,1)
	txt(p+Vector2(186,1),"%d%%"%roundi(value*100),23,col if low else WHT,2)
	for i in 16:
		var a:=p+Vector2(i*11.75,8)
		var b:=a+Vector2(10,0)
		var shift:=Vector2(-2,10)
		poly([a,b,b+shift,a+shift],Color("3b4949"))
		var v:=clampf(value*16-i,0,1)
		if v>.001:
			b=a.lerp(b,v)
			poly([a,b,b+shift,a+shift],col)

func flight(H:float,d:Dictionary):
	var c:=Vector2(131,H-131)
	plate(Vector2(141,H-189),336,144)
	meter(Vector2(266,H-146),d.hp,false)
	meter(Vector2(266,H-85),d.fuel,true)
	dot(c,96,Color("051013ee"))
	dot(c,92,Color("203137"))
	arc(c,92,0,TAU,EDGE,1.7)
	dot(c,85,INK)
	arc(c,86,0,TAU,Color("485753"),1.6)
	var a:=PI*.73
	var rng:=PI*1.54
	var v:=clampf(d.thrust,0,1)
	arc(c,77,a,a+rng,Color("364746"),6)
	arc(c,77,a,a+v*rng,GOLD,6)
	for i in 41:
		var g:=a+i*rng/40
		line(radial(c,69,g),radial(c,58 if i%5==0 else 64,g),WHT if i%5==0 else EDGE,2.5 if i%5==0 else 1.4)
	var theta:=a+rng*v
	poly([radial(c,53,theta),radial(c,74,theta-.076),radial(c,74,theta+.076)],GOLD)
	txt(c+Vector2(0,9),str(d.speed),51,WHT,1,0,102)
	txt(c+Vector2(0,33),L("PRĘDKOŚĆ","SPEED"),16,SUB,1,1)
	txt(c+Vector2(0,68),L("GAZ ","THR ")+str(roundi(v*100))+"%",17,GOLD,1,1)


func ammo_icon(p:Vector2,kind:String,col:Color):
	if kind=="":
		arc(p,14,0,TAU,EDGE,2)
		line(p+Vector2(-10,10),p+Vector2(10,-10),EDGE,2)
	elif kind in ["MGun","Cannon"]:
		for i in range(-1,2):
			if i==0 and kind=="Cannon":continue
			var a:=p+Vector2(i*11,absi(i)*4-2)
			poly([a+Vector2(-4,12),a+Vector2(-4,-6),a+Vector2(0,-16),a+Vector2(4,-6),a+Vector2(4,12)],col)
			line(a+Vector2(-4,15),a+Vector2(4,15),col,2)
			line(a+Vector2(-4,-5),a+Vector2(4,-5),INK,1)
	elif kind in ["Rocket","Missile"]:
		var shape:Array=[]
		for t in [Vector2(0,-24),Vector2(5,-12),Vector2(5,6),Vector2(10,12),Vector2(10,19),Vector2(4,16),Vector2(-4,16),Vector2(-10,19),Vector2(-10,12),Vector2(-5,6),Vector2(-5,-12)]:
			shape.append(p+t.rotated(PI*.25))
		poly(shape,col)
		line(p+Vector2(3,-10),p+Vector2(10,-3),INK,2)
	elif kind in ["Teslacoil","ParticleBeam"]:
		poly([p+Vector2(5,-19),p+Vector2(-12,3),p+Vector2(-2,3),p+Vector2(-6,19),p+Vector2(12,-5),p+Vector2(3,-5)],col)
	else:
		dot(p+Vector2(0,4),11,col)
		poly([p+Vector2(-10,-16),p+Vector2(10,-16),p+Vector2(3,2),p+Vector2(-3,2)],col)
		line(p+Vector2(-4,-10),p+Vector2(4,-10),INK,2)

func weapons(W:float,H:float,d:Dictionary):
	var c:=Vector2(W*.5,H-91)
	plate(c-Vector2(251,46),502,92,16)
	for i in 2:
		var x:=c+Vector2(-216 if i==0 else 81,0)
		var name:String=d.secondary if i else "MGun"
		var count:int=d.other if i else d.ammo
		var col:=EDGE if name=="" else (RED if count<1 else GOLD)
		ammo_icon(x,name,col)
		txt(x+Vector2(34,-8),WEAP.get(name,[name,name])[lang],17,SUB if name!="" else EDGE,0,1,125)
		txt(x+Vector2(33,29),str(count) if name!="" else "—",36,WHT if count>0 else col,0)
		var sep:=c+Vector2(53 if i else -53,0)
		line(sep+Vector2(0,-30),sep+Vector2(0,30),Color(EDGE,.5),1.5)
	txt(c+Vector2(0,-12),"TECH",16,SUB,1,1)
	txt(c+Vector2(0,18),str(d.tech),29,GOLD,1,0,78)
	for j in 4:
		var a:=c+Vector2(-32+17*j,29)
		line(a,a+Vector2(13,0),GOLD if j<d.tech else Color("495455"),5)

func radar(W:float,H:float,d:Dictionary):
	var c:=Vector2(W-152,H-152)
	dot(c,117,Color("061316f0"))
	arc(c,116,0,TAU,EDGE,1.8)
	arc(c,110,0,TAU,Color("34484a"),4)
	dot(c,102,Color("0c2829d7"))
	for j in 3:arc(c,(j+1)*33,0,TAU,Color("71c6b457"),1.35)
	for i in 48:
		var ang:=TAU*i/48
		var major:=i%12==0
		line(radial(c,99 if major else 104,ang),radial(c,112,ang),GOLD if major else EDGE,3 if major else 1.4)
		if i%6==0:line(c,radial(c,99,ang),Color("8aceb838"),1.15)
	for seg in d.walls:
		line(c+seg[0],c+seg[1],Color("8eb6acca"),2.4)
	var phase:float=d.time*TAU/2.5+PI*.5
	for i in 22:
		poly([c,radial(c,99,phase-i*.041),radial(c,99,phase-(i+1)*.041)],Color(MINT,.28*(1-i/22.0)))
	line(c,radial(c,99,phase),Color(MINT,.9),1.8)
	for b in d.blips:
		var q:Vector2=c+b[0]
		match b[1]:
			0:
				dot(q,6,INK)
				dot(q,4.7,MINT)
			1:
				poly([q+Vector2(0,-8),q+Vector2(7,6),q+Vector2(-7,6)],INK)
				poly([q+Vector2(0,-6),q+Vector2(5,5),q+Vector2(-5,5)],RED)
			2:
				arc(q,6+fposmod(d.time*7,6),0,TAU,Color(GOLD,.44),1.4)
				poly([q+Vector2(0,-6),q+Vector2(6,0),q+Vector2(0,6),q+Vector2(-6,0)],GOLD)
	for i in 2:
		var size:=14.0-i*3
		poly([c+Vector2(0,-size),c+Vector2(size*.76,size*.82),c+Vector2(0,size*.43),c+Vector2(-size*.76,size*.82)],WHT if i else INK)
	poly([c+Vector2(-7,-119),c+Vector2(7,-119),c+Vector2(0,-109)],GOLD)

func notices(W:float,H:float,d:Dictionary):
	var y:=H-158
	var warnings:=PackedStringArray()
	if d.hp<=.25:warnings.append(L("USZKODZONY KADŁUB","HULL DAMAGE"))
	if d.fuel<=.15:warnings.append(L("BRAK PALIWA","OUT OF FUEL") if d.fuel<=0 else L("MAŁO PALIWA","LOW FUEL"))
	if d.ammo<=0:warnings.append(L("PUSTY MAGAZYNEK","MG EMPTY"))
	if not warnings.is_empty():
		var s:="   /   ".join(warnings)
		var w:=minf(minf(594,W-990),55+12*s.length())
		plate(Vector2((W-w)*.5,y-42),w,42,8,Color("8b201cf5"))
		txt(Vector2(W*.5,y-12),s,22,WHT,1,0,w-16)
		y-=52
	for i in mini(3,d.msg.size()):
		var s:=String(d.msg[d.msg.size()-1-i]).replace("\n","  ").strip_edges()
		var width:=minf(minf(720,W-990),42+FACES[1].get_string_size(s,HORIZONTAL_ALIGNMENT_LEFT,-1,22).x)
		var x:=(W-width)*.5
		plate(Vector2(x,y-37),width,37,6,Color("0c191fe6"))
		txt(Vector2(W*.5,y-11),s,22,WHT if i==0 else SUB,1,1,width-22)
		y-=42

func instruments(rect:Rect2,d:Dictionary,custom:=1.0):
	k=minf(rect.size.y/1080.0*custom,rect.size.x/1540.0)
	k=minf(k,rect.size.y/800.0)
	origin=rect.position
	var w:=rect.size.x/k
	var h:=rect.size.y/k
	top(w,d)
	flight(h,d)
	weapons(w,h,d)
	radar(w,h,d)
	notices(w,h,d)

# Przewidywane pierwsze zetknięcie z geometrią planszy. Odczytujemy punkt
# mocowania bez mount_next(), żeby celownik nie zmieniał kolejności zrzutów.
var _drop_at:=Vector3.INF
var _drop_stamp:=-1.0
var _drop_type:=""
var _drop_owner:=0
var _drop_slot:=-1

func drop_position(game,a:Dictionary,ac:OaAircraft,kind:String) -> Vector3:
	if OaAircraft.world_room_count()==0:return Vector3.INF
	var slot:="bomb" if kind=="Bomb" else "special"
	var mounts:Array=game.weapons.mounts(ac,slot)
	if mounts.is_empty():return Vector3.INF
	var pos:Vector3=mounts[int(a.get("mount_"+slot,0))%mounts.size()]
	var room:=OaAircraft.world_room_index(game.actor_room(game.player_uid))
	if room<0:room=OaAircraft.world_room_index(game.room_of(pos))
	var spec:Dictionary=game.weapons.WEAPONS[kind]
	var vel:=ac.get_velocity()
	var accel:Vector3=spec.accel
	var remaining:=float(spec.life)
	while room>=0 and remaining>.00001:
		var step:=minf(remaining,1.0/15.0)
		var dest:=pos+vel*step+accel*(.5*step*step)
		var hit:=OaAircraft.trace_projectile(pos,dest,room,ac)
		if hit.hit:return pos.lerp(dest,clampf(hit.t,0,1))
		room=int(hit.room)
		vel+=accel*step
		pos=dest
		remaining-=step
	return Vector3.INF

func drop_update(canvas:Control,game,a:Dictionary,ac:OaAircraft,kind:String):
	var cam:Camera3D=game.camera
	if kind not in ["Bomb","ABomb"] or not a.get("alive",true) or cam==null or int(a.get("weapons",{}).get(kind,0))<=0:
		_drop_type=""
		return
	var now:=float(game.time)
	var idx:=int(a.get("mount_bomb" if kind=="Bomb" else "mount_special",0))
	if _drop_type!=kind or _drop_slot!=idx or _drop_owner!=ac.get_instance_id() or now<_drop_stamp or now-_drop_stamp>=1.0/24.0:
		_drop_type=kind
		_drop_slot=idx
		_drop_stamp=now
		_drop_owner=ac.get_instance_id()
		_drop_at=drop_position(game,a,ac,kind)
	if not _drop_at.is_finite() or cam.is_position_behind(_drop_at):return
	var p:=cam.unproject_position(_drop_at)
	if not p.is_finite():return
	var size:=canvas.get_viewport_rect().size
	var safe:=Rect2(size*Vector2(.035,.115),size*Vector2(.93,.715))
	if safe.has_point(p):
		drop_mark(canvas,p)
	else:
		var v:=p-size*.5
		var m:=minf(size.x*.46/maxf(.001,absf(v.x)),size.y*(.315 if v.y>0 else .368)/maxf(.001,absf(v.y)))
		drop_mark(canvas,size*.5+v*m,v.normalized())

func drop_mark(canvas:Control,p:Vector2,edge:=Vector2.ZERO):
	cv=canvas
	origin=p
	k=clampf(canvas.get_viewport_rect().size.y/1080,.60,2.7)
	for i in 2:
		var c:=Color("ffcc50") if i else Color("0a141bf5")
		var w:=3.0 if i else 6.5
		if edge!=Vector2.ZERO:
			for j in 2:
				var tip:=edge*(10-j*11)
				for s in [-1,1]:
					line(tip-edge*10+edge.orthogonal()*s*12,tip+edge,c,w)
			continue
		for j in 4:
			var a:=Vector2.from_angle(j*PI*.5)*24
			var b:=a.rotated(PI*.5)
			line(a.lerp(b,-.035),a.lerp(b,1.035),c,w)
		for s in [-1,1]:
			line(Vector2(s*24,0),Vector2(s*41,0),c,w)
			line(Vector2(0,-29),Vector2(s*10,-39),c,w)
		for h in [48,65,82]:
			line(Vector2(0,-h),Vector2(0,-h-9),c,w)
		dot(Vector2.ZERO,3.8 if i else 6,c)

func sight(canvas:Control,p:Vector2,kind:String,zoom:float,col:Color):
	if kind in ["Bomb","ABomb"]:return
	cv=canvas
	origin=p
	k=clampf(canvas.get_viewport_rect().size.y/1080,0.6,2.7)*clampf(zoom,1,1.3)
	var b:=Color("06161bc0")
	var fg:=Color(col,1.0) if col.g<.96 or col.b<.96 else WHT
	for i in 2:
		var c:=fg if i else b
		var w:=2.2 if i else 5.2
		for j in 4:
			var a:=j*PI*.5
			if kind=="MGun":
				arc(Vector2.ZERO,22,a+.20,a+PI*.5-.20,c,w)
				line(Vector2.from_angle(a)*15,Vector2.from_angle(a)*32,c,w)
			else:
				var v:=Vector2.from_angle(a+PI*.25)*41
				line(v,v-Vector2(signf(v.x)*13,0),c,w)
				line(v,v-Vector2(0,signf(v.y)*13),c,w)
		if kind=="MGun":dot(Vector2.ZERO,2.6 if i else 4.5,c)


func paint(canvas:Control,game,a:Dictionary,ac:OaAircraft,rect:Rect2):
	cv=canvas
	lang=1 if game.language=="English" else 0
	var me:=ac.global_position
	var b:=ac.global_transform.basis.orthonormalized()
	var flat:=Vector2(b.z.x,b.z.z)
	if flat.length_squared()>.00001:prev=flat.normalized()
	var fwd:=Vector3(prev.x,0,prev.y)
	var right:=Vector3(-fwd.z,0,fwd.x)
	var room:String=game.actor_room(game.player_uid)
	var level:int=game.radar_floor(me.y)
	var walls:=[]
	var blips:=[]
	var arr:PackedFloat32Array=game.radar_lines.get(room.to_lower(),PackedFloat32Array())
	for i in range(0,arr.size()-3,4):
		var u:Vector2=canvas._radar_pt(me,fwd,right,arr[i],arr[i+1])
		var v:Vector2=canvas._radar_pt(me,fwd,right,arr[i+2],arr[i+3])
		var seg:Array=canvas._clip_circle(u,v,60)
		if seg.size()==2:walls.append([seg[0]*1.65,seg[1]*1.65])
	for uid in game.actors:
		var obj:Dictionary=game.actors[uid]
		if uid==game.player_uid or not obj.get("alive",false) or obj.kind not in ["air","ground"] or not obj.node is Node3D:continue
		var q:Vector3=obj.node.global_position
		var rel:=q-me
		if rel.length_squared()>576 or (game.actor_room(uid)!=room and game.radar_floor(q.y)!=level):continue
		var ally:=int(obj.get("team",0))==int(a.get("team",0))
		blips.append([Vector2(rel.dot(right),-rel.dot(fwd))*4.125,0 if ally else 1])
	for pk in game.pickups:
		if not is_instance_valid(pk.node) or not pk.node.is_visible_in_tree() or String(pk.get("type","")).to_lower()=="puspawn":continue
		var q:Vector3=pk.node.global_position
		var rel:=q-me
		if rel.length_squared()>576 or (String(pk.get("room",""))!=room and game.radar_floor(q.y)!=level):continue
		blips.append([Vector2(rel.dot(right),-rel.dot(fwd))*4.125,2])
	var w:Dictionary=a.get("weapons",{})
	var sec:String=game.weapons.secondary_of(game.player_uid)
	drop_update(canvas,game,a,ac,sec)
	var messages:=[]
	for m in game.messages:
		if m.until>game.time:messages.append(m.text)
	var clock:=float(game.time)
	var deadline:=false
	var score:=""
	var duel:bool=game.dogfight!=null
	if duel:
		var df=game.dogfight
		clock=maxf(0,clock-df._round_t0)
		if df.timelimit>0:
			deadline=true
			clock=ceilf(df.timelimit*60-clock)
		for p in df.players:
			if p.uid==game.player_uid:
				score=str(p.frags)+(" / "+str(df.fraglimit) if df.fraglimit>0 else "")
				break
		title=OaHouseLevel.display_name(game.dogfight_level,game.language)
		mode_name=L("POJEDYNEK","DOGFIGHT")
	elif title=="":
		mode_name=L("MISJA","MISSION")
		if game.user_mission!="":title=game.user_mission.replace("_"," ")
		else:title=String(game._objectives_text()).get_slice("\n",0).strip_edges()
		if title=="":title=game.mission_name
	var side:=faction(int(a.get("team",0)),String(a.get("type","")),game.dogfight,game.mission_name)
	var d:={"faction":side,"duel":duel,"title":title,"mode":mode_name,"course":rad_to_deg(atan2(prev.x,-prev.y)),
		"clock":clock,"deadline":deadline,"score":score,"time":game.time,"walls":walls,"blips":blips,
		"hp":clampf(float(a.health)/maxf(0.001,a.max_health),0,1),"fuel":clampf(ac.fuel/maxf(.001,ac.fuel_max),0,1),
		"speed":int(ac.get_speed()*100),"thrust":ac.get_hud_throttle(),"tech":floori(a.get("tech",0)),
		"ammo":int(w.get("MGun",0)),"secondary":sec,"other":int(w.get(sec,0)),"msg":messages}
	var custom:=1.0
	if str(OaDisplay.ui_scale_setting)!="auto":
		custom=clampf(OaDisplay.ui_scale(rect.size.y)*480.0/rect.size.y,.76,1.35)
	instruments(rect,d,custom)

