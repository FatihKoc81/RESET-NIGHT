shader_type spatial;
render_mode unshaded, blend_mix, cull_disabled, depth_draw_never, shadows_disabled;
uniform bool wet = false;
uniform bool mist = false;
uniform bool interior = false;
varying float opacity;
varying vec3 shade;
void vertex(){
	vec3 eye=CAMERA_POSITION_WORLD;
	vec3 seed=MODEL_MATRIX[3].xyz;
	float phase=fract(TIME*0.14+INSTANCE_CUSTOM.x);
	vec3 at=mod(seed+vec3(TIME*.26, TIME*.065, -TIME*.17)-eye,vec3(26.,7.,26.))-vec3(13.,3.5,13.)+eye;
	float radius=mix(.010,.027,INSTANCE_CUSTOM.y);
	if(wet){
		at.y=0.04+phase*.13;
		radius=mix(.05,.14,phase);
	}
	if(mist){
		at.y=0.12+INSTANCE_CUSTOM.z*.72;
		radius=mix(.20,.62,INSTANCE_CUSTOM.y);
	}
	float dist=distance(at,eye);
	opacity=smoothstep(1.3,3.2,dist)*(1.-smoothstep(9.,13.,dist))*sin(3.14159*phase)*step(0.04,at.y);
	if(interior){opacity*=0.55;}
	shade=wet?vec3(.57,.72,.85):(mist?vec3(.42,.49,.56):vec3(.84,.76,.61));
	MODELVIEW_MATRIX=VIEW_MATRIX;
	VERTEX=at+INV_VIEW_MATRIX[0].xyz*VERTEX.x*radius+INV_VIEW_MATRIX[1].xyz*VERTEX.y*radius*(mist?.35:1.);
}
void fragment(){
	float r=length(UV-vec2(.5))*2.;
	float core=1.-smoothstep(.08,1.,r);
	ALBEDO=shade;
	ALPHA=opacity*core*(mist?.13:(wet?.35:.38));
}
