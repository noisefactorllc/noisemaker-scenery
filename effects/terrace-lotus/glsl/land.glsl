#version 300 es
// SPDX-FileCopyrightText: 2026 Noise Factor LLC
// SPDX-License-Identifier: MIT

precision highp float;
precision highp int;
uniform vec2 resolution;
uniform float time;
uniform float glide;
uniform float altitude;
uniform float sunrise;
uniform float mist;
uniform float ripples;
uniform float foliage;
uniform float clouds;
uniform float shimmer;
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

float season() { return 6.28318530718*fract(time); }
float bell(float a) { return exp(-a*a); }
float hills(vec2 q) {
    float a = noise2(q);
    vec2 v = vec2(q.x*1.623+q.y*1.217,q.x*1.217-q.y*1.623);
    float b = noise2(v+vec2(7.1,11.9));
    float c = noise2(q*4.139+vec2(3.81,2.93));
    float d = noise2(v*4.133+vec2(17.73,3.71));
    return 0.521*a+0.271*b+0.139*c+0.069*d;
}
vec3 camera() {
    float t = season();
    return vec3(3.71*(glide-0.5)+0.27*sin(t),7.231+1.97*(altitude-0.5)+0.107*cos(t),0.0);
}

float rowZ(float i) {
    return 2.93*exp(i*0.007220283131);
}
float terrace() { return 0.147; }
float orchard(vec2 p) {
    float shoulder = length((p-vec2(-8.189,9.359))*vec2(0.269,0.371));
    float divide = length((p-vec2(-4.511,15.931))*vec2(0.531,0.401));
    float ridge = length((p-vec2(10.119,14.171))*vec2(0.351,0.459));
    float c = min(shoulder,min(divide,ridge));
    float forest = abs(p.y-53.27-3.37*sin(0.371*p.x))*0.379;
    forest = min(forest,abs(p.y-34.11-0.17*p.x)*0.419);
    float v = noise2(p*1.81)-0.5;
    return 1.0-smoothstep(0.911,1.037,min(c,forest)+0.219*v);
}

// The foreground spur separates two tributaries. Farther upstream a
// second ridge catches the light across a shadowed bend of the gorge.
float highland(vec2 p) {
    float x = p.x;
    float z = p.y;
    vec2 st = p*vec2(0.199,0.177);
    float slow = noise2(st*0.671+vec2(-31.1,7.871))-0.5;
    float meander = noise2(st*1.3+vec2(9.191,0.631))-0.5;
    float ox = x+0.411*slow+0.231*meander+0.171*sin(z*0.891+0.411*x);
    float oz = z-0.517*meander-0.251*sin(x*1.27-z*0.361);
    float rise = smoothstep(3.7,15.1,z);
    float bend = (ox+5.81-0.061*oz-0.31*sin(z));
    float drawdown = 1.27*bell(bend/2.717)*rise;
    float contour = 5.13-0.163*oz+0.18*slow+0.081*meander+0.031*sin(oz*1.39+0.613*ox)+0.013*sin(2.61*ox-1.837*oz);
    float spur = 1.91*bell((ox-4.311-0.143*oz-0.47*sin(0.481*oz))/6.589)*bell((oz-15.31)/7.719);
    float west = 1.381*bell((ox+19.13-0.217*oz)/7.71)*bell((oz-17.27)/11.31);
    float field = contour+spur+west-drawdown-0.173;
    field -= 0.319*bell((ox+0.617*oz-7.11)/2.737)*bell((oz-11.17)/4.771);
    vec2 delta = vec2(ox-4.11-0.221*(oz-14.3)+0.571*sin(oz*0.7),oz-14.3);
    float flank = 4.431-0.217*length(delta*vec2(1.197,0.69))+0.161*delta.x;
    flank += 0.159*slow+0.087*meander+0.021*sin(oz*1.39+0.613*ox)+0.011*sin(2.61*ox-1.837*oz);
    flank -= 0.37*bell((ox-1.27+0.231*(oz-14.3))/2.619)*bell((oz-8.3)/3.43);
    field = mix(field,flank,smoothstep(-8.9,0.19,ox-0.317+0.127*oz)*(1.0-smoothstep(15.0,19.0,z)));
    float rest = 1.0-smoothstep(0.53,1.671,length((p-vec2(3.97,14.3))*vec2(0.931,1.11)));
    field = mix(min(field,4.329),4.351,rest);
    // Vary the cut spacing before quantisation. The derivative with
    // respect to elevation stays positive, preserving the uphill order.
    float stagger = 0.077*sin(field*7.793+0.311*ox-0.139*oz)+0.021*sin(field*11.33-0.391*ox);
    return field+0.173*orchard(p)+stagger*(1.0-rest)*smoothstep(0.0,0.173,4.351-field);
}
float upland(vec2 p) {
    float z = p.y;
    float x = p.x;
    float crest = 0.0;
    if (z>71.0) {
        float slope = abs(x/z+0.051);
        float peak = 0.027+0.139*smoothstep(0.11,1.09,slope);
        float fog = hills(p*0.013);
        crest = (peak+0.11*(fog-0.539)+0.031*(hills(p*0.047)-0.5))*z;
        if (z>=171.0) { return crest; }
    }
    float r = sin(z*0.069+1.911);
    float gorge = (x-0.227*z-5.117*r)/(12.11+z*0.271);
    float high = hills(p*vec2(0.021,0.033));
    float shelf = -2.371+0.039*z+0.097*abs(x)-4.91*bell(gorge*1.419);
    shelf += 4.79*(high-0.53)+0.671*(noise2(p*0.151)-0.5)+0.091*(noise2(p*0.379)-0.5);
    shelf += 1.91*sin(z*0.153+0.081*x+high);
    shelf -= 1.937*bell((z-38.0)*0.091);
    float inner = 0.517-0.169*(z-25.0)-0.14*x;
    inner += (high-0.5)*2.17+0.49*(noise2(p*0.131)-0.5)+0.17*(noise2(p*0.331)-0.5);
    float join = smoothstep(-25.0,5.0,x+0.197*z-0.45*(z-29.0));
    shelf = mix(inner,shelf,max(join,smoothstep(39.0,51.0,z)));
    return mix(shelf,crest,smoothstep(71.0,171.0,z));
}
float surface(vec2 p) {
    if (p.y<18.7) { return highland(p); }
    if (p.y>35.0) { return upland(p); }
    return mix(highland(p),upland(p),smoothstep(18.7,34.9,p.y));
}
// For a given bearing both a primary ray and its water reflection
// stay in one vertical section. Interpolate heights within that section.
vec4 draw(vec2 pixel) {
    float z = rowZ(floor(pixel.y));
    float x = (pixel.x-640.0)*(1.497/638.0);
    vec2 p = vec2(camera().x+x*z,z);
    float v = surface(p)/terrace();
    float grass = noise2(p*vec2(2.39,1.971));
    float cloud = 0.0;
    int row = int(pixel.y);
    if (row>=278 && row<=465 && (row-278)%17==0) {
        vec2 drift = vec2(sin(season()),cos(season()));
        cloud = hills(p*vec2(0.117,0.437)+0.679*drift);
        cloud += 0.239*(noise2(p*vec2(0.871,0.71)-drift)-0.5);
    }
    return vec4(v,z,grass,cloud);
}

void main() { fragColor = draw(gl_FragCoord.xy); }
