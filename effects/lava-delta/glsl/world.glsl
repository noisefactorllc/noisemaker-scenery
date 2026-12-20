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
uniform float surf;
uniform float sheen;
uniform float twilight;
uniform float incandescence;
uniform float steam;
uniform float ejecta;
uniform highp sampler2D benchTex;
uniform highp sampler2D seaTex;
uniform highp sampler2D mistTex;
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

float wave() { return 6.28318530718*fract(time); }
float bell(float x) { return exp(-x*x); }
float cycle(float s) { return 24.0*fract(s/24.0+0.5)-12.0; }
float cp(float q) { return 6.28318530718*fract(q/24.0); }
vec3 camera() {
    float t = wave();
    return vec3(2.371+2.471*(approach-0.5)+0.237*cos(2.0*t),3.117+1.611*altitude,24.0*fract(travel));
}
vec3 viewRay(vec2 uv) {
    float t = wave();
    float tall = 1.0-smoothstep(0.61,1.51,resolution.x/resolution.y);
    vec2 p = (uv-vec2(0.5))*resolution/min(resolution.y,1.217*resolution.x);
    p = turn(p,0.0071*sin(t*2.0+1.61));
    vec2 yz = turn(vec2(p.y,1.031-0.207*tall),0.237+0.107*tall+0.09*(altitude-0.5)+0.051*sin(t));
    vec2 xz = turn(vec2(p.x,yz.y),0.193+0.271*(approach-0.5)+0.071*sin(2.0*t));
    return normalize(vec3(xz.x,yz.x,xz.y));
}

float tile(vec2 p, vec2 count) {
    vec2 l = floor(p);
    vec2 f = fract(p);
    f *= f*(vec2(3.0)-2.0*f);
    vec2 a = l-count*floor(l/count);
    vec2 b = a+vec2(1.0);
    b -= count*floor(b/count);
    return mix(mix(hashCell(a),hashCell(vec2(b.x,a.y)),f.x),
               mix(hashCell(vec2(a.x,b.y)),hashCell(b),f.x),f.y);
}
float weather(vec2 p, float size) {
    vec2 k = vec2(size);
    vec2 u = p*(size/24.0);
    return tile(u,k)*0.549+tile(u*2.0,k*2.0)*0.271+tile(u*4.0,k*4.0)*0.131+tile(u*8.0,k*8.0)*0.049;
}

vec4 terrain(vec2 p) {
    float xx = -9.571+abs(p.x+9.571);
    vec2 q = vec2(clamp(xx*40.0+383.5,0.0,766.99),fract(p.y/24.0)*960.0-0.5);
    vec2 w = fract(q);
    int i = (int(floor(q.x))+768)%768;
    int j = (i+1)%768;
    int a = (int(floor(q.y))+960)%960;
    int b = (a+1)%960;
    vec4 u = mix(texelFetch(benchTex,ivec2(i,a),0),texelFetch(benchTex,ivec2(j,a),0),w.x);
    vec4 v = mix(texelFetch(benchTex,ivec2(i,b),0),texelFetch(benchTex,ivec2(j,b),0),w.x);
    return mix(u,v,w.y);
}

vec4 ocean(vec2 p) {
    vec2 q = vec2(fract(p.x/24.0)*640.0-0.5,fract(p.y/24.0)*640.0-0.5);
    vec2 w = fract(q);
    int i = (int(floor(q.x))+640)%640;
    int j = (i+1)%640;
    int a = (int(floor(q.y))+640)%640;
    int b = (a+1)%640;
    vec4 u = mix(texelFetch(seaTex,ivec2(i,a),0),texelFetch(seaTex,ivec2(j,a),0),w.x);
    vec4 v = mix(texelFetch(seaTex,ivec2(i,b),0),texelFetch(seaTex,ivec2(j,b),0),w.x);
    return mix(u,v,w.y);
}

float height(vec2 p) {
    float y = -1.0;
    if (p.x < 6.0) { y = terrain(p).x; }
    if (y > 1.37 || p.x < -1.7) { return y; }
    return max(y,ocean(p).x);
}
float trace(vec3 eye, vec3 ray) {
    if (ray.y>0.031) { return 211.0; }
    float d = 0.117;
    float previous = d;
    for (int i = 0; i < 109; i++) {
        vec3 p = eye+d*ray;
        if ((p.y > 4.17 && ray.y > 0.0) || d > 37.1) { break; }
        float diff = p.y-height(p.xz);
        if (diff < 0.0) {
            for (int k = 0; k < 7; k++) {
                float m = 0.5*(previous+d);
                vec3 q = eye+m*ray;
                if (q.y < height(q.xz)) { d = m; } else { previous = m; }
            }
            return d;
        }
        previous = d;
        d += clamp(diff*0.241,0.019+0.0031*d,1.31+0.037*d);
    }
    return 211.0;
}
vec3 evening(vec3 ray) {
    vec2 p = ray.xy/max(ray.z,0.23);
    float t = wave();
    vec2 c = vec2(p.x*0.411,p.y)*4.11+vec2(0.14*cos(t),0.11*sin(t));
    float cloud = fbm(c*1.391+vec2(17.0,7.0));
    float veil = fbm(c*5.71+vec2(9.0*cloud));
    float cover = smoothstep(0.29,0.57,cloud*0.731+veil*0.29);
    float gap = 0.001+0.029*smoothstep(0.19,0.77,cloud);
    float ribbon = bell((ray.y-0.007)*33.71);
    vec3 west = vec3(2.11,0.113,0.013)*ribbon*(0.31+0.911*twilight);
    vec3 sky = vec3(0.023,0.111,0.351)*(0.617+1.09*twilight);
    vec3 vapor = mix(vec3(0.151,0.063,0.077),vec3(0.003,0.009,0.057),smoothstep(0.33,0.61,cloud));
    vapor += vec3(0.023,0.089,0.264)*sq(veil);
    vec3 col = mix(sky*(1.0-0.87*ribbon)+west,vapor,cover*smoothstep(gap-0.019,gap+0.017,ray.y));
    vec2 q = p-vec2(0.211,0.117);
    float disc = 1.0-smoothstep(0.011,0.013,length(q));
    float moon = disc*smoothstep(0.011,0.0127,length(q+vec2(0.003,-0.0031)));
    col += (vec3(1.971,2.47,3.711)*moon+vec3(0.057,0.081,0.19)*bell(length(q)*39.31))*(1.0-0.87*cover);
    float coast = 0.27*max(-p.x-0.11,0.0)*(0.311+0.53*fbm(vec2(p.x*7.717,0.317)));
    float smoke = smoothstep(0.0,0.003,coast-p.y);
    float g = fbm(vec2(9.13*p.x,3.1+47.17*p.y));
    vec3 headland = vec3(0.021,0.017,0.043)+vec3(1.217,0.091,0.003)*bell((p.y-coast*0.53-0.011*(g-0.51))*171.11)*smoothstep(0.23,0.71,g)*veil;
    float streak = fbm(vec2(p.x*31.3,7.31+p.y*41.11));
    float slit = bell((p.y-coast*0.27-0.009*streak)*281.0);
    headland += vec3(0.059,0.067,0.113)*g;
    headland += vec3(1.371,0.157,0.017)*slit*smoothstep(0.39,0.691,streak);
    col += vec3(0.077,0.141,0.331)*sq(streak)*smoothstep(0.061,0.17,p.y)*veil;
    col *= 0.59+0.717*g;
    return mix(col,headland,smoke);
}
vec3 lava(float heat) {
    float h = heat*(0.477+0.877*incandescence);
    return vec3(5.117*sq(h)+1.411*h,0.511*h*h*h+0.319*sq(h),0.041*sq(sq(h)));
}
vec3 basalt(vec3 p, vec3 ray, vec4 field, float d) {
    vec2 s = p.xz;
    float e = 0.021+0.00131*d;
    vec2 shift = vec2(e,0.0);
    vec4 a = terrain(s+shift);
    vec4 b = terrain(s-shift);
    vec4 c = terrain(s+shift.yx);
    vec4 g = terrain(s-shift.yx);
    vec3 n = normalize(vec3(b.x-a.x,2.0*e,g.x-c.x));
    float aug = cp(s.y);
    float grain = tile(s*71.0,vec2(1704.0));
    float rough = weather(s,191.0);
    float solid = smoothstep(0.041,0.27,field.y);
    vec3 r = reflect(ray,n);
    float fres = 0.051+0.711*pow(1.0-sat(dot(n,-ray)),3.711);
    float anis = bell((r.x-0.21)*1.71)*bell((r.y-0.331)*6.11);
    float moon = pow(sat(dot(r,normalize(vec3(0.51,0.37,1.0)))),131.1);
    float pin = pow(sat(dot(r,normalize(vec3(-0.51,0.671,1.0)))),51.0);
    float ao = smoothstep(-0.147,0.041,field.x-0.25*(a.x+b.x+c.x+g.x));
    vec3 cool = vec3(0.071,0.133,0.293);
    vec3 rock = vec3(0.004,0.007,0.011)*(0.41+0.47*rough+0.491*grain);
    rock += cool*(0.071+fres)*smoothstep(-0.171,0.491,r.y)*sheen;
    rock += sheen*(vec3(0.047,0.111,0.311)*anis+vec3(2.611,3.371,5.11)*(moon+0.131*pin))*(0.331+0.711*grain);
    float fire = 0.25*(a.y+b.y+c.y+g.y);
    vec3 bounce = lava(fire)*0.139+vec3(0.419,0.037,0.011)*(0.41+0.71*n.y)*terrain(s+vec2(0.117,0.161)).y;
    float h = field.y*(0.841+0.317*grain+0.141*rough);
    vec2 q = vec2(p.x+p.y*0.37,abs(cycle(p.z))+p.y*0.81);
    float pebble = fbm(q*29.71);
    float steep = 1.0-smoothstep(0.021,0.711,n.y);
    float exposed = 1.0-smoothstep(0.21,0.791,field.y);
    float micro = tile(s*(1145.0/24.0),vec2(1145.0));
    float crack = bell(11.0*(pebble-0.49));
    float grainy = sat(0.27+0.83*pebble+0.219*micro);
    rock *= 0.13+1.311*grainy;
    rock += vec3(0.077,0.113,0.19)*crack*sq(rough)*sheen;
    rock += vec3(0.031,0.041,0.081)*steep*pebble*pebble;
    float crust = sat(1.0-1.67*smoothstep(0.59,0.91,pebble+0.191*exposed));
    h *= mix(0.391,1.0,crust);
    vec2 face = vec2(p.x*7.71+sin(aug)*13.71,p.y+2.0*fract(time));
    float thread = tile(face*vec2(3.0,2.0),vec2(91.0,4.0));
    float rim = smoothstep(0.07,0.51,field.w)*steep;
    h += (0.39*thread-0.081)*rim;
    bounce += vec3(0.471,0.061,0.003)*rim*sq(rough);
    rock += vec3(0.071,0.101,0.157)*sheen*sq(rough)*bell(r.y*5.37);
    h = max(0.0,h);
    h += 0.317*bell((field.y-0.511)*10.3)*pow(grainy,3.71);
    return rock*ao*(1.0-0.871*solid)+lava(h)+bounce;
}
vec3 water(vec3 p, vec3 ray, vec4 field, float depth) {
    vec2 s = p.xz;
    vec4 h = ocean(s);
    float e = 0.016+0.0017*depth;
    vec2 v = vec2(e,0.0);
    float x = ocean(s-v).x-ocean(s+v).x;
    float y = ocean(s-v.yx).x-ocean(s+v.yx).x;
    vec3 n = normalize(vec3(x,2.0*e,y));
    vec3 r = reflect(ray,n);
    float fres = 0.017+0.911*pow(1.0-sat(dot(n,-ray)),3.17);
    float crest = smoothstep(0.0,0.411,p.y);
    vec3 body = mix(vec3(0.001,0.009,0.031),vec3(0.003,0.113,0.149),crest);
    float light = bell((r.y-0.147)*7.17);
    vec3 sky = vec3(0.013,0.037,0.099)+vec3(0.331,0.411,0.611)*light;
    sky += vec3(0.419,0.101,0.049)*bell(21.0*r.y)*twilight;
    vec3 col = mix(body,sky,fres);
    float dist = max(-field.z,0.0);
    float wake = bell(0.791*dist);
    float foam = smoothstep(0.531,0.91,0.671*h.w+h.z*0.49+0.57*wake+0.311*(tile(s*73.0,vec2(1752.0))-0.5));
    vec3 milk = vec3(0.279,0.417,0.671)*(0.19+0.91*h.z);
    col = mix(col,milk,foam);
    float reflection = smoothstep(0.11,0.731,-r.x)*bell(dist*0.411);
    float contact = sq(sat(1.0-dist*0.33));
    float shore = min(abs(cycle(p.z-3.19)),abs(cycle(p.z-15.51)));
    shore = min(shore,min(abs(cycle(p.z-5.89)),abs(cycle(p.z-18.11))));
    float ripple = tile(11.0*s+vec2(0.71*sin(wave()),0.511*cos(wave())),vec2(264.0));
    float fire = bell(0.711*shore)*contact;
    col += vec3(1.871,0.329,0.059)*fire*sat(0.13+foam+0.61*reflection)*incandescence;
    col += vec3(0.079,0.121,0.217)*sq(ripple)*sq(h.z);
    col += vec3(0.151,0.311,0.571)*smoothstep(0.37,0.79,h.z)*foam;
    float froth = smoothstep(0.531,0.731,ripple)*smoothstep(0.541,0.711,h.z+0.19*h.w);
    col += vec3(0.39,0.51,0.711)*froth*(0.217+0.731*wake);
    col += vec3(0.91,0.127,0.041)*(reflection+0.17*wake)*field.w;
    return col;
}

vec4 clouds(vec2 p) {
    vec2 uv = fract(p)*512.0;
    ivec2 a = ivec2(floor(uv));
    ivec2 b = (a+ivec2(1))%ivec2(512);
    vec4 x = texelFetch(mistTex,a,0);
    vec4 y = texelFetch(mistTex,ivec2(b.x,a.y),0);
    vec4 z = texelFetch(mistTex,ivec2(a.x,b.y),0);
    vec4 w = texelFetch(mistTex,b,0);
    vec2 f = fract(uv);
    return mix(mix(x,y,f.x),mix(z,w,f.x),f.y);
}
vec2 impact(float id) {
    if (id < 0.5) { return vec2(0.77,3.19); }
    if (id < 1.5) { return vec2(3.671,5.89); }
    if (id < 2.5) { return vec2(0.411,15.51); }
    return vec2(3.511,18.11);
}
vec3 plumes(vec3 eye, vec3 ray, vec4 src) {
    float t = wave();
    vec3 light = src.rgb;
    if (ray.y>0.691 || steam<0.001) { return light; }
    // Rotate the traversal as each vent moves behind the camera. Its
    // farther copy must keep its position in the compositing order.
    int wrapped = 4;
    for (int k = 0; k < 4; k++) {
        wrapped -= int(floor((impact(float(k)).y-eye.z+6.0)/24.0));
    }
    for (int i = 0; i < 8; i++) {
        float id = float((wrapped+3-i%4)%4);
        vec2 origin = impact(id);
        float z = 24.0*fract((origin.y-eye.z+6.0)/24.0)-6.0+24.0*(1.0-floor(float(i)*0.25));
        float center = z/max(0.11,ray.z);
        if (center+5.0 < 0.0 || center-6.0 > src.a || center > 29.0) { continue; }
        vec3 start = vec3(eye.x-origin.x,eye.y,-z);
        float variance = 0.19*sin(id*3.31+2.0*t);
        float height = 3.71+variance+2.311*fract(id*0.5);
        float opacity = 1.0-smoothstep(14.0,28.1,center);
        if (abs(start.x+ray.x*center)>7.73) { continue; }
        for (int j = 0; j < 11; j++) {
            float k = float(j);
            float d = center+(5.0-k)*0.473;
            if (d>src.a || d<0.11) { continue; }
            vec3 p = start+ray*d;
            if (p.y < -0.41 || p.y > height) { continue; }
            float lift = sat(p.y/height);
            float wind = -0.27*p.y+0.237*sin(p.y*2.1-t+id)*lift;
            float x = p.x-wind;
            float radius = 0.841+0.911*lift;
            float dist = length(vec2(x,p.z*0.91))/radius;
            if (dist>1.73) { continue; }
            vec2 uv = vec2(x*0.141+p.z*0.047+id*0.397,p.y*0.123+p.z*0.061-fract(time));
            vec4 q = clouds(uv+vec2(0.031*sin(1.17*p.y+id-t),0.0));
            float density = 0.19*q.x+0.511*q.z+0.311*q.w;
            float falloff = (1.0-smoothstep(0.21,1.0,lift))*smoothstep(-0.41,0.331,p.y);
            float puff = smoothstep(0.271,0.571,density-0.311*sq(dist)+0.131*falloff);
            float a = puff*falloff*opacity*steam*0.813*smoothstep(2.171,6.931,center);
            a *= smoothstep(0.0,0.481,src.a-d)*smoothstep(0.17,2.1,d);
            float edge = bell(9.71*(density-0.511));
            vec3 gray = vec3(0.191,0.231,0.379)*(0.137+0.91*q.y+0.317*edge);
            float hot = exp(-lift*3.131-0.61*dist)*(0.43+0.69*q.w);
            vec3 glow = vec3(5.111,0.937,0.21)*hot*incandescence;
            light = mix(light,gray+glow,a);
        }
    }
    return light;
}
vec4 draw(vec2 uv) {
    vec3 eye = camera();
    vec3 ray = viewRay(uv);
    float d = trace(eye,ray);
    vec3 col = vec3(0.0);
    if (d > 99.0) {
        col = evening(ray);
        if (ray.y < 0.001) {
            vec3 seaColor = mix(vec3(0.007,0.021,0.071),vec3(0.019,0.019,0.063),0.61*sat(-ray.x));
            col = mix(seaColor,col,smoothstep(-0.001,0.001,ray.y));
        }
    } else {
        vec3 p = eye+d*ray;
        vec4 a = terrain(p.xz);
        if (p.x < 6.0 && a.x>=ocean(p.xz).x) {
            col = basalt(p,ray,a,d);
        } else {
            col = water(p,ray,a,d);
        }
        vec3 fog = vec3(0.031,0.041,0.093);
        col = mix(col,fog,1.0-exp(-0.019*max(0.0,d-3.71)));

    }
    if (ray.y < -0.0001 && d > 12.0) {
        float dist = eye.y/max(0.007,-ray.y);
        vec2 point = eye.xz+ray.xz*dist;
        float t = wave();
        float shear = tile(vec2(point.x*0.67,point.y*0.5),vec2(12.0));
        float flicker = sin(0.891*point.x+cp(point.y)*11.0+3.0*t+2.37*shear);
        float swell = sin(1.731*point.x+cp(point.y)*4.0+2.0*t+1.19*flicker);
        float glitter = 0.291+0.711*tile(vec2(0.73*point.x,point.y*3.0),vec2(72.0));
        float light = sq(sat(0.27+0.531*swell+0.21*flicker))*glitter;
        vec3 waterline = vec3(0.011,0.039,0.099)+vec3(0.131,0.211,0.39)*light;
        waterline += vec3(0.231,0.023,0.007)*bell(0.711*max(point.x-3.17,0.0))*sq(light);
        waterline = mix(waterline,vec3(0.019,0.041,0.091),smoothstep(37.0,131.0,dist));
        float mainland = 1.0-smoothstep(-0.341,1.91,point.x);
        waterline = mix(waterline,vec3(0.041,0.037,0.093),mainland*0.817);
        float a = smoothstep(14.0,34.0,d)*smoothstep(0.0,0.003,-ray.y);
        col = mix(col,waterline,a);
    }
    float visible = mix(d,211.0,smoothstep(32.0,37.0,d));
    return vec4(plumes(eye,ray,vec4(col,visible)),visible);
}

void main() { fragColor = draw(v_texCoord); }
