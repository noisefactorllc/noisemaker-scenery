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
uniform float breeze;
uniform float opening;
uniform float sunlight;
uniform float hover;
uniform float flutter;
uniform float pollen;
uniform float focus;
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

float magnification() {
    float ratio = resolution.x/resolution.y;
    float frame = min(max(1.12,ratio)/1.76,1.0);
    return frame*(0.92+0.17*approach);
}

vec2 flower() {
    return vec2(0.39+0.066*(breeze-0.5),-0.231+0.017*sin(12.566371*fract(time)));
}

vec2 thorax(float t) {
    return flower()+vec2(-0.575-0.119*hover,0.355+0.107*hover+0.019*sin(8.0*t));
}

// Ease the camera into the swept envelope of the wings, independent
// of the current beat, so the framing follows the bee without jitter.
float protect(float x, float limit) {
    return min(x,limit)-0.045*sq(max(0.0,1.0-abs(x-limit)/0.18));
}

vec2 meadow(vec2 pix) {
    float t = 6.2831853*fract(time);
    float mag = magnification();
    vec2 track = vec2(0.149*(travel-0.5),0.069*(altitude-0.5));
    vec2 anchor = thorax(t);
    float lift = 0.345+0.064*flutter-0.102*hover+0.013*sin(7.0*t);
    track.x = anchor.x+protect(track.x-anchor.x,0.88/mag-0.548);
    track.y = anchor.y-protect(anchor.y-track.y,0.5/mag-lift);
    return view(pix)/mag+track;
}

// A curved stalk is tangent to the opening turn of an Archimedean spiral.
// Test both turns and the tip to keep the contour continuous across the angle wrap.
vec3 fiddle(vec3 base, vec2 v, float size, float softness, float id) {
    vec2 p = v/size;
    if (abs(p.x)>2.56 || p.y>1.88) { return base; }
    float s = min(0.0,p.y);
    float bend = 1.0+0.47*sin(s*0.9)-0.302*sin(s*1.65);
    float ds = length(vec2(p.x-bend,max(0.0,p.y)));
    float a = atan(p.y,p.x+1e-8);
    float r = length(p);
    float turn = a;
    if (a<0.0) { turn += 6.2831853; }
    float u = turn;
    if (abs(r-(1.0-0.076*turn))>abs(r-(0.522478-0.076*turn))) { u += 6.2831853; }
    float dr = r-(1.0-0.076*u);
    float spiral = abs(dr);
    float x = p.x-bend;
    float phi = 8.0*s;
    if (spiral<ds) { x = dr; phi = 8.0*u-0.304*u*u; }
    float core = length(p-vec2(0.04495,0.0));
    float dist = min(min(spiral,ds),core);
    float barb = 0.5+0.5*sin(phi*3.17+id)*smoothstep(0.29,0.43,r);
    float fuzz = noise2(p*21.0+vec2(id));
    float fiber = noise2(p*6.6);
    float width = 0.142+0.036*barb+0.093*sq(fuzz)+0.027*fiber;
    float soft = softness/size;
    float n = x/width;
    float lit = -0.548*n;
    if (spiral<ds) { lit = n*sin(a-0.58); }
    float coreK = smoothstep(0.29,0.448,r);
    dist = mix(core,dist,coreK);
    float outD = dist-width;
    float mask = ink(outD,soft);
    lit = mix((p.y-0.5*p.x)/width,lit,coreK);
    float edge = glow(outD+0.058,0.078+soft*0.26);
    vec3 fern = mix(vec3(0.005,0.009,0.001),vec3(0.143,0.165,0.011),smoothstep(-0.18,1.0,lit+0.54*fiber));
    fern += vec3(0.307,0.162,0.013)*edge*(0.29+sq(fuzz)+0.43*fiber)*smoothstep(-0.77,0.91,lit);
    fern += vec3(0.047,0.022,0.005)*sq(fiber);
    return mix(base,fern,smoothstep(-1.03,-0.19,v.y)*mask*(1.0-smoothstep(1.63,1.88,p.y))*(1.0-smoothstep(2.22,2.56,abs(p.x))));
}

vec3 thicket(vec3 color, vec2 p, float t) {
    vec2 q = p-vec2(0.067*(travel-0.5),0.061*(altitude-0.5));
    float wave = sin(2.0*t+q.y*5.0);
    q.x += 0.035*(breeze-0.5)+wave*0.009;
    vec3 c = color;
    float soft = 0.011+0.012*focus;
    if (q.x>0.017) {
        c = fiddle(c,vec2(0.669-q.x,q.y-0.361),0.109,soft,18.2);
        c = fiddle(c,q-vec2(0.409,0.343),0.066,soft*0.78,3.4);
        c = fiddle(c,vec2(0.826-q.x,q.y-0.114),0.15,soft,0.1);
    }
    if (q.x< -0.28) {
        c = fiddle(c,q-vec2(-0.827,-0.132),0.093,0.006+0.007*focus,1.6);
        c = fiddle(c,vec2(-0.602-q.x,q.y+0.278),0.048,0.007,5.7);
    }
    return c;
}

vec4 draw(vec2 uv) {
    vec2 p = meadow(uv * resolution);
    p += 0.37*(view(uv*resolution)-p);
    float t = 6.2831853 * fract(time);
    vec2 sunPos = vec2(0.289, 0.589);
    vec2 sun = p - sunPos;
    float sunBreak = fbm(p * vec2(4.8, 3.4) + 0.23 * unit(t));
    float canopy = fbm(p * vec2(2.6, 4.1) - 0.16 * unit(t));
    // Deep warm forest olive-emerald shadow to sunlit golden meadow bokeh.
    vec3 c = mix(vec3(0.008, 0.022, 0.011), vec3(0.145, 0.218, 0.056), smoothstep(0.14, 0.90, sunBreak + 0.27 * p.y));
    float openingLight = smoothstep(-0.12, 0.56, p.x + 0.42 * sunBreak);
    c = mix(c, vec3(0.84, 0.46, 0.105), smoothstep(0.48, 1.22, sunBreak + 0.56 * p.y) * openingLight);
    // Warm sunlit upper-right bokeh meadow foliage and feathery frond silhouettes.
    float frondCoord = p.x * 7.2 - p.y * 4.6 + 0.28 * sin(p.y * 11.0 + 0.3 * sin(t));
    float frondRibbon = 0.5 + 0.5 * sin(frondCoord * 3.14159 + 1.4 * canopy);
    float upperCorner = smoothstep(0.04, 0.54, p.x) * smoothstep(-0.04, 0.46, p.y);
    float frondMask = smoothstep(0.45, 0.85, frondRibbon) * upperCorner * (0.45 + 0.55 * smoothstep(0.32, 0.78, canopy));
    c = mix(c, vec3(0.042, 0.088, 0.021) + vec3(0.38, 0.26, 0.045) * openingLight, 0.42 * frondMask);
    // Diagonal golden sunbeam shafts slanting from upper-right toward the blossom.
    vec2 beamDir = normalize(vec2(-0.74, -0.67));
    float along = dot(sun, beamDir);
    float across = dot(sun, vec2(-beamDir.y, beamDir.x));
    float rays = 0.5 + 0.5 * sin(across * 16.5 + 1.8 * sunBreak + 0.22 * sin(t));
    rays *= 0.5 + 0.5 * cos(across * 29.0 - 1.1 * canopy);
    float shaft = smoothstep(-0.15, 0.85, along + 0.35) * exp(-sq(across * 1.95)) * (0.42 + 0.58 * rays);
    c += vec3(0.30, 0.184, 0.053) * shaft * (0.28 + 0.62 * sunlight);
    // Out-of-focus meadow bokeh circles of confusion.
    for (int i = 0; i < 8; i++) {
        float l = float(i);
        float s = 3.2 + 0.96 * l;
        vec2 q = (p - vec2(travel * 0.24, 0.07 * altitude) / (1.0 + l)) * s + vec2(19.3 * l, 63.0 * l);
        q.x += 0.07 * sin(t * 2.0 + l);
        float h = hashCell(floor(q));
        vec2 d = fract(q) - vec2(0.41 + 0.18 * h, 0.48 + 0.079 * sin(73.0 * h));
        float r = length(d) - 0.105 - 0.165 * h;
        float soft = 0.036 + 0.107 * focus + 0.04 * (1.0 - h);
        vec3 bokehCol = mix(vec3(0.18, 0.26, 0.055), vec3(1.18, 0.78, 0.26), h);
        c += bokehCol * sq(sq(h)) * (0.21 * ink(r, soft) + 0.028 * glow(r, soft * 0.55) * ink(r - 0.089, 0.053)) * (0.76 + 0.24 * sin(3.0 * t + l)) * ink(max(abs(d.x), abs(d.y)) - 0.38, 0.025);
    }
    c *= (0.40 + 0.48 * openingLight) * 0.72 + 0.25 * smoothstep(-0.4, 0.33, p.y + 0.32 * sunBreak);
    c *= vec3(0.412,0.375,0.25);
    c = thicket(c,p,t);
    float angle = atan(sun.x,-sun.y+1e-7);
    vec2 slit = vec2(sin(angle)*18.0+0.21*sin(2.0*t),cos(angle)*21.0);
    float beam = noise2(slit)+0.52*noise2(4.17*slit)+0.22*noise2(7.63*slit);
    float penumbra = glow(length(sun),0.187);
    float flares = penumbra*sq(smoothstep(0.15,1.48,beam))*glow(sin(0.5*(angle+0.26)),0.33)*smoothstep(0.0,0.12,length(sun));
    c += vec3(1.22,0.538,0.132)*(0.324+sunlight)*(0.526*penumbra+0.51*flares);
    c += vec3(1.831,1.132,0.518)*glow(length(sun),0.058)*(0.48+sunlight);
    return vec4(c, 1.0);
}

void main() { fragColor = draw(v_texCoord); }
