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
uniform float eruption;
uniform float wind;
uniform float charge;
uniform float river;
uniform float shimmer;
uniform float embers;
uniform highp sampler2D lightTex;
uniform highp sampler2D rimTex;
in vec2 v_texCoord;
out vec4 fragColor;

float hashCell(vec2 p) {
    uint h = (uint(int(p.x))*1597334677u) ^ (uint(int(p.y))*3812015801u);
    h = (h ^ (h >> 16u))*2246822519u;
    h = (h ^ (h >> 13u))*3266489917u;
    return float(h ^ (h >> 16u))*2.32830643654e-10;
}

float noise2(vec2 p) {
    vec2 i = floor(p);
    vec2 f = fract(p);
    f = f*f*(vec2(3.0)-2.0*f);
    return mix(mix(hashCell(i),hashCell(i+vec2(1.0,0.0)),f.x),
               mix(hashCell(i+vec2(0.0,1.0)),hashCell(i+vec2(1.0)),f.x),f.y);
}

float fbm(vec2 p) {
    vec2 q = p;
    float a = 0.52;
    float h = 0.0;
    for (int i = 0; i<5; i++) {
        h += a*noise2(q);
        q = vec2(1.72*q.x-1.13*q.y,1.13*q.x+1.72*q.y)+vec2(3.75);
        a *= 0.5;
    }
    return h;
}

float sat(float a) {
    return clamp(a,0.0,1.0);
}

float sq(float x) {
    return x*x;
}

vec2 unit(float a) {
    return vec2(cos(a),sin(a));
}

float ink(float d, float aa) {
    return 1.0-smoothstep(-aa,aa,d);
}

float glow(float r, float s) {
    return 1.0/(1.0+sq(r/s));
}

float scaleView() {
    return max(1.0/resolution.y,1.12/resolution.x);
}

vec2 view(vec2 pixel) {
    return (pixel-0.5*resolution)*scaleView();
}

vec2 summit(vec2 pixel) {
    return view(pixel)/(0.85+0.34*approach)+vec2(0.279*(travel-0.5),0.091*(altitude-0.5)+0.076);
}
float blast(float t) {
    return 0.31+0.39*eruption+0.45*sq(sq(0.5+0.5*cos(3.0*t-0.24)));
}

vec3 rimEye() {
    float phase = 6.28318530718*fract(time);
    return vec3(0.178*(travel-0.5)+0.026*sin(phase),0.244+0.057*(altitude-0.5),0.147*(approach-0.5));
}
vec4 draw(vec2 uv) {
    vec2 p = summit(uv*resolution);
    float t = 6.2831853*fract(time);
    float power = blast(t);
    vec3 eye = rimEye();
    vec3 slope = (vec3(p,1.0)-eye)/(1.0-eye.z);
    float through = 1.0;
    vec3 c = vec3(0.0);
    float shear = 0.469*(wind-0.43)-0.161;
    vec2 bend = 0.00591*(vec2(fbm(131.0*p+unit(t)),fbm(76.0*p+unit(3.0*t)))-vec2(0.5));
    ivec2 size = ivec2(textureSize(rimTex,0));
    float clipZ = texelFetch(rimTex,clamp(ivec2(uv*vec2(size)),ivec2(0),size-ivec2(1)),0).a;
    if (p.y> -0.223 && abs(p.x)<1.124) {
        for (int i = 0; i<48; i++) {
            float z = 0.686745+float(i)*0.01333;
            if (z>clipZ+0.006665) { break; }
            vec2 pt = eye.xy+slope.xy*(z-eye.z)+bend;
            vec2 uvw = vec2((pt.x-shear*pt.y)/1.024+0.5,(pt.y+0.071)/1.012);
            if (uvw.x<=0.0041 || uvw.y<=0.0041 || uvw.x>=0.9959 || uvw.y>=0.9959) { continue; }
            vec2 f = uvw*128.0-vec2(0.5);
            ivec2 lo = ivec2(f)+ivec2(i%8,i/8)*128;
            vec2 fr = fract(f);
            vec4 a = mix(texelFetch(lightTex,lo,0),texelFetch(lightTex,lo+ivec2(1,0),0),fr.x);
            vec4 b = mix(texelFetch(lightTex,lo+ivec2(0,1),0),texelFetch(lightTex,lo+ivec2(1),0),fr.x);
            vec4 cloud = mix(a,b,fr.y)*sat(0.5+(clipZ-z)/0.01333);
            c += through*cloud.rgb;
            through *= 1.0-cloud.w;
            if (through<0.008) { break; }
        }
    }
    if (through<0.99) {
        vec2 q = p*vec2(31.7,41.1)+vec2(0.71*sin(p.y*16.1-2.0*t),0.661*cos(t+21.3*p.x));
        float a = fbm(q);
        float b = fbm(q+vec2(0.163,-0.21));
        float ridge = sat(0.411+3.17*(a-b));
        float lit = sat((c.x-c.z)*1.27);
        c *= (0.801+0.42*ridge)*(0.851+0.37*a);
        c += vec3(0.491,0.059,0.012)*lit*sq(1.0-ridge);
    }
    float y = max(0.0,p.y);
    float roll = 0.5+0.5*sin(t*5.0+4.0*wind);
    float discharge = 0.5+0.5*cos(5.0*t+1.27*sin(3.0*t)+0.26);
    float flash = sq(sq(sq(sq(discharge))))*charge;
    float flicker = 0.37+0.63*sq(sq(0.5+0.5*sin(41.0*t)));
    float surge = flash*flicker;
    c += vec3(0.913,0.066,0.017)*power*smoothstep(0.86,0.99,clipZ)*glow(length(p*vec2(1.0,0.869)),0.063);
    // A fork propagates through the charged plume.
    if (p.y>0.024 && p.y<0.612 && flash>0.001) {
        float bend = 0.39*sin(2.0*t+0.71);
        float path = 0.051+shear*y+bend*(0.39-y);
        float strike = floor((5.0*t+1.27*sin(3.0*t)+3.40159)*0.15915494);
        float r = 7.03+5.0*fract(strike*0.2);
        float jitter = fbm(vec2(11.6*y,r))-0.478;
        float split = fbm(vec2(51.0*y,2.1*r))-0.49;
        float x = path+0.221*jitter+0.046*split;
        float d = abs(p.x-x);
        float leader = glow(d,0.0016)+0.28*glow(d,0.009);
        for (int j = 0; j<5; j++) {
            float id = float(j);
            float dir = cos(3.14159265*id);
            float drop = 0.487-0.061*id-y;
            float tip = 0.147+0.094*sin(id*12.0+1.82);
            float crawl = noise2(vec2(48.0*drop,19.0*id+r))-0.51;
            float crooked = 0.031*crawl+0.021*sin(drop*76.0+id*2.49)+0.063*split;
            float spread = drop*(0.37+0.51*roll+0.18*id+1.03*sin(id*9.0+roll));
            spread += crooked*smoothstep(0.0,0.041,drop)+2.1*drop*drop;
            float branch = abs(p.x-x+dir*spread);
            float envelope = smoothstep(-0.003,0.006,drop)*(1.0-smoothstep(0.066,0.125+tip,drop));
            leader += envelope*((0.73-0.089*id)*glow(branch,0.00221)+0.07*glow(branch,0.011));
        }
        float energy = surge*smoothstep(0.033,0.167,y)*ink(y-0.495,0.103);
        c += vec3(0.967,0.873,1.39)*energy*(2.89*leader+0.19*glow(d,0.058));
    }
    return vec4(c,through);
}

void main() { fragColor = draw(v_texCoord); }
