extends RefCounted
# Reusable art meshes: build once, instance across the world.
const MESHES=["crown","blade_tuft","roof_shingle","contact_plane","cliff_face","rock_surface"]
# The wall, its rim and its relief share an XZ origin per tile. Scale
# around ground level so all three stay together, including in shadows.
const CUTAWAY="""
uniform vec2 player;
uniform vec2 observer;
uniform vec2 toward_camera;
float cover(vec2 q){
 float ahead=dot(q,toward_camera);
 float side=abs(dot(q,vec2(-toward_camera.y,toward_camera.x)));
 return smoothstep(.05,.54,ahead)*(1.-smoothstep(1.35,2.85,ahead))*(1.-smoothstep(.72,1.96,side));
}
void lower_wall(inout vec3 local, mat4 model){
 vec2 cell=model[3].xz;
 float fade=max(cover(cell-player),cover(cell-observer));
 local.y-=.74*fade*(local.y+model[3].y/model[1].y);
}
"""
var cache={}
func mesh(kind: String) -> Mesh:
	if cache.has(kind): return cache[kind]
	var st=SurfaceTool.new(); st.begin(Mesh.PRIMITIVE_TRIANGLES)
	if kind=="contact_plane":
		var plane=PlaneMesh.new(); plane.size=Vector2.ONE; cache[kind]=plane; return plane
	if kind=="rock_surface":
		var plane=PlaneMesh.new(); plane.size=Vector2.ONE; plane.subdivide_width=7; plane.subdivide_depth=7; cache[kind]=plane; return plane
	if kind=="crown":
		var profile=[Vector2(.33,0),Vector2(.5,.12),Vector2(.46,.29),Vector2(.37,.49),Vector2(.25,.70),Vector2(.12,.88),Vector2(0,1)]
		for row in range(profile.size()-1):
			for side in range(48):
				var points=[]
				for pair in [[row,side],[row,side+1],[row+1,side],[row+1,side+1]]:
					var angle=pair[1]*TAU/48.0; var t=profile[pair[0]].y
					var r=profile[pair[0]].x*(1.+.045*cos(angle*12.))
					points.append(Vector3(cos(angle)*r,t+.02*sin(angle*12.)*(1.-t),sin(angle)*r))
				for i in [0,1,2,1,3,2]:
					st.set_color(Color("4b8433").lerp(Color("98c74b"),points[i].y).srgb_to_linear()); st.add_vertex(points[i])
		# Overlapping individual leaf scales follow the crown's rounded silhouette.
		for row in range(4):
			var count=22-row*4; var t=.13+row*.17; var radius=[.49,.44,.36,.26][row]
			for side in range(count):
				var angle=side*TAU/count+row*.17
				var basis=Basis(Vector3.UP,angle)
				var center=Vector3(sin(angle)*radius,t,cos(angle)*radius)
				var points=[Vector3(0,-.13,.01),Vector3(-.075,-.04,0),Vector3(-.065,.075,-.025),Vector3(0,.12,-.055),Vector3(.065,.075,-.025),Vector3(.075,-.04,0),Vector3(0,0,.055)]
				var shade=Color("518c34").lerp(Color("a4cf56"),t+.03*sin(side*2.))
				for edge in range(6):
					for i in [edge,(edge+1)%6,6]:
						st.set_color(shade.lightened(.06 if i==6 else 0).srgb_to_linear()); st.add_vertex(center+basis*points[i])
	elif kind=="roof_shingle":
		for strip in range(8):
			var points=[]; var uvs=[]
			for pair in [[strip,0],[strip+1,0],[strip,1],[strip+1,1]]:
				var x=-.5+pair[0]/8.0
				points.append(Vector3(x,.4*cos(x*PI)-pair[1]*.04,pair[1]-.5))
				uvs.append(Vector2(x+.5,pair[1]))
			for i in [0,1,2,1,3,2]: st.set_uv(uvs[i]); st.add_vertex(points[i])
	elif kind=="cliff_face":
		# Matching end points keep adjacent faces continuous, with shallow facets.
		for row in range(4):
			for column in range(6):
				var points=[]
				for pair in [[column,row],[column+1,row],[column,row+1],[column+1,row+1]]:
					var x=pair[0]/6.0; var y=pair[1]/4.0
					points.append(Vector3(x-.5,y,.5+.065*sin(x*PI)*sin(y*PI)+.025*sin(x*TAU)*sin(y*TAU)))
				for i in [0,2,1,1,2,3]: st.add_vertex(points[i])
	elif kind=="blade_tuft":
		for blade in range(5):
			var turn=Basis(Vector3.UP,blade*2.39996)
			var height=.68+(blade%3)*.11
			for segment in range(8):
				for half in [-1,1]:
					var points=[]; var uvs=[]
					for pair in [[segment,0],[segment,half],[segment+1,0],[segment+1,half]]:
						var t=pair[0]/8.0; var lateral=float(pair[1]); var width=.22*pow(maxf(0.,sin(t*PI)),.82)
						points.append(turn*Vector3(lateral*width,height*(1.12*t-.18*t*t),.04+.52*t*t+.055*(1.-absf(lateral))*sin(t*PI)))
						uvs.append(Vector2((lateral+1.)*.5,t))
					for i in ([0,1,2,1,3,2] if half==1 else [1,0,2,3,1,2]): st.set_uv(uvs[i]); st.add_vertex(points[i])
	st.index(); st.generate_normals(); var result=st.commit(); cache[kind]=result; return result

func material(kind: String) -> Material:
	var cutaway=kind in ["cave_wall","cave_roof"]
	var vertex_cut="lower_wall(VERTEX,MODEL_MATRIX);" if cutaway else ""
	if kind in ["cave_cap","cave_roof"]:
		var shader=Shader.new(); shader.code="""shader_type spatial;
%s
varying vec3 p;
float relief(vec2 q){
 return .17+.06*sin(q.x*3.+sin(q.y*2.4))+.05*cos(q.y*4.3+q.x*1.7)+.025*sin(q.x*9.-q.y*6.);
}
void vertex(){
 p=(MODEL_MATRIX*vec4(VERTEX,1.)).xyz;
 VERTEX.y+=relief(p.xz);
 %s
 float dx=(relief(p.xz+vec2(.02,0.))-relief(p.xz-vec2(.02,0.)))/.04;
 float dz=(relief(p.xz+vec2(0.,.02))-relief(p.xz-vec2(0.,.02)))/.04;
 NORMAL=normalize(vec3(-dx,1.,-dz));
}
void fragment(){
 float grain=sin(p.x*61.+p.z*17.)*sin(p.z*49.-p.x*21.);
 ALBEDO=vec3(.27,.29,.27)*(1.+grain*.045+relief(p.xz)*.2); ROUGHNESS=.97;
}
""" % [CUTAWAY if cutaway else "",vertex_cut]
		var mat=ShaderMaterial.new(); mat.shader=shader; return mat
	if kind in ["waterfall","shore_foam"]:
		var shader=Shader.new(); shader.code="""shader_type spatial;
render_mode cull_disabled;
uniform float falling=0.;
varying vec3 p;
void vertex(){p=(MODEL_MATRIX*vec4(VERTEX,1.)).xyz;}
void fragment(){
 float flow=sin(p.x*37.+sin(p.y*5.+TIME*3.))*sin(p.y*18.+TIME*6.);
 float ripple=sin(p.x*9.+p.z*11.-TIME*.8)*.5+.5;
 ALBEDO=mix(vec3(.17,.39,.49),vec3(.57,.76,.75),.48+flow*.15);
 if(falling<.5){ALBEDO=vec3(.47,.67,.60); ALPHA=.28+.15*ripple;}
 ROUGHNESS=.47; SPECULAR=.25;
}
"""
		var mat=ShaderMaterial.new(); mat.shader=shader; mat.set_shader_parameter("falling",1. if kind=="waterfall" else 0.); return mat
	if kind in ["stone","cave_wall"]:
		var shader=Shader.new(); shader.code="""shader_type spatial;
%s
varying vec3 p;
void vertex(){%s p=(MODEL_MATRIX*vec4(VERTEX,1.)).xyz;}
void fragment(){
 float grain=sin(p.x*59.+p.y*19.)*sin(p.z*47.+p.y*71.);
 float strata=sin((p.y+p.x*.23+p.z*.17)*16.+sin(p.x*3.)*.5);
 ALBEDO=vec3(.29,.32,.31)*(1.+grain*.06-smoothstep(.9,.99,strata)*.18);
 ROUGHNESS=.96;
}
""" % [CUTAWAY if cutaway else "",vertex_cut]
		var mat=ShaderMaterial.new(); mat.shader=shader; return mat
	if kind=="quilt":
		var shader=Shader.new(); shader.code="""shader_type spatial;
varying vec3 p;
void vertex(){p=(MODEL_MATRIX*vec4(VERTEX,1.)).xyz;}
void fragment(){
 vec2 tile=fract(p.xz*5.);
 float seam=max(1.-smoothstep(.01,.06,tile.x),1.-smoothstep(.01,.06,tile.y));
 ALBEDO=mix(vec3(.20,.40,.32),vec3(.39,.57,.45),seam*.5);
 ROUGHNESS=1.;
}
"""
		var mat=ShaderMaterial.new(); mat.shader=shader; return mat
	if kind in ["door_left","door_right"]:
		var shader=Shader.new(); shader.code="""shader_type spatial;
uniform vec3 player=vec3(10000.);
uniform float side=1.;
void vertex(){
 vec3 origin=MODEL_MATRIX[3].xyz;
 float opened=1.-smoothstep(.7,1.9,distance(origin.xz,player.xz));
 VERTEX.x+=side*.38*opened/length(MODEL_MATRIX[0].xyz);
}
void fragment(){
 float frame=max(step(.92,UV.x),step(UV.x,.08));
 frame=max(frame,max(step(.95,UV.y),step(UV.y,.05)));
 ALBEDO=mix(vec3(.27,.49,.54),vec3(.60,.68,.65),frame);
 float reflection=1.-smoothstep(.025,.045,abs(UV.x*.45+UV.y-.7));
 ALBEDO+=vec3(.08)*reflection*(1.-frame); ROUGHNESS=.3; SPECULAR=.35;
}
"""
		var mat=ShaderMaterial.new(); mat.shader=shader; mat.set_shader_parameter("side",-1. if kind=="door_left" else 1.); return mat
	if kind=="foliage":
		var shader=Shader.new(); shader.code="""shader_type spatial;
render_mode cull_disabled;
varying vec3 shade;
void vertex(){
 vec2 origin=MODEL_MATRIX[3].xz;
 float hue=sin(dot(origin,vec2(.57,1.17))+.38*sin(origin.y));
 shade=mix(vec3(.64,.94,1.28),vec3(1.36,1.12,.83),hue*.5+.5);
 VERTEX.x+=.018*VERTEX.y*sin(TIME*1.6+dot(origin,vec2(.4,.63)));
}
void fragment(){ ALBEDO=COLOR.rgb*shade; ROUGHNESS=.83; BACKLIGHT=COLOR.rgb*.13; }
"""
		var mat=ShaderMaterial.new(); mat.shader=shader; return mat
	if kind=="swim_ripple":
		var shader=Shader.new(); shader.code="""shader_type spatial;
render_mode unshaded,depth_draw_never,cull_disabled;
varying float phase;
void vertex(){phase=MODEL_MATRIX[3].x*.6+MODEL_MATRIX[3].z*.4;}
void fragment(){
 vec2 p=(UV-.5)*2.;
 float wave=sin(TIME*3.+phase);
 float r=length(p)+.02*sin(p.x*11.+TIME*2.);
 float foam=1.-smoothstep(.012,.087,abs(r-.64-.05*wave));
 float wake=1.-smoothstep(.01,.06,abs(r-.85+.05*wave));
 float arc=smoothstep(.15,.55,abs(p.x+.14*wave));
 ALBEDO=mix(vec3(.045,.18,.26),vec3(.76,.97,1.),max(foam,wake));
 ALPHA=.37*(1.-smoothstep(.12,.59,r))+.65*foam+.4*wake*arc;
}
"""
		var mat=ShaderMaterial.new(); mat.shader=shader; return mat
	if kind=="contact_shadow":
		var shader=Shader.new(); shader.code="""shader_type spatial;
render_mode unshaded,depth_draw_never,cull_disabled;
void fragment(){ float d=length((UV-.5)*2.); ALBEDO=vec3(.055,.09,.055); ALPHA=.25*pow(1.-smoothstep(.15,1.,d),1.6); }
"""
		var mat=ShaderMaterial.new(); mat.shader=shader; return mat
	if kind.begins_with("wood_") or kind.begins_with("roof_") or kind.begins_with("plaster_"):
		var shader=Shader.new(); shader.code="""shader_type spatial;
uniform vec4 tint:source_color;
uniform float wood=0.;
uniform float tile=0.;
varying vec3 p;
void vertex(){p=(MODEL_MATRIX*vec4(VERTEX,1.)).xyz;}
void fragment(){
 float grain=sin(p.y*82.+sin(p.x*3.5+p.z*4.)*2.)*.035;
 float fleck=sin(p.x*123.+p.z*17.)*sin(p.y*93.+p.z*69.)*.012;
 float joint=(1.-smoothstep(.04,.12,UV.y))+smoothstep(.88,.96,UV.y);
 ALBEDO=tint.rgb*(1.+grain*wood+fleck)*(1.-joint*.22*tile); ROUGHNESS=.76;
}
"""
		var mat=ShaderMaterial.new(); mat.shader=shader
		mat.set_shader_parameter("tint",Color(kind.get_slice("_",1))); mat.set_shader_parameter("wood",1. if kind.begins_with("wood_") else 0.); mat.set_shader_parameter("tile",1. if kind.begins_with("roof_") else 0.); return mat
	if kind=="wallpaper":
		var shader=Shader.new(); shader.code="""shader_type spatial;
varying vec3 p; varying vec3 n;
void vertex(){p=(MODEL_MATRIX*vec4(VERTEX,1.)).xyz; n=MODEL_NORMAL_MATRIX*NORMAL;}
void fragment(){float stripes=smoothstep(.38,.44,fract((p.x+p.z)*4.)); ALBEDO=mix(vec3(.38,.52,.53),vec3(.52,.64,.63),stripes); if(abs(n.y)>.7){ALBEDO=vec3(.42,.32,.20);} ROUGHNESS=.95;}
"""
		var mat=ShaderMaterial.new(); mat.shader=shader; return mat
	if kind=="tablecloth":
		var shader=Shader.new(); shader.code="""shader_type spatial;
varying vec3 p;
void vertex(){p=(MODEL_MATRIX*vec4(VERTEX,1.)).xyz;}
void fragment(){ float check=mod(floor(p.x*6.)+floor(p.z*6.),2.); ALBEDO=mix(vec3(.34,.51,.52),vec3(.65,.72,.65),check); ROUGHNESS=1.;}
"""
		var mat=ShaderMaterial.new(); mat.shader=shader; return mat
	return null

var floor_shader: Shader
func interior_floor(extent: Vector2, style: int) -> Material:
	if floor_shader==null:
		floor_shader=Shader.new()
		floor_shader.code="""shader_type spatial;
uniform vec2 extent;
uniform int style;
void fragment(){
 vec2 p=UV*extent;
 vec2 q=abs(fract(p)-.5);
 float edge=max(q.x,q.y);
 float grain=sin(p.x*77.+sin(p.y*8.))*sin(p.y*53.);
 float seam=smoothstep(.467,.5,edge);
 vec3 base;
 if(style==0){
  float band=smoothstep(.395,.432,edge)*(1.-smoothstep(.435,.46,edge));
  base=mix(vec3(.395,.63,.64),vec3(.30,.53,.58),mod(floor(p.x)+floor(p.y),2.)*.38);
  base*=1.-seam*.23+band*.10;
 }else if(style==1 || style==2){
  float diamond=abs(q.x+q.y-.5);
  float stitching=1.-smoothstep(.008,.045,diamond);
  float knot=1.-smoothstep(.03,.07,length(q-vec2(.5,0.)));
  base=style==1 ? vec3(.105,.215,.36) : vec3(.43,.13,.115);
  base*=1.+stitching*.24+grain*.045;
  base=mix(base,vec3(.88,.63,.29),knot*.5);
 }else if(style==3){
  float path=smoothstep(9.,14.,p.y+sin(p.x*1.6)*.3)*(1.-smoothstep(1.7,2.1,abs(p.x-extent.x*.5)));
  base=mix(vec3(.22,.48,.26),vec3(.67,.51,.24),max(path,smoothstep(15.,16.,p.y)));
  base*=1.+grain*.08+sin(p.y*3.+cos(p.x*5.))*.032;
 }else if(style>=5){
  base=vec3(.54,.42,.29);
  if(style==5){base=vec3(.245,.46,.67);}
  if(style==6){base=vec3(.73,.65,.49);}
  if(style==7){base=vec3(.32,.23,.42);}
  if(style==8){base=vec3(.22,.35,.30);}
  if(style==10){base=vec3(.57,.63,.66);}
  if(style==11){base=vec3(.71,.47,.40);}
  float panel=mod(floor(p.x)+floor(p.y),2.);
  base*=1.-seam*.18+panel*.044;
  if(style==6 || style==7){
   vec2 r=p-extent*.5;
   float radius=length(r);
   float icon=min(abs(radius-1.6),abs(radius-.51));
   if(radius>.51 && radius<1.6){icon=min(icon,abs(r.y));}
   base=mix(base,vec3(.90,.84,.67),.62*(1.-smoothstep(.055,.105,icon)));
  }
 }else{
  float grain2=sin(55.*p.x+sin(2.5*p.y)+sin(p.x*31.));
  base=vec3(.67,.435,.235)*(1.-seam*.11+.032*grain2+.042*sin(floor(p.x)*4.));
 }
 ALBEDO=base*(1.+grain*.013);
 ROUGHNESS=style==0 ? .55 : .93;
 SPECULAR=.21;
}
"""
	var mat=ShaderMaterial.new()
	mat.shader=floor_shader
	mat.set_shader_parameter("extent",extent)
	mat.set_shader_parameter("style",style)
	return mat

var soil_shader: Shader

func terrain_finish(texture: Texture2D, extent: Vector2, cave: bool) -> Material:
	# Work in map-local coordinates so rebasing a neighboring route never
	# slides its grain or its pebbles. All maps share a single shader.
	if soil_shader==null:
		soil_shader=Shader.new()
		soil_shader.code="""shader_type spatial;
uniform sampler2D terrain : source_color, filter_linear_mipmap, repeat_disable;
uniform vec2 extent;
uniform float cave;
float hash21(vec2 v) {
 vec3 q=fract(vec3(v.xyx)*vec3(.1031,.1030,.0973));
 q+=dot(q,q.yzx+33.33);
 return fract((q.x+q.y)*q.z);
}
float cloud(vec2 v) {
 vec2 i=floor(v); vec2 f=fract(v); f=f*f*(3.-2.*f);
 return mix(mix(hash21(i),hash21(i+vec2(1.,0.)),f.x),
            mix(hash21(i+vec2(0.,1.)),hash21(i+1.),f.x),f.y);
}
void fragment(){
 vec2 p=UV*extent;
 float broad=cloud(p*1.35);
 float fine=cloud(p*7.5);
 vec2 drift=vec2(fine-.5,cloud(p*8.3+2.)-.5)*.16;
 vec3 col=texture(terrain,UV+drift/extent).rgb;
 float dirt=max(cave,smoothstep(.0,.075,col.r-col.g));
 float fleck=hash21(floor(p*32.));
 float wear=(broad-.5)*.14+(fine-.5)*.08+(fleck-.5)*.053;
 col*=1.+wear*(.55+dirt*.65);
 col*=mix(vec3(.99,1.,.96),mix(vec3(1.,.965,.92),vec3(.975,.99,1.02),cave),dirt);
 // Small scattered chips with a sunlit lip and a darker underside.
 vec2 grid=p*2.35;
 vec2 tile=floor(grid);
 float seed=hash21(tile+43.);
 vec2 offset=vec2(hash21(tile+12.),hash21(tile-22.))*.54+.23;
 vec2 uv=fract(grid)-offset;
 uv.y+=uv.x*(seed-.75)*1.6;
 uv.y*=1.24;
 float radius=.07+.085*hash21(tile+3.);
 float chip=smoothstep(.65,.86,seed)*dirt;
 float shadow=1.-smoothstep(radius-.02,radius+.07,length(uv-vec2(.02,.046)));
 float top=1.-smoothstep(radius-.04,radius+.025,length(uv));
 col*=1.-.28*shadow*chip;
 col=mix(col,col*vec3(1.12,1.14,1.17)+vec3(.055),top*chip*(1.-smoothstep(-.05,.10,uv.y)));
 // Pairs of short, slanted grass blades break up the turf at path edges.
 vec2 tuft=uv*vec2(1.,.8);
 float blade=length(vec2((abs(tuft.x)+tuft.y*.43-.055)*3.2,tuft.y));
 col*=1.+(1.-dirt)*step(.70,seed)*(1.-smoothstep(.06,.16,blade))*(-.15-tuft.y*2.);
 ALBEDO=col; ROUGHNESS=.97; SPECULAR=.13;
}
"""
	var mat=ShaderMaterial.new(); mat.shader=soil_shader
	mat.set_shader_parameter("terrain",texture); mat.set_shader_parameter("extent",extent)
	mat.set_shader_parameter("cave",1. if cave else 0.)
	return mat

func ground(texture: Texture2D) -> Material:
	var shader=Shader.new(); shader.code="""shader_type spatial;
uniform sampler2D flooring:source_color,filter_linear_mipmap;
varying vec3 p;
void vertex(){p=(MODEL_MATRIX*vec4(VERTEX,1.)).xyz;}
void fragment(){
 vec3 base=texture(flooring,UV).rgb;
 float wood=step(base.g*1.09,base.r)*step(base.b*1.4,base.r);
 float grain=sin(p.z*180.+sin(p.x*2.+p.z*.3)*4.)*.025;
 ALBEDO=base*(1.+grain*wood); ROUGHNESS=mix(.92,.56,wood); SPECULAR=.22;
}
"""
	var mat=ShaderMaterial.new(); mat.shader=shader; mat.set_shader_parameter("flooring",texture); return mat
