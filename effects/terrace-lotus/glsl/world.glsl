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
uniform highp sampler2D landTex;
uniform highp sampler2D sightTex;
uniform highp sampler2D canopyTex;
uniform highp sampler2D riceTex;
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

float sat(float a) { return clamp(a,0.0,1.0); }

vec2 turn(vec2 p, float a) {
    return p*cos(a)+vec2(-p.y,p.x)*sin(a);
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
vec3 viewRay(vec2 uv) {
    float mobile = 1.0-smoothstep(0.571,1.57,resolution.x/resolution.y);
    vec2 film = (uv-vec2(0.5))*resolution/max(min(resolution.y,resolution.x*1.21),resolution.x*0.513);
    vec2 yz = turn(vec2(film.y,0.981-0.119*mobile),0.221+0.173*(altitude-0.5)+0.061*mobile);
    vec2 xz = turn(vec2(film.x,yz.y),0.174*(glide-0.5)-0.037*mobile);
    return normalize(vec3(xz.x,yz.x,xz.y));
}
vec3 sunriseDir() {
    return normalize(vec3(-0.226+0.017*cos(season()),0.031+0.057*sunrise,1.0));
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

vec4 profile(int i,float f,int row) {
    vec3 a = texelFetch(landTex,ivec2(i,row),0).xyz;
    vec3 b = texelFetch(landTex,ivec2(i+1,row),0).xyz;
    return vec4(mix(a.xy,b.xy,f),(b.x-a.x)*(638.0/1.497)/a.y,mix(a.z,b.z,f));
}
// In each interval g is affine in z. Clip against the water level and
// the raised outer edge separately. Crossing a boundary under the cap
// gives the vertical face, even if it is thinner than a texel.

float reflectedGrade(vec3 p,vec2 bearing) {
    vec2 wind = vec2(cos(season()),sin(season()));
    float grad = noise2(p.xz*vec2(11.71,39.331)-wind*0.271)-0.5;
    float rip = (0.013+0.023*ripples)/(1.0+p.z*0.081);
    return max(0.0001,-bearing.y+rip*grad);
}
vec3 morning(vec3 ray) {
    vec3 sun = sunriseDir();
    float t = season();
    float y = max(0.0,ray.y);
    float v = sat(dot(ray,sun));
    float heat = 0.47+0.71*sunrise;
    vec3 rose = mix(vec3(0.319,0.311,0.313),vec3(0.939,0.371,0.139)*heat,pow(v,13.0));
    vec3 sky = mix(rose,vec3(0.139,0.137,0.251),smoothstep(0.053,0.489,y));
    vec2 p = ray.xz/(0.117+y);
    p += vec2(0.113*sin(t),0.189*cos(t));
    float a = hills(p*vec2(0.913,1.791));
    float b = hills(p*vec2(3.37,5.631)+0.537*vec2(a));
    float cover = smoothstep(0.497,0.623,a*0.693+b*0.307+0.091*(clouds-0.6))*smoothstep(0.033,0.213,y);
    vec3 vapor = mix(vec3(0.061,0.041,0.071),vec3(0.493,0.211,0.139),pow(v,11.0));
    sky = mix(sky,vapor*(1.53-b),cover*0.811);
    sky += vec3(0.583,0.341,0.169)*pow(v,97.0)*(1.0-cover*0.81);
    sky += vec3(9.71,4.31,1.31)*exp(-max(0.0,1.0-v)*37391.0);
    return sky;
}
vec3 tint(vec3 c,vec3 ray,float z) {
    float v = sat(dot(ray,sunriseDir()));
    float veil = 1.0-exp(-z*(0.00317+0.00467*mist));
    vec3 haze = mix(vec3(0.117,0.157,0.241),vec3(0.273,0.173,0.171),pow(v,13.0));
    return mix(c,haze,veil)+vec3(0.23,0.071,0.021)*pow(v,427.0)*veil;
}
// The humidity field moves in world space. Integrate up to the nearest
// solid, weighting the last slice by the length actually in view.
vec3 valley(vec3 color,vec3 eye,vec3 ray,float depth) {
    if (depth<20.1 || ray.y>0.073 || ray.y< -0.391) { return color; }
    vec2 bearing = ray.xy/ray.z;
    float column = clamp(639.5+bearing.x*(638.0/1.497),0.0,1278.999);
    int ix = int(column);
    float path = 0.0;
    float light = 0.0;
    float t = season();
    float trans = 1.0;
    for (int j = 0; j<12; j++) {
        int row = 278+17*j;
        vec4 a = texelFetch(landTex,ivec2(ix,row),0);
        vec4 b = texelFetch(landTex,ivec2(ix+1,row),0);
        vec4 h = mix(a,b,fract(column));
        float z = h.y;
        float part = sat(0.5+(depth-z)/(0.123*z));
        if (part<=0.0) { break; }
        vec2 p = eye.xy+bearing*z;
        float g = p.x-0.117*z;
        float height = 3.613-0.067*z+0.049*abs(g)+0.431*sin(0.211*g-0.171*z);
        height += 1.713*(h.w-0.5);
        float thin = mix(0.141,0.939,h.w);
        vec2 curl = vec2(p.x*0.917+0.571*sin(t),p.y*2.911+0.119*z+cos(t));
        if (abs(p.y-height)>thin*2.71+0.211) { continue; }
        float tuft = noise2(curl+vec2(h.w*2.31));
        float dy = (p.y-height+0.411*(tuft-0.5))/thin;
        float amount = bell(dy)*part*smoothstep(0.417,0.741,h.w+0.31*(tuft-0.5));
        float ground = smoothstep(-0.139,1.19,p.y-h.x*terrace());
        float ribbon = bell((p.x+8.31+0.107*z)/7.17)+0.81*bell((p.x-0.431*z)/7.31);
        amount *= (0.037+1.11*ribbon)*(0.771+0.21*sin(0.311*z+0.571*g));
        float absorb = amount*(0.063+0.511*mist)*ground;
        path += trans*absorb;
        light += trans*absorb*sat(0.571+0.271*dy+0.511*(tuft-0.5));
        trans *= 1.0-absorb;
    }
    float forward = pow(sat(dot(ray,sunriseDir())),19.0);
    vec3 scatter = mix(vec3(0.17,0.167,0.207),vec3(0.581,0.331,0.209),forward);
    return color*trans+scatter*(0.63*path+light);
}
vec3 sedges(vec3 col,vec3 eye,vec2 dir,vec4 hit) {
    vec3 outColor = col;
    if (hit.x>=14.97 || dir.y> -0.117) { return col; }
    float first = (hit.x-3.81)/0.063;
    int endRow = int(floor(first));
    float lod = 1.0-smoothstep(8.31,14.97,hit.x);
    for (int j = -2; j<6; j++) {
        if (j>=4 && hit.x>11.0) { break; }
        int row = endRow-j;
        if (row<0 || row>=192 || (j<0 && hit.y>0.5)) { continue; }
        float z = 3.81+0.063*float(row);
        vec2 p = eye.xy+z*dir;
        float slot = (p.x-0.013*sin(float(row)*31.713))/0.061+256.0;
        int ix = int(floor(slot));
        if (ix<0 || ix>=512) { continue; }
        vec4 stalk = texelFetch(riceTex,ivec2(ix,row),0);
        if (stalk.y<0.001) { continue; }
        float y = p.y-stalk.x;
        float opacity = 1.0;
        if (j<0) {
            y = 2.0*hit.w*terrace()-p.y-stalk.x;
            opacity = 0.287;
        }
        float u = y/stalk.y;
        if (u<0.0 || u>=1.0) { continue; }
        float s = (fract(slot)-0.5)*0.061-stalk.z*u*u;
        float side = min(0.019,stalk.y*0.411)*u*(1.59-0.59*u);
        float d = min(abs(s),abs(abs(s)-side));
        float foot = max(0.001,z/resolution.y);
        float r = (0.0051+0.0041*stalk.w)*(1.0-u);
        float alpha = sat((r-d)/foot+0.5)*sat(2.0*r/foot);
        alpha *= smoothstep(0.0,0.931,stalk.y/foot)*lod*opacity;
        alpha *= 1.0-smoothstep(4.51,5.99,first-float(row));
        vec3 leaf = mix(vec3(0.009,0.013,0.003),vec3(0.279,0.233,0.071),u*stalk.w);
        outColor = mix(outColor,leaf,alpha);
    }
    return outColor;
}
vec3 paddies(vec3 eye,vec3 ray,vec2 bearing,vec4 hit,float across,vec4 tree) {
    vec3 p = eye+vec3(bearing,1.0)*hit.x;
    vec3 sun = sunriseDir();
    float z = hit.x;
    float rough = hills(p.xz*vec2(6.731,5.17));
    float foot = z/max(1.0,-ray.y*resolution.y);
    float blade = mix(noise2(p.xz*61.97+p.y*vec2(33.21,77.1)),0.5,smoothstep(0.011,0.071,foot));
    rough = mix(rough,0.5,smoothstep(0.07,0.41,foot));
    float green = sat(0.19+0.93*rough+0.731*(blade-0.5));
    vec3 moss = mix(vec3(0.007,0.006,0.003),vec3(0.089,0.081,0.031),green)*(0.551+0.801*foliage);
    if (hit.y>1.5) { moss *= vec3(0.611,0.431,0.461); }
    moss *= 0.469+0.831*blade;
    moss += vec3(0.009,0.006,0.006);
    float land = smoothstep(0.21,0.671,orchard(p.xz)+0.53*(blade-0.5));
    float knoll = length((p.xz-vec2(3.97,14.3))*vec2(0.87,1.19));
    float damp = noise2(p.xz*vec2(3.31,4.17)+vec2(p.y*19.0));
    if (hit.y>1.5) {
        float rim = smoothstep(0.81,1.19,p.y/terrace()-hit.w+0.437*damp);
        moss *= (0.63+0.791*damp);
        moss += vec3(0.037,0.051,0.011)*rim;
    }
    vec3 color = moss;
    if (hit.y<0.5 && z<31.0 && land<0.997) {
        float t = season();
        vec2 wind = vec2(cos(t),sin(t));
        float wave = noise2(p.xz*7.713+wind*0.49)-0.5;
        float up = reflectedGrade(p,bearing);
        float rip = (0.013+0.023*ripples)/(1.0+z*0.081);
        vec3 refl = normalize(vec3(bearing.x+rip*wave,up,1.0));
        vec3 env = vec3(0.0);
        if (across<387.0) {
            float range = across-z;
            env = mix(vec3(0.041,0.031,0.023),tint(vec3(0.021,0.017,0.019),refl,range),smoothstep(0.0,3.1,range));
        }
        if (tree.w<0.0) {
            env = tint(tree.rgb,refl,max(0.0,-tree.w-z));
        } else if (across>=387.0) {
            env = morning(refl);
        }
        float f = 0.447+0.517*pow(sat(1.0+ray.y),3.17);
        float rim = 0.761+0.239*smoothstep(0.0,0.071,hit.z);
        vec3 silt = vec3(0.041,0.021,0.019)*(0.49+rough);
        vec3 water = mix(silt,env,f)*(0.753+0.33*shimmer);
        water = mix(water,vec3(0.051,0.057,0.061),0.033);
        water += vec3(0.007,0.006,0.004)*(0.73+0.5*rough);
        water *= mix(vec3(1.051,1.0,0.971),vec3(1.079,1.0,0.881),sat(-ray.y));
        float forward = pow(sat(dot(refl,sun)),13.0);
        float sunpath = bell((bearing.x+0.23)*3.71);
        water += vec3(0.497,0.289,0.109)*forward+vec3(0.239,0.127,0.067)*sunpath*smoothstep(6.9,14.3,z);
        float d = hit.w;
        float line = p.x+0.631*p.z+0.211*sin(1.317*p.z)+hashCell(vec2(d,71.1))*3.81;
        float div = abs(fract(line*0.219)-0.5)*4.566;
        float split = (1.0-smoothstep(0.039,0.039+0.91*foot,div))*step(0.17,hashCell(vec2(d,47.1)))*(1.0-smoothstep(16.7,23.0,z));
        color = mix(moss*0.59,water,rim*(1.0-split));
    }
    if (z>17.0) {
        float v = hills(p.xz*vec2(0.307,0.291));
        float c = hills(p.xz*0.091);
        vec3 plants = mix(vec3(0.007,0.013,0.009),vec3(0.061,0.039,0.023),v);
        float column = clamp(639.5+bearing.x*(638.0/1.497),0.0,1278.99);
        int i = int(column);
        float row = log2(z/2.93)*96.0;
        int j = min(int(row),767);
        vec4 a = profile(i,fract(column),j);
        vec4 b = profile(i,fract(column),j+1);
        float slope = terrace()*(b.x-a.x)/(b.y-a.y);
        float descent = max(0.001,-bearing.y);
        float share = descent/(descent+max(0.0,slope));
        float track = pow(sat(dot(vec3(ray.x,-ray.y,ray.z),sun)),27.0);
        // The local slope projects each level onto a fraction of a
        // pixel in the distance. Average over its projected width.
        float slopeX = mix(a.z,b.z,fract(row))*terrace();
        float divisor = max(0.041,descent+slope);
        float projected = z/(resolution.y*terrace())*length(vec2(slopeX*descent,slope))/divisor;
        float value = mix(a.x,b.x,fract(row));
        float phase = value+(p.y/terrace()-value)*slope/divisor;
        float ratio = 0.51*share;
        float thin = max(0.09,projected*0.67);
        float wavelet = abs(fract(phase-0.259)-0.5);
        float strip = 1.0-smoothstep(0.5*ratio-thin,0.5*ratio+thin,wavelet);
        strip = mix(strip,ratio,smoothstep(0.123,0.511,projected));
        float gleam = 0.011+(0.091+0.067*v+0.157*track)*strip;
        vec3 avg = plants+vec3(1.0,0.641,0.41)*gleam;
        float distant = max(smoothstep(0.13,0.46,projected),smoothstep(19.0,31.0,z));
        color = mix(color,avg,distant);
        color = mix(color,plants,smoothstep(19.0,37.0,z)*smoothstep(0.539,0.697,c));
        color = mix(color,plants,smoothstep(55.0,109.0,z));
    }
    vec3 scrub = mix(vec3(0.004,0.009,0.003),vec3(0.061,0.057,0.013),rough*blade*2.0);
    if (hit.y>1.5) {
        float soil = noise2(vec2(p.x*21.71+p.z*31.71,p.y*63.1));
        scrub = mix(scrub,vec3(0.069,0.049,0.023)*(0.231+0.721*soil),0.79);
    }
    float track = p.x+7.49-0.53*(p.z-9.1)+0.351*sin(p.z*1.97);
    float path = (1.0-smoothstep(0.097,0.179,abs(track)+0.047*blade))*(1.0-smoothstep(11.37,12.3,z));
    scrub = mix(scrub,vec3(0.099,0.063,0.031)*(0.571+0.819*rough),path);
    color = mix(color,scrub,land*(0.911+0.089*rough)*(1.0-0.63*smoothstep(24.1,39.7,z)));
    color *= 0.491+0.509*smoothstep(0.31,0.79,knoll);
    return tint(sedges(color,eye,bearing,hit),ray,z);
}

vec4 draw(vec2 uv) {
    vec3 eye = camera();
    vec3 ray = viewRay(uv);
    vec2 bearing = ray.xy/ray.z;
    vec4 data = texelFetch(sightTex,ivec2(uv*vec2(textureSize(sightTex,0))),0);
    vec4 hit = vec4(data.xyz,data.z);
    if (data.y==0.0) { hit.w = floor((eye.y+bearing.y*hit.x)/terrace()+0.5); }
    vec4 trees = texelFetch(canopyTex,ivec2(uv*vec2(textureSize(canopyTex,0))),0);
    if (trees.w>0.0) { return vec4(valley(tint(trees.rgb,ray,trees.w),eye,ray,trees.w),1.0); }
    if (hit.y<0.0) { return vec4(morning(ray),1.0); }
    return vec4(valley(paddies(eye,ray,bearing,hit,data.w,trees),eye,ray,hit.x),1.0);
}

void main() { fragColor = draw(v_texCoord); }
