shader_type spatial;
render_mode cull_disabled;
varying vec3 wp;
void vertex() {
	wp=(MODEL_MATRIX*vec4(VERTEX,1.0)).xyz;
	VERTEX.y+=0.17*sin(VERTEX.x*.42+TIME*.7)+0.08*cos(VERTEX.z*.73-TIME*.95);
}
void fragment(){
	float a=sin(wp.x*.48+wp.z*.31+TIME*.92);
	float b=cos(wp.z*.72-wp.x*.22-TIME*1.26);
	float c=sin(wp.x*1.7+wp.z*1.1+TIME*.8);
	vec3 norm=normalize(vec3(a*.11+c*.035,1.0,b*.11-c*.04));
	NORMAL=normalize((VIEW_MATRIX*vec4(norm,0.0)).xyz);
	float fres=pow(1.0-max(dot(normalize(VIEW),NORMAL),0.0),3.0);
	ALBEDO=mix(vec3(.023,.075,.115),vec3(.16,.28,.40),fres);
	METALLIC=.45;
	ROUGHNESS=.25;
	EMISSION=vec3(.07,.12,.17)*fres*(.8+.2*b)+vec3(.02,.035,.05)*smoothstep(.82,1.0,(a+b+c)*.333);
}
