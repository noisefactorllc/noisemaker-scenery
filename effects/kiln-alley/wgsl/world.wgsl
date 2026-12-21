// SPDX-FileCopyrightText: 2026 Noise Factor LLC
// SPDX-License-Identifier: MIT

struct Uniforms {
    resolution: vec2f,
    time: f32,
    travel: f32,
    approach: f32,
    altitude: f32,
    heat: f32,
    glaze: f32,
    focus: f32,
    motes: f32,
}
@group(0) @binding(0) var<uniform> uniforms: Uniforms;
@group(0) @binding(1) var claySampler: sampler;
@group(0) @binding(2) var poseTex: texture_2d<f32>;
@group(0) @binding(3) var boundsTex: texture_2d<f32>;
@group(0) @binding(4) var clayTex: texture_2d<f32>;
@group(0) @binding(5) var hillsTex: texture_2d<f32>;
@group(0) @binding(6) var bedTex: texture_2d<f32>;
@group(0) @binding(7) var blockTex: texture_2d<f32>;
@group(0) @binding(8) var ceilingTex: texture_2d<f32>;
@group(0) @binding(9) var flameTex: texture_2d<f32>;

fn hashCell(p: vec2f) -> f32 {
    var h: u32 = (u32(i32(p.x))*1597334677u) ^ (u32(i32(p.y))*3812015801u);
    h = (h ^ (h >> 16u))*2246822519u;
    h = (h ^ (h >> 13u))*3266489917u;
    return f32(h ^ (h >> 16u)) * 2.32830643654e-10;
}

fn noise2(p: vec2f) -> f32 {
    var i: vec2f = floor(p);
    var f: vec2f = fract(p);
    f = f*f*(vec2f(3.0)-2.0*f);
    return mix(mix(hashCell(i),hashCell(i+vec2f(1.0,0.0)),f.x),
               mix(hashCell(i+vec2f(0.0,1.0)),hashCell(i+vec2f(1.0)),f.x),f.y);
}

fn sat(a: f32) -> f32 { return clamp(a,0.0,1.0); }
fn sq(a: f32) -> f32 { return a*a; }
fn turn(p: vec2f, a: f32) -> vec2f {
    return p*cos(a)+vec2f(-p.y,p.x)*sin(a);
}

fn turnTime() -> f32 { return fract(uniforms.time)*6.28318530718; }
fn bell(x: f32) -> f32 { return exp(-x*x); }
fn gradeY(z: f32) -> f32 { return 0.117*z; }
fn camera() -> vec3f {
    var t: f32 = turnTime();
    var z: f32 = -0.041+0.79*(uniforms.approach-0.5)+0.071*sin(2.0*t);
    return vec3f(0.503+0.399*(uniforms.travel-0.5),1.213+0.371*(uniforms.altitude-0.5)+gradeY(z),z);
}

fn viewRay(uv: vec2f) -> vec3f {
    var t: f32 = turnTime();
    var narrow: f32 = 1.0-smoothstep(0.69,1.41,uniforms.resolution.x/uniforms.resolution.y);
    var lens: vec2f = (uv-vec2f(0.5))*uniforms.resolution/min(uniforms.resolution.y,uniforms.resolution.x*1.397);
    var yz: vec2f = turn(vec2f(lens.y,1.076-0.427*narrow),-0.087+0.013*cos(2.0*t));
    var xz: vec2f = turn(vec2f(lens.x,yz.y),0.163+0.031*sin(t)+0.022*narrow);
    return normalize(vec3f(xz.x,yz.x,max(0.003,xz.y)));
}

fn kilnID(z: f32) -> f32 { return clamp(floor((z-3.481)/3.371+0.5),0.0,4.0); }
fn mouth(k: f32) -> vec3f {
    var z: f32 = 3.481+3.371*k;
    return vec3f(-1.761,gradeY(z)+1.113,z);
}
fn flameTint() -> vec3f { return vec3f(1.0,0.211,0.017); }
fn glow(k: f32) -> f32 {
    var t: f32 = turnTime();
    var f: f32 = 0.131*sin(t*8.0+k*2.71)+0.071*cos(t*13.0-k*1.71)+0.037*sin(t*19.0+k*9.17);
    return (0.51+1.19*uniforms.heat+f)*(0.701+0.19*cos(3.511*k)+0.121*bell(k*9.1));
}

fn clayAt(p: vec2f) -> vec4f {
    let q = abs(fract(p/9.0)*2.0-vec2f(1.0))*958.999;
    return textureSampleLevel(clayTex,claySampler,(q+vec2f(0.5))/960.0,0.0);
}
fn flameAt(p: vec2f) -> vec4f {
    let q = clamp(p*252.0+vec2f(255.5,0.5),vec2f(0.0),vec2f(510.999,494.999));
    return textureSampleLevel(flameTex,claySampler,(q+vec2f(0.5))/vec2f(512.0,496.0),0.0);
}
fn sideOf(x: f32) -> f32 { return 2.0*step(0.0,x)-1.0; }
fn reciprocal(x: f32) -> f32 { return sideOf(x)/max(0.00000001,abs(x)); }
fn inverseRay(d: vec3f) -> vec3f {
    return (2.0*step(vec3f(0.0),d)-vec3f(1.0))/max(abs(d),vec3f(0.00000001));
}
fn fireSpread(z: f32, k: f32) -> f32 {
    var offset: f32 = z-mouth(k).z;
    if (k==0.0 && offset<0.0) { return 1.0; }
    if (k==4.0 && offset>0.0) { return 1.0; }
    return 1.0-smoothstep(1.171,1.6855,abs(offset));
}
fn flameLight(p: vec3f, n: vec3f, ray: vec3f, albedo: vec3f, wet: f32) -> vec3f {
    var k: f32 = kilnID(p.z);
    var source: vec3f = mouth(k);
    var delta: vec3f = source-p;
    var dist: f32 = dot(delta,delta);
    var lightDir: vec3f = delta*inverseSqrt(max(dist,0.00001));
    var r: vec3f = reflect(ray,n);
    var align: f32 = sat(dot(lightDir,r));
    var spread: f32 = fireSpread(p.z,k);
    var power: f32 = glow(k)*0.917*spread/(0.79+dist);
    var sky: vec3f = vec3f(0.481,0.521,0.617)*(0.31+0.61*sat(0.47+0.53*n.y));
    var ambient: f32 = 0.871+0.219*smoothstep(0.13,1.71,1.591-p.x);
    var c: vec3f = albedo*sky*ambient;
    c += flameTint()*power*(albedo*(0.431+1.31*sat(dot(n,lightDir)))+vec3f(wet*pow(align,17.0)*1.71));
    c += vec3f(0.211,0.237,0.279)*ambient*wet*pow(sat(dot(r,normalize(vec3f(0.041,0.491,1.0)))),11.71);
    return c;
}

fn trace(eye: vec3f, ray: vec3f, limit: f32) -> vec3f {
    var best: vec3f = vec3f(limit,-1.0,0.0);
    var inv: vec3f = inverseRay(ray);
    for (var g: i32 = 0; g < 20; g++) {
        var lo: vec4f = textureLoad(boundsTex,vec2i(0,g),0);
        var hi: vec4f = textureLoad(boundsTex,vec2i(1,g),0);
        var t0g: vec3f = (lo.xyz-eye)*inv;
        var t1g: vec3f = (hi.xyz-eye)*inv;
        var entry: vec3f = min(t0g,t1g);
        var exitT: vec3f = max(t0g,t1g);
        var start: f32 = max(0.0,max(entry.x,max(entry.y,entry.z)));
        if (start >= best.x || start > min(exitT.x,min(exitT.y,exitT.z))) { continue; }
        for (var i: i32 = i32(lo.w); i < i32(hi.w); i++) {
            var rel: vec3f = eye-textureLoad(poseTex,vec2i(0,i),0).xyz;
            var u: vec4f = textureLoad(poseTex,vec2i(1,i),0);
            var v: vec4f = textureLoad(poseTex,vec2i(2,i),0);
            var w: vec4f = textureLoad(poseTex,vec2i(3,i),0);
            var o: vec3f = vec3f(dot(u.xyz,rel),dot(v.xyz,rel),dot(w.xyz,rel));
            var d: vec3f = vec3f(dot(u.xyz,ray),dot(v.xyz,ray),dot(w.xyz,ray));
            var extent: vec3f = vec3f(u.w,v.w,w.w);
            var invLocal: vec3f = inverseRay(d);
            var c0: vec3f = (-extent-o)*invLocal;
            var c1: vec3f = (extent-o)*invLocal;
            var a: vec3f = min(c0,c1);
            var b: vec3f = max(c0,c1);
            var nearT: f32 = max(a.x,max(a.y,a.z));
            var farT: f32 = min(b.x,min(b.y,b.z));
            if (nearT > 0.0 && nearT < min(farT,best.x)) {
                best = vec3f(nearT,f32(i),farT-nearT);
            }
        }
    }
    return best;
}

fn hearth(eye: vec3f, ray: vec3f, start: f32, stopT: f32, back: vec3f, id: f32) -> vec4f {
    var depth: f32 = stopT;
    var c: vec3f = back;
    var t: f32 = turnTime();
    for (var j: i32 = 0; j < 8; j++) {
        var k: f32 = f32(j);
        var u: f32 = f32(j % 3) - 1.0;
        var row: f32 = floor(k / 3.0);
        var base: vec3f = vec3f(-0.831 + 0.201 * u, -0.811 + 0.207 * row, 0.071 * sin(3.71 * k));
        var dir: vec3f = normalize(vec3f(0.181 * cos(k * 9.11), 0.167 * sin(k * 4.931) - 0.311, 1.0));
        if (row == 1.0) {
            base = vec3f(-0.817, -0.609 + 0.057 * u, 0.237 * u);
            dir = normalize(vec3f(1.0, -0.119 + 0.211 * cos(4.71 * k), 0.171 * u));
        }
        var o: vec3f = eye - base;
        var rad: f32 = 0.101 + 0.017 * sin(1.731 * k);
        var len: f32 = 0.367 + 0.071 * cos(11.71 * k);
        if (row==1.0) { len = 0.289+0.041*u; }
        var side: f32 = dot(o, dir);
        var slope: f32 = dot(ray, dir);
        var v: vec3f = ray - dir * slope;
        var a: vec3f = o - dir * side;
        var A: f32 = max(dot(v, v), 0.000001);
        var B: f32 = dot(v, a);
        var h: f32 = B * B - A * (dot(a, a) - rad * rad);
        if (h < 0.0) { continue; }
        var root: f32 = sqrt(h);
        var inv: f32 = mix(-1.0, 1.0, step(0.0, slope)) / max(abs(slope), 0.000001);
        var cap: f32 = -side * inv - abs(inv) * len;
        var s: f32 = max(cap, (-B - root) / A);
        if (s >= depth || s < start || s > min((-B + root) / A, -side * inv + abs(inv) * len)) { continue; }
        depth = s;
        var n: vec3f = normalize(a + v * s + vec3f(0.000001));
        if (cap >= s) { n = -mix(-1.0, 1.0, step(0.0, slope)) * dir; }
        var p: vec3f = eye + ray * s;
        // Alligator-charred deep black bark cracked by glowing incandescent ember grids.
        var along: f32 = dot(p-base,dir);
        var lateral: vec3f = normalize(cross(dir,vec3f(0.0,1.0,0.0)));
        var up: vec3f = cross(lateral,dir);
        var nx: f32 = dot(lateral,n);
        var ny: f32 = dot(up,n);
        var around: f32 = atan2(ny,sideOf(nx)*max(abs(nx),0.000001));
        var bark: vec2f = vec2f(along*17.71+0.117*sin(around*3.0+4.11*along),around*1.90985932);
        var coal: vec4f = clayAt(vec2f(along * 1.45, p.y * 1.8 + 0.65 * p.z));
        var crackTex: vec4f = clayAt(vec2f(along * 5.2, p.y * 6.4 + p.z * 3.1));
        var gridCrack: f32 = smoothstep(0.62, 0.86, coal.w) * (0.45 + 0.55 * smoothstep(0.35, 0.78, crackTex.y));
        var seam: vec2f = abs(fract(bark+vec2f(0.917*coal.y+0.311*crackTex.w+0.49*crackTex.y,0.671*crackTex.x+0.69*coal.x))-vec2f(0.5));
        var fault: f32 = smoothstep(0.347,0.491,max(seam.x,seam.y)+0.217*(coal.y-0.51)+0.149*crackTex.w);
        var charcoal: f32 = 0.033+0.961*pow(sat(1.0-1.571*max(seam.x,seam.y)),0.47);
        var end: f32 = sat(abs(dot(dir,n)));
        var radial: f32 = length(a+v*s)/rad;
        var rings: f32 = sin(radial*39.71+coal.x*11.19+crackTex.z*4.71);
        var tips: f32 = smoothstep(0.71,0.98,rings)*0.11+0.371*gridCrack+0.371*crackTex.w*coal.z+0.131*radial*radial*crackTex.z;
        gridCrack = mix((1.0-0.971*fault)*(0.11*gridCrack+charcoal),tips,end);
        var heatZone: f32 = smoothstep(0.17,0.83,0.71*coal.y+0.19*coal.x+0.29*crackTex.y);
        gridCrack *= (0.079+0.921*heatZone)*(0.177+0.719*crackTex.z+0.29*coal.x);
        var underGlow: f32 = (1.0 - smoothstep(-0.55, 0.18, n.y)) * 0.65;
        var emberPulse: f32 = 0.71 + 0.18 * sin(t * 6.0 + k * 2.3 + along * 8.0);
        var rim: f32 = pow(sat(1.0 + dot(ray, n)), 3.2);
        var charredWood: vec3f = vec3f(0.011,0.008,0.006)*(0.4+0.8*coal.z);
        var ashCover: f32 = smoothstep(0.371,0.711,coal.x+0.111*crackTex.z-0.071*coal.z);
        charredWood += vec3f(0.391,0.219,0.153)*ashCover*sat(n.y+0.291)*(1.0-fault)*crackTex.z;
        var emberRed: vec3f = vec3f(2.45, 0.24, 0.012);
        var emberGold: vec3f = vec3f(4.31, 1.013, 0.079);
        var emberCol: vec3f = mix(emberRed, emberGold, smoothstep(0.55, 0.94, gridCrack + underGlow * 0.45));
        c = charredWood + emberCol * (gridCrack * 1.311 + underGlow * 0.091 + rim * 0.119) * emberPulse * glow(id);
    }
    var stepT: f32 = min(2.81,max(0.0,depth-start))/23.0;
    var sum: vec3f = vec3f(0.0);
    var tau: f32 = 1.0;
    for (var j: i32 = 0; j<23; j++) {
        var q: vec3f = eye+ray*(start+(f32(j)+0.5)*stepT);
        var y: f32 = q.y+0.917;
        var a: f32 = q.x+0.751;
        var shear: f32 = 0.051*sin(3.0*t+id+3.31*y);
        var u: f32 = 0.61*q.z+0.871*a+shear;
        var fire: vec4f = flameAt(vec2f(u,y));
        var side: f32 = clayAt(vec2f(1.37*q.x+0.47*q.z+id,0.91*y-9.0*fract(uniforms.time))).y;
        var plume: f32 = fire.x-5.71*sq(a+0.097)+0.41*(side-0.491);
        var shell: f32 = bell((plume-0.079)*27.71)+fire.z*bell(4.1*a);
        var core: f32 = smoothstep(0.07,0.81,plume);
        var density: f32 = smoothstep(0.0,0.33,y-0.211)+0.217;
        if (depth<stopT) { density *= 0.033; }
        density *= fire.w*(smoothstep(-0.077,0.31,plume)*0.73+0.71*shell);
        var hue: vec3f = mix(vec3f(2.517,0.191,0.003),vec3f(7.731,2.41,0.031),core);
        hue += vec3f(7.711,2.711,0.079)*shell+vec3f(3.791,3.11,0.561)*sq(core);
        var opacity: f32 = 1.0-exp(-stepT*(5.71+6.71*uniforms.heat)*density);
        sum += hue*opacity*tau;
        tau *= 1.0-opacity;
    }
    return vec4f(c*tau+sum*glow(id)*0.87,depth);
}
fn brick(p: vec3f, n: vec3f, ray: vec3f, uv: vec2f, pattern: vec2f, age: f32) -> vec3f {
    var m: vec4f = clayAt(uv * 0.771);
    var s: vec4f = clayAt(uv * 3.11);
    var t: vec2f = pattern;
    t.x += 0.491 * floor(t.y);
    var cellId: vec2f = floor(t);
    var edge: vec2f = abs(fract(t) - vec2f(0.5));
    var joint: f32 = 0.5 - max(edge.x, edge.y);
    var seed: f32 = hashCell(cellId);
    // Softer natural hand-laid mortar crevices.
    var erosion: f32 = smoothstep(0.008, 0.068, joint + 0.16 * (s.y - 0.51) + 0.045 * (m.z - 0.5));
    var cool: f32 = sat(m.x * 1.55 - 0.36 + 0.12 * seed);
    var kilnBrick: vec3f = mix(vec3f(0.24, 0.072, 0.028), vec3f(0.38, 0.21, 0.125), seed);
    kilnBrick = mix(kilnBrick, vec3f(0.048, 0.038, 0.034), sat(0.72 * cool + age));
    kilnBrick *= (0.58 + 0.68 * s.z) * (0.48 + 0.78 * s.y);
    // Subtle dark-green damp kiln moss tucked along cool mortar seams.
    var mortarMoss: vec3f = mix(vec3f(0.065, 0.055, 0.044), vec3f(0.036, 0.072, 0.018), smoothstep(0.45, 0.80, m.x));
    var base: vec3f = mix(mortarMoss, kilnBrick, 0.32 + 0.68 * erosion);
    base += vec3f(0.26, 0.25, 0.20) * smoothstep(0.72, 0.85, m.y + 0.12 * s.z);
    var tRef: vec3f = vec3f(0.0, 1.0, 0.0);
    if (abs(n.y) > 0.8) { tRef = vec3f(1.0, 0.0, 0.0); }
    var tangent: vec3f = normalize(cross(n, tRef));
    var b: vec3f = cross(n, tangent);
    var g: vec3f = normalize(n + (s.y - 0.5) * tangent * 0.68 + (s.x - 0.5) * b * 0.74 + (0.90 - erosion) * tangent * 0.36);
    var wet: f32 = sat(m.x + 0.34 * s.y - 0.36);
    return flameLight(p, g, ray, base, wet) * (0.46 + 0.54 * erosion);
}

fn bend(z: f32) -> f32 {
    var front: f32 = -0.331+0.317*sin(0.67*z+0.71)+0.191*sin(z*1.031);
    var farLane: f32 = -0.219+0.791*sin(z*0.671)+0.39*cos(z*0.39-1.0);
    return mix(front,farLane,smoothstep(5.0,11.0,z));
}
fn pavingFinish(p: vec3f, n: vec3f, ray: vec3f, bed: vec4f) -> vec3f {
    var s: vec4f = clayAt(p.xz*1.71);
    var m: vec4f = clayAt(p.xz*0.591);
    var wear: vec4f = clayAt(vec2f(4.71*p.x,3.171*p.z));
    var h: f32 = bed.x;
    var seed: f32 = bed.y;
    var margin: f32 = bed.z;
    var shMask: f32 = smoothstep(0.191,0.671,bed.w);
    var age: f32 = smoothstep(0.451,1.047,abs(p.x-bend(p.z))+0.31*(m.x-0.57));
    var clay: vec3f = mix(vec3f(0.139,0.041,0.019),vec3f(0.397,0.201,0.103),seed);
    clay = mix(clay,vec3f(0.077,0.073,0.069),smoothstep(0.61,0.83,s.x+0.51*(m.y-0.39)));
    var stone: vec3f = mix(vec3f(0.061,0.041,0.029),vec3f(0.191,0.219,0.021),smoothstep(0.441,0.67,m.x));
    age = max(age,smoothstep(0.381,0.891,p.x+0.281*(m.y-0.5))*(1.0-smoothstep(7.1,16.9,p.z)));
    clay = mix(clay,stone,0.91*age);
    clay *= 0.63+0.93*wear.y;
    clay += vec3f(0.31,0.31,0.231)*smoothstep(0.69,0.877,0.619*wear.y+0.39*s.z);
    clay *= (0.317+0.91*s.x+0.391*wear.z)*(0.47+0.53*margin);
    var shCol: vec3f = mix(vec3f(0.061,0.131,0.121),vec3f(0.261,0.179,0.093),fract(seed*7.13));
    var g: vec3f = normalize(n+0.231*(wear.xyz-vec3f(0.5)));
    var c: vec3f = flameLight(p,g,ray,mix(clay,shCol,shMask),0.07);
    var puddle: f32 = smoothstep(0.31,0.671,m.y+0.13*s.y-0.171*age-0.137*wear.w);
    var smoothN: vec3f = normalize(vec3f(0.113*(s.y-0.5),1.0,0.071*(s.x-0.5)-0.117));
    var r: vec3f = reflect(ray,normalize(mix(g,smoothN,puddle*0.93)));
    var wet: vec3f = vec3f(0.193,0.227,0.271)*smoothstep(0.11,0.41,r.y);
    wet *= (0.39+0.71*m.x)*smoothstep(-0.11,0.41,r.z);
    var k: f32 = kilnID(p.z);
    var lamp: vec3f = mouth(k)-p;
    var reflected: f32 = sat(dot(normalize(lamp),r));
    var attenuation: f32 = fireSpread(p.z,k);
    var lobes: vec3f = vec3f(1.19,0.271,0.011)*glow(k)*attenuation;
    wet += lobes*(0.73*pow(reflected,47.0)+4.31*pow(reflected,173.0));
    if (r.x< -0.11) {
        var flight: f32 = (-2.51-p.x)/r.x;
        var landing: vec3f = p+flight*r;
        var id: f32 = kilnID(landing.z);
        var u: vec3f = landing-mouth(id);
        var fire: vec4f = flameAt(vec2f(u.z,u.y+0.917));
        var slit: f32 = smoothstep(-0.913,-0.719,u.y);
        wet += vec3f(9.171,2.831,0.31)*glow(id)*fire.y*slit;
    }
    var sheet: f32 = smoothstep(0.019,0.037,h+0.007*(wear.y-0.511));
    var pool: f32 = (1.0-sheet)*smoothstep(0.117,0.571,n.y)*smoothstep(0.19,0.57,m.x);
    var reflection: f32 = pow(sat(1.0+dot(ray,smoothN)),2.0);
    var glimmer: f32 = smoothstep(0.43,0.731,0.571*s.y+0.71*wear.z-0.39*wear.w);
    var skyGate: f32 = smoothstep(0.21,0.71,r.y+0.271*r.z)*(1.0-smoothstep(0.279,0.513,abs(r.x+0.11)));
    var water: f32 = pool*0.73+glimmer*puddle*skyGate;
    wet += vec3f(0.231,0.251,0.271)*sq(water)*sq(glimmer)*(0.23+0.81*reflection);
    var shine: f32 = sat(puddle+shMask+0.31*s.w);
    c += wet*(1.07*shine+0.31*pool)*(0.07+0.93*margin)*(0.37+0.63*sq(sat(1.0+dot(ray,g))));
    var glint: f32 = sq(sat(n.y))*smoothstep(0.55,0.79,0.69*s.y+0.37*wear.z);
    c += vec3f(0.117,0.137,0.157)*(0.31+0.91*puddle+0.93*shMask)*glint;
    c += vec3f(0.19,0.161,0.137)*wear.w*wear.z*sat(n.y)*shMask;
    var valley: f32 = smoothstep(4.1,14.7,p.z);
    var sun: f32 = smoothstep(0.17,0.69,0.51*m.x+0.41*s.x+0.29*m.y);
    c += vec3f(0.311,0.249,0.167)*valley*sun*sq(sat(n.y));
    c *= 0.591+0.671*sq(m.x)+0.29*wear.y;
    c += vec3f(0.137,0.131,0.121)*wear.w*wear.z*sat(n.y)*age;
    c *= 0.211+0.789*margin;
    c *= 0.49+0.51*sat(0.21+0.79*n.y);
    c *= 0.73 + 0.27 * smoothstep(0.017, 0.43, 1.139 - p.x);
    var stack: f32 = abs(fract((p.z - 5.147) / 3.371 + 0.5) - 0.5);
    c *= 1.0 - 0.72 * smoothstep(4.61, 5.2, p.z) * (1.0 - smoothstep(0.06, 0.19, stack)) * (1.0 - smoothstep(-1.41, -0.71, p.x));
    c *= 1.0 - 0.74 * bell(length(p.xz - vec2f(-1.191, 6.317)) * 3.717);
    c += vec3f(0.079,0.091,0.111)*sq(wear.y)*glimmer*sq(sat(n.y));
    var moss: f32 = smoothstep(0.41,0.711,0.51*m.x+0.71*s.y+0.13*wear.w-0.231*wear.z);
    c += age*vec3f(0.291,0.301,0.031)*moss*sq(wear.y)*sat(n.y+0.19);
    c += vec3f(1.03,0.301,0.011)*glow(k)*attenuation*sq(sat(r.y))*bell(2.71*(p.x+1.41))*sat(n.y)*glimmer;
    return c;
}

// A ray crosses a bilinear patch as a quadratic. Keep the entering
// root even when a ray starts in the opposite half of a saddle.
fn entering(a: f32, b: f32, c: f32) -> f32 {
    var det: f32 = b*b-4.0*a*c;
    if (det<0.0) { return 131.0; }
    var s: f32 = sqrt(det);
    if (b<0.0) { return 2.0*c/max(0.000000001,s-b); }
    if (a< -0.000000001) { return (-b-s)/(2.0*a); }
    return 131.0;
}
fn road(eye: vec3f, ray: vec3f, limit: f32) -> f32 {
    var freq: vec2f = vec2f(80.0,48.0);
    var vel: vec2f = ray.xz*freq;
    var advance: vec2f = step(vec2f(0.0),vel);
    var inv: vec2f = vec2f(1.0)/max(vec2f(0.0000001),abs(vel));
    var start: f32 = eye.y-gradeY(eye.z);
    var rise: f32 = ray.y-0.117*ray.z;
    var desc: f32 = 0.121*ray.z-rise;
    if (desc<=0.0) { return limit; }
    var d: f32 = max(0.0,(start-0.433-0.121*eye.z)/desc);
    for (var j: i32 = 0; j<1984; j++) {
        if (d>=limit) { break; }
        var q: vec2f = (eye.xz+d*ray.xz)*freq+vec2f(192.0,0.0);
        var lo: vec2f = mix(ceil(q)-vec2f(1.0),floor(q),advance);
        if (lo.x<0.0 || lo.x>382.0 || lo.y>=1535.0) { break; }
        if (lo.y<0.0) { d = -eye.z/ray.z+0.00001; continue; }
        var cell: vec2i = vec2i(lo);
        var edge: vec2f = abs((floor(lo/8.0)+advance)*8.0-q)*inv;
        var stepT: f32 = min(edge.x,edge.y);
        var y: f32 = start+d*rise;
        if (y+min(0.0,rise)*stepT>textureLoad(ceilingTex,cell/8,0).x) {
            d += stepT+0.0000071;
            continue;
        }
        var h: vec4f = textureLoad(blockTex,cell,0);
        var f: vec2f = q-lo;
        edge = abs(advance-f)*inv;
        stepT = min(edge.x,edge.y);
        var slope: vec2f = h.yz-vec2f(h.x);
        var twist: f32 = h.w-h.z-slope.x;
        var c: f32 = y-h.x-dot(slope,f)-twist*f.x*f.y;
        if (c<=0.0) { return d; }
        var b: f32 = rise-dot(slope,vel)-twist*dot(f.yx,vel);
        var hit: f32 = entering(-twist*vel.x*vel.y,b,c);
        if (hit>=0.0 && hit<=stepT) { return min(limit,d+hit); }
        d += stepT+0.0000071;
    }
    return limit;
}
fn paving(eye: vec3f, ray: vec3f, hit: vec4f) -> vec4f {
    var d: f32 = road(eye,ray,hit.w);
    if (d>=hit.w) { return hit; }
    var p: vec3f = eye+ray*d;
    var q: vec2f = clamp(p.xz*vec2f(80.0,48.0)+vec2f(192.0,0.0),vec2f(0.0),vec2f(382.999,1534.999));
    var ij: vec2i = vec2i(q);
    var f: vec2f = fract(q);
    var h: vec4f = textureLoad(blockTex,ij,0);
    var x: f32 = mix(h.x-h.y,h.z-h.w,f.y);
    var z: f32 = mix(h.x-h.z,h.y-h.w,f.x);
    var normal: vec3f = normalize(vec3f(80.0*x,1.0,48.0*z-0.117));
    var bed: vec4f = mix(mix(textureLoad(bedTex,ij,0),textureLoad(bedTex,ij+vec2i(1,0),0),f.x),
                   mix(textureLoad(bedTex,ij+vec2i(0,1),0),textureLoad(bedTex,ij+vec2i(1),0),f.x),f.y);
    return vec4f(pavingFinish(p,normal,ray,bed),d);
}
fn firebox(eye: vec3f, ray: vec3f, hit: vec4f) -> vec4f {
    if (ray.x> -0.001) { return hit; }
    var depth: f32 = (-1.761-eye.x)/ray.x;
    if (depth>hit.w) { return hit; }
    var p: vec3f = eye+depth*ray;
    if (p.z>18.1) { return hit; }
    var rise: f32 = p.y-gradeY(p.z);
    if (rise>2.639) {
        var o: vec2f = vec2f(eye.x+2.794,eye.y-gradeY(eye.z)-2.639);
        var v: vec2f = vec2f(ray.x,ray.y-0.117*ray.z);
        var a: f32 = dot(v,v);
        var b: f32 = dot(o,v);
        var h: f32 = b*b-a*(dot(o,o)-1.033*1.033);
        if (h<0.0) { return hit; }
        depth = (-b-sqrt(h))/a;
        p = eye+depth*ray;
        if (p.z>18.1 || depth>=hit.w) { return hit; }
    }
    var k: f32 = kilnID(p.z);
    var q: vec3f = p-mouth(k);
    var radial: vec2f = vec2f(q.z,max(0.0,q.y));
    var r: f32 = length(radial);
    if (r>1.493 || q.y< -0.917) {
        var u: f32 = max(p.y-gradeY(p.z)-2.639,0.0);
        var n: vec3f = normalize(vec3f(p.x+2.794,u,-0.117*u));
        var uv: vec2f = vec2f(p.z,p.y-gradeY(p.z)-q.x);
        var c: vec3f = brick(p,n,ray,uv,uv*vec2f(2.75,5.71),0.111);
        var stone: vec4f = clayAt(uv*1.91);
        var fines: vec4f = clayAt(uv*5.71);
        var weather: f32 = smoothstep(0.461,0.671,0.61*stone.x+0.39*fines.y);
        var dapple: f32 = smoothstep(0.417,0.793,stone.y+0.317*(fines.z-0.51));
        c *= 0.341+0.731*stone.z+0.411*weather;
        c += vec3f(0.317,0.289,0.231)*weather*dapple*sq(fines.z);
        c += vec3f(0.167,0.171,0.031)*smoothstep(0.541,0.781,0.71*clayAt(uv*0.61).x+0.27*stone.y)*dapple;
        c += vec3f(0.491,0.397,0.321)*stone.w*sq(fines.y);
        c *= 0.71+0.63*dapple;
        return vec4f(c,depth);
    }
    var start: vec3f = mouth(k);
    var ro: vec3f = eye-start;
    var n: vec3f = vec3f(1.0,0.0,0.0);
    var reach: f32 = depth;
    var enter: f32 = depth;
    for (var j: i32 = 0; j<5; j++) {
        var layer: f32 = f32(j);
        var rad: f32 = 1.317-0.161*min(layer,3.0);
        var t: f32 = (-0.097*layer-ro.x)/ray.x;
        var here: vec3f = ro+ray*t;
        if (length(vec2f(max(here.y,0.0),here.z))>=rad) {
            reach = t;
            n = vec3f(1.0,0.0,0.0);
            break;
        }
        var endX: f32 = 0.097*(layer+1.0);
        if (j==4) { endX = 1.913; enter = t; }
        reach = (-endX-ro.x)/ray.x;
        var farP: vec3f = ro+ray*reach;
        if (farP.y< -0.917 || length(vec2f(max(farP.y,0.0),farP.z))>rad) {
            var a: f32 = dot(ray.yz,ray.yz);
            var b: f32 = dot(ro.yz,ray.yz);
            var disc: f32 = b*b-a*(dot(ro.yz,ro.yz)-rad*rad);
            var top: f32 = (-b+sqrt(max(0.0,disc)))/max(a,0.0000001);
            var side: f32 = (sideOf(ray.z)*rad-ro.z)*reciprocal(ray.z);
            var floorT: f32 = (-0.917-ro.y)*reciprocal(ray.y);
            if (ray.y<0.0 && floorT>t && floorT<reach) { reach = floorT; n = vec3f(0.0,1.0,0.0); }
            if (ro.y+side*ray.y<=0.0 && side>t && side<reach) { reach=side; n=vec3f(0.0,0.0,-1.0); }
            if (ro.y+top*ray.y>0.0 && top>t && top<reach) { reach=top; n=normalize(vec3f(0.0,-ro.yz-top*ray.yz)); }
            break;
        }
    }
    if (reach>hit.w) { return hit; }
    var wall: vec3f = ro+reach*ray;
    var wp: vec3f = eye+ray*reach;
    var axis: vec2f = vec2f(wall.z,max(0.0,wall.y));
    var angle: f32 = atan2(axis.y,sideOf(axis.x)*max(abs(axis.x),0.000001));
    var radius: f32 = length(axis);
    var pattern: vec2f = vec2f(angle*6.37,(radius-0.834)*6.21);
    if (wall.y<0.0) { pattern.x = wall.y*6.311; }
    var patina: vec2f = vec2f(wall.z,wall.y);
    if (n.x<0.71) {
        var arc: f32 = angle*0.811;
        if (wall.y<0.0) { arc = wall.y; }
        patina = vec2f(wall.x,arc);
        if (n.y>0.97 && wall.y<0.0) { patina.y = wall.z; }
        pattern = patina*vec2f(3.911,6.371);
    }
    var c: vec3f = brick(wp,n,ray,patina,pattern,0.09);
    var grid: vec2f = pattern+vec2f(0.491*floor(pattern.y),0.0);
    var joint: vec2f = abs(fract(grid)-vec2f(0.5));
    var wear: vec4f = clayAt(1.61*patina);
    var recess: f32 = smoothstep(0.373,0.467,max(joint.x,joint.y)+0.51*(wear.x-0.47));
    var ash: f32 = smoothstep(0.47,0.81,0.511*wear.y+0.271*wear.x+0.221*wear.z);
    var nearFire: f32 = smoothstep(0.271,0.691,-wall.x);
    var face: f32 = sat(0.49-0.43*n.z+0.37*n.y);
    var breakage: f32 = sat(1.0-0.81*recess+0.14*wear.w);
    var brickLight: f32 = hashCell(floor(grid));
    var score: f32 = bell(31.71*(joint.y-0.461))*wear.w;
    var state: f32 = 0.431+0.411*brickLight+0.319*wear.x;
    var spore: f32 = smoothstep(0.711,0.831,0.37*wear.z+0.47*wear.y+0.19*wear.w);
    var rim: f32 = smoothstep(0.66,1.0,breakage)*bell(23.71*(radius-1.311));
    c *= (0.29+0.29*nearFire)*(0.31+0.91*wear.z)*breakage;
    c += vec3f(0.157,0.129,0.091)*ash*breakage;
    var light: f32 = glow(k)*nearFire*face*(0.31+0.691*breakage)*(0.039+0.91*wear.y)*(0.39+0.91*wear.z);
    var spall: f32 = smoothstep(0.19,0.83,wear.x+0.47*(wear.y-0.5)+0.27*(wear.z-0.5));
    light *= 0.11+1.531*spall;
    c += vec3f(1.357,0.211,0.021)*light*(0.19+0.89*wear.z)*sat(0.67-0.75*wall.y);
    c += vec3f(0.21,0.091,0.021)*glow(k)*sq(sat(1.23-radius))*breakage;
    c += flameTint()*(0.017+0.097*sat(-wall.x))*glow(k)*sat(1.19-0.71*radius);
    c *= 0.63+0.71*wear.z;
    c += vec3f(0.091,0.073,0.051)*smoothstep(0.391,0.83,ash+0.19*wear.z)*spall;
    c *= state*(0.419+0.891*sq(sat(wear.x+0.113)));
    c += vec3f(0.371,0.29,0.231)*spore;
    c += vec3f(0.21,0.083,0.037)*(rim+0.417*score)*brickLight;
    c += vec3f(0.179,0.041,0.007)*sat(1.0+wall.x)*glow(k)*nearFire;
    var front: f32 = sat(1.0+wall.x*2.37);
    var salt: vec4f = clayAt((patina+0.437*patina.yx)*2.071);
    var crust: f32 = smoothstep(0.37,0.831,0.67*salt.y+0.39*wear.y);
    var broken: f32 = sat(0.11+0.37*breakage+0.73*crust);
    c += vec3f(0.119,0.097,0.083)*sq(salt.z)*broken*front;
    c += vec3f(0.151,0.087,0.041)*glow(k)*crust*sat(1.93-radius)*face;
    c += vec3f(0.51,0.41,0.31)*wear.w*sq(salt.y)*front;
    c += vec3f(0.319,0.061,0.003)*glow(k)*broken*sat(wear.z+0.43*salt.y)*sat(-1.93*wall.x)*sat(1.537-radius);
    c *= 0.777+0.633*crust;
    var edge: f32 = clamp((radius-0.834)/0.161,0.0,3.999);
    var proud: f32 = smoothstep(0.17,0.491,fract(edge)+0.091*(wear.x-0.5));
    var cavity: f32 = 1.0-smoothstep(0.017,0.171,fract(edge)+0.131*(wear.y-0.511));
    var soot: f32 = smoothstep(0.371,0.891,wear.x+0.311*(salt.z-0.411));
    var tip: f32 = bell(9.71*(fract(edge)-0.871+0.31*(salt.y-0.47)));
    var inset: f32 = sat(1.0+2.21*wall.x)*sat(n.x);
    var occ: f32 = mix(0.77,0.397+0.47*proud+0.11*soot,inset);
    var fine: f32 = smoothstep(0.273,0.819,0.37*wear.x+0.41*salt.y+0.31*wear.z);
    var lost: f32 = smoothstep(0.079,0.193,abs(fract(pattern.x+0.051*salt.y)-0.5));
    c *= mix(1.11,0.731+0.39*fine,lost);
    c += vec3f(0.261,0.119,0.039)*sat(0.53-0.51*n.y)*spall*sq(1.0-recess)*glow(k);
    c *= occ*(0.41+0.59*breakage)*(1.0-0.53*cavity*front);
    c += vec3f(0.207,0.119,0.071)*tip*inset*broken;
    c += vec3f(0.371,0.067,0.007)*glow(k)*nearFire*(0.27+0.83*wear.z)*sat(1.27-radius);
    if (wall.x< -0.381) {
        return hearth(ro,ray,max(enter,depth-0.31/ray.x),reach,c,k);
    }
    return vec4f(c,reach);
}

fn chimney(id: f32) -> vec3f {
    var z: f32 = 12.291+5.17*id;
    return vec3f(-2.379+0.191*id,5.631+0.117*z-0.217*id,z);
}
// Integrate the smoke in world space, front to back within each
// column. Each chimney or vent is clipped by the nearest solid.
fn ash(eye: vec3f, ray: vec3f, bg: vec3f, stopT: f32) -> vec3f {
    if (ray.y<0.043 || ray.x>0.41) { return bg; }
    var color: vec3f = bg;
    var t: f32 = turnTime();
    for (var i: i32 = 0; i<5; i++) {
        var k: f32 = f32(i);
        var origin: vec3f = chimney(1.0-k);
        var width: f32 = 0.29;
        if (i>=2) {
            var z: f32 = 11.741-3.371*(k-2.0);
            origin = vec3f(-1.781,gradeY(z)+2.577,z);
            width = 0.117;
        }
        var middle: f32 = (origin.z-eye.z)/ray.z;
        var rise: f32 = eye.y+ray.y*middle-origin.y;
        if (rise< -1.37 || middle>stopT+2.61) { continue; }
        var spread: f32 = width+max(0.0,rise)*0.431;
        var off: f32 = eye.x+ray.x*middle-origin.x-0.637*rise;
        if (abs(off)>4.91*spread+1.31) { continue; }
        var sum: vec3f = vec3f(0.0);
        var tr: f32 = 1.0;
        var path: f32 = min(2.61,2.73*spread+0.47);
        var stride: f32 = path*0.125;
        for (var j: i32 = 0; j<16; j++) {
            var d: f32 = middle-path+stride*(f32(j)+0.5);
            if (d>stopT+stride) { break; }
            var p: vec3f = eye+ray*d-origin;
            var h: f32 = max(0.0,p.y);
            var f: f32 = 0.31*sin(2.0*t-1.311*h+k)+0.231*cos(3.0*t+3.31*h+k);
            var crosswind: vec2f = p.xz-vec2f(0.41+f,0.217)*h;
            var r: f32 = width+0.377*h;
            var radial: f32 = length(crosswind)/r;
            if (radial>2.47) { continue; }
            var st: vec2f = vec2f(crosswind.x+0.397*p.z+k*1.071,0.517*h+0.291*crosswind.y-9.0*fract(uniforms.time));
            var curls: vec4f = clayAt(0.67*crosswind+vec2f(0.49*h,0.437*h-9.0*fract(uniforms.time)));
            st += 0.61*(curls.xy-vec2f(0.5));
            var wind: vec4f = clayAt(st);
            var eddy: vec4f = clayAt(vec2f(crosswind.y,0.0)+2.0*st+0.43*(wind.yx-vec2f(0.5)));
            var mist: f32 = smoothstep(0.51,0.761,0.57*wind.x+0.37*eddy.x+0.137*eddy.y+0.37*curls.x-0.19*radial);
            var envelope: f32 = (1.0-smoothstep(0.0,2.391,radial))*smoothstep(-0.07,0.117,p.y);
            var plume: f32 = mist*envelope*(1.0-smoothstep(0.37,3.61,h));
            var a: f32 = 1.0-exp(-2.371*stride*plume*smoothstep(-stride,0.0,stopT-d));
            var light: vec3f = mix(vec3f(0.119,0.091,0.093),vec3f(1.731,1.531,1.391),sat(1.171*eddy.x+0.19*h-0.21*wind.x));
            if (i>=2) { a *= 0.397*uniforms.heat; light *= vec3f(1.0,0.941,0.891); }
            sum += tr*a*light;
            tr *= 1.0-a;
        }
        color = tr*color+sum;
    }
    return color;
}
fn workshopWall(q: vec3f, st: vec3f, m: vec4f) -> vec3f {
    var local: vec2f = vec2f(q.x + q.z, q.y);
    var planks: f32 = 0.65 + 0.35 * sin(local.y * 28.0 + 1.4 * m.x);
    var cell: vec2f = fract(local * vec2f(0.54, 0.72) + vec2f(0.5));
    var panel: vec2f = abs(cell - vec2f(0.5));
    var beam: f32 = smoothstep(0.42, 0.475, max(panel.x, panel.y));
    var shojiBox: f32 = 1.0 - smoothstep(0.26, 0.30, max(panel.x, panel.y));
    var lattice: vec2f = abs(fract(local * vec2f(7.5, 5.2)) - vec2f(0.5));
    var paper: f32 = shojiBox * (1.0 - smoothstep(0.32, 0.42, max(lattice.x, lattice.y)));
    // Charred dark-cedar siding & warm cream plaster gable panels with lantern-lit shoji panes.
    var timber: vec3f = vec3f(0.075, 0.052, 0.038) * planks * (0.65 + 0.65 * m.x);
    var plaster: vec3f = vec3f(0.54, 0.47, 0.38) * (0.62 + 0.45 * m.y);
    var wall: vec3f = mix(timber, plaster, smoothstep(-0.12, 0.36, st.y) * 0.78);
    wall = mix(wall, vec3f(0.042, 0.028, 0.022), max(beam, shojiBox));
    wall += vec3f(0.92, 0.56, 0.22) * paper * (0.45 + 0.55 * uniforms.heat);
    return wall;
}

fn horizon(p: vec2f) -> vec3f {
    let q = clamp(p*vec2f(1280.0,384.0)-vec2f(0.5),vec2f(0.0),vec2f(1278.999,382.999));
    return textureSampleLevel(hillsTex,claySampler,(q+vec2f(0.5))/vec2f(1280.0,384.0),0.0).rgb;
}
fn buildings(eye: vec3f, ray: vec3f) -> vec4f {
    var hit: vec3f = trace(eye,ray,47.0);
    if (hit.y<0.0) {
        var st: vec2f = (ray.xy/max(0.001,ray.z)+vec2f(1.313,0.0))/vec2f(2.19,0.911);
        return vec4f(horizon(st),hit.x);
    }
    var p: vec3f = eye+hit.x*ray;

    var i: i32 = i32(hit.y);
    var origin: vec4f = textureLoad(poseTex,vec2i(0,i),0);
    var u: vec4f = textureLoad(poseTex,vec2i(1,i),0);
    var v: vec4f = textureLoad(poseTex,vec2i(2,i),0);
    var w: vec4f = textureLoad(poseTex,vec2i(3,i),0);
    var rel: vec3f = p-origin.xyz;
    var q: vec3f = vec3f(dot(u.xyz,rel),dot(v.xyz,rel),dot(w.xyz,rel));
    var size: vec3f = vec3f(u.w,v.w,w.w);
    var st: vec3f = q/size;
    var key: f32 = origin.w;

    var edge: vec3f = size-abs(q);
    var normal: vec3f = u.xyz*sideOf(q.x);
    if (edge.y < edge.x) { normal = v.xyz*sideOf(q.y); }
    if (edge.z < min(edge.x,edge.y)) { normal = w.xyz*sideOf(q.z); }

    var tex: vec2f = q.xy;
    if (edge.x<min(edge.y,edge.z)) { tex = q.zy; }
    if (edge.y<min(edge.z,edge.x)) { tex = q.xz; }
    if (key==5.0) {
        var stain: vec4f = clayAt(tex*1.73);
        var moss: vec4f = clayAt(tex.yx*4.71);
        var mortar: vec3f = brick(p,normal,ray,tex,tex*vec2f(3.27,6.71),0.11);
        var green: vec3f = vec3f(0.191,0.207,0.039)*sq(stain.x)*(0.31+0.91*moss.z);
        var chips: f32 = smoothstep(0.471,0.791,0.611*moss.x+0.471*stain.z);
        var top: f32 = sat(normal.y+0.471*chips+0.29*moss.w);
        var corner: f32 = min(max(edge.x,edge.y),min(max(edge.y,edge.z),max(edge.z,edge.x)));
        mortar *= 0.371+0.831*stain.z;
        mortar += green*chips+vec3f(0.51,0.29,0.111)*chips*top*stain.w;
        mortar += vec3f(0.271,0.193,0.137)*(1.0-smoothstep(0.0,0.017,corner))*sq(stain.y);
        var z: f32 = mouth(kilnID(p.z)).z;
        var facing: f32 = sat(normal.y+0.33*normal.x);
        var depth: f32 = abs(p.y-gradeY(z)-0.19);
        var edgeT: f32 = smoothstep(0.51,0.91,stain.y+0.21*moss.w);
        mortar += vec3f(0.23,0.197,0.171)*edgeT*sq(moss.z);
        var direct: f32 = glow(kilnID(p.z))*exp(-abs(p.z-z)*1.31-3.71*depth);
        mortar += vec3f(1.617,0.437,0.091)*direct*(0.061+0.931*facing)*stain.z;
        mortar *= 0.491+0.71*stain.y;
        var fleck: vec4f = clayAt(vec2f(p.z+p.x,p.y-p.z*0.19)*4.71);
        var raised: f32 = smoothstep(0.37,0.691,stain.x+0.29*(fleck.z-0.47));
        mortar += vec3f(0.341,0.261,0.137)*sq(moss.y)*raised*(0.31+0.57*facing);
        mortar += vec3f(1.711,0.47,0.079)*direct*(0.31+0.93*top)*sq(fleck.z);
        mortar += vec3f(0.31,0.279,0.227)*fleck.w*moss.y;
        var joint: f32 = abs(fract(p.z*3.271-0.47+0.171*moss.x)-0.5);
        var cavity: f32 = smoothstep(0.427,0.501,joint+0.097*(stain.y-0.23))*sat(normal.x+normal.y);
        mortar *= (1.0-0.811*cavity)*(0.49+0.81*fleck.z+0.571*stain.x);
        mortar += vec3f(0.931,0.391,0.137)*sq(raised)*direct*pow(sat(0.119+normal.y),3.0);
        return vec4f(mortar,hit.x);
    }
    if (key==3.0) {
        var stone: vec3f = brick(p,normal,ray,tex,tex*vec2f(3.911,7.91),0.0);
        if (i==7) {
            var glazeDust: vec4f = clayAt(tex*1.319);
            stone *= 0.61+0.97*glazeDust.x;
            stone += vec3f(0.271,0.191,0.119)*sq(glazeDust.y)*sat(normal.y+0.231);
            var foot: f32 = min(length(p.xz-vec2f(1.469,1.511))-0.237,length(p.xz-vec2f(1.373,2.261))-0.237);
            foot = min(foot,min(length(p.xz-vec2f(1.433,3.047))-0.29,length(p.xz-vec2f(0.996,2.661))-0.069));
            stone *= 0.37+0.63*smoothstep(0.0,0.153,foot);
        }
        if (i>=48 && i<56) {
            var unit: vec2f = vec2f(tex.x*4.0,tex.y*11.11);
            unit.x += 0.5*floor(unit.y);
            var groove: vec2f = abs(fract(unit)-vec2f(0.5));
            var edgeLight: f32 = smoothstep(0.391,0.493,groove.y);
            var speck: vec4f = clayAt(tex*1.117);
            stone *= 0.191+1.131*speck.z;
            stone += vec3f(0.241,0.171,0.117)*(edgeLight+speck.w)*sat(0.31+normal.x);
            stone *= 0.63+1.57*sat(normal.x);
        }
        return vec4f(stone,hit.x);
    }
    var m: vec4f = clayAt(tex*vec2f(1.631,0.31));
    var c: vec3f = vec3f(0.091,0.037,0.017)*(0.31+1.91*m.x)*(0.41+0.71*m.y);
    if (key==4.0) { c = workshopWall(q,st,m); }
    if (key==2.0) {
        var ridge: f32 = sin(51.117*tex.x);
        c = vec3f(0.091,0.081,0.071)*(0.51+0.41*ridge);
        normal = normalize(normal+u.xyz*ridge*0.619);
    }
    var knots: vec4f = clayAt(tex*vec2f(6.71,1.37));
    if (key==1.0) {
        var grain: f32 = 0.43+0.59*cos(tex.x*111.71+11.11*m.x+3.33*knots.x);
        c *= 0.81+0.47*grain+0.71*knots.y;
        c += vec3f(0.231,0.179,0.11)*smoothstep(0.49,0.79,0.39*m.y+0.47*knots.y+0.21*knots.w);
        var trim: f32 = smoothstep(0.93,0.997,max(max(abs(st.y*st.z),abs(st.x*st.z)),abs(st.x*st.y)));
        c += vec3f(0.173,0.097,0.041)*trim;
    }
    c = flameLight(p,normal,ray,c,0.13)*(1.211+0.41*knots.z);
    if (key==2.0) {
        var crisp: f32 = bell((fract(3.17*tex.y)-0.091)*11.31);
        c += vec3f(0.491,0.53,0.63)*sat(0.17+normal.y)*(crisp+sq(knots.y))*knots.x;
        c += vec3f(0.211,0.191,0.163)*knots.y*smoothstep(0.951,0.999,abs(st.z));
    }
    if (key==4.0) { c += vec3f(0.61,0.471,0.313)*sq(sat(st.y))*m.x; }
    if (key==1.0) { c += vec3f(0.37,0.23,0.119)*sq(knots.z)*knots.y*sat(0.411+0.511*normal.y-0.31*normal.x); }
    return vec4f(c,hit.x);
}

fn draw(uv: vec2f) -> vec4f {
    var eye: vec3f = camera();
    var ray: vec3f = viewRay(uv);
    var scene: vec4f = buildings(eye,ray);
    scene = paving(eye,ray,scene);
    scene = firebox(eye,ray,scene);
    var haze: f32 = 0.0171*(0.87+0.611*clayAt((ray.xy+vec2f(0.071*sin(turnTime()),0.081*cos(turnTime())))*vec2f(2.171,5.171)).y);
    var mist: f32 = 1.0-exp(-haze*max(scene.w-6.311,0.0));
    var veil: vec3f = mix(scene.rgb,vec3f(0.691,0.743,0.839),mist);
    return vec4f(ash(eye,ray,veil,scene.w),scene.w);
}

@fragment
fn main(@location(0) uv: vec2f) -> @location(0) vec4f {
    return draw(vec2f(uv.x,1.0-uv.y));
}
