// SPDX-FileCopyrightText: 2026 Noise Factor LLC
// SPDX-License-Identifier: MIT

struct Uniforms {
    resolution: vec2f,
    time: f32,
    travel: f32,
    approach: f32,
    altitude: f32,
    turquoise: f32,
    sunlight: f32,
    focus: f32,
    motes: f32,
}
@group(0) @binding(0) var<uniform> uniforms: Uniforms;
@group(0) @binding(1) var stoneTex: texture_2d<f32>;
@group(0) @binding(2) var poseTex: texture_2d<f32>;
@group(0) @binding(3) var tilesTex: texture_2d<f32>;
@group(0) @binding(4) var rigTex: texture_2d<f32>;
@group(0) @binding(5) var binsTex: texture_2d<f32>;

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
    for (var i: i32 = 0; i < 6; i++) {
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

fn phase() -> f32 { return fract(uniforms.time)*6.28318530718; }
fn bell(x: f32) -> f32 { return exp(-x*x); }
fn camera() -> vec3f {
    var t: f32 = phase();
    return vec3f(-1.191+1.317*(uniforms.travel-0.5),1.231+0.387*(uniforms.altitude-0.5),1.431*(uniforms.approach-0.5)+0.111*sin(t*2.0));
}
fn viewRay(uv: vec2f) -> vec3f {
    var t: f32 = phase();
    var portrait: f32 = 1.0-smoothstep(0.661,1.491,uniforms.resolution.x/uniforms.resolution.y);
    var gate: vec2f = (uv-vec2f(0.5))*uniforms.resolution/min(uniforms.resolution.y,uniforms.resolution.x*1.281);
    var yz: vec2f = turn(vec2f(gate.y,1.071-0.283*portrait),-0.171+0.031*cos(t));
    var xz: vec2f = turn(vec2f(gate.x,yz.y),0.071+0.041*sin(t)-0.111*portrait);
    return normalize(vec3f(xz.x,yz.x,max(0.001,xz.y)));
}

fn mineral(p: vec2f) -> vec4f {
    var q: vec2f = abs(fract(p/14.0)*2.0-vec2f(1.0));
    return textureLoad(stoneTex,vec2i(q*895.99),0);
}
fn sunshine() -> vec3f { return normalize(vec3f(-0.73,0.91,-0.37+0.11*cos(phase()))); }

fn limestone(p: vec3f, n: vec3f, ray: vec3f, tex: vec2f, ornament: f32) -> vec3f {
    var grain: vec4f = mineral(tex*2.211);
    var vein: vec4f = mineral(tex*0.611);
    var field: vec2f = tex*vec2f(1.337,2.031);
    field.x += 0.431*floor(field.y);
    var rim: vec2f = abs(fract(field)-vec2f(0.5));
    var crack: f32 = smoothstep(0.451,0.497,max(rim.x,rim.y)+0.159*(grain.y-0.5));
    var tone: f32 = hashCell(floor(field));
    var face: f32 = 1.0-0.49*crack;
    var sandstone: vec3f = mix(vec3f(0.431,0.159,0.041),vec3f(0.911,0.531,0.231),0.391*tone+0.811*vein.x);
    if (ornament>0.5) {
        var unit: vec2f = fract(tex*vec2f(4.171,4.171))-vec2f(0.5);
        var spike: f32 = atan2(unit.y,unit.x);
        var rose: f32 = length(unit)+0.039*cos(8.0*spike);
        var detail: f32 = 0.31*bell((rose-0.271)*47.1)+0.41*bell((rose-0.411)*37.1);
        face = 1.311-detail-0.123*crack;
    }
    var damp: f32 = 1.0-smoothstep(-0.231,0.761,p.y+0.51*(vein.y-0.5));
    var base: vec3f = mix(sandstone,vec3f(0.047,0.119,0.051),damp);
    base *= face*(0.391+0.591*vein.y+0.561*grain.z)*(0.531+0.871*grain.y);
    var tangent: vec3f = normalize(cross(n,vec3f(0.711,0.411,0.299)));
    var b: vec3f = cross(n,tangent);
    var rough: vec3f = normalize(n+0.541*(grain.y-0.5)*tangent+0.417*(grain.x-0.5)*b+0.191*(grain.z-0.5)*vec3f(1.0));
    var sun: vec3f = sunshine();
    var incident: f32 = sat(dot(rough,sun));
    var entry: vec3f = p+sun*((9.711-p.y)/sun.y);
    var canopy: vec4f = mineral(entry.xz+vec2f(0.137*sin(phase()),0.119*cos(phase())));
    var shaft: f32 = smoothstep(-13.71,-9.971,entry.x);
    shaft = mix(0.11,1.0,shaft)*smoothstep(0.251,0.619,canopy.x+0.071*canopy.y);
    var interior: f32 = 1.0-smoothstep(16.1,19.9,p.z);
    var bounce: f32 = 0.317+0.61*sat(0.59+n.y);
    var sky: vec3f = vec3f(0.319,0.351,0.391)*bounce;
    var c: vec3f = base*(sky+vec3f(0.281,0.159,0.067))*(0.471+0.717*interior);
    c += base*vec3f(4.371,3.031,1.911)*incident*shaft*(0.211+1.317*uniforms.sunlight)*interior;
    c += vec3f(0.719,0.291,0.041)*pow(sat(dot(reflect(ray,rough),sun)),31.0)*shaft;
    var lace: vec2f = tex*0.591+vec2f(0.171*sin(phase()),0.191*cos(phase()));
    var whirl: vec4f = mineral(0.7*lace);
    var caustic: f32 = mineral(lace+0.217*whirl.xy).w;
    caustic *= 0.311+1.211*whirl.x;
    var low: f32 = (1.0-smoothstep(0.071,0.399,p.y))*smoothstep(4.51,8.31,p.z);
    var reach: f32 = exp(-max(0.0,p.y)*0.971);
    c += vec3f(0.017,0.511,0.391)*(0.071+1.731*caustic)*reach*(0.061+0.871*uniforms.turquoise)*(1.0-interior+low*interior*0.281);
    return c;
}
fn skyAt(ray: vec3f) -> vec3f {
    var sun: vec3f = sunshine();
    var wisps: f32 = fbm(ray.xy*vec2f(3.91,11.17));
    return vec3f(0.117,0.731,1.371)*(0.631+0.491*wisps)+vec3f(0.311,0.331,0.241)*pow(sat(dot(ray,sun)),3.7);
}
// Clip each staircase strip to its depth interval before stepping through treads.
fn stairwell(eye: vec3f, ray: vec3f, prior: vec4f) -> vec4f {
    var hit: vec4f = prior;
    var normal: vec3f = vec3f(0.0);
    var reach: f32 = hit.w;
    var bevel: f32 = 0.0;
    var side: f32 = sign(ray.x);
    var vx: f32 = max(abs(ray.x),0.00001);
    var vz: f32 = max(ray.z,0.00001);
    for (var i: i32 = 0; i<4; i++) {
        var id: f32 = f32(i);
        var front: f32 = 4.211+1.191*id;
        var t: f32 = (front-side*eye.x)/vx;
        if (t>reach) { break; }
        var stopT: f32 = min(min(reach,t+1.191/vx),(21.117-eye.z)/vz);
        var ht: f32 = 2.691*id;
        for (var j: i32 = 0; j<24; j++) {
            if (t>=stopT) { break; }
            var p: vec3f = eye+t*ray;
            var index: f32 = floor((p.z+3.211)/0.407);
            var unit: f32 = 24.0*fract((index+12.0*id)/24.0);
            var stepN: f32 = min(unit,24.0-unit);
            var y: f32 = ht+0.379+0.211*stepN;
            if (i==3) { y = 9.471; }
            var next: f32 = min(stopT,((index+1.0)*0.407-3.211-eye.z)/vz);
            var top: f32 = (eye.y-y)/max(-ray.y,0.000001);
            var n: vec3f = vec3f(-side,0.0,0.0);
            if (j!=0) { n = vec3f(0.0,0.0,-1.0); }
            var d: f32 = t;
            if (p.y>y) {
                if (ray.y<0.0 && top>=t && top<next) {
                    d = top;
                    n = vec3f(0.0,1.0,0.0);
                } else { t = next+0.000031; continue; }
            }
            normal = n;
            reach = d;
            bevel = 1.0-smoothstep(0.0011,0.031,abs(y-eye.y-d*ray.y));
            break;
        }
    }
    // Broad landing descending from the viewer's left.
    for (var j: i32 = 0; j<6; j++) {
        var k: f32 = f32(j);
        var hi: vec3f = vec3f(-3.211+k*0.791,1.047-0.199*k,4.471-k*0.091);
        var lo: vec3f = vec3f(-4.271,-0.291,0.217);
        var inv: vec3f = vec3f(1.0)/(ray+vec3f(0.0000001));
        var a: vec3f = (lo-eye)*inv;
        var b: vec3f = (hi-eye)*inv;
        var nearP: vec3f = min(a,b);
        var farP: vec3f = max(a,b);
        var d: f32 = max(max(nearP.x,nearP.y),nearP.z);
        if (d<=0.0 || d>=reach || d>min(min(farP.x,farP.y),farP.z)) { continue; }
        reach = d;
        normal = vec3f(0.0,1.0,0.0);
        if (d==nearP.x) { normal = vec3f(-sign(ray.x),0.0,0.0); }
        if (d==nearP.z) { normal = vec3f(0.0,0.0,-1.0); }
        var q: vec3f = eye+ray*d;
        bevel = (1.0-smoothstep(0.003,0.027,hi.x-q.x))*(1.0-smoothstep(0.003,0.027,hi.y-q.y));
    }
    if (reach>=hit.w) { return hit; }
    var p: vec3f = eye+reach*ray;
    var uv: vec2f = p.zy;
    if (normal.y>0.5) { uv = p.zx; }
    if (normal.z< -0.5) { uv = p.xy; }
    var c: vec3f = limestone(p,normal,ray,uv,0.0);
    if (p.z<=4.471 && normal.y>0.5 && p.x<0.8) {
        var j: f32 = round((1.047-p.y)/0.199)-1.0;
        if (j>=0.0 && j<4.0) {
            var shadow: f32 = 0.0;
            for (var i: i32 = 0; i<20; i++) {
                var bead: vec4f = textureLoad(rigTex,vec2i(20*i32(j)+i,18),0);
                var shift: vec2f = vec2f(0.711,0.37)*bead.w;
                var d: vec2f = p.xz-bead.xz-shift;
                shadow = max(shadow,exp(-dot(d,d)*0.519/(bead.w*bead.w)));
            }
            c *= 1.0-0.771*shadow;
            if (j==0.0) {
                var d: f32 = min(length(p.xz-vec2f(-2.937,3.391)),length(p.xz-vec2f(-2.62,3.172)));
                c *= 0.371+0.629*smoothstep(0.051,0.191,d);
            }
        }
    }
    if (normal.y<0.5) { c *= 0.691; }
    return vec4f(c*(1.0+0.911*bevel),reach);
}

fn trace(eye: vec3f, ray: vec3f, limit: f32) -> vec3f {
    var best: vec3f = vec3f(limit,-1.0,0.0);
    var inv: vec3f = vec3f(1.0)/(ray+vec3f(1e-8));

    var q: vec2f = ray.xy/(abs(ray.xy)+vec2f(max(0.00001,ray.z)));
    var cell: vec2i = clamp(vec2i(floor((q+vec2f(1.0))*vec2f(40.0,32.0))),vec2i(0),vec2i(79,63));
    if (eye.y<0.001) { cell.y += 64; }
    for (var g: i32 = 0; g<3; g++) {
        var words: vec4f = textureLoad(tilesTex,cell+vec2i(80*g,0),0);
        if (dot(vec4f(1.0),words)<0.5) { continue; }
        for (var lane: i32 = 0; lane < 4; lane++) {
            var bits: u32 = u32(words[lane]);
            for (var j: i32 = 0; j < 20; j++) {
                if (bits==0u) { break; }
                var i: i32 = 80*g+20*lane+i32(bitcast<u32>(f32(bits & (~bits+1u)))>>23u)-127;
                bits = bits & (bits-1u);
            var rel: vec3f = eye-textureLoad(poseTex,vec2i(0,i),0).xyz;
            var u: vec4f = textureLoad(poseTex,vec2i(1,i),0);
            var v: vec4f = textureLoad(poseTex,vec2i(2,i),0);
            var w: vec4f = textureLoad(poseTex,vec2i(3,i),0);
            var o: vec3f = vec3f(dot(u.xyz,rel),dot(v.xyz,rel),dot(w.xyz,rel));
            var d: vec3f = vec3f(dot(u.xyz,ray),dot(v.xyz,ray),dot(w.xyz,ray));
            var extent: vec3f = vec3f(u.w,v.w,w.w);
            var invLocal: vec3f = vec3f(1.0)/(d+vec3f(1e-8));
            var m: vec3f = -o*invLocal;
            var r: vec3f = abs(invLocal)*extent;
            var a: vec3f = m-r;
            var b: vec3f = m+r;
            var nearT: f32 = max(a.x,max(a.y,a.z));
            var farT: f32 = min(b.x,min(b.y,b.z));
            if (nearT > 0.0 && nearT < min(farT,best.x)) {
                best = vec3f(nearT,f32(i),farT-nearT);
            }
        }
    }
    }
    return best;
}

fn eaves(eye: vec3f, ray: vec3f, prior: vec4f) -> vec4f {
    var hit: vec3f = trace(eye,ray,prior.w);
    if (hit.y<0.0) { return prior; }
    var p: vec3f = eye+ray*hit.x;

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
    var normal: vec3f = u.xyz*sign(q.x);
    if (edge.y < edge.x) { normal = v.xyz*sign(q.y); }
    if (edge.z < min(edge.x,edge.y)) { normal = w.xyz*sign(q.z); }

    var tex: vec2f = p.xy;
    if (edge.x<min(edge.y,edge.z)) { tex = p.zy; }
    if (edge.y<min(edge.x,edge.z)) { tex = p.xz; }
    var uCarve: f32 = tex.x*3.711;
    var vCarve: f32 = tex.y*4.711;
    var fret: f32 = sin(6.28318*uCarve)*cos(6.28318*vCarve);
    var carved: vec3f = normalize(normal+vec3f(0.237*sin(57.11*tex.x),0.217*fret,0.0));
    var c: vec3f = limestone(p,carved,ray,tex,1.0);
    var trim: f32 = smoothstep(0.81,0.951,max(abs(st.x*st.z),max(abs(st.y*st.z),abs(st.x*st.y))));
    var inner: f32 = 0.71+0.19*cos(17.91*tex.x+sin(13.71*tex.y));
    c *= (0.581+0.571*inner+trim)*(0.937+0.151*normal.y);
    if (key==3.0) { c *= 0.891; }
    return vec4f(c,hit.x);
}

fn rigging(ray: vec3f, bg: vec4f, mirror: i32, clipT: f32) -> vec4f {
    if (ray.z <= 0.0) { return bg; }
    var q: vec2f = ray.xy/(abs(ray.xy)+vec2f(ray.z));
    var cell: vec2i = clamp(vec2i(floor((q+vec2f(1.0))*vec2f(28.0,23.0))),vec2i(0),vec2i(55,45));
    var nearest: f32 = bg.a+clipT;
    var eye: vec3f = camera();
    if (mirror>0) { eye.y = -eye.y; cell.y += 46; }
    var normal: vec3f = vec3f(0.0,1.0,0.0);
    var point: vec3f = vec3f(0.0);
    var seed: f32 = 0.0;
    var kind: i32 = -1;
    for (var i: i32 = 0; i < 18; i++) {
        var words: vec4f = textureLoad(binsTex,cell+vec2i(56*i,0),0);
        if (dot(vec4f(1.0),words)<0.5) { continue; }
        for (var lane: i32 = 0; lane < 4; lane++) {
            var bits: u32 = u32(words[lane]);
            for (var j: i32 = 0; j < 20; j++) {
                if (bits == 0u) { break; }
                var k: i32 = 20*lane+i32(bitcast<u32>(f32(bits & (~bits+1u)))>>23u)-127;
                bits = bits & (bits-1u);
                var a: vec4f = textureLoad(rigTex,vec2i(k,2*i),0);
                var b: vec4f = textureLoad(rigTex,vec2i(k,2*i+1),0);
                a -= vec4f(eye,0.0);
                b -= vec4f(eye,0.0);
                var tip: f32 = b.w;

                var axis: vec3f = b.xyz-a.xyz;
                var proj: vec3f = axis-ray*dot(ray,axis);
                var s: f32 = sat(-dot(proj,a.xyz)/max(0.000001,dot(proj,proj)));
                var c: vec3f = a.xyz+s*axis;
                var d: f32 = dot(ray,c);
                var w: f32 = mix(a.w,tip,s);
                var delta: vec3f = ray*d-c;
                var h: f32 = w*w-dot(delta,delta);
                if (h>0.0 && d-w < nearest && d > 0.1) {
                    if (i<10 || (i>=10 && k>1 && (k-2)%13>0 && (k-2)%13!=2)) {
                        var uvw: vec3f = eye+ray*(d-sqrt(h));
                        var bud: vec4f = mineral(8.31*(uvw.xy+0.731*uvw.zy));
                        var dimple: f32 = 0.31*bud.y;
                        if (i>=10) {
                            var leafUV: vec2f = (uvw.xy+0.69*uvw.zy)*11.117;
                            var l: vec2f = fract(leafUV)-vec2f(0.5);
                            var tips: f32 = dot(l,l)*1.41;
                            dimple = 1.43*tips-0.11+1.391*(bud.x-0.391)+0.31*bud.y;
                        }
                        h -= dimple*w*w;
                        if (h<=0.0) { continue; }
                    }
                    var hit: f32 = d-sqrt(h);
                    if (hit < nearest && hit>clipT) {

                        nearest = hit;
                        normal = normalize(ray*hit-c);
                        point = eye+ray*hit;
                        seed = hashCell(vec2f(f32(i),f32(k)));
                        kind = i;
                        if (i>=10 && (k<=1 || (k-2)%13==0 || (k-2)%13==2)) { kind = 20; }
                    }
                }
            }
        }
    }
    if (kind<0) { return bg; }
    var grain: vec4f = mineral(point.xy*8.0+point.z*vec2f(0.47,3.711));
    var wrap: f32 = sat(0.5+0.5*dot(normal,sunshine()));
    var glow: f32 = smoothstep(0.19,0.79,normal.y+0.317*grain.y);
    var tint: vec3f = vec3f(0.431,0.279,0.091);
    if (kind==20) {
        tint *= (0.211+grain.x)*vec3f(0.691,0.541,0.411);
    } else if (kind>=10) {
        tint = mix(vec3f(0.019,0.051,0.003),vec3f(0.297,0.481,0.071),sat(0.719*seed+grain.x-0.371));
        tint *= (0.591+glow*1.871)*(0.319+grain.y*grain.y*3.51);
    } else {
        var a: f32 = atan2(normal.y,normal.x);
        var pleat: f32 = sin(11.0*a+21.0*normal.z+seed*41.0+11.0*grain.x);
        var petal: f32 = sin(41.0*normal.z+3.191*pleat+17.0*grain.y);
        var floret: f32 = sat(0.411+0.329*pleat+0.271*petal+0.531*(grain.y-0.5));
        var gold: f32 = smoothstep(0.47,0.54,0.57*seed+0.43*sin(point.x*4.117+point.z+f32(kind)));
        tint = mix(vec3f(1.381,0.109,0.001),vec3f(1.571,0.871,0.017),gold);
        tint *= 0.181+1.491*floret;
        tint += vec3f(0.319,0.079,0.011)*floret;
    }
    var c: vec3f = tint*(0.371+3.211*wrap*wrap+1.171*glow);
    return vec4f(c,nearest-clipT);
}

// Recessed courts and cusped sandstone openings. A column has a flared foot,
// incised shaft, bell capital and springing, repeated on deeper galleries.
fn pierRadius(y: f32) -> f32 {
    var radius: f32 = 0.127+0.017*cos(y*2.731);
    radius += 0.071*(1.0-smoothstep(0.47,0.611,y));
    radius += 0.093*(1.0-smoothstep(0.113,0.211,y));
    radius += 0.097*smoothstep(1.371,1.717,y);
    radius += 0.039*bell((y-0.51)*44.1)+0.057*bell((y-1.651)*29.11);
    return radius;
}
fn opening(q: vec2f) -> f32 {
    var x: f32 = abs(q.x);
    var y: f32 = q.y;
    var col: f32 = 1.263-x-pierRadius(y);
    var rise: f32 = max(y-1.891,0.0);
    if (rise<=0.0) { return col; }
    var a: f32 = atan2(rise,x);
    var crown: f32 = 1.011-0.071*abs(sin(9.0*a));
    return min(col,crown-length(vec2f(x,rise)));
}
fn court(eye: vec3f, ray: vec3f, limit: f32) -> vec4f {
    var depth: f32 = limit;
    var c: vec3f = vec3f(0.0);
    for (var i: i32 = 0; i<5; i++) {
        var k: f32 = f32(i);
        var z: f32 = 16.731+2.141*k;
        var t: f32 = (z-eye.z)/max(0.00001,ray.z);
        if (t>=limit) { break; }
        var p: vec3f = eye+ray*t;
        var width: f32 = 3.911;
        if (i>=2) { width = 9.311; }
        if (abs(p.x)>width || p.y>9.711+0.811*smoothstep(1.0,2.0,k)) { continue; }
        var ly: f32 = max(0.0,p.y);
        var tier: f32 = min(2.0,floor(ly/3.211));
        var y: f32 = ly-tier*3.211;
        var col: f32 = clamp(floor(p.x/2.526+0.5),-1.0,1.0);
        if (i>=2) { col = floor(p.x/2.526+0.5); }
        var q: vec2f = vec2f(p.x-col*2.526,y);
        var arch: f32 = opening(q);
        var n: vec3f = vec3f(0.0,0.0,-1.0);
        var carved: f32 = 0.0;
        if (i==4 || (i>=2 && tier==2.0)) { arch = -0.51; }
        if (arch>0.0) {
            var farP: vec2f = q+ray.xy*(0.491/ray.z);
            if (opening(farP)>0.0) { continue; }
            var lo: f32 = 0.0;
            var hi: f32 = 0.491/ray.z;
            for (var j: i32 = 0; j<5; j++) {
                var s: f32 = (lo+hi)*0.5;
                if (opening(q+s*ray.xy)>0.0) { lo=s; } else { hi=s; }
            }
            t += hi;
            p = eye+ray*t;
            var at: vec2f = q+hi*ray.xy;
            var h: f32 = opening(at);
            var grad: vec2f = vec2f(opening(at+vec2f(0.011,0.0))-h,opening(at+vec2f(0.0,0.011))-h);
            n = normalize(vec3f(grad,-0.00031));
            carved = 1.0;
        } else if (i<4) {
            var offset: f32 = abs(q.x)-1.263;
            if (y<1.891) {
                n = normalize(vec3f(sign(q.x)*offset/pierRadius(y),0.0,-1.0));
            }
            var band: f32 = abs(arch+0.119);
            var relief: f32 = bell(band*41.11)+0.619*bell((band-0.069)*87.1);
            n = normalize(n+vec3f(0.39*relief,0.47*sin(57.11*y)*smoothstep(1.439,1.711,y),0.0));
            if (y>1.431 || y<0.411) { carved = 1.0; }
        }
        if (t>=limit) { continue; }
        var tex: vec2f = p.xy+vec2f(0.61,0.047)*p.z;
        c = limestone(p,n,ray,tex,carved);
        var shaft: f32 = 0.571+0.431*bell((abs(q.x)-1.263)*11.71);
        var upper: f32 = smoothstep(1.57,2.111,y);
        c *= mix(shaft,1.0,upper);
        var rim: f32 = bell((arch+0.037)*73.17)+0.591*bell((arch+0.131)*81.17);
        c *= 1.0+rim*0.931;
        c *= 1.0-0.61*bell((y-2.931)*13.111);
        if (i==0) { c *= 1.613; }
        if (abs(p.x)>3.87 && i<4) { c *= 0.59; }
        depth = t;
        break;
    }
    if (depth>=limit) { c = skyAt(ray); }
    return vec4f(c,depth);
}
fn vista(eye: vec3f, ray: vec3f, limit: f32) -> vec4f {
    var hit: vec4f = stairwell(eye,ray,vec4f(vec3f(0.0),limit));
    hit = eaves(eye,ray,hit);
    if (eye.z+ray.z*hit.w>=16.731) {
        var wall: vec4f = court(eye,ray,hit.w);
        if (wall.w<hit.w || hit.w>=limit) { hit = wall; }
    } else if (hit.w>=limit) { hit = vec4f(skyAt(ray),limit); }
    return hit;
}

// Paired diyas on the landing, polished lower bowl with a pool of oil.
fn lamp(k: f32) -> vec3f {
    return vec3f(-2.937+0.317*k,0.848,3.391-0.219*k);
}
fn lamps(eye: vec3f, ray: vec3f, hit: vec4f) -> vec4f {
    var nearest: vec4f = hit;
    var light: vec3f = vec3f(0.0);
    for (var j: i32 = 0; j<2; j++) {
        var id: f32 = f32(j);
        var base: vec3f = lamp(id);
        var o: vec3f = eye-base;
        var nearT: f32 = dot(-o,ray);
        if (nearT>nearest.w+0.43 || length(o+ray*nearT)>0.391) { continue; }
        var centre: vec3f = vec3f(0.0,0.091,0.0);
        var scale: vec3f = vec3f(1.0,1.381,1.0);
        var d: vec3f = scale*ray;
        var v: vec3f = scale*(o-centre);
        var a: f32 = dot(d,d);
        var b: f32 = dot(d,v);
        var disc: f32 = b*b-a*(dot(v,v)-0.131*0.131);
        if (disc>=0.0) {
            var t: f32 = (-b-sqrt(disc))/a;
            var cap: f32 = (centre.y-o.y)/min(ray.y,-0.00001);
            var t1: f32 = (sqrt(disc)-b)/a;
            var inside: bool = t<cap;
            t = max(t,cap);
            if (t<t1 && t>0.0 && t<nearest.w) {
                var pt: vec3f = o+ray*t;
                var n: vec3f = normalize((pt-centre)*scale*scale);
                var lip: f32 = bell((pt.y-0.081)*157.0)+bell((pt.y-0.031)*219.0);
                var patina: vec3f = vec3f(0.741,0.231,0.051)*(0.121+lip*1.317+1.317*pow(sat(dot(n,sunshine())),11.0));
                if (inside) { patina = vec3f(0.117,0.031,0.009)+vec3f(2.111,0.651,0.191)*smoothstep(0.113,0.124,length(pt.xz)); }
                var angle: f32 = atan2(pt.x,pt.z);
                var dotwork: f32 = bell((pt.y-0.061-0.009*cos(23.0*angle))*291.0);
                patina += vec3f(1.511,0.511,0.129)*dotwork;
                if (!inside) { patina *= 0.211+1.471*mineral(pt.xy*17.11+pt.zy*11.31).y; }
                nearest = vec4f(patina,t);
            }
        }
        var fire: vec3f = o-vec3f(0.051,0.137,-0.021);
        var depth: f32 = dot(-fire,ray);
        var rel: vec3f = fire+depth*ray;
        var flicker: f32 = sin(13.0*phase()+id*4.21)+0.57*sin(19.0*phase());
        if (depth<nearest.w+0.219) {
            var visibility: f32 = smoothstep(-0.219,0.027,nearest.w-depth);
            rel.x -= 0.111*rel.y*flicker;
            var radius: f32 = max(0.003,0.011-0.131*rel.y);
            var hot: f32 = dot(rel.xz,rel.xz)/(radius*radius)+sq(rel.y/(0.057+0.007*flicker));
            light += vec3f(6.771,3.711,0.911)*exp(-hot*0.719)*smoothstep(-0.046,-0.027,rel.y)*visibility;
            light += vec3f(0.471,0.091,0.007)*exp(-dot(rel,rel)*101.91)*visibility;
        }
    }
    return vec4f(nearest.rgb+light,nearest.w);
}

fn draw(uv: vec2f) -> vec4f {
    var eye: vec3f = camera();
    var ray: vec3f = viewRay(uv);
    var level: f32 = min(71.0,eye.y/max(0.00001,-ray.y));
    var hit: vec4f = vista(eye,ray,level);
    hit = rigging(ray,hit,0,0.0);
    if (ray.x<0.0) { hit = lamps(eye,ray,hit); }
    var c: vec3f = hit.rgb;
    if (hit.w>=level && level<71.0) {
        var p: vec3f = eye+level*ray;
        var t: f32 = phase();
        var m: vec4f = mineral(p.xz*0.711+vec2f(0.171*cos(t),0.111*sin(t)));
        var s: vec4f = mineral(p.xz*vec2f(0.311,2.317)-vec2f(0.071*cos(t),0.137*sin(t)));
        var n: vec3f = normalize(vec3f(0.071*(m.y-0.5),1.0,0.107*(s.y-0.5)));
        var r: vec3f = reflect(ray,n);
        r.y = max(0.001,r.y);
        r = normalize(r);
        var cut: f32 = eye.y/r.y;
        var src: vec3f = vec3f(eye.x,-eye.y,eye.z)+r*cut+vec3f(0.0,0.0001,0.0);
        var other: vec4f = vista(src,r,71.0);
        var reflected: vec3f = rigging(r,other,1,cut).rgb;
        var fresnel: f32 = 0.211+0.771*pow(sat(1.0+dot(n,ray)),4.11);
        var pool: vec3f = mix(vec3f(0.013,0.091,0.079),vec3f(0.009,0.291,0.251),uniforms.turquoise);
        pool *= 0.37+0.671*m.x;
        pool += vec3f(0.377,1.711,0.719)*mineral(0.581*p.xz+m.xy*0.197+vec2f(0.211*sin(t),0.137*cos(t))).w*exp(-0.27*max(p.z-3.3,0.0));
        c = mix(pool,reflected,fresnel);
    }
    // Sun shafts shaped by gaps in the canopy.
    var light: vec3f = sunshine();
    var span: f32 = min(hit.w,17.0);
    var shafts: f32 = 0.0;
    for (var j: i32 = 0; j<9; j++) {
        var d: f32 = span*(f32(j)+0.5)/9.0;
        var q: vec3f = eye+ray*d;
        var entry: vec3f = q+light*((9.71-q.y)/light.y);
        var strand: vec4f = mineral(0.591*entry.xz+vec2f(0.071*sin(phase()),0.081*cos(phase())));
        var col: f32 = smoothstep(0.427,0.731,strand.x+0.21*strand.y)*bell((entry.x+9.411)*0.691);
        shafts += col*bell((entry.z-7.17)*0.41)*smoothstep(1.171,5.11,q.y);
    }
    c += vec3f(1.671,1.019,0.331)*shafts*uniforms.sunlight*span*0.0171;
    return vec4f(c,hit.w);
}

@fragment
fn main(@location(0) uv: vec2f) -> @location(0) vec4f {
    return draw(vec2f(uv.x,1.0-uv.y));
}
