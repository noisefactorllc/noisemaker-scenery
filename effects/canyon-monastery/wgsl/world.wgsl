// SPDX-FileCopyrightText: 2026 Noise Factor LLC
// SPDX-License-Identifier: MIT

struct Uniforms {
    resolution: vec2f,
    time: f32,
    travel: f32,
    approach: f32,
    altitude: f32,
    erosion: f32,
    lamps: f32,
    sunlight: f32,
    haze: f32,
    motes: f32,
    focus: f32,
}
@group(0) @binding(0) var<uniform> uniforms: Uniforms;
@group(0) @binding(1) var mesaTex: texture_2d<f32>;
@group(0) @binding(2) var pathTex: texture_2d<f32>;
@group(0) @binding(3) var sunTex: texture_2d<f32>;
@group(0) @binding(4) var hitTex: texture_2d<f32>;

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

fn fbm(q: vec2f) -> f32 {
    var p: vec2f = q;
    var a: f32 = 0.51;
    var v: f32 = 0.0;
    for (var i: i32 = 0; i < 4; i++) {
        v += a*noise2(p);
        p = vec2f(1.63*p.x-1.25*p.y,1.25*p.x+1.63*p.y)+vec2f(8.31,3.17);
        a *= 0.5;
    }
    return v;
}

fn sat(a: f32) -> f32 { return clamp(a,0.0,1.0); }
fn sq(a: f32) -> f32 { return a*a; }
fn turn(p: vec2f, a: f32) -> vec2f {
    return p*cos(a)+vec2f(-p.y,p.x)*sin(a);
}

fn tau() -> f32 { return 6.28318530718*fract(uniforms.time); }
fn bell(x: f32) -> f32 { return exp(-x*x); }
fn camera() -> vec3f {
    var t: f32 = tau();
    var z: f32 = 3.931*uniforms.approach-2.661;
    return vec3f(-1.691+0.601*(uniforms.travel-0.5)-0.307*z+0.131*sin(2.0*t),1.871+0.741*uniforms.altitude+0.056*sin(8.0*t),z);
}
fn viewRay(uv: vec2f) -> vec3f {
    var t: f32 = tau();
    var tall: f32 = 1.0-smoothstep(0.67,1.49,uniforms.resolution.x/uniforms.resolution.y);
    var p: vec2f = (uv-vec2f(0.5))*uniforms.resolution/min(uniforms.resolution.y,uniforms.resolution.x*1.241);
    p = turn(p,0.019*sin(2.0*t)-0.016*cos(t));
    var yz: vec2f = turn(vec2f(p.y,1.029-0.347*tall),0.011+0.061*(0.5-uniforms.altitude)+0.026*cos(t));
    var xz: vec2f = turn(vec2f(p.x,yz.y),0.202-0.098*(uniforms.travel-0.5)-0.154*tall);
    return normalize(vec3f(xz.x,yz.x,xz.y));
}


fn keyLight() -> vec3f { return normalize(vec3f(-1.131,0.417,1.0)); }
fn faceX(z: f32) -> f32 { return 3.917-0.307*z; }
fn lip(z: f32) -> f32 {
    return -4.421+0.594*sin(0.841*z+0.33)+0.151*sin(1.78*z)+0.49*smoothstep(5.7,8.7,z);
}
fn meander(z: f32) -> f32 {
    return -12.97-0.494*z+3.831*sin(z*0.251+0.781)+1.13*sin(0.413*z)+1.317*sin(0.586*z);
}
fn bench(z: f32) -> f32 {
    return -3.01*smoothstep(14.71,18.41,z)-4.33*smoothstep(17.13,34.71,z)-3.69*smoothstep(34.71,41.19,z)-3.14*smoothstep(41.19,60.0,z);
}

fn strata(p: vec2f) -> vec4f {
    var q: vec2f = vec2f(log((21.0+p.x)/16.0)/0.00290,(p.y+20.0)/0.086667)-vec2f(0.5);
    q = clamp(q,vec2f(0.0),vec2f(846.99,510.99));
    var i: vec2i = vec2i(floor(q));
    var f: vec2f = fract(q);
    var a: vec4f = mix(textureLoad(mesaTex,i,0),textureLoad(mesaTex,i+vec2i(1,0),0),f.x);
    var b: vec4f = mix(textureLoad(mesaTex,i+vec2i(0,1),0),textureLoad(mesaTex,i+vec2i(1),0),f.x);
    return mix(a,b,f.y);
}
fn box(p: vec3f, w: vec3f) -> f32 {
    var q: vec3f = abs(p)-w;
    return length(max(q,vec3f(0.0)))+min(0.0,max(q.x,max(q.y,q.z)));
}
fn wrap(x: f32, span: f32) -> f32 {
    return (fract(x/span+0.5)-0.5)*span;
}

fn trailAt(p: vec2f) -> vec4f {
    var q: vec2f = (p+vec2f(6.0,0.521))*vec2f(73.0,61.0)-vec2f(0.5);
    var over: f32 = min(q.x,0.0)/73.0;
    q = clamp(q,vec2f(0.0),vec2f(510.99,830.99));
    var i: vec2i = vec2i(floor(q));
    var f: vec2f = fract(q);
    var a: vec4f = mix(textureLoad(pathTex,i,0),textureLoad(pathTex,i+vec2i(1,0),0),f.x);
    var b: vec4f = mix(textureLoad(pathTex,i+vec2i(0,1),0),textureLoad(pathTex,i+vec2i(1),0),f.x);
    return mix(a,b,f.y)+vec4f(0.0,over,0.0,0.0);
}
fn bay(x: f32, y: f32, z: f32) -> vec4f {
    var b: vec4f = vec4f(0.0,0.917,4.877,2.507);
    if (z>14.81) {
        b = vec4f(-3.131,0.271,3.13,2.143);
        if (y>4.212) { b = vec4f(-2.411,4.961,5.041,2.411); }
        if (y< -1.817) { b = vec4f(-4.131,-6.831,3.571,2.49); }
    }
    if (z>36.41) {
        b = vec4f(-7.64,2.013,3.373,2.013);
        if (y<0.731) { b = vec4f(-8.571,-4.911,3.731,2.571); }
    }
    if (z>14.81 && z<=36.41) { b.x += -0.717-0.197*(z-17.63); }
    if (z>36.41) { b.x += -4.241-0.181*(z-39.431); }
    return b;
}
fn hall(z: f32) -> vec2f {
    if (z<14.81) { return vec2f(6.11,13.63); }
    if (z<36.41) { return vec2f(17.63,33.161); }
    return vec2f(39.431,54.721);
}
fn sdf(p: vec3f) -> vec3f {
    var x: f32 = p.x-faceX(p.z);
    var r: vec4f = strata(p.zy);
    var west: f32 = p.x-r.x;
    var bed: f32 = p.y+13.03;
    var rock: f32 = min(west,bed);
    var mat: f32 = 1.0;
    if (bed<west) { mat = 2.0; }
    var east: f32 = r.y-p.x;
    var key: f32 = 0.0;
    if (p.z<14.81) {
        var frame: f32 = max(5.813-p.z,max(-p.y-0.39,p.y-6.37));
        east = max(east,min(-frame,0.61-x));
        if (x<0.77 && p.z<12.97 && x> -9.91) {
            var path: vec4f = trailAt(vec2f(x,p.z));
            var ledge: f32 = max(-path.y,p.z-12.411);
            var trail: f32 = max(ledge,p.y-path.x);
            var base: f32 = max(max(ledge-0.31+0.111*p.y+0.146*(r.w-1.71),p.y-path.x+0.131),p.z-12.714);
            if (base<rock) { rock = base; mat = 1.125; }
            if (trail<rock) { rock = trail; mat = 3.0; key = path.z; }
        }
    }
    if (p.z<5.03 || p.z>56.0 || p.y< -9.41 || p.y>11.041 || x< -19.11) {
        if (p.z<5.03) { east = min(east,5.43-p.z); }
        if (east<rock) { return vec3f(east,1.0,0.0); }
        return vec3f(rock,mat,key);
    }
    var b: vec4f = bay(x,p.y,p.z);
    var rn: vec2f = hall(p.z);
    var rim: f32 = max(rn.x-p.z,p.z-rn.y);
    var q: vec3f = vec3f(x-b.x,p.y-b.y,wrap(p.z-rn.x-0.391,b.w));
    var lid: f32 = abs(q.y - 0.5 * b.z) - 0.5 * b.z;
    var broad: f32 = max(rim - 0.617, lid - 0.591);
    east = min(east, max(broad, -q.x + 0.24));
    east = max(east, min(-broad, -q.x + 0.24));
    var cut: f32 = max(rim, max(lid, q.x - 4.75));
    east = max(east, -cut);
    var gap: f32 = abs(q.z) - 0.5 * b.w;
    var portal: f32 = length(vec2f(gap, max(q.y - 1.517, 0.0))) - 0.72;
    var niche: f32 = max(portal, max(q.x - 6.65, max(-q.y, rim)));
    east = max(east, -niche);
    // Let the stone under each gallery spread back into the cliff.
    var dropY: f32 = max(0.0, -(q.y + 0.24));
    var talus: f32 = smoothstep(0.0,1.541,dropY);
    var toe: f32 = 0.44 - dropY * 0.78 + 0.241*talus*(r.w-1.53);
    var corbelSlope: f32 = -q.x - toe;
    var corbel: f32 = max(rim - 0.58 + dropY*0.21, max(corbelSlope, max(q.y + 0.04, -q.y - 2.45)));
    east = min(east, corbel);
    if (east < rock) { rock = east; mat = 1.0; }
    rock = min(rock, max(0.761, max(-q.x - 0.691, broad)));
    if (broad > 0.641 || q.x < -1.91) { return vec3f(rock, mat, key); }
    var cornice: f32 = abs(q.y - b.z - 0.201);
    var entab: f32 = max(rim - 0.311, max(-q.x - 0.44 - 0.14 * smoothstep(0.257, 0.323, cornice), cornice - 0.33));
    var apron: f32 = max(rim - 0.56, max(-q.x - 0.46, abs(q.y + 0.22) - 0.24));
    var shelf: f32 = min(apron, entab);
    if (shelf < rock) { rock = shelf; mat = 4.0; key = 0.0; }
    if (q.x > 3.25 && rim < 0.0) {
        var carved: f32 = max(max(abs(portal - 0.087) - 0.079, abs(q.x - 4.68) - 0.14), -q.y);
        if (carved < rock) { rock = carved; mat = 4.0; }
    }
    // The wide carving and lintel are resolved above. Bound the
    // column, basin, and lantern together before carving the capital.
    var outer: f32 = max(rim,max(-q.x-0.713,q.x-1.011));
    if (outer>=rock) { return vec3f(rock,mat,key); }
    var capital: f32 = min(q.y,b.z-0.941-q.y);
    var radius: f32 = 0.229+0.063*sq(1.0-q.y/b.z);
    radius += 0.141*(1.0-smoothstep(0.114,0.42,capital));
    radius += 0.081*bell(25.71*(capital-0.339))+0.044*bell(36.31*(capital-0.467));
    var petal: f32 = 0.0;
    if (capital<0.891) {
        var rot: vec2f = q.xz/max(0.001,length(q.xz));
        for (var i: i32 = 0; i<4; i++) {
            rot = vec2f(sq(rot.x)-sq(rot.y),2.0*rot.x*rot.y);
        }
        var leaf: f32 = 0.5+0.5*rot.x;
        var foliage: f32 = smoothstep(0.131,0.357,capital)*(1.0-smoothstep(0.51,0.791,capital+0.079*leaf));
        var bud: f32 = bell((capital-0.614+0.097*leaf)*26.71);
        petal = foliage*(0.019+0.033*leaf)+0.023*bud;
    }
    var col: f32 = length(q.xz)-radius-petal;
    var foot: f32 = box(q-vec3f(0.0,0.09,0.0),vec3f(0.434,0.124,0.434))-0.021;
    var head: f32 = box(q-vec3f(0.0,b.z-1.021,0.0),vec3f(0.441,0.103,0.441))-0.029;
    var pillar: f32 = min(min(foot,head),max(col,-capital));
    var v: f32 = q.y-b.z+1.19;
    var barrel: f32 = length(vec2f(gap,max(v,0.0)));
    var arch: f32 = max(abs(q.x)-0.341,max(-v-0.041,0.391*b.w-barrel));
    arch = max(arch,q.y-b.z);
    var trim: f32 = max(abs(q.x)-0.421,max(abs(barrel-0.421*b.w)-0.047,-v));
    var shell: f32 = max(rim,min(pillar,min(arch,trim)));
    if (shell<rock) { mat = 4.0; rock = shell; key = capital; }
    var lamp: vec3f = vec3f(q.x-0.817,q.y-b.z+1.831,gap);
    var pot: f32 = length(lamp*vec3f(1.0,1.421,1.0))-0.184;
    var thread: f32 = max(length(lamp.xz)-0.017,abs(lamp.y-0.951)-0.931);
    var fire: f32 = max(rim,min(pot,thread));
    if (fire<rock) { rock = fire; mat = 5.0; key = lamp.y; }
    // Raised votive basins at the entry to each excavated bay.
    var bowl: vec2f = vec2f(q.x-0.431,gap+0.291);
    var basin: f32 = max(rim,max(length(bowl)-0.241-0.031*cos(q.y*37.0),abs(q.y-0.137)-0.149));
    if (basin<rock) { rock = basin; mat = 4.0; key = 0.0; }
    var wick: f32 = max(rim,length(vec3f(bowl.x,0.64*(q.y-0.361),bowl.y))-0.087);
    if (wick<rock) { rock = wick; mat = 6.0; key = q.y-0.361; }
    return vec3f(rock,mat,key);
}
fn sundial(p: vec2f) -> vec4f {
    var q: vec2f = vec2f(log((21.0+p.x)/16.0)/0.0064,(p.y+20.0)/0.194666667)-vec2f(0.5);
    q = clamp(q,vec2f(0.0),vec2f(382.99,226.99));
    var i: vec2i = vec2i(floor(q));
    var f: vec2f = fract(q);
    var a: vec4f = mix(textureLoad(sunTex,i,0),textureLoad(sunTex,i+vec2i(1,0),0),f.x);
    var b: vec4f = mix(textureLoad(sunTex,i+vec2i(0,1),0),textureLoad(sunTex,i+vec2i(1),0),f.x);
    return mix(a,b,f.y);
}

fn litAt(p: vec3f, width: f32) -> f32 {
    var bounds: vec2f = sundial(p.zy).xy;
    return 0.67*smoothstep(-width,width,p.x-bounds.x)+0.33*smoothstep(-width,width,p.x-bounds.y);
}

fn sky(d: vec3f, t: f32) -> vec3f {
    var s: vec2f = d.xy/max(0.063,d.z);
    var g: f32 = fbm(s*vec2f(2.141,7.31)+vec2f(0.071*sin(t),0.061*cos(t)));
    var n: f32 = fbm(s*14.671+vec2f(0.97*g));
    var sun: f32 = length(d-keyLight());
    var c: vec3f = mix(vec3f(0.913,0.461,0.287),vec3f(0.167,0.161,0.25),smoothstep(0.09,0.49,d.y));
    c *= 0.3+0.631*g+0.371*n;
    c += vec3f(0.817,0.347,0.131)*smoothstep(0.551,0.78,0.61*g+0.39*n);
    c += vec3f(0.381,0.261,0.091)*exp(-2.271*sun);
    c += vec3f(2.11,0.91,0.391)*exp(-7.611*sun);
    c += vec3f(43.7,35.7,21.71)*bell(sun*97.7);
    var sheet: vec2f = d.xz/max(d.y,0.061);
    var q: vec2f = sheet*1.871+vec2f(0.137*sin(t),0.144*cos(t));
    var cumulus: f32 = fbm(q+0.91*vec2f(g,n));
    var puff: f32 = fbm(q*3.41+vec2f(1.731*cumulus));
    var mass: f32 = smoothstep(0.313,0.701,cumulus*0.711+puff*0.291);
    var cover: f32 = mass*(1.0-bell(23.41*sun));
    var under: vec3f = mix(vec3f(0.076,0.039,0.091),vec3f(0.449,0.237,0.193),sat(2.17*puff-0.213));
    var rim: f32 = bell((mass-0.247)*5.11);
    c = mix(c,under,0.911*cover);
    c += vec3f(3.21,1.071,0.223)*rim*exp(-6.93*sun)*(0.56+0.79*puff);
    var az: f32 = s.x+0.031*sin(s.x*37.0);
    for (var ridge: i32 = 0; ridge < 4; ridge++) {
        var f: f32 = f32(ridge);
        var terrace: f32 = fbm(vec2f(az*4.7,11.0+9.717*f));
        var peak: f32 = 0.091+0.046*terrace-0.079*f+floor(terrace*6.0)*0.009+terrace*0.073+0.031*abs(s.x);
        var veil: f32 = smoothstep(peak-0.002,peak+0.001,s.y);
        var rock: vec3f = vec3f(0.641,0.317,0.237)*(1.0-0.209*f);
        c = mix(rock*(0.71+0.24*noise2(s*71.7)),c,veil);
    }
    return c;
}

fn normalAt(p: vec3f, e: f32) -> vec3f {
    var a: vec3f = vec3f(e,-e,-e);
    var b: vec3f = a.yxy;
    var c: vec3f = a.yyx;
    var v: vec3f = vec3f(e);
    var n: vec3f = a*sdf(p+a).x+b*sdf(p+b).x+c*sdf(p+c).x+v*sdf(p+v).x;
    return n/max(0.00001,length(n));
}
fn shadow(p: vec3f, n: vec3f, dist: f32) -> f32 {
    var l: vec3f = keyLight();
    var d: f32 = 0.157;
    var sh: f32 = 1.0;
    for (var i: i32 = 0; i<6; i++) {
        var v: vec3f = p+l*d+n*(0.041+0.00041*dist);
        var x: f32 = v.x-faceX(v.z);
        var h: f32 = 2.0;
        if (v.z<12.37 && x< -1.031) {
            var path: vec4f = trailAt(vec2f(x,v.z));
            h = max(v.y-path.x,-path.y);
        } else if (v.z<55.51 && v.y> -7.01 && v.y<10.97 && x> -17.33) {
            h = sdf(v).x;
        } else {
            h = strata(v.zy).y-v.x;
        }
        sh = min(sh,11.71*h/d);
        if (sh<0.001 || d>10.3) { break; }
        d += clamp(h,0.057,2.41);
    }
    return sat(sh);
}
fn river(p: vec3f, ray: vec3f, t: f32) -> vec3f {
    var q: vec2f = p.xz*vec2f(1.73,3.71);
    var ripple: vec2f = vec2f(cos(t),sin(t));
    var flow: f32 = fbm(q+1.71*ripple);
    var waterline: f32 = abs(p.x-meander(p.z));
    var wake: f32 = sq(smoothstep(0.971,1.83,waterline+0.33*flow));
    var glint: f32 = noise2(p.xz*vec2f(7.7,16.91)+vec2f(0.81*flow)+0.79*ripple);
    var beam: f32 = bell(9.311*(ray.x+0.591+0.134*(glint-0.5)));
    var water: vec3f = mix(vec3f(0.007,0.031,0.029),vec3f(0.079,0.161,0.191),flow);
    water *= 0.691+0.43*glint-0.34*wake;
    var sun: vec3f = vec3f(1.371,0.771,0.231)*sq(beam)*(0.119+1.27*smoothstep(0.431,0.769,flow+0.137*glint));
    sun *= 0.261+0.739*bell((ray.x+0.597)*14.61);
    return water+sun*(0.79+0.21*litAt(p,0.91));
}
fn warmPetraMasonryAlbedo(mat: vec3f, q: vec3f, b: vec4f, hitDist: f32, vStrata: f32, crust: f32) -> vec3f {
    var petraRose: vec3f = mix(vec3f(0.42, 0.165, 0.105), vec3f(1.18, 0.72, 0.43), smoothstep(0.28, 0.78, vStrata));
    var res: vec3f = mix(mat, petraRose * (0.58 + 0.42 * crust), 0.52);

    var collar: f32 = min(q.y, b.z - 0.941 - q.y);
    if (collar < 0.931 && collar > 0.091 && length(q.xz) < 0.64) {
        var rot: vec2f = q.xz / max(0.001, length(q.xz));
        for (var i: i32 = 0; i < 4; i++) {
            rot = vec2f(sq(rot.x) - sq(rot.y), 2.0 * rot.x * rot.y);
        }
        var leaf: f32 = 0.5 + 0.5 * rot.x;
        var ribs: f32 = sq(leaf) * smoothstep(0.051, 0.251, collar) * (1.0 - smoothstep(0.541, 0.881, collar));
        var emboss: f32 = bell((collar - 0.614 + 0.097 * leaf) * 32.0);
        res *= 0.82 + 0.88 * ribs + 0.62 * emboss;
        res += vec3f(0.19, 0.085, 0.025) * emboss;
    }
    var flute: f32 = cos(57.41 * q.z) * cos(57.41 * q.x);
    var arc: f32 = length(vec2f(abs(q.z) - b.w * 0.5, max(q.y - 1.517, 0.0)));
    var ring: f32 = bell((arc - 0.781) * 36.71);
    if (q.x > 3.2) { res *= 0.78 + 0.60 * ring; }
    var framing: f32 = min(q.y, b.z - 0.93 - q.y);
    var fret: f32 = (0.51 + 0.49 * cos(117.71 * q.z)) * bell(14.11 * (framing - 0.531));
    res *= 1.0 + 0.65 * fret + 0.28 * bell((framing - 0.661) * 64.7);
    res *= 1.12 + 0.11 * flute;
    var block: f32 = abs(wrap(q.y, 0.561));
    res *= 0.66 + 0.34 * smoothstep(0.0, 0.017 + 0.0004 * hitDist, block);
    return res;
}

fn templeShrineGlow(p: vec3f, q: vec3f, b: vec4f, fire: f32, t: f32) -> vec3f {
    if (p.z <= 5.0 || p.z >= 58.0 || q.x <= 1.2) { return vec3f(0.0); }
    var dish: f32 = abs(q.z) - b.w * 0.5;
    var innerWash: f32 = smoothstep(1.21, 2.78, q.x) * (1.0 - smoothstep(0.20, 2.85, abs(q.y - 1.15)));
    var archCenter: f32 = exp(-sq(dish * 1.45));
    var spill: vec3f = vec3f(1.65, 0.56, 0.09) * fire * innerWash * (0.38 + 0.62 * archCenter);

    var sillArea: f32 = smoothstep(4.25, 5.63, q.x);
    var pools: f32 = bell(4.20 * dish) * bell(3.40 * (q.y - 0.34));
    var votive: f32 = bell(15.0 * (q.y - 0.34)) * bell(dish * 3.45);
    var candles: f32 = pow(sat(cos(dish * 36.0 + 0.06 * sin(11.0 * t))), 3.0);
    var shrine: vec3f = sillArea * fire * (vec3f(6.4, 1.55, 0.14) * pools + vec3f(28.0, 9.2, 0.95) * votive * candles);
    // Fade the spill into the rock around the end bays.
    var rn: vec2f = hall(p.z);
    var interior: f32 = smoothstep(0.0,0.43,min(p.z-rn.x,rn.y-p.z));
    return (1.117*spill+shrine)*interior;
}

fn stone(p: vec3f, ray: vec3f, hit: vec4f, t: f32) -> vec3f {
    var e: f32 = 0.0087+hit.x*0.000811;
    var norm: vec3f = vec3f(0.0,1.0,0.0);
    var ao: f32 = 1.0;
    var occlusion: f32 = 1.0;
    if (hit.y==3.0) {
        var v: vec2f = vec2f(p.x-faceX(p.z),p.z);
        var ePath: f32 = 0.031;
        var rx: vec2f = vec2f(ePath,0.0);
        var rz: vec2f = vec2f(0.307*ePath,ePath);
        var dx: f32 = trailAt(v-rx).x-trailAt(v+rx).x;
        var dz: f32 = trailAt(v-rz).x-trailAt(v+rz).x;
        norm = normalize(vec3f(dx,2.0*ePath,dz));
        ao = sat(1.0+1.31*(p.y-trailAt(v+vec2f(0.13,0.161)).x));
        occlusion = 1.0-0.591*hit.z;
    } else if (hit.y==1.125) {
        var slope: f32 = 0.307+0.499*cos(p.z*0.841+0.33)+0.261*cos(p.z*1.78);
        norm = normalize(vec3f(-1.0,0.109+noise2(p.zy*8.41),slope));
        ao = 0.71;
        occlusion = 0.781;
    } else if (p.x-faceX(p.z)< -17.71 || p.z>56.71 || p.y>11.41) {
        var pos: vec2f = strata(p.zy).xy;
        var dir: vec2f = vec2f(1.0,0.0);
        if (p.x>0.5*(pos.x+pos.y)) { dir = vec2f(0.0,-1.0); }
        var eps: f32 = 0.047+hit.x*0.0019;
        var rx: vec2f = vec2f(eps,0.0);
        var dz: vec2f = strata(p.zy-rx).xy-strata(p.zy+rx).xy;
        var dy: vec2f = strata(p.zy-rx.yx).xy-strata(p.zy+rx.yx).xy;
        norm = normalize(vec3f(2.0*eps*(dir.x+dir.y),dot(dir,dy),dot(dir,dz)));
        var cove: f32 = dot(dir,strata(p.zy+vec2f(0.416,1.13)).xy-pos);
        ao = 0.281+0.719*smoothstep(-2.41,0.69,-cove);
    } else {
        norm = normalAt(p,e);
        ao = sat(sdf(p+norm*0.239).x*4.173);
        occlusion = sat(sdf(p+norm*0.871).x*1.117);
    }
    var x: f32 = p.x-faceX(p.z);
    var b: vec4f = bay(x,p.y,p.z);
    var start: f32 = hall(p.z).x;
    var q: vec3f = vec3f(x-b.x,p.y-b.y,wrap(p.z-start-0.391,b.w));
    var lantern: vec3f = vec3f(q.x-0.817,q.y-b.z+1.831,abs(q.z)-0.5*b.w);
    var d: f32 = length(lantern);
    // Attach flicker to the fixture. Blend the phase where adjacent
    // lamps contribute equally at the dividing column.
    var fixture: f32 = p.z-q.z+b.w*(smoothstep(-0.411,0.411,q.z)-0.5);
    var fire: f32 = uniforms.lamps*(0.79+0.097*sin(7.0*t+fixture)+0.091*cos(13.0*t+1.217*fixture));
    var borders: vec2f = hall(p.z);
    fire *= smoothstep(borders.x,borders.x+1.19,p.z)*(1.0-smoothstep(borders.y-0.79,borders.y,p.z));
    if (hit.y>5.5) {
        var ember: f32 = bell(13.71*hit.z);
        return vec3f(1.87,0.47,0.047)*fire+vec3f(11.9,4.29,0.41)*ember*fire;
    }
    if (hit.y > 4.5) {
        if (hit.z > -0.013 && hit.z < 0.137) {
            var wick: f32 = bell((hit.z-0.043)*23.7);
            var lattice: f32 = 0.24+0.76*smoothstep(0.0,0.71,abs(sin(lantern.x*41.711)));
            return vec3f(12.17,2.971,0.171)*fire*lattice*(0.31+wick);
        }
        return vec3f(0.861,0.291,0.071)*(0.671+0.591*norm.y)*fire;
    }
    var uv: vec2f = vec2f(0.831*p.z+p.x*0.371,p.y+p.x*0.171);
    if (hit.y > 2.5 && hit.y < 3.5) {
        uv = vec2f(p.x+0.117*p.y,p.z+0.911*p.y);
    }
    if (hit.y<1.5) {
        uv = vec2f(p.z+p.x*0.593,p.y+0.131*p.x+0.111*p.z);
    }
    var patchy: f32 = fbm(0.741*uv);
    var seams: f32 = fbm(vec2f(0.671*uv.x,7.11*(uv.y+0.471*patchy)));
    var crust: f32 = fbm(17.541*uv);
    var grain: f32 = mix(noise2(uv*111.1),0.51,smoothstep(2.31,14.0,hit.x));
    var veins: f32 = noise2(vec2f(8.31*uv.x,36.41*(uv.y+0.081*seams)));
    var n: vec3f = normalize(norm+vec3f(veins-0.5,crust-0.51,grain-0.5)*(0.107+0.421*uniforms.erosion));
    var v: f32 = 0.44*patchy+0.349*seams+0.251*crust;
    var pale: vec3f = vec3f(1.131,0.677,0.43);
    var red: vec3f = vec3f(0.213,0.072,0.059);
    var mat: vec3f = mix(red,pale,smoothstep(0.341,0.76,v));
    mat *= (0.331+0.471*veins+0.376*grain+0.317*crust);
    if (hit.y > 3.5) {
        mat = warmPetraMasonryAlbedo(mat,q,b,hit.x,v,crust);
    }
    if (hit.y > 2.5 && hit.y < 3.5) {
        mat = mix(mat,vec3f(0.873,0.471,0.307)*(0.437+0.881*crust),0.411);
        mat *= (1.19-0.391*hit.z);
    }
    var sun: vec3f = keyLight();
    var direct: f32 = sat(dot(n,sun)+0.091);
    if (hit.y==3.0) { direct = mix(direct,0.491,0.46); }
    var bounce: f32 = 0.173*sat(-n.y)+0.12*sat(-n.x)+0.211*sat(n.y);
    var ambient: vec3f = vec3f(0.467,0.341,0.441)*(0.441+0.636*sat(n.y))+vec3f(0.571,0.271,0.143)*bounce;
    var sh: f32 = 0.0;
    if (direct > 0.0) {
        var masonry: f32 = smoothstep(-7.17,-3.73,x);
        if (hit.y==1.125) { masonry = 0.0; }
        if (masonry < 1.0) {
            var shadeX: f32 = p.x-strata(p.zy+vec2f(1.31,0.91)).x;
            sh = smoothstep(0.87,1.741,shadeX)*smoothstep(-19.1,1.0,p.y);
        }
        if (masonry > 0.0) { sh = mix(sh,shadow(p,norm,hit.x),masonry); }
    }
    if (hit.y>3.5 && d>0.417) { sh = max(sh,0.41*sat(1.0-q.x*0.613)); }
    var facingSun: f32 = litAt(p,0.431+hit.x*0.013);
    sh *= 0.11+0.89*facingSun;
    var light: vec3f = vec3f(3.71,2.271,1.317)*direct*sh*uniforms.sunlight;
    if (hit.y<1.5) {
        var layer: f32 = noise2(vec2f(uv.x*1.77,uv.y*0.417));
        var gash: f32 = fbm(vec2f(uv.x*3.711+0.74*layer,uv.y*0.431));
        var band: f32 = abs(2.0*fract(uv.y*0.47+0.361*layer)-1.0);
        mat *= mix(vec3f(0.361,0.231,0.371),vec3f(1.39,1.13,0.99),smoothstep(0.11,0.741,0.67*gash+0.31*band));
        var crest: f32 = smoothstep(0.29,0.771,layer+0.217*crust)*sq(sat(-ray.z*norm.z+0.131))*smoothstep(15.21,39.81,hit.x);
        light += vec3f(2.31,0.931,0.441)*uniforms.sunlight*crest*facingSun;
    }
    var facing: f32 = sat(dot(n,-lantern/max(0.014,d)));
    var lamp: vec3f = vec3f(13.11,3.931,0.371)*fire*facing*exp(-d*0.861)/(0.097+d*d);
    if (hit.y>3.5) {
        var facingRim: f32 = pow(sat(1.0+dot(norm,ray)),3.0);
        light += vec3f(1.741,0.731,0.271)*facingRim*sat(-n.x+0.37)*uniforms.sunlight;
    }
    var cavity: f32 = 0.19+0.81*ao*(0.21+0.79*occlusion);
    var col: vec3f = mat*(ambient*cavity+light+lamp);
    col += templeShrineGlow(p,q,b,fire,t);
    var shrine: vec3f = vec3f(q.x-0.431,q.y-0.361,abs(q.z)-0.5*b.w+0.291);
    var spill: f32 = dot(shrine,shrine);
    var sideLight: f32 = sat(-dot(n,shrine)/sqrt(spill+0.003));
    col += vec3f(1.59,0.391,0.037)*fire*(0.29+0.71*sideLight)*exp(-spill*0.83)/(0.293+spill);

    col += vec3f(1.13,0.271,0.033)*fire*bell(d*2.23)*smoothstep(4.91,5.41,p.z);
    col += vec3f(2.91,1.33,0.381)*sh*pow(sat(dot(sun,reflect(ray,n))),21.0)*sat(grain-0.711);
    if (hit.y<1.5 && p.y< -7.1) {
        var gap: f32 = abs(p.x-meander(p.z));
        var apron: f32 = (1.0-smoothstep(2.9,8.11,gap))*smoothstep(7.1,12.41,-p.y);
        var bank: vec2f = vec2f(p.x+0.19*p.y,p.z-0.39*p.y);
        var brush: f32 = noise2(bank*vec2f(1.73,2.41));
        var clump: f32 = smoothstep(0.33,0.711,brush+0.177*grain);
        var leaf: vec3f = vec3f(0.081,0.107,0.039)*(0.27+0.71*crust+0.461*grain);
        col = mix(col,leaf*sq(0.49+0.57*ao),clump*apron);
        col *= 1.0-0.47*apron;
    }
    return col;
}

fn atmosphere(eye: vec3f, ray: vec3f, c: vec3f, dist: f32, t: f32) -> vec3f {
    var angle: f32 = length(ray-keyLight());
    var fog: vec3f = mix(vec3f(0.219,0.191,0.269),vec3f(0.461,0.239,0.176),exp(-2.79*angle));
    var depth: f32 = 1.0-exp(-max(0.0,dist-4.21)*(0.0031+0.009*uniforms.haze));
    var col: vec3f = mix(c,fog,depth);
    if (dist>190.0) { col = c; }
    var reach: f32 = min(dist,84.0);
    if (dist>7.19) {
        var u: f32 = (ray.y+ray.x*0.411)/max(0.23,ray.z-0.73*ray.x);
        var v: f32 = ray.x-0.51*ray.y;
        var w: f32 = fbm(vec2f(u*113.91+0.131*sin(t),v*2.911+0.173*cos(t)));
        var integral: f32 = 0.0;
        for (var i: i32 = 0; i<8; i++) {
            var d: f32 = (f32(i)+0.5)*reach/8.0;
            var p: vec3f = eye+ray*d;
            var sun: f32 = litAt(p,1.73);
            var thick: f32 = 0.89*bell((p.y-0.17)*0.147)+0.11;
            integral += thick*exp(-0.024*d)*sun;
        }
        var a: f32 = 0.53+1.03*w;
        var beam: f32 = 0.00691*integral*reach*sq(a)*smoothstep(6.71,21.1,dist);
        col += vec3f(0.791,0.281,0.079)*beam*uniforms.sunlight*exp(-3.761*angle)*bell((u+0.067)*11.17);
    }
    var valley: f32 = smoothstep(28.0,94.0,reach)*bell((ray.y+0.047)*8.01);
    col += valley*vec3f(0.349,0.177,0.083)*uniforms.sunlight;
    col += vec3f(0.231,0.141,0.091)*exp(-6.317*angle);
    return col;
}
fn draw(uv: vec2f) -> vec4f {
    var t: f32 = tau();
    var eye: vec3f = camera();
    var ray: vec3f = viewRay(uv);
    var extent: vec2i = vec2i(textureDimensions(hitTex,0));
    var hit: vec4f = textureLoad(hitTex,min(vec2i(uv*vec2f(extent)),extent-vec2i(1)),0);
    var p: vec3f = eye+ray*hit.x;
    var c: vec3f = vec3f(0.0);
    if (hit.y < 0.5) { c = sky(ray,t); }
    else if (hit.y > 1.5 && hit.y < 2.5) { c = river(p,ray,t); }
    else { c = stone(p,ray,hit,t); }
    return vec4f(atmosphere(eye,ray,c,hit.x,t),hit.x);
}

@fragment
fn main(@location(0) uv: vec2f) -> @location(0) vec4f {
    return draw(vec2f(uv.x,1.0-uv.y));
}
