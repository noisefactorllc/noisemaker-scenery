#version 300 es
// SPDX-FileCopyrightText: 2026 Noise Factor LLC
// SPDX-License-Identifier: MIT

precision highp float;
precision highp int;
uniform vec2 resolution;
uniform float time;
uniform float travel;
uniform float approach;
uniform float altitude;
uniform float flight;
uniform float wingbeat;
uniform float silkTint;
uniform float lanterns;
uniform float mist;
uniform float ripples;
uniform float motes;
uniform float focus;
uniform highp sampler2D vaporTex;
in vec2 v_texCoord;
out vec4 fragColor;

float hashCell(vec2 p) {
    uint h = (uint(int(p.x))*1597334677u) ^ (uint(int(p.y))*3812015801u);
    h = (h ^ (h >> 16u))*2246822519u;
    h = (h ^ (h >> 13u))*3266489917u;
    return float(h ^ (h >> 16u)) * 2.32830643654e-10;
}

float noise2(vec2 p) {
    vec2 i = floor(p);
    vec2 f = fract(p);
    f = f*f*(vec2(3.0)-2.0*f);
    return mix(mix(hashCell(i),hashCell(i+vec2(1.0,0.0)),f.x),
               mix(hashCell(i+vec2(0.0,1.0)),hashCell(i+vec2(1.0)),f.x),f.y);
}

float fbm(vec2 q) {
    vec2 p = q;
    float a = 0.51;
    float v = 0.0;
    for (int i = 0; i < 6; i++) {
        v += a*noise2(p);
        p = vec2(1.63*p.x-1.25*p.y,1.25*p.x+1.63*p.y)+vec2(8.31,3.17);
        a *= 0.5;
    }
    return v;
}

float sat(float a) { return clamp(a,0.0,1.0); }
float sq(float a) { return a*a; }
vec2 turn(vec2 p, float a) {
    return p*cos(a)+vec2(-p.y,p.x)*sin(a);
}

float polarity(float x) { return 2.0*step(0.0,x)-1.0; }

float phase() { return 6.28318530718*fract(time); }
vec3 camera() {
    float a = phase();
    return vec3(0.179*(travel-0.5)+0.041*sin(2.0*a),0.304+0.091*(altitude-0.5)+0.018*sin(a*3.0),0.413*(approach-0.5));
}
vec3 viewRay(vec2 uv) {
    float t = phase();
    vec2 p = (uv-vec2(0.5))*resolution/min(resolution.y,resolution.x*1.33);
    p = turn(p,0.014*sin(t));
    vec2 yz = turn(vec2(p.y,1.011),-0.231+0.023*(altitude-0.5));
    vec2 xz = turn(vec2(p.x,yz.y),0.051*(travel-0.5)-0.017*sin(t));
    return normalize(vec3(xz.x,yz.x,xz.y));
}

float fourth(float a) { return sq(sq(a)); }
float repeatAt(float v) { return abs(fract(v+0.5)-0.5); }
vec4 orb(vec3 eye, vec3 rd, vec3 p, vec3 rad) {
    vec3 o = (eye-p)/rad;
    vec3 r = rd/rad;
    float a = dot(r,r);
    float b = -dot(o,r)/a;
    vec3 u = o+b*r;
    float disc = 1.0-dot(u,u);
    if (b < 0.0 || disc <= 0.0) { return vec4(0.0,0.0,0.0,120.0); }
    float h = sqrt(disc/a);
    return vec4(normalize((u-r*h)/rad),b-h);
}
vec3 nearest(vec3 eye, vec3 rd, vec3 root, vec3 tip) {
    vec3 axis = tip-root;
    vec3 side = axis-rd*dot(rd,axis);
    float u = sat(dot(eye-root,side)/max(0.00000001,dot(side,side)));
    vec3 t = mix(root,tip,u)-eye;
    float d = dot(t,rd);
    return vec3(length(t-d*rd),u,d);
}

vec2 volumeAt(vec3 p) {
    vec3 q = min(fract(p)*64.0,vec3(63.99991));
    float z = floor(q.z);
    vec2 tile = vec2(z-8.0*floor(z/8.0),floor(z/8.0));
    vec2 coord = q.xy+tile*65.0;
    ivec2 i = ivec2(coord);
    vec2 u = fract(coord);
    vec4 a = mix(texelFetch(vaporTex,i,0),texelFetch(vaporTex,i+ivec2(1,0),0),u.x);
    vec4 b = mix(texelFetch(vaporTex,i+ivec2(0,1),0),texelFetch(vaporTex,i+ivec2(1,1),0),u.x);
    vec4 f = mix(a,b,u.y);
    return mix(f.xz,f.yw,fract(q.z));
}
vec3 moonlight(vec3 rd, float t) {
    vec2 u = rd.xy/max(0.031,rd.z);
    vec2 q = u-vec2(0.231,0.704);
    float r = length(q);
    vec3 c = mix(vec3(0.014,0.094,0.139),vec3(0.089,0.51,0.63),exp(-4.11*r));
    float veil = fbm(u*vec2(4.27,7.61)+vec2(sin(t),cos(t))*0.17);
    c *= 0.61+0.76*veil;
    c += vec3(0.817,1.916,2.461)*(1.0-smoothstep(0.041,0.0435,r))*(0.131+1.27*sq(fbm(q*109.0)));
    return c;
}

// Integrate moonlight through suspended moisture. Overhead gaps in
// the crown project diagonal shafts through the opening over the brook.
vec3 scattering(vec3 eye, vec3 rd, float depth, float t) {
    float farD = min(21.0,depth);
    vec3 axis = normalize(vec3(0.417,0.811,0.31));
    vec3 wind = vec3(0.093*sin(t),0.043*cos(t),0.061*cos(2.0*t));
    float total = 0.0;
    float beam = 0.0;
    for (int i = 0; i<11; i++) {
        float z = 1.29+1.61*float(i);
        if (z>farD) { break; }
        vec3 p = eye+rd*(z+0.59*sat((farD-z)/1.61));
        vec2 gap = p.xz-p.y*axis.xz/axis.y;
        vec2 n = volumeAt(p*vec3(0.081,0.119,0.079)+wind);
        float vapor = sat(0.37+1.27*(n.x-0.39)+0.019*n.y);
        float shafts = noise2(gap*vec2(1.941,0.437)+0.41*wind.xz);
        float spill = smoothstep(0.51,0.81,shafts+0.207*(noise2(gap*vec2(7.97,1.171))-0.5));
        float center = exp(-0.169*sq(p.x-0.57)-0.077*sq(p.z-7.29));
        float width = smoothstep(0.0,1.61,farD-z);
        total += width*vapor*(0.311+0.67*exp(-abs(p.y)*1.17));
        beam += center*width*vapor*spill;
    }
    return (vec3(0.002,0.0097,0.011)*total+vec3(0.057,0.159,0.137)*beam)*(0.31+mist);
}
// Depth-ordered, tapered boughs growing toward the light.
vec4 canopy(vec3 eye, vec3 rd, float t) {
    vec3 color = moonlight(rd,t);
    vec2 plane = rd.xy/max(0.051,rd.z);
    float depth = 91.0;
    vec2 delta = plane-vec2(0.231,0.704);
    float angle = atan(delta.y,delta.x);
    float shaft = noise2(vec2(17.1*angle,2.73+0.271*sin(t)));
    float vapor = fbm(plane*vec2(7.13,9.76)+vec2(0.179*sin(t),0.131*cos(t)));
    float streak = exp(-2.07*length(delta))*smoothstep(-0.1,0.44,-delta.x-0.41*delta.y);
    for (int j = 0; j < 11; j++) {
        float k = float(j);
        float z = 2.771+1.41*k+0.091*k*k;
        float side = polarity(eye.x+rd.x*z/max(0.001,rd.z));
        float id = hashCell(vec2(k,11.0*side));
        float span = 1.986+0.19*k+0.79*id;
        float yaw = -0.039+0.141*sin(k*2.73);
        float top = 2.91+1.11*k;
        if (side > 0.0) { span += smoothstep(0.71,3.0,k)*0.619; }
        // Let the crowns on either side grow toward an opening in the canopy.
        if (side > 0.0) {
            float toLight = 0.231*z-yaw*(0.704*z+0.981);
            float gap = 0.754+0.077*z;
            if (span > toLight-0.411) { span = max(span,toLight+gap); }
            else { span = min(span,toLight-gap); }
        }
        vec3 root = vec3(side*span,-0.71,z);
        float crown = max(top+2.91,1.419*z+2.0);
        vec3 end = root+vec3(side*crown*yaw,crown,0.471*cos(2.1*k));
        vec3 stem = nearest(eye,rd,root,end);
        float radius = (0.169+0.271*id+0.27*exp(-1.31*stem.y*top));
        float knot = 0.079*sin(18.0*stem.y+91.7*id)+0.097*cos(11.13*stem.y+11.91*k)+0.143*noise2(vec2(6.1*stem.y,k));
        radius += knot;
        float gap = stem.x-radius;
        vec3 center = mix(root,end,stem.y);
        float at = stem.z;
        float amount = 1.0;
        vec3 a = mix(root,end,(top+2.91)/crown*(0.241+0.143*id+0.139*cos(k*2.147+side)));
        vec3 b = a+vec3(-side*span*(0.296+0.571*id),-0.411+id*1.793+0.731*sin(k+side*1.81),0.619+id);
        b.x = side*max(0.197,side*b.x);
        if (side>0.0) { b.y -= 0.89; b.x += 0.191; }
        vec3 middle = mix(a,b,0.53)+vec3(0.0,0.461+0.341*sin(4.1*k+side),0.227);
        vec3 first = nearest(eye,rd,a,middle);
        vec3 second = nearest(eye,rd,middle,b);
        vec3 fork = first;
        vec3 branch = mix(a,middle,first.y);
        fork.y *= 0.53;
        if (second.x < first.x) {
            fork = second;
            branch = mix(middle,b,second.y);
            fork.y = 0.53+0.47*second.y;
        }
        float arm = (0.099+0.075*id)*(1.0-0.83*fork.y);
        if (fork.x-arm < gap) {
            center = branch;
            gap = fork.x-arm;
            radius = arm;
            at = fork.z;
            amount = 0.341;
        }
        if (gap > 0.919) { continue; }
        vec3 p = eye+rd*at;
        vec2 q = vec2(p.x+p.z*0.413,p.y);
        float moss = noise2(q*vec2(5.37,3.817));
        float tuft = noise2(q*vec2(21.7,14.31));
        float cover = (0.119+0.141*(1.0-amount))*tuft*(0.29+1.19*sq(moss));
        float tendril = noise2(vec2(q.x*33.7+1.179*sin(q.y*3.71+side+t),q.y*0.67));
        cover += (1.0-amount)*smoothstep(0.0,0.139,center.y-p.y)*0.931*fourth(tendril);
        cover += 0.093*noise2(q*vec2(2.71,5.413))*amount;
        if (gap > cover) { continue; }
        float edge = gap-cover;
        float d = at-sqrt(max(0.0,-edge*(2.0*(radius+cover)+edge)));
        if (d >= depth) { continue; }
        vec3 n = normalize(eye+d*rd-center+vec3(0.001));
        float key = sat(dot(n,normalize(vec3(-side,0.631,1.391)))+0.13);
        float grit = fbm(q*vec2(19.7,2.471));
        vec3 foliage = mix(vec3(0.004,0.009,0.007),vec3(0.211,0.287,0.036),sq(moss));
        float fissure = noise2(q*vec2(53.11,4.151)+vec2(1.841*grit));
        foliage *= (0.131+0.981*sq(tuft)+0.721*grit)*(0.51+1.137*fissure)*(0.191+2.19*sq(key));
        foliage += vec3(0.319,0.659,0.311)*exp(33.0*edge)*sq(tuft)*(0.181+key);
        float leaves = noise2(q*17.1+vec2(0.37*grit));
        foliage += vec3(0.457,0.617,0.193)*sq(tuft)*pow(sat(leaves),4.0)*(0.27+key);
        // Split bark follows the trunk. Rain collects in the grooves,
        // while moss catches the moon along their raised shoulders.
        vec2 bark = vec2(q.x+0.067*grit+0.033*sin(4.1*q.y+id),q.y);
        float seam = noise2(bark*vec2(17.71,1.73));
        float lift = noise2(bark*vec2(73.19,16.33)+vec2(1.37*seam));
        float split = smoothstep(0.041,0.29,abs(seam-0.48)+0.11*(lift-0.5));
        float raised = sq(smoothstep(0.17,0.63,lift+0.21*tuft));
        vec3 rind = vec3(0.063,0.049,0.019)*raised*(0.27+1.37*key);
        foliage = mix(rind,foliage,0.27+0.73*smoothstep(0.21,0.47,moss+0.18*lift));
        foliage *= (0.27+1.19*split)*(0.37+1.17*lift);
        foliage += vec3(0.27,0.319,0.071)*smoothstep(0.51,0.97,moss+0.19*key)*sq(lift)*split;
        float haze = 1.0-exp(-0.069*(d-1.41));
        vec3 fog = vec3(0.031,0.123,0.127)*(0.39+0.73*vapor+0.71*streak);
        depth = d;
        color = mix(foliage,fog,haze);
        if (gap < -0.13) { break; }
    }
    float fog = smoothstep(1.61,19.41,depth);
    float light = exp(-5.1*length(delta))*fog;
    color += vec3(0.111,0.317,0.341)*light*(0.34+0.89*vapor);
    color += vec3(0.117,0.551,0.581)*fog*(0.081+0.411*sq(shaft))*streak;
    color += vec3(0.116,0.314,0.301)*mist*sq(vapor)*exp(-4.71*abs(plane.y-0.151));
    return vec4(color,depth);
}

vec4 draw(vec2 uv) {
    vec3 ray = viewRay(uv);
    vec3 eye = camera();
    float t = phase();
    vec4 woods = canopy(eye,ray,t);
    return vec4(woods.rgb+scattering(eye,ray,woods.a,t),woods.a);
}

void main() { fragColor = draw(v_texCoord); }
