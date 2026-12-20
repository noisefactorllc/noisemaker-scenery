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
uniform float twist;
uniform float lightning;
uniform float sunbreak;
uniform float wind;
uniform float focus;
uniform float motes;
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

vec3 camera() {
    float t = 6.28318531*fract(time);
    return vec3(0.41*(travel-0.5)+0.073*sin(2.0*t),1.61+0.4*(altitude-0.5)+0.04*sin(3.0*t),0.86*(approach-0.5));
}
vec3 viewRay(vec2 uv) {
    float t = 6.28318531*fract(time);
    vec2 plane = (uv-vec2(0.5))*resolution/min(resolution.y,resolution.x*1.42);
    plane = turn(plane,0.019*sin(t)+0.007*cos(3.0*t));
    vec2 yz = turn(vec2(plane.y,0.986),-0.107+0.039*(altitude-0.5)+0.014*sin(2.0*t));
    vec2 xz = turn(vec2(plane.x,yz.y),0.081*(travel-0.5)-0.028*cos(t)+0.254*(1.0-smoothstep(0.637,1.32,resolution.x/resolution.y)));
    return normalize(vec3(xz.x,yz.x,xz.y));
}
float pulse(float phase) {
    float p = abs(fract(phase+0.5)-0.5);
    return exp(-187.0*p)+0.57*exp(-371.0*abs(p-0.021));
}
float strike() {
    return lightning*(pulse(fract(time)-0.002)+0.81*pulse(fract(time)-0.639));
}

// Roll a ridged octave field along each ring in a frame that revolves about the vortex.
float cumulus(vec2 q) {
    vec2 p = q;
    float v = 0.0;
    float amp = 0.51;
    for (int i = 0; i < 6; i++) {
        float density = noise2(p);
        v += amp*(1.0-abs(density*1.61-0.72));
        p = turn(p,0.71)*2.16+vec2(14.0,31.0);
        amp *= 0.5;
    }
    return v;
}
float cloudNoise(vec2 p, float t) {
    float large = fbm(p*0.41+vec2(cos(t),sin(t))*0.34);
    float shape = cumulus(p+vec2(1.91*large));
    float towers = cumulus(p*2.83+vec2(0.61*large,shape*1.51));
    return shape*0.74+0.38*towers-0.713;
}

// Project nested, tilted volumes. The toroidal leading edge curls under the shelf.
vec4 anvil(vec2 s, float t, float level, vec4 bg) {
    vec2 mid = vec2(-0.289+0.087*level,0.329+0.118*level);
    vec2 extent = vec2(0.21+0.153*level,0.091+0.035*level);
    vec2 u = turn(s-mid,-0.104-0.041*level)/extent;
    float d = length(u);
    if (d > 1.69) { return bg; }
    float r = length(u*vec2(1.0,0.89));
    float roll = t+0.47*level;
    vec2 local = turn(u,roll+0.62*r);
    float p = fbm(local*3.7+vec2(13.8*level));
    float wrinkled = r+0.46*(p-0.52);
    vec2 v = local*5.21+vec2(wrinkled*2.61+1.21*level,13.1*level);
    float gas = cloudNoise(v,roll);
    float puff = cumulus(v*3.43+vec2(1.67*gas,0.31*wrinkled));
    gas += 0.69*(puff-0.679);
    float ring = wrinkled-0.866+0.18*gas;
    float a = 1.0-smoothstep(0.064,0.31,ring-0.38*gas);
    float curl = sqrt(sat(1.0-sq(ring*4.12)));
    float rim = smoothstep(-0.71,0.79,u.x+0.21*level);
    float billow = noise2(11.0*v+vec2(3.0*gas));
    float glow = sat(0.49+gas*1.42+0.37*p-0.16*billow);
    vec3 teal = mix(vec3(0.18,0.213,0.176),vec3(0.083,0.186,0.216),level*0.48);
    float lobe = sat(0.34-ring*2.69+gas*1.17)*curl;
    vec3 light = vec3(0.012,0.023,0.029)*(0.83+gas*1.6+0.51*p);
    light += teal*(0.13+0.96*rim)*(0.074+2.01*lobe)*sq(glow);
    light += vec3(0.018,0.126,0.128)*(0.26+0.73*rim)*exp(-11.0*abs(ring+0.37))*(0.61+gas);
    light *= 0.72+0.29*level+0.36*billow;
    float underside = smoothstep(0.006,0.31,ring+0.11-0.36*gas);
    float occlusion = 0.87-0.38*underside+0.19*sq(sat(0.47+0.39*u.x+1.81*gas));
    light *= 0.56+0.73*puff;
    vec3 silver = vec3(0.046,0.074,0.064)*sat(1.0+2.1*gas);
    light += silver*sqrt(sat(1.0-abs(ring)*4.9))*sq(sat(0.43+1.26*u.x));
    return vec4(mix(bg.rgb,light*occlusion,a),max(bg.a,a));
}

vec3 funnel(vec2 s, vec3 bg, float t) {
    float h = s.y+0.043;
    float drift = (twist-0.5)*0.074;
    float center = -0.447+drift+0.14*h+0.823*h*h;
    center += (0.003+0.021*h)*sin(24.0*h+2.0*t)+0.01*sin(9.0*h-3.0*t);
    float radius = max(0.012,0.012+0.176*h+1.68*h*h*h);
    radius *= 0.69+0.62*twist;
    float x = (s.x-center)/radius;
    if (abs(x) > 1.89 || h < -0.018 || h > 0.468) { return bg; }
    float optical = 0.0;
    vec3 sum = vec3(0.0);
    // Tangential advection and rising turbulent core, integrated front to back.
    float wave = log(max(0.047,h+0.068))*4.21;
    float striation = wave*6.3-3.0*t-1.9*x+0.89*noise2(s*71.0);
    float rib = sat(0.5+0.49*sin(striation));
    for (int i = 0; i < 17; i++) {
        float z = -1.39+0.16*float(i);
        float r = length(vec2(x,z));
        if (r > 1.61) { continue; }
        float a = atan(z,x)+0.56*wave-2.0*t;
        vec2 q = vec2(cos(a),sin(a))*r;
        vec2 p = q*2.43+vec2(0.174*wave,1.21*wave);
        float mass = noise2(p);
        float cloud = cumulus(p*2.23+vec2(mass*1.46));
        float spiral = 0.104*sin(striation+q.x*0.81+cloud*1.27);
        float depth = 0.89-r+0.48*(mass-0.47)+0.59*(cloud-0.69)+spiral;
        float density = smoothstep(-0.141,0.24,depth);
        if (density < 0.001) { continue; }
        float side = sat(0.44+0.56*x+0.91*(mass-0.48)+0.39*(cloud-0.68)-0.29*z);
        float weight = density*(1.0-optical);
        float visibility = exp(-2.9*max(depth,0.0));
        float shade = 0.133+sq(side)*visibility*(0.22+1.47*cloud*cloud);
        shade *= 0.74+0.55*rib+0.21*noise2(19.0*p);
        vec3 smoke = mix(vec3(0.291,0.21,0.146),vec3(0.117,0.139,0.138),smoothstep(0.01,0.27,h));
        smoke += vec3(0.194,0.137,0.084)*sq(sat(x));
        sum += weight*smoke*shade;
        optical += weight;
        if (optical > 0.996) { break; }
    }
    float fade = smoothstep(-0.012,0.041,h)*(1.0-smoothstep(0.276,0.438,h));
    return mix(bg,bg*(1.0-optical)+sum,fade);
}

vec4 draw(vec2 uv) {
    float t = 6.28318531*fract(time);
    vec3 ray = viewRay(uv);
    vec2 s = ray.xy/max(0.24,ray.z);
    if (s.y < -0.153) { return vec4(0.12,0.154,0.16,1.0); }
    vec2 q = turn(s,0.16)*vec2(2.43,5.61);
    vec2 v = q+vec2(cos(t)*0.21,0.17*sin(t));
    float billow = cloudNoise(v*1.29,t);
    float rain = fbm(vec2(29.0*(s.x-s.y*0.31),s.y*3.1)+vec2(sin(t)*0.57,cos(t)));
    float light = sat(0.26+0.79*s.x+0.41*rain+billow);
    vec3 gold = vec3(2.7,1.37,0.391)*(0.36+sunbreak);
    vec3 col = mix(vec3(0.068,0.109,0.139),vec3(0.21,0.23,0.21),sq(light));
    float solar = length((s-vec2(0.89,0.071))*vec2(0.741,1.41));
    col += gold*(1.16+rain)*exp(-6.7*solar);
    float curtain = smoothstep(-0.46,0.239,s.x)*(1.0-smoothstep(0.53,0.74,s.x));
    float ceiling = 0.097+0.21*(1.0-sq(s.x-0.16))+0.27*billow;
    float line = s.y-ceiling+0.1;
    float solid = smoothstep(-0.191,0.034,line+0.061*rain);
    vec3 anvilColor = vec3(0.023,0.038,0.048)*(1.0+1.73*billow);
    anvilColor += vec3(0.029,0.161,0.161)*sq(sat(0.51+1.78*billow))*exp(-6.1*abs(line));
    anvilColor += vec3(0.053,0.065,0.069)*sq(sat(0.44+billow+0.43*rain))*smoothstep(0.161,0.74,s.x);
    col = mix(col,anvilColor,solid);
    col = mix(col,vec3(0.083,0.099,0.103)*(0.16+1.51*rain*rain),curtain*(1.0-solid)*rain);
    float cloudBase = 0.129+0.126*billow+0.079*sin(s.x*4.61)+0.23*sq(s.x);
    float bill = cloudNoise(4.17*v+vec2(16.4),t);
    float front = s.y-cloudBase+0.054*bill+0.039*rain;
    float shelf = smoothstep(-0.053,0.044,front);
    vec3 bank = vec3(0.018,0.029,0.036)*(1.29+2.81*bill+0.39*rain);
    bank += vec3(0.051,0.114,0.123)*(1.21+1.91*bill)*exp(-11.0*abs(front-0.099))*sq(sat(0.46+billow+0.57*rain));
    bank += vec3(0.096,0.063,0.041)*smoothstep(0.52,0.91,s.x);
    col = mix(col,bank,shelf*(1.0-smoothstep(0.061,0.246,front)));
    float veil = noise2(vec2(223.0*(s.x-0.29*s.y)+sin(t),14.0*s.y+cos(t)));
    col += vec3(0.047,0.062,0.074)*curtain*(1.0-shelf)*rain*sq(veil);
    vec4 storm = vec4(col,0.0);
    for (int k = 0; k < 3; k++) {
        storm = anvil(s,t,2.0-float(k),storm);
    }
    col = funnel(s,storm.rgb,t);
    float hills = fbm(vec2(s.x*17.0,56.0));
    float haze = 1.0-smoothstep(-0.002,0.001,s.y+0.044-0.023*hills);
    col = mix(col,vec3(0.094,0.119,0.143)*(0.76+0.43*hills),haze);
    vec2 foot = (s-vec2(-0.447+0.074*(twist-0.5),-0.039))*vec2(5.0,14.0);
    float grit = fbm(foot*vec2(4.11,1.76)+vec2(sin(t*2.0),cos(t)));
    float roll = fbm(vec2(foot.x*11.6,foot.y*4.51+0.51*sin(t))+vec2(grit*2.84));
    float dust = exp(-1.46*dot(foot,foot))*smoothstep(0.09,0.58,grit+0.33*roll);
    col = mix(col,vec3(0.89,0.509,0.234)*(0.074+0.33*sq(grit)+1.04*sq(roll)),dust);
    float flash = exp(-3.7*length(s-vec2(0.51,0.174)));
    col += vec3(0.21,0.31,0.53)*strike()*flash;
    return vec4(col,1.0);
}

void main() { fragColor = draw(v_texCoord); }
