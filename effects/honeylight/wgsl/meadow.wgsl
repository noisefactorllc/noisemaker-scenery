// SPDX-FileCopyrightText: 2026 Noise Factor LLC
// SPDX-License-Identifier: MIT

struct Uniforms {
    resolution: vec2f,
    time: f32,
    travel: f32,
    approach: f32,
    altitude: f32,
    breeze: f32,
    opening: f32,
    sunlight: f32,
    hover: f32,
    flutter: f32,
    pollen: f32,
    focus: f32,
}
@group(0) @binding(0) var<uniform> uniforms: Uniforms;

fn hashCell(p: vec2f) -> f32 {
    var h: u32 = (u32(i32(p.x))*1597334677u) ^ (u32(i32(p.y))*3812015801u);
    h = (h ^ (h >> 16u))*2246822519u;
    h = (h ^ (h >> 13u))*3266489917u;
    return f32(h ^ (h >> 16u))*2.32830643654e-10;
}

fn noise2(p: vec2f) -> f32 {
    var i: vec2f = floor(p);
    var f: vec2f = fract(p);
    f = f*f*(vec2f(3.0)-2.0*f);
    return mix(mix(hashCell(i),hashCell(i+vec2f(1.0,0.0)),f.x),
               mix(hashCell(i+vec2f(0.0,1.0)),hashCell(i+vec2f(1.0)),f.x),f.y);
}

fn fbm(p: vec2f) -> f32 {
    var q: vec2f = p;
    var a: f32 = 0.52;
    var h: f32 = 0.0;
    for (var i: i32 = 0; i<5; i++) {
        h += a*noise2(q);
        q = vec2f(1.72*q.x-1.13*q.y,1.13*q.x+1.72*q.y)+vec2f(3.75);
        a *= 0.5;
    }
    return h;
}

fn sq(x: f32) -> f32 {
    return x*x;
}

fn unit(a: f32) -> vec2f {
    return vec2f(cos(a),sin(a));
}

fn ink(d: f32, aa: f32) -> f32 {
    return 1.0-smoothstep(-aa,aa,d);
}

fn glow(r: f32, s: f32) -> f32 {
    return 1.0/(1.0+sq(r/s));
}

fn scaleView() -> f32 {
    return max(1.0/uniforms.resolution.y,1.12/uniforms.resolution.x);
}

fn view(pixel: vec2f) -> vec2f {
    return (pixel-0.5*uniforms.resolution)*scaleView();
}

fn magnification() -> f32 {
    var ratio: f32 = uniforms.resolution.x/uniforms.resolution.y;
    var frame: f32 = min(max(1.12,ratio)/1.76,1.0);
    return frame*(0.92+0.17*uniforms.approach);
}

fn flower() -> vec2f {
    return vec2f(0.39+0.066*(uniforms.breeze-0.5),-0.231+0.017*sin(12.566371*fract(uniforms.time)));
}

fn thorax(t: f32) -> vec2f {
    return flower()+vec2f(-0.575-0.119*uniforms.hover,0.355+0.107*uniforms.hover+0.019*sin(8.0*t));
}

// Ease the camera into the swept envelope of the wings, independent
// of the current beat, so the framing follows the bee without jitter.
fn protect(x: f32, limit: f32) -> f32 {
    return min(x,limit)-0.045*sq(max(0.0,1.0-abs(x-limit)/0.18));
}

fn meadow(pix: vec2f) -> vec2f {
    var t: f32 = 6.2831853*fract(uniforms.time);
    var mag: f32 = magnification();
    var track: vec2f = vec2f(0.149*(uniforms.travel-0.5),0.069*(uniforms.altitude-0.5));
    var anchor: vec2f = thorax(t);
    var lift: f32 = 0.345+0.064*uniforms.flutter-0.102*uniforms.hover+0.013*sin(7.0*t);
    track.x = anchor.x+protect(track.x-anchor.x,0.88/mag-0.548);
    track.y = anchor.y-protect(anchor.y-track.y,0.5/mag-lift);
    return view(pix)/mag+track;
}

// A curved stalk is tangent to the opening turn of an Archimedean spiral.
// Test both turns and the tip to keep the contour continuous across the angle wrap.
fn fiddle(base: vec3f, v: vec2f, size: f32, softness: f32, id: f32) -> vec3f {
    var p: vec2f = v/size;
    if (abs(p.x)>2.56 || p.y>1.88) { return base; }
    var s: f32 = min(0.0,p.y);
    var bend: f32 = 1.0+0.47*sin(s*0.9)-0.302*sin(s*1.65);
    var ds: f32 = length(vec2f(p.x-bend,max(0.0,p.y)));
    var a: f32 = atan2(p.y,p.x+1e-8);
    var r: f32 = length(p);
    var turn: f32 = a;
    if (a<0.0) { turn += 6.2831853; }
    var u: f32 = turn;
    if (abs(r-(1.0-0.076*turn))>abs(r-(0.522478-0.076*turn))) { u += 6.2831853; }
    var dr: f32 = r-(1.0-0.076*u);
    var spiral: f32 = abs(dr);
    var x: f32 = p.x-bend;
    var phi: f32 = 8.0*s;
    if (spiral<ds) { x = dr; phi = 8.0*u-0.304*u*u; }
    var core: f32 = length(p-vec2f(0.04495,0.0));
    var dist: f32 = min(min(spiral,ds),core);
    var barb: f32 = 0.5+0.5*sin(phi*3.17+id)*smoothstep(0.29,0.43,r);
    var fuzz: f32 = noise2(p*21.0+vec2f(id));
    var fiber: f32 = noise2(p*6.6);
    var width: f32 = 0.142+0.036*barb+0.093*sq(fuzz)+0.027*fiber;
    var soft: f32 = softness/size;
    var n: f32 = x/width;
    var lit: f32 = -0.548*n;
    if (spiral<ds) { lit = n*sin(a-0.58); }
    var coreK: f32 = smoothstep(0.29,0.448,r);
    dist = mix(core,dist,coreK);
    var outD: f32 = dist-width;
    var mask: f32 = ink(outD,soft);
    lit = mix((p.y-0.5*p.x)/width,lit,coreK);
    var edge: f32 = glow(outD+0.058,0.078+soft*0.26);
    var fern: vec3f = mix(vec3f(0.005,0.009,0.001),vec3f(0.143,0.165,0.011),smoothstep(-0.18,1.0,lit+0.54*fiber));
    fern += vec3f(0.307,0.162,0.013)*edge*(0.29+sq(fuzz)+0.43*fiber)*smoothstep(-0.77,0.91,lit);
    fern += vec3f(0.047,0.022,0.005)*sq(fiber);
    return mix(base,fern,smoothstep(-1.03,-0.19,v.y)*mask*(1.0-smoothstep(1.63,1.88,p.y))*(1.0-smoothstep(2.22,2.56,abs(p.x))));
}

fn thicket(color: vec3f, p: vec2f, t: f32) -> vec3f {
    var q: vec2f = p-vec2f(0.067*(uniforms.travel-0.5),0.061*(uniforms.altitude-0.5));
    var wave: f32 = sin(2.0*t+q.y*5.0);
    q.x += 0.035*(uniforms.breeze-0.5)+wave*0.009;
    var c: vec3f = color;
    var soft: f32 = 0.011+0.012*uniforms.focus;
    if (q.x>0.017) {
        c = fiddle(c,vec2f(0.669-q.x,q.y-0.361),0.109,soft,18.2);
        c = fiddle(c,q-vec2f(0.409,0.343),0.066,soft*0.78,3.4);
        c = fiddle(c,vec2f(0.826-q.x,q.y-0.114),0.15,soft,0.1);
    }
    if (q.x< -0.28) {
        c = fiddle(c,q-vec2f(-0.827,-0.132),0.093,0.006+0.007*uniforms.focus,1.6);
        c = fiddle(c,vec2f(-0.602-q.x,q.y+0.278),0.048,0.007,5.7);
    }
    return c;
}

fn draw(uv: vec2f) -> vec4f {
    var p: vec2f = meadow(uv * uniforms.resolution);
    p += 0.37*(view(uv*uniforms.resolution)-p);
    var t: f32 = 6.2831853 * fract(uniforms.time);
    var sunPos: vec2f = vec2f(0.289, 0.589);
    var sun: vec2f = p - sunPos;
    var sunBreak: f32 = fbm(p * vec2f(4.8, 3.4) + 0.23 * unit(t));
    var canopy: f32 = fbm(p * vec2f(2.6, 4.1) - 0.16 * unit(t));
    // Deep warm forest olive-emerald shadow to sunlit golden meadow bokeh.
    var c: vec3f = mix(vec3f(0.008, 0.022, 0.011), vec3f(0.145, 0.218, 0.056), smoothstep(0.14, 0.90, sunBreak + 0.27 * p.y));
    var openingLight: f32 = smoothstep(-0.12, 0.56, p.x + 0.42 * sunBreak);
    c = mix(c, vec3f(0.84, 0.46, 0.105), smoothstep(0.48, 1.22, sunBreak + 0.56 * p.y) * openingLight);
    // Warm sunlit upper-right bokeh meadow foliage and feathery frond silhouettes.
    var frondCoord: f32 = p.x * 7.2 - p.y * 4.6 + 0.28 * sin(p.y * 11.0 + 0.3 * sin(t));
    var frondRibbon: f32 = 0.5 + 0.5 * sin(frondCoord * 3.14159 + 1.4 * canopy);
    var upperCorner: f32 = smoothstep(0.04, 0.54, p.x) * smoothstep(-0.04, 0.46, p.y);
    var frondMask: f32 = smoothstep(0.45, 0.85, frondRibbon) * upperCorner * (0.45 + 0.55 * smoothstep(0.32, 0.78, canopy));
    c = mix(c, vec3f(0.042, 0.088, 0.021) + vec3f(0.38, 0.26, 0.045) * openingLight, 0.42 * frondMask);
    // Diagonal golden sunbeam shafts slanting from upper-right toward the blossom.
    var beamDir: vec2f = normalize(vec2f(-0.74, -0.67));
    var along: f32 = dot(sun, beamDir);
    var across: f32 = dot(sun, vec2f(-beamDir.y, beamDir.x));
    var rays: f32 = 0.5 + 0.5 * sin(across * 16.5 + 1.8 * sunBreak + 0.22 * sin(t));
    rays *= 0.5 + 0.5 * cos(across * 29.0 - 1.1 * canopy);
    var shaft: f32 = smoothstep(-0.15, 0.85, along + 0.35) * exp(-sq(across * 1.95)) * (0.42 + 0.58 * rays);
    c += vec3f(0.30, 0.184, 0.053) * shaft * (0.28 + 0.62 * uniforms.sunlight);
    // Out-of-focus meadow bokeh circles of confusion.
    for (var i: i32 = 0; i < 8; i++) {
        var l: f32 = f32(i);
        var s: f32 = 3.2 + 0.96 * l;
        var q: vec2f = (p - vec2f(uniforms.travel * 0.24, 0.07 * uniforms.altitude) / (1.0 + l)) * s + vec2f(19.3 * l, 63.0 * l);
        q.x += 0.07 * sin(t * 2.0 + l);
        var h: f32 = hashCell(floor(q));
        var d: vec2f = fract(q) - vec2f(0.41 + 0.18 * h, 0.48 + 0.079 * sin(73.0 * h));
        var r: f32 = length(d) - 0.105 - 0.165 * h;
        var soft: f32 = 0.036 + 0.107 * uniforms.focus + 0.04 * (1.0 - h);
        var bokehCol: vec3f = mix(vec3f(0.18, 0.26, 0.055), vec3f(1.18, 0.78, 0.26), h);
        c += bokehCol * sq(sq(h)) * (0.21 * ink(r, soft) + 0.028 * glow(r, soft * 0.55) * ink(r - 0.089, 0.053)) * (0.76 + 0.24 * sin(3.0 * t + l)) * ink(max(abs(d.x), abs(d.y)) - 0.38, 0.025);
    }
    c *= (0.40 + 0.48 * openingLight) * 0.72 + 0.25 * smoothstep(-0.4, 0.33, p.y + 0.32 * sunBreak);
    c *= vec3f(0.412,0.375,0.25);
    c = thicket(c,p,t);
    var angle: f32 = atan2(sun.x,-sun.y+1e-7);
    var slit: vec2f = vec2f(sin(angle)*18.0+0.21*sin(2.0*t),cos(angle)*21.0);
    var beam: f32 = noise2(slit)+0.52*noise2(4.17*slit)+0.22*noise2(7.63*slit);
    var penumbra: f32 = glow(length(sun),0.187);
    var flares: f32 = penumbra*sq(smoothstep(0.15,1.48,beam))*glow(sin(0.5*(angle+0.26)),0.33)*smoothstep(0.0,0.12,length(sun));
    c += vec3f(1.22,0.538,0.132)*(0.324+uniforms.sunlight)*(0.526*penumbra+0.51*flares);
    c += vec3f(1.831,1.132,0.518)*glow(length(sun),0.058)*(0.48+uniforms.sunlight);
    return vec4f(c, 1.0);
}

@fragment
fn main(@location(0) uv: vec2f) -> @location(0) vec4f {
    return draw(vec2f(uv.x,1.0-uv.y));
}
