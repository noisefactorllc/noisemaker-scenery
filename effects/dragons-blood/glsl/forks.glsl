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
uniform float spread;
uniform float wind;
uniform float veil;
uniform float resin;
uniform float sunset;
uniform float focus;
uniform float motes;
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
    return vec3(0.11+1.91*(travel-0.5),1.53+0.71*(altitude-0.5)+0.057*sin(3.0*t),2.26*(approach-0.5)+0.27*sin(2.0*t));
}

vec3 viewRay(vec2 uv) {
    vec2 film = (uv-vec2(0.5))*resolution/min(resolution.y,resolution.x*1.32);
    vec2 yz = turn(vec2(film.y,0.923),-0.039+0.03*(altitude-0.5));
    vec2 xz = turn(vec2(film.x,yz.y),0.213*(travel-0.5)+0.02);
    return normalize(vec3(xz.x,yz.x,xz.y));
}

float plateau(vec2 p) {
    float z = p.y;
    float edge = 4.06+0.69*sin(p.y*0.571)+0.91*sin(p.y*0.24+0.6);
    return 0.041-0.057*p.x+0.086*sin(p.x*0.76+z*0.81)+0.069*cos(z*0.49)-3.91*smoothstep(edge,edge+1.3,p.x);
}
float karst(vec2 p) {
    float x = p.x-0.19-0.071*p.y-0.41*sin(p.y*0.69+0.73);
    float bank = smoothstep(0.26,1.21,abs(x));
    float small = noise2(p*11.0);
    float rock = noise2(p*vec2(1.56,1.11)+vec2(0.116*small));
    float shelf = noise2(p*3.67);
    float crack = smoothstep(0.12,0.36,abs(rock-0.42));
    float fall = smoothstep(0.0,7.4,max(-p.x-16.3,p.y-26.3));
    return plateau(p)-7.11*fall+0.019*small+0.081*shelf+bank*(0.093*rock+0.27*crack+0.061*small+0.089*shelf)*smoothstep(0.51,1.91,distance(p,vec2(-2.86,7.53)));
}

vec3 spoke(float a) { return vec3(cos(a),0.0,sin(a)); }

// A fork has a shared parent endpoint. Alternating radial and angular
// splits distribute leaf rosettes across the dome rather than on its rim.
vec4 junction(float path, float theta, float id, float stages, float t, float rest) {
    if (path < 0.5) { return vec4(spoke(theta)*0.34+vec3(0.091,1.21+0.23*sin(4.1*theta),0.0),0.27); }
    float depth = floor(log2(path)+0.001);
    float h = (depth+1.0)/(stages+1.0);
    float node = path;
    float alpha = theta;
    float outward = 0.0;
    for (int j = 0; j < 4; j++) {
        float k = depth-float(j);
        if (k < 0.5) { break; }
        float signX = 4.0*fract(node*0.5)-1.0;
        float a = hashCell(vec2(node,id+1.0));
        if (k == 1.0) { alpha += signX*(0.069+0.061*a); }
        if (k == 2.0) { outward += signX*(0.32+0.40*a)*min(1.0,0.61+0.23*(depth-2.0)); }
        if (k == 3.0) { alpha += signX*(0.047+0.035*a); }
        if (k == 4.0) { outward += signX*(0.17+0.21*a); }
        node = floor(node*0.5);
    }
    float roll = hashCell(vec2(id+2.0,path));
    float r = 0.34+2.39*(1.0-pow(max(0.0,1.0-h),1.45))+outward+0.16*roll;
    r *= 0.81+0.26*mix(spread,0.56,rest)+0.12*sin(theta*3.0);
    float rise = 1.34+2.46*h+0.71*sq(h)-0.093*sq(r)*h+0.23*roll;
    float sway = 0.136*wind*h*h*sin(t*2.0+theta*0.91)+0.021*sin(3.0*t+theta*7.0)*h;
    vec3 pos = vec3(0.11+sway*(1.0-rest),rise,0.0)+spoke(alpha+0.15*sin(3.1*h+theta))*r;
    return vec4(pos,0.236*exp(-1.39*h)+0.013);
}

// Paired endpoints and their radii, followed by the projected bounds.
vec4 draw(vec2 pixel) {
    float t = fract(time)*6.28318531;
    float rest = step(3.0,pixel.x);
    float i = floor(pixel.y);
    float tree = 0.0;
    vec2 site = vec2(-2.86,7.53);
    float scale = 1.0;
    float arms = 16.0;
    float count = 50.0;
    float stages = 4.0;
    if (i >= 800.0 && i < 1034.0) {
        tree = 1.0;
        i -= 800.0;
        site = vec2(2.56,16.81);
        scale = 0.77;
        arms = 9.0; count = 26.0; stages = 3.0;
    } else if (i >= 1034.0 && i < 1242.0) {
        tree = 2.0;
        i -= 1034.0;
        site = vec2(-5.16,18.2);
        scale = 0.73;
        arms = 8.0; count = 26.0; stages = 3.0;
    } else if (i >= 1242.0) {
        i -= 1242.0;
        tree = 3.0+floor(i/84.0);
        i -= (tree-3.0)*84.0;
        float rnd = hashCell(vec2(tree,55.0));
        site = vec2(-12.7+2.74*(tree-3.0)+0.53*rnd,12.61+1.91*(tree-3.0)+1.9*rnd);
        scale = 0.31+0.28*rnd;
        arms = 6.0; count = 14.0; stages = 2.0;
    }
    if (tree > 8.0) { return vec4(0.0); }
    float k = floor(i/count);
    float j = i-count*k;
    float id = 31.0*tree+k;
    float a = hashCell(vec2(id,7.0));
    float b = hashCell(vec2(id,13.0));
    float theta = (k+0.41*a)*6.28318531/arms+1.23*tree;
    vec3 root = vec3(site.x,plateau(site)+0.21,site.y);
    if (tree == 0.0) { root.y -= 0.11; }
    vec3 base = spoke(theta)*(0.39+0.14*a)+vec3(0.0,0.267+0.31*b,0.0);
    vec4 start = vec4(base,0.32);
    vec4 end = junction(0.0,theta,id,stages,t,rest);
    if (j == 0.0) {
        end = vec4(spoke(theta)*(1.13+0.51*a)+vec3(0.0,0.086*b,0.0),0.21);
        start = vec4(base,0.33);
    } else if (j == 1.0) {
        start = vec4(spoke(theta)*(1.13+0.51*a)+vec3(0.0,0.086*b,0.0),0.21);
        end = vec4(spoke(theta+0.113)*(2.13+0.71*b)+vec3(0.0,-0.46,0.0),0.081);
    } else if (j >= 3.0) {
        float leaves = exp2(stages);
        float first = count-leaves;
        float path = j-2.0;
        if (j >= first) { path = j-first+leaves; }
        start = junction(floor(path*0.5),theta,id,stages,t,rest);
        end = junction(path,theta,id,stages,t,rest);
        if (j >= first) {
            float r = 0.39+0.143*a+0.146*(4.0-stages);
            start = vec4(end.xyz+vec3(0.0,0.11,0.0),-r);
            end = vec4(start.xyz,r);
        }
    }
    // Different exposures to prevailing wind give the smaller trees a lean.
    if (tree > 0.5) {
        float lean = 0.28*cos(tree*7.16);
        float shape = 0.79+0.17*hashCell(vec2(79.0,tree));
        start.x += lean*start.y;
        end.x += lean*end.y;
        start.y *= shape;
        end.y *= shape;
    }
    start = vec4(root+scale*start.xyz,scale*start.w);
    end = vec4(root+scale*end.xyz,scale*end.w);
    if (j == 0.0) { end.y = mix(end.y,karst(end.xz),0.43); }
    if (j == 1.0) {
        start.y = mix(start.y,karst(start.xz),0.43);
        end.y = min(end.y,karst(end.xz)-0.13);
    }
    // Bind grain and resin to the undeformed endpoints, including the joins.
    if (pixel.x > 4.0) { return end; }
    if (pixel.x > 3.0) { return start; }
    if (pixel.x < 1.0) { return start; }
    if (pixel.x < 2.0) { return end; }
    vec3 p = start.xyz-camera();
    vec3 q = end.xyz-camera();
    vec2 r = vec2(abs(start.w)*1.66/max(0.03,p.z-abs(start.w)));
    vec2 w = vec2(end.w*1.66/max(0.03,q.z-end.w));
    return vec4(min(p.xy/p.z-r,q.xy/q.z-w),max(p.xy/p.z+r,q.xy/q.z+w));
}

void main() { fragColor = draw(gl_FragCoord.xy); }
