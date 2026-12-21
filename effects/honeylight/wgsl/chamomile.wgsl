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
@group(0) @binding(1) var sceneTex: texture_2d<f32>;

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

fn rnd(j: f32) -> f32 {
    return hashCell(vec2f(j,87.0));
}

fn sat(a: f32) -> f32 {
    return clamp(a,0.0,1.0);
}

fn sq(x: f32) -> f32 {
    return x*x;
}

fn unit(a: f32) -> vec2f {
    return vec2f(cos(a),sin(a));
}

fn spin(p: vec2f, a: f32) -> vec2f {
    var cs: vec2f = unit(a);
    return vec2f(dot(vec2f(cs.x,-cs.y),p),dot(cs.yx,p));
}

fn sector(a: f32, n: f32) -> f32 {
    return (fract(a*n*0.159154943+0.5)-0.5)*(6.2831853/n);
}

fn oval(p: vec2f, r: vec2f) -> f32 {
    return (length(p/r)-1.0)*min(r.x,r.y);
}

fn lineDist(p: vec2f, a: vec2f, b: vec2f) -> f32 {
    var v: vec2f = b-a;
    return length(p-a-v*sat(dot(p-a,v)/max(1e-9,dot(v,v))));
}

fn ink(d: f32, aa: f32) -> f32 {
    return 1.0-smoothstep(-aa,aa,d);
}

fn glow(r: f32, s: f32) -> f32 {
    return 1.0/(1.0+sq(r/s));
}

fn angleOf(p: vec2f) -> f32 {
    return atan2(p.y,p.x+1e-8);
}

fn scaleView() -> f32 {
    return max(1.0/uniforms.resolution.y,1.12/uniforms.resolution.x);
}

fn view(pixel: vec2f) -> vec2f {
    return (pixel-0.5*uniforms.resolution)*scaleView();
}

fn sampleScene(pixel: vec2f) -> vec3f {
    var size: vec2i = vec2i(textureDimensions(sceneTex,0));
    var q: vec2f = pixel*vec2f(size)/uniforms.resolution-vec2f(0.5);
    var f: vec2f = fract(q);
    var i: vec2i = clamp(vec2i(floor(q)),vec2i(0),size-vec2i(1));
    var j: vec2i = clamp(vec2i(floor(q))+vec2i(1),vec2i(0),size-vec2i(1));
    return mix(mix(textureLoad(sceneTex,i,0).rgb,textureLoad(sceneTex,vec2i(j.x,i.y),0).rgb,f.x),
               mix(textureLoad(sceneTex,vec2i(i.x,j.y),0).rgb,textureLoad(sceneTex,j,0).rgb,f.x),f.y);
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

fn dusting(base: vec3f, p: vec2f, pitch: f32, density: f32, light: f32, aa: f32) -> vec3f {
    if (density<0.001) { return base; }
    var st: vec2f = p/pitch;
    var corner: vec2f = floor(st-vec2f(0.5));
    var c: vec3f = base;
    for (var j: i32 = 0; j<4; j++) {
        var row: f32 = floor(f32(j)*0.5);
        var cell: vec2f = corner+vec2f(f32(j)-2.0*row,row);
        var h: f32 = hashCell(cell);
        var keep: f32 = smoothstep(h,h+0.09,density);
        if (keep>0.0) {
            var seed: f32 = hashCell(cell+vec2f(153.0,27.0));
            var f: f32 = fract(seed*121.77);
            var shift: vec2f = vec2f(fract(seed*27.2),fract(seed*47.31));
            var w: vec2f = st-cell-vec2f(0.123)-0.754*shift;
            var size: f32 = 0.106+0.122*f;
            var a: f32 = min(0.14,0.68*aa/pitch);
            var g: vec2f = spin(w,6.2831853*seed);
            var d: f32 = length(g*vec2f(0.89,1.19))-size;
            var shadow: f32 = length(w+vec2f(0.066,0.097))-size;
            c *= 1.0-0.52*keep*ink(shadow,0.122);
            var sun: f32 = sat(0.49+dot(w,vec2f(0.46,0.74))/size);
            var shell: vec3f = mix(vec3f(0.33,0.044,0.002),vec3f(1.84,0.74,0.018),sun);
            shell += vec3f(2.75,2.11,0.59)*glow(length(w-size*vec2f(0.29,0.44)),0.44*size);
            shell += vec3f(0.57,0.221,0.036)*glow(d,0.026);
            c = mix(c,shell*light*(0.6+0.69*seed),keep*ink(d,a));
        }
    }
    return c;
}

// A bead magnifies the ribs behind it. The dark meniscus and displaced
// caustic sit on opposite sides of the sun's reflection.
fn dewPoint(v: vec2f, key: f32, radius: f32) -> vec2f {
    var center: vec2f = vec2f(0.44+0.36*rnd(key+116.0),0.045*sin(key*17.1));
    return (v-center)/radius;
}
fn nectar(base: vec3f, drop: vec2f, sun: vec2f, a: f32) -> vec3f {
    var r: f32 = length(drop);
    if (r>2.46) { return base; }
    var lens: vec2f = vec2f(dot(drop,vec2f(sun.y,-sun.x)),dot(drop,sun));
    var shadow: f32 = length(lens+vec2f(0.0,0.46));
    var fire: f32 = length(lens+vec2f(0.1,0.76));
    var c: vec3f = base*(1.0-0.66*ink(shadow-1.12,0.39));
    c += vec3f(1.84,0.96,0.24)*glow(fire,0.28)*ink(r-1.0,0.64);
    var refracted: vec3f = base*(0.57+0.33*sat(0.5-lens.y));
    refracted += vec3f(0.097,0.26,0.305)*sq(sat(lens.y+0.33));
    refracted += vec3f(1.81,1.08,0.51)*glow(fire,0.34);
    refracted *= 1.0-0.76*glow(r-0.89,0.108);
    refracted += vec3f(3.99,3.21,2.66)*glow(length(lens-vec2f(0.14,0.51)),0.155);
    refracted += vec3f(0.6,0.74,0.85)*glow(r-0.98,0.036);
    return mix(c,refracted,ink(r-1.0,a));
}

// Unfold each petal about its own midrib. Adjacent sectors overlap,
// so evaluate the neighbouring blades at the seams as well.
fn corolla(base: vec3f, p: vec2f, a: f32, k: f32) -> vec3f {
    var t: f32 = 6.2831853 * fract(uniforms.time);
    var count: f32 = 17.0 - 4.0 * k;
    var offset: f32 = 0.026 + 0.246 * k + 0.039 * sin(t * 2.0);
    var q: vec2f = vec2f(p.x, (p.y + (0.126 - 0.065 * k) * p.x * p.x - 0.042 * k) * 2.06);
    q.y -= 0.073*sq(q.x)*ink(q.y+0.041,0.28);
    var radial: f32 = length(q);
    if (radial > 1.66 || radial < 0.183) { return base; }
    var sectorPos: f32 = (angleOf(q) - offset) * count * 0.15915494;
    var nearPetal: f32 = floor(sectorPos + 0.5);
    var c: vec3f = base;
    for (var j: i32 = 0; j < 3; j++) {
        var idx: f32 = nearPetal + f32(j) - 1.0;
        var key: f32 = floor(fract((idx + 0.25) / count) * count) + 87.0 * k;
        var seed: f32 = rnd(key + 27.0);
        var sway: f32 = sin(3.0 * t + seed * 21.0);
        var axis: vec2f = unit(6.2831853 * idx / count + offset + 0.047 * (seed - 0.5));
        var reach: f32 = 0.974 + 0.261 * seed + 0.184 * uniforms.opening - 0.229 * k + 0.044 * uniforms.breeze * sway + 0.09*max(0.0,-axis.x);
        var x: f32 = dot(q, axis);
        var u: f32 = (x - 0.189) / (reach - 0.189);
        if (u < 0.0 || u > 1.12) { continue; }
        var bend: f32 = sq(u) * (0.122 * (seed - 0.5) + 0.023 * sway) + 0.036 * sin(5.0 * u + seed * 12.0);
        var y: f32 = dot(q, vec2f(-axis.y, axis.x)) - bend;
        var tip: f32 = smoothstep(0.61, 1.0, u);
        var width: f32 = (0.166 + 0.044 * k + 0.025 * seed) * (0.52 + 0.68 * u);
        var split: f32 = 0.055 * glow(y - 0.007, 0.014) + 0.026 * glow(abs(y) - 0.083, 0.011);
        var petalEnd: f32 = 1.0 - tip * (split + 0.006 * sin(87.0 * y + key) + 0.002 * cos(159.0 * y));
        var arc: f32 = 2.0 * u / petalEnd - 1.0;
        var d: f32 = (length(vec2f(arc, y / width)) - 1.0) * width * (1.0 + 0.84 * tip);
        if (d > 0.091) { continue; }
        var dropRadius: f32 = 0.015 + 0.029 * sq(rnd(key + 314.0));
        var drop: vec2f = dewPoint(vec2f(u, y), key, dropRadius);
        var tiny: vec2f = (drop - vec2f(1.36, 0.67)) * 2.73;
        var condensation: f32 = k * step(0.32, rnd(key + 77.0));
        var side: f32 = y / width;
        side -= 0.31 * drop.y * sat(1.0 - dot(drop, drop)) * condensation;
        var creases: f32 = side + 0.032 * sin(9.0 * u + 9.0 * side + key) + 0.017 * sin(17.0 * u + 17.0 * side);
        var ribs: f32 = 16.1 * creases + 0.6 * sin(6.0 * u + key);
        var veil: f32 = noise2(vec2f(13.1 * creases + seed * 31.0, 7.7 * u));
        var gills: f32 = 0.42 * sin(ribs) + 0.27 * sin(2.37 * ribs + seed) + 0.17 * sin(4.73 * ribs + 11.0 * u);
        var fold: f32 = cos(4.0 * side) - 0.34 * cos(8.0 * side);
        var tilt: f32 = 0.51 * axis.y + 0.36 * axis.x + 0.14 * sway;
        var bounce: f32 = 0.38 + 0.25 * tilt + 0.16 * k + 0.07 * seed + 0.18 * tip;
        var scatter: f32 = sat(bounce + 0.088 * gills + 0.095 * fold - 0.12 * side * axis.x);
            var ivory: vec3f = mix(vec3f(0.201, 0.148, 0.079), vec3f(0.78, 0.676, 0.53), sq(scatter));
        ivory += vec3f(0.24, 0.215, 0.175) * scatter + vec3f(0.125, 0.092, 0.044) * veil;
        var tipLight: f32 = sat(0.48 + 0.66 * tilt + 0.34 * uniforms.sunlight);
        ivory += vec3f(0.36, 0.325, 0.23) * sq(tipLight) * smoothstep(0.24, 1.0, u);
        // Delicate warm honey-amber nectar guides near the golden capitulum throat.
        var guide: f32 = abs(creases) - 0.43 * smoothstep(0.05, 0.73, u);
        var branch: f32 = abs(fract(guide * 3.18 + 0.5) - 0.5);
        var vein: f32 = glow(branch, 0.081) + 0.71 * glow(creases, 0.062);
        var throat: f32 = sat(1.0 - 2.05 * u + 0.22 * veil + 0.08 * sin(ribs) + 0.06 * seed);
        var honeyThroat: vec3f = mix(vec3f(0.48, 0.24, 0.032), vec3f(0.92, 0.64, 0.18), sat(2.2 * u + 0.20 * gills));
        honeyThroat += vec3f(0.42, 0.28, 0.06) * sq(veil) * vein;
        var blade: vec3f = mix(ivory, honeyThroat, throat * 0.78);
        // Subtle warm translucent vein grooves and silky surface micro-striations.
        var occlusion: f32 = smoothstep(0.09,0.75,u+0.16*side);
        blade *= vec3f(0.728,0.596,0.428)*(0.398+0.602*occlusion)*(0.68+0.41*sat(0.65+fold-side*axis.x));
        blade *= 1.0 - 0.14 * vein * (0.35 + 0.65 * throat);
        blade += vec3f(0.26, 0.19, 0.07) * glow(guide, 0.116) * sq(sat(1.25 - u)) * (0.45 + 0.55 * uniforms.sunlight);
        blade += vec3f(0.32, 0.28, 0.18) * (0.25 + 0.65 * tipLight) * glow(creases, 0.034);
        var filament: f32 = 0.5 + 0.5 * cos(81.0 * creases + 0.4 * sin(ribs * 4.0));
        var skin: f32 = noise2(vec2f(63.0 * creases + 3.0 * sin(14.0 * u), 73.0 * u + key));
        blade *= 0.80 + 0.14 * filament + 0.08 * veil + 0.13 * skin;
        var rim: f32 = glow(d, 0.006)+0.44*glow(d+0.023,0.012)*sq(veil);
        blade += vec3f(1.62, 1.04, 0.46) * rim * (0.18 + 0.64 * tipLight) * sat(1.74 * u);
        var coc: f32 = a + 0.033 * uniforms.focus * sat(1.61 * q.y) + 0.012 * tip + (1.0 - k) * 0.012;
        blade *= 0.55 + 0.35 * k;
        if (k > 0.5 && d < 0.0) {
            var local: vec2f = vec2f(u * 0.93, y) + vec2f(1.79, 3.83) * seed;
            var amount: f32 = uniforms.pollen * sq(sat(1.18 - u)) * (0.28 + 1.08 * veil);
            blade = dusting(blade, local, 0.055, amount, 0.46 + 0.62 * tipLight, a);
        }
        if (condensation > 0.0 && d < 0.0) {
            var sunVec: vec2f = vec2f(0.471 * axis.x + 0.882 * axis.y, 0.882 * axis.x - 0.471 * axis.y);
            blade = nectar(blade, drop, sunVec, a / dropRadius);
            blade = nectar(blade, tiny, sunVec, 2.73 * a / dropRadius);
        }
        var shadow: f32 = glow(d, 0.026) * ink(d - 0.038, 0.032) * ink(u - 1.036, 0.079);
        var gate: f32 = ink(abs(idx-sectorPos)-1.391,0.107)*smoothstep(0.0,0.039,u)*ink(u-1.09,0.029);
        c *= 1.0 - 0.44 * shadow * gate;
        c = mix(c, blade, ink(d, coc)*gate);
    }
    return c;
}
fn filaments(base: vec3f, p: vec2f, a: f32, side: f32) -> vec3f {
    if (abs(p.x)>0.671 || abs(p.y)>0.536) { return base; }
    var t: f32 = 6.2831853*fract(uniforms.time);
    var c: vec3f = base;
    for (var j: i32 = 0; j<23; j++) {
        var id: f32 = f32(j)+31.0*side;
        var h: f32 = rnd(id+117.0);
        var dir: vec2f = unit(3.14159265*(f32(j)+0.12+0.67*h)/23.0);
        dir.y *= side;
        var root: vec2f = dir*vec2f(0.337,0.174)+vec2f(0.0,0.053);
        var d: vec2f = p-root;
        if (abs(d.x)>0.318 || abs(d.y)>0.316) { continue; }
        var pulse: f32 = sin(t*3.0+5.0*dir.x-4.0*dir.y+1.69*h);
        var span: vec2f = vec2f(0.136*dir.x+0.031*pulse,0.097+0.086*dir.y);
        span *= (0.31+0.52*h)*(0.78+0.37*uniforms.opening);
        var bend: vec2f = vec2f(0.042*dir.x+0.013*pulse,-0.069)*(0.6+0.45*h);
        var chord: vec2f = d-span*sat(dot(d,span)/dot(span,span));
        if (dot(chord,chord)>0.010609) { continue; }
        var arc: f32 = 1.0;
        var last: vec2f = vec2f(0.0);
        for (var i: i32 = 1; i<=6; i++) {
            var u: f32 = f32(i)/6.0;
            var knot: vec2f = u*span+2.0*u*(1.0-u)*bend;
            arc = min(arc,lineDist(d,last,knot));
            last = knot;
        }
        var fade: f32 = sat(dot(d,span)/dot(span,span));
        var stalk: vec3f = mix(vec3f(0.193,0.018,0.008),vec3f(1.44,0.623,0.051),fade);
        c = mix(c,stalk,ink(arc-0.0038+0.0016*fade,a));
        var width: f32 = 0.0057+0.0061*h;
        var cup: vec2f = spin(d-span,0.61*dir.x);
        var bud: f32 = length(cup*vec2f(0.87,1.07));
        var pearl: vec3f = mix(vec3f(0.621,0.118,0.003),vec3f(0.918,0.331,0.026),smoothstep(0.59,0.94,h));
        pearl *= 0.38+1.4*sat(cup.y/width+0.38);
        pearl += vec3f(1.58,0.96,0.14)*glow(length(cup-vec2f(0.23,0.46)*width),0.37*width);
        c = mix(c,pearl,ink(bud-width,a));
        c += vec3f(0.155,0.083,0.021)*glow(bud,width*1.7)*ink(bud-0.061,0.027)*uniforms.pollen*(1.0+0.77*pulse);
    }
    return c;
}

fn shadeFloretCrown(head: vec2f, xy: vec2f, key: f32, param: f32, dist: f32, edge: f32, width: f32, aspect: f32, a: f32) -> vec3f {
    var lift: f32 = 0.25 + 0.75 * sat(0.57 + xy.y * 0.45 + 0.27 * xy.x - 0.36 * dot(xy, xy));
    var sunlightGate: f32 = (0.38 + 0.51 * uniforms.sunlight) * (0.58 + 0.78 * key) * lift;
    var lobe: f32 = cos(5.0 * angleOf(head) + 21.0 * key);
    var rad: f32 = length(head) - 0.108 * lobe;
    var inner: f32 = glow(rad - 0.646, 0.185);
    var cap: f32 = ink(rad - 0.992, 0.75 * a / (width * aspect));
    var rib: f32 = 0.55 + 0.42 * glow(edge - 0.37, 0.23) + 0.23 * sq(cos(8.0 * edge));
    var stemShade: vec3f = mix(vec3f(0.068, 0.008, 0.003), vec3f(1.18, 0.32, 0.012), sq(param) * rib);
    stemShade += vec3f(1.48, 0.62, 0.08) * glow(dist, 0.004) * param;
    var textureLight: f32 = 0.51 + 0.64 * noise2(4.2 * head + vec2f(key * 11.0));
    var flare: f32 = sat(0.48 + 0.49 * lobe + 0.46 * head.y + 0.29 * head.x);
    var crown: vec3f = vec3f(0.055, 0.006, 0.002) + vec3f(1.67, 0.533, 0.012) * inner * (0.42 + 0.80 * flare);
    crown += vec3f(1.27, 0.431, 0.075) * glow(rad - 0.89, 0.101) * flare;
    var glint: f32 = length(head - vec2f(0.181, 0.16));
    crown += vec3f(3.15, 2.18, 0.44) * glow(glint, 0.175) * smoothstep(0.24, 0.88, key);
    // Glistening sunlit nectar dew bead perched on selected upper florets.
    var beadOn: f32 = step(0.39, key) * smoothstep(-0.69, 0.33, xy.y + 0.25 * xy.x);
    var beadP: vec2f = (head - vec2f(0.06, 0.28)) * 1.12;
    var beadR: f32 = length(beadP);
    var beadMask: f32 = ink(beadR - 0.56, 0.16) * beadOn;
    var beadCol: vec3f = vec3f(0.95, 0.52, 0.08) * (0.45 + 0.55 * sat(-beadP.y + 0.35));
    beadCol += vec3f(4.2, 3.3, 1.8) * glow(length(beadP - vec2f(0.16, 0.24)), 0.16);
    crown = mix(crown, beadCol, beadMask * 0.86);
    crown *= 0.68+0.19*sq(lobe)+0.19*glow(rad-0.78,0.09);
    var dew: vec3f = nectar(crown,head*1.18,vec2f(0.293,0.956),a/width);
    crown = mix(crown,dew,0.18+0.71*smoothstep(0.15,0.84,key))*vec3f(1.0,0.721,0.237);
    crown *= 0.73+0.73*noise2(13.0*head+vec2f(key*148.0));
    stemShade += vec3f(0.546,0.198,0.006)*textureLight*param;
    var gold: vec3f = mix(stemShade, crown, cap) * sunlightGate * textureLight;
    return dusting(gold, head * width + vec2f(key), 0.023, uniforms.pollen * 0.75, 0.36 + 0.82 * lift, a);
}

// The unopened florets form a second, tighter spiral. Squared radius
// gives the index, so only a thin annulus can contribute to this pixel.
fn heart(base: vec3f, v: vec2f, a: f32) -> vec3f {
    var g: vec2f = (v-vec2f(0.0,0.132))*vec2f(1.0,1.662);
    g.y += 0.69*sq(g.x);
    var pitch: f32 = 0.0152;
    var st: vec2f = spin(g/pitch,0.36*length(g)+0.11*uniforms.opening);
    var r: f32 = length(st);
    if (r>16.67) { return base; }
    var start: f32 = floor(sq(max(0.0,r-1.35)));
    var ray: vec2f = unit(start*2.39996323);
    var best: f32 = 1.711;
    var hit: vec2f = vec2f(0.0);
    var id: f32 = 0.0;
    for (var i: i32 = 0; i<91; i++) {
        var m: f32 = start+f32(i);
        if (m>sq(r+1.35) || m>=237.0) { break; }
        var xy: vec2f = ray*sqrt(m+0.5);
        ray = vec2f(-0.73736888*ray.x-0.67549029*ray.y,0.67549029*ray.x-0.73736888*ray.y);
        var d: vec2f = st-xy;
        var z: f32 = dot(d,d);
        if (z<best) { hit = d; id = m; best = z; }
    }
    var key: f32 = rnd(id+91.0);
    var rad: f32 = sqrt(best);
    var lobe: f32 = cos(angleOf(hit)*5.0+6.16*key);
    var rim: f32 = rad-0.756-0.116*lobe;
    var incidence: f32 = sat(0.28+dot(hit,vec2f(0.77,0.81))+0.49*key);
    var recess: f32 = glow(rad,0.472);
    var husk: vec3f = mix(vec3f(0.262,0.066,0.001),vec3f(0.891,0.321,0.006),incidence);
    husk *= 1.0-0.72*recess;
    husk += vec3f(0.71,0.31,0.016)*glow(rim,0.152)*incidence;
    husk += vec3f(1.23,0.64,0.13)*sq(key)*glow(length(hit-vec2f(0.23,0.41)),0.17);
    husk *= (0.407+0.557*uniforms.sunlight+0.092*sin(r*0.866))*(0.55+0.66*key)*(0.56+0.72*noise2(st*3.3));
    var c: vec3f = mix(base,husk,ink(rim-0.23,a*1.09/pitch));
    return dusting(c,st*pitch,0.023,uniforms.pollen*0.54*ink(r-15.21,1.32),0.628,a);
}

fn capitulum(base: vec3f, p: vec2f, a: f32) -> vec3f {
    var v: vec2f = p-vec2f(0.0,0.024);
    // Let the soft shadow extend past the bounds of the florets.
    var dome: f32 = oval(v,vec2f(0.339,0.197));
    var occlusion: f32 = glow(dome+0.01,0.057)*ink(dome-0.161,0.086);
    var c: vec3f = base*(1.0-0.76*occlusion);
    if (abs(v.x)>0.493 || abs(v.y)>0.421) { return c; }
    var t: f32 = 6.2831853*fract(uniforms.time);
    c = mix(c,vec3f(0.065,0.008,0.002),ink(dome,0.022));
    var summit: vec2f = vec2f(v.x,v.y-0.132+0.69*sq(v.x));
    var capR: f32 = length(summit*vec2f(1.0,1.662));
    if (capR<0.265) { c = heart(c,v,a); }
    var ray: vec2f = vec2f(1.0,0.0);
    var best: f32 = -1.0;
    var dist: f32 = 1.0;
    var param: f32 = 0.0;
    var head: vec2f = vec2f(0.0);
    var xy: vec2f = vec2f(0.0);
    var key: f32 = 0.0;
    var width: f32 = 0.0;
    var edge: f32 = 0.0;
    var aspect: f32 = 1.0;
    for (var m: i32 = 0; m<111; m++) {
        var seed: f32 = f32(m);
        var r2: f32 = 0.218+0.782*(seed+0.5)/111.0;
        var uv: vec2f = ray*sqrt(r2);
        ray = vec2f(-0.73736888*ray.x-0.67549029*ray.y,0.67549029*ray.x-0.73736888*ray.y);
        var root: vec2f = vec2f(0.302*uv.x,0.162*uv.y+0.041*(1.0-r2));
        var d: vec2f = v-root;
        if (abs(d.x)>0.173 || abs(d.y)>0.213) { continue; }
        if (d.y< -0.071 || abs(d.x)>0.067+0.105*abs(uv.x)) { continue; }
        var h: f32 = rnd(seed+359.0);
        var axis: vec2f = vec2f(0.072*uv.x,0.064+0.052*uv.y-0.022*r2);
        var open: f32 = 0.845+0.34*uniforms.opening+0.26*h;
        var stem: vec2f = axis*open;
        stem.x += 0.007*sin(3.0*t+12.0*h+uv.x*4.0);
        var s: f32 = sat(dot(d,stem)/dot(stem,stem));
        var size: f32 = 0.013+0.0085*h+0.012*r2;
        var cup: vec2f = (d-stem)/size;
        var rim: f32 = 0.833-0.202*uv.y-0.103*r2;
        cup.y /= rim;
        var outside: f32 = length(d-stem*s)-size*(0.51+0.39*s);
        var top: f32 = length(cup);
        var border: f32 = (top-1.0)*size*rim;
        if (min(outside,border)>a+0.003) { continue; }
        var scallop: f32 = cos(5.0*angleOf(cup)+21.0*h);
        var silhouette: f32 = min(outside,border-0.003*scallop);
        var z: f32 = 0.48-0.26*uv.y-0.194*r2+0.081*s+0.034*h-0.36*smoothstep(-a,a,silhouette);
        var above: f32 = smoothstep(0.159,0.226,capR);
        z -= 0.49*(1.0-above)*smoothstep(-0.521,-0.119,uv.y);
        if (z>best) {
            best = z;
            dist = silhouette;
            param = s;
            edge = dot(d-stem*s,vec2f(stem.y,-stem.x))/(size*length(stem));
            head = cup;
            xy = uv;
            key = h;
            width = size;
            aspect = rim;
        }
    }
    if (best<0.0) { return c; }
    var gold: vec3f = shadeFloretCrown(head,xy,key,param,dist,edge,width,aspect,a);
    var cover: f32 = ink(dist,a)*smoothstep(0.0,0.124,best+0.024);
    var emergence: f32 = smoothstep(0.139,0.239,capR+0.012*key);
    cover *= mix(1.0,emergence,smoothstep(-0.67,-0.21,xy.y));
    gold += vec3f(0.82,0.352,0.035)*glow(dist,0.0021)*sq(param)*sat(0.44+xy.y);
    return mix(c,gold,cover);
}

fn daisy(under: vec3f, p: vec2f, a: f32) -> vec3f {
    var c: vec3f = under;
    var stem: f32 = abs(p.x-0.17*p.y-0.08*sin(2.0*p.y))-0.046;
    var green: vec3f = mix(vec3f(0.008,0.026,0.012),vec3f(0.118,0.15,0.029),smoothstep(-0.031,0.055,stem));
    c = mix(c,green,ink(max(p.y,stem),a+0.042*abs(p.y)));
    if (abs(p.x)>1.68 || abs(p.y)>1.19) { return c; }
    c = corolla(c,p,a,0.0);
    c = corolla(c,p,a,1.0);
    var disc: vec2f = p*vec2f(0.823,0.972);
    c = filaments(c,disc,0.87*a,1.0);
    c = capitulum(c,disc,0.87*a);
    return filaments(c,disc,0.87*a,-1.0);
}

// Moss grows on a set of rounded stones. Sample the same weathered
// surface for the silhouette, the local gradient and the damp hollows.
fn hummock(base: vec3f, coord: vec2f, t: f32) -> vec3f {
    if (coord.x>0.083 || coord.y>0.163) { return base; }
    var p: vec2f = coord+vec2f(0.82,-0.07)+vec2f(0.085*(uniforms.travel-0.5),0.047*(uniforms.altitude-0.5));
    var c: vec3f = base;
    for (var j: i32 = 0; j<7; j++) {
        var k: f32 = f32(j);
        var rand: f32 = hashCell(vec2f(k,27.1));
        var h: f32 = 0.143+0.214*rand;
        var lean: f32 = -0.08*rand+0.02*uniforms.breeze+0.009*sin(3.0*t+7.0*rand);
        var b: vec2f = vec2f(0.026*k-0.057,-0.423);
        var v: vec2f = p-b;
        var u: f32 = clamp(v.y/h,0.0,1.0);
        var shift: f32 = lean*u*u+0.063*u*(1.0-u);
        var width: f32 = (0.0051-0.0021*u)*(1.0+0.37*rand);
        var s: f32 = v.x-shift;
        var stem: f32 = length(vec2f(s,v.y-u*h))-width;
        if (stem>0.057) { continue; }
        var blur: f32 = 0.0019+0.0041*rand;
        var stemColor: vec3f = vec3f(0.043,0.019,0.004)+vec3f(1.29,0.582,0.113)*glow(s-width,0.0011+blur*0.29);
        c = mix(c,stemColor,ink(stem,blur));
        var bud: vec2f = (v-vec2f(lean,h))/(0.015+0.013*rand);
        bud.y += 0.26*bud.x;
        var g: f32 = noise2(bud*6.0);
        var d: f32 = length(bud*vec2f(1.0,1.5))-0.77-0.41*g;
        var cup: vec3f = vec3f(0.191,0.051,0.003)*(0.19+g)+vec3f(1.06,0.58,0.19)*glow(d,0.16)*sat(bud.y+0.51+0.52*bud.x);
        cup += vec3f(1.57,1.28,0.716)*sq(sq(g))*smoothstep(-0.52,0.48,bud.y);
        c = mix(c,cup,ink(d,blur*61.0));
    }
    if (p.x>0.516 && p.y> -0.481) { return c; }
    var coarse: f32 = 0.53*noise2(p*18.0)+0.31*noise2(p*46.0)+0.16*noise2(p*90.0);
    var medium: f32 = noise2(p*106.0);
    var grain: f32 = 0.36*medium+0.64*noise2(p*281.0);
    var cover: f32 = 0.065*(coarse-0.5)+0.016*medium+0.008*grain;
    // Extend the bank into damp leaf litter on tall frames.
    if (p.y< -0.46) {
        var rise: f32 = max(-p.y-0.49,0.0);
        var root: f32 = 0.16+0.236*smoothstep(0.0,0.44,rise)+0.083*sin(8.1*rise);
        var grade: f32 = p.x-root+0.32*(coarse-0.5)-0.042*(medium-0.5);
        var mask: f32 = ink(max(grade,p.y+0.545),0.021);
        var strata: f32 = noise2(vec2f((p.x+0.08*coarse)*35.0,13.0*p.y));
        var damp: f32 = smoothstep(0.28,0.85,coarse+0.44*medium-0.29*grain);
        var bed: vec3f = mix(vec3f(0.073,0.031,0.013),vec3f(0.102,0.136,0.012),damp);
        bed *= (0.28+grain)*sq(0.19+strata)*(0.22+0.75*glow(grade,0.127));
        bed += vec3f(0.78,0.417,0.084)*sq(medium)*sq(grain)*glow(grade+0.009,0.023);
        c = mix(c,bed,mask);
    }
    for (var j: i32 = 0; j<4; j++) {
        var k: f32 = f32(j);
        var b: vec2f = vec2f(0.072*k-0.064,-0.556-0.049*k+0.137*sin(1.1*k+0.39));
        var radii: vec2f = vec2f(0.224-0.004*k,0.146+0.025*cos(k*3.1));
        var q: vec2f = (p-b)/radii;
        var rd: f32 = length(q);
        var d: f32 = (rd-1.0)*radii.y-cover;
        if (d>0.023) { continue; }
        var normal: vec3f = normalize(vec3f(q,0.09+sqrt(sat(1.0-dot(q,q))))+vec3f(0.57*(grain-0.45),0.69*(medium-0.58),0.14*coarse));
        var crest: f32 = sat(dot(normal,vec3f(0.624,0.775,-0.076)));
        var leaf: f32 = smoothstep(0.35,0.77,coarse+0.43*q.y-0.22*medium);
        var rock: vec3f = mix(vec3f(0.008,0.004,0.002),vec3f(0.195,0.099,0.046),coarse*grain);
        rock += vec3f(0.46,0.349,0.26)*glow(normal.x-0.61,0.094)*sq(crest)*sq(grain);
        var moss: vec3f = vec3f(0.112,0.142,0.009)*sq(medium)+vec3f(0.241,0.136,0.011)*grain;
        var pebble: vec3f = mix(rock,moss,leaf)*(0.14+1.35*sq(crest))*(0.5+grain);
        pebble += vec3f(2.37,1.17,0.365)*sq(sq(grain))*crest*glow(d+0.014,0.031);
        var rim: f32 = glow(d,0.003)*crest;
        pebble += vec3f(0.85,0.375,0.022)*rim;
        c *= 1.0-0.56*glow(d,0.012)*ink(d-0.018,0.005);
        c = mix(c,pebble,ink(d,0.0024+0.0014*k));
        var phi: f32 = angleOf(q)+0.007*sin(46.0*q.x);
        var station: f32 = phi*109.0+4.9*grain+1.7*medium;
        var id: f32 = floor(station);
        var seed: f32 = hashCell(vec2f(id,k));
        var hair: f32 = abs(fract(station)-0.5)-0.169;
        var tips: f32 = ink(hair,0.31)*ink(d-0.019*seed,0.004)*smoothstep(-0.005,0.001,d);
        c = mix(c,vec3f(1.41,0.714,0.133)*sq(crest)*seed,tips*leaf);
    }
    return c;
}

fn draw(pixel: vec2f) -> vec4f {
    var p: vec2f = meadow(pixel);
    var t: f32 = 6.2831853*fract(uniforms.time);
    var c: vec3f = sampleScene(pixel);
    for (var j: i32 = 0; j<5; j++) {
        if (j>=3 && p.y> -0.47) { break; }
        var l: f32 = f32(j);
        var freq: f32 = 4.4-0.85*min(2.71,l)+0.157*sin(l*8.1);
        var q: vec2f = p*vec2f(freq,1.0)+vec2f(0.71*l-0.32*uniforms.travel,0.08*l);
        var id: f32 = floor(q.x);
        var h: f32 = hashCell(vec2f(id*3.0+19.0,l+28.0));
        var scatter: f32 = hashCell(vec2f(id+214.0,l+75.0));
        var s: f32 = 0.058+0.03*h+0.028*l;
        var v: vec2f = vec2f((fract(q.x)-0.5)/freq,q.y+0.088+0.21*l-0.31*h+0.17*step(2.5,l)+0.256*(scatter-0.5));
        v.x += 0.018*sin(2.0*t+15.0*h+v.y*3.0)+0.012*uniforms.breeze;
        var haze: f32 = (0.19+0.093*l)*ink(p.y+0.66*step(2.5,l)-0.49*(1.0-step(2.5,l)),0.138);
        var head: vec2f = spin(v/(s*(0.72+0.39*scatter)),0.648-h*1.237);
        var rim: f32 = oval(head,vec2f(0.723,0.364));
        var soft: f32 = 0.29+0.54*uniforms.focus;
        var bud: vec3f = mix(c,vec3f(0.026,0.066,0.018),ink(max(head.y,abs(head.x)-0.052),0.32));
        var lobe: f32 = sin(9.0*angleOf(head)+h*43.0);
        bud = mix(bud,vec3f(0.287,0.227,0.104)*(0.49+0.86*scatter),ink(rim-0.066*lobe,soft));
        bud = mix(bud,vec3f(0.29,0.109,0.014),ink(length(head)-0.31,soft));
        c = mix(c,bud,haze*(1.0-smoothstep(0.39,0.5,abs(fract(q.x)-0.5))));
    }
    c = hummock(c,p,t);
    var v: vec2f = spin(p-flower(),-0.43+0.135*uniforms.breeze);
    c = daisy(c,v/0.674,0.83*scaleView()/(magnification()*0.674)+0.0011*uniforms.focus);
    var shade: vec2f = (p-thorax(t)+vec2f(0.101,0.35))*vec2f(3.47,6.2);
    c *= 1.0-0.53*exp(-dot(shade,shade))*(1.0-uniforms.hover);
    if (p.y< -0.572) {
        var fall: f32 = smoothstep(0.598,1.34,-p.y);
        var shadeLeaf: vec3f = vec3f(0.005,0.014,0.001);
        for (var i: i32 = 0; i<8; i++) {
            var k: f32 = f32(i);
            var h: f32 = rnd(17.0+k);
            var start: vec2f = vec2f(0.83-0.17*k,-1.27+0.19*h);
            var axis: vec2f = unit(0.61+1.74*h+0.047*sin(2.0*t+k));
            var delta: vec2f = p-start;
            var w: f32 = dot(delta,axis);
            var s: f32 = dot(delta,vec2f(-axis.y,axis.x))-0.124*sin(w*4.0+12.0*h);
            var edge: f32 = oval(vec2f(w,s),vec2f(0.723,0.041+0.063*h));
            var blade: vec3f = shadeLeaf+vec3f(0.129,0.157,0.016)*glow(s-0.024,0.034)*(0.51+0.42*cos(s*63.0));
            blade += vec3f(0.254,0.175,0.035)*glow(edge,0.013)*sat(0.43+8.0*s);
            c = mix(c,blade,ink(edge,0.026+0.032*h)*fall);
        }
        c *= 1.0-0.42*fall;
    }
    return vec4f(c,1.0);
}

@fragment
fn main(@builtin(position) pos: vec4f) -> @location(0) vec4f { return draw(pos.xy); }
