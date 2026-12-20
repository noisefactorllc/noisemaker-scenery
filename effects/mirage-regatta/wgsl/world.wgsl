// SPDX-FileCopyrightText: 2026 Noise Factor LLC
// SPDX-License-Identifier: MIT

struct Uniforms {
    resolution: vec2f,
    time: f32,
    travel: f32,
    approach: f32,
    altitude: f32,
    wind: f32,
    spray: f32,
    daylight: f32,
    caustics: f32,
    breakers: f32,
    cloudsHigh: f32,
    focus: f32,
}
@group(0) @binding(0) var<uniform> uniforms: Uniforms;
@group(0) @binding(1) var seaTex: texture_2d<f32>;
@group(0) @binding(2) var coralTex: texture_2d<f32>;
@group(0) @binding(3) var peaksTex: texture_2d<f32>;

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

fn tau() -> f32 { return fract(uniforms.time)*6.28318530718; }
fn bell(x: f32) -> f32 { return exp(-x*x); }
fn camera() -> vec3f {
    var t: f32 = tau();
    return vec3f(2.71*(uniforms.travel-0.5),0.797+0.646*uniforms.altitude+0.117*sin(4.0*t),2.7*(uniforms.approach-0.5));
}
fn viewRay(uv: vec2f) -> vec3f {
    var t: f32 = tau();
    var tall: f32 = 1.0-smoothstep(0.61,1.4,uniforms.resolution.x/uniforms.resolution.y);
    var p: vec2f = (uv-vec2f(0.5))*uniforms.resolution/min(uniforms.resolution.y,uniforms.resolution.x*1.11);
    p = turn(p,0.021*sin(3.0*t)+0.015*sin(t));
    var yz: vec2f = turn(vec2f(p.y,0.941-0.303*tall),0.031+0.017*sin(t)+0.011*sin(5.0*t)-0.142*tall);
    var xz: vec2f = turn(vec2f(p.x,yz.y),0.179*(uniforms.travel-0.5)+0.067*sin(t)-0.251*tall);
    return normalize(vec3f(xz.x,yz.x,xz.y));
}

fn vessel(i: i32, t: f32) -> vec4f {
    var f: f32 = f32(i);
    var a: f32 = hashCell(vec2f(3.0,f));
    var b: f32 = hashCell(vec2f(7.0,f));
    var z: f32 = 47.0+12.71*(f-2.0)+23.0*a;
    var x: f32 = z*(0.537+0.081*(f-2.0))+5.1*sin(t*2.0+f);
    var yaw: f32 = 0.33+0.151*b;
    if (i == 0) {
        x = 1.69+0.419*sin(t)+0.314*sin(2.0*t);
        z = 8.071+0.361*sin(2.0*t)+0.441*cos(t);
        yaw = -0.224+0.116*sin(t+0.21);
    }
    if (i == 1) {
        x = -12.31+1.671*sin(t+0.39);
        z = 23.61+2.35*sin(t*2.0+1.7);
        yaw = 0.51+0.28*cos(t);
    }
    return vec4f(x,0.039*sin(4.0*t+f)+0.021*cos(7.0*t+3.0*f),z,yaw);
}
fn boatRay(p: vec3f, boat: vec4f, a: f32) -> vec3f {
    var q: vec2f = turn(p.xz,-boat.w);
    return vec3f(turn(vec2f(q.x,p.y),a),q.y);
}
fn edges(v: f32) -> vec2f {
    return vec2f(-2.34+4.951*v+0.294*v*(1.0-v),0.919+0.481*v+1.211*v*v*v+0.201*v*(1.0-v));
}
fn tension(u: f32, v: f32) -> f32 {
    return 0.481+((0.246+0.117*v)*(1.0-v))*4.0*u*(1.0-u);
}
fn panel(u: f32, v: f32, t: f32) -> f32 {
    var s: f32 = sin(3.142*u)*(1.0-v);
    return -s*(0.277+0.264*uniforms.wind+0.037*sin(t*4.0+v*7.419))-0.21*v;
}
// Invert the billowing surface in boat space. The seams, batten ends,
// rope trim and woven band follow the sail as it fills and goes slack.
fn cloth(o: vec3f, d: vec3f, h: vec4f, i: i32, t: f32) -> vec4f {
    if (abs(d.z) < 0.012) { return h; }
    var dist: f32 = -o.z/d.z;
    var p: vec2f = o.xy+d.xy*dist;
    if (p.y < -0.187 || p.y > 5.13 || abs(p.x) > 3.74 || dist > h.a+1.84 || dist < 0.0) { return h; }
    var v: f32 = sat((p.y-0.59)*0.2695);
    var u: f32 = 0.5;
    for (var k: i32 = 0; k < 4; k++) {
        var ab: vec2f = edges(v);
        u = sat((p.x-ab.x)/max(0.001,ab.y-ab.x));
        dist = (panel(u,v,t)-o.z)/d.z;
        p = o.xy+d.xy*dist;
        v = sat((p.y-tension(u,v))*0.2695);
    }
    var edge: vec2f = edges(v);
    var y: f32 = p.y-tension(u,v)-3.71*v;
    var margin: f32 = min(p.x-edge.x,edge.y-p.x);
    var trim: f32 = min(margin,3.71*v);
    if (y > 0.012 || y < -0.012 || margin < -0.013 || dist < 0.01 || dist >= h.a) { return h; }
    var a: f32 = v+0.032*sin(v*6.28+0.73*u);
    var band: f32 = abs(a-0.261);

    var base: vec3f = vec3f(3.371,0.151,0.008);
    if (i == 1) { base = vec3f(3.271,1.113,0.019); }
    if (i > 1) { base = mix(vec3f(1.41,0.011,0.013),vec3f(2.41,0.971,0.089),hashCell(vec2f(f32(i),9.0))); }
    var pearl: vec3f = vec3f(3.18,2.176,1.06);
    if ((u > 0.891 || abs(v-0.841) < 0.034 || v > 0.941) && i != 1) { base = pearl; }
    var seam: f32 = abs(fract(12.0*u)-0.5);
    var batten: f32 = abs(fract(6.0*v+0.5)-0.5);
    var weave: f32 = noise2(vec2f(457.0*u,331.0*v));
    var fold: f32 = noise2(vec2f(u*58.0+v*0.631,5.81*v));
    var light: f32 = 0.613+0.41*sin(u*3.1415)+0.31*fold+0.193*(weave-0.5);
    light *= 0.83+0.27*smoothstep(0.0,0.437,seam);
    light *= 0.59+0.41*(1.0-smoothstep(0.437,0.497,seam));
    var paint: vec3f = base;
    if (band < 0.108 && u < 0.891) {
        var tile: vec2f = vec2f(8.0*u,(a-0.261)*7.41);
        if (band > 0.079) { tile *= 3.0; }
        var q: vec2f = abs(fract(tile+vec2f(0.0,0.5))-vec2f(0.5));
        var diamond: f32 = q.x+q.y;
        var petal: f32 = abs(length(vec2f(min(q.x,q.y)*2.71,max(q.x,q.y)-0.26))-0.163);
        var gold: f32 = 1.0-smoothstep(0.022,0.043,min(abs(diamond-0.51),min(petal,abs(q.x-q.y)*3.1)));
        if (band > 0.101 || abs(band-0.08) < 0.006) { gold = 1.0; }
        paint = mix(vec3f(0.286,0.026,0.008),pearl*0.88,gold);
    }
    var shirr: f32 = noise2(vec2f(211.0*u,6.41*v+fold*0.591));
    paint *= light*(0.736+0.47*shirr+0.13*weave);
    paint += vec3f(1.047,0.316,0.031)*sq(sq(1.0-u))*sat(1.71-2.0*v);
    paint *= 1.0-0.411*bell(19.17*(batten-0.013));
    if (batten < 0.024 || trim < 0.028) {
        var m: f32 = min(trim*31.0,batten*33.0);
        paint = vec3f(0.221,0.043,0.014)*(0.41+0.72*weave)+vec3f(1.0,0.63,0.31)*bell(4.0*(m-0.316));
        if (seam > 0.377) { paint = mix(paint,pearl,0.574); }
    }
    return vec4f(paint,dist);
}
fn timber(p: vec3f, n: vec3f, ray: vec3f) -> vec3f {
    var grain: f32 = noise2(vec2f(p.x*6.37,(p.y+p.z)*167.91));
    var light: f32 = sat(dot(n,vec3f(0.71,0.63,-0.286)));
    var dark: vec3f = vec3f(0.044,0.014,0.009);
    var varnish: vec3f = vec3f(0.621,0.113,0.021);
    var wood: vec3f = mix(dark,varnish,sq(sq(grain)))*(0.14+1.6*light);
    var r: vec3f = reflect(ray,n);
    return wood+vec3f(0.017,0.071,0.117)*(0.11+0.72*sat(r.y))+vec3f(2.73,2.31,1.73)*pow(sat(dot(r,normalize(vec3f(0.84,0.59,0.11)))),73.0);
}
fn hull(eye: vec3f, d: vec3f, h: vec4f, i: i32) -> vec4f {
    var o: vec3f = eye;
    var scale: vec3f = vec3f(3.68,0.304,0.44);
    if (i == 1) {
        o += vec3f(1.48,0.071,2.018);
        scale = vec3f(1.617,0.189,0.161);
    }
    var ta: vec3f = (-scale*vec3f(1.0,2.46,1.0)-o)/d;
    var tb: vec3f = (scale*vec3f(1.0,2.46,1.0)-o)/d;
    var front: vec3f = min(ta,tb);
    var back: vec3f = max(ta,tb);
    var z: f32 = max(0.001,max(front.x,max(front.y,front.z)));
    var end: f32 = min(h.a,min(back.x,min(back.y,back.z)));
    for (var k: i32 = 0; k < 18; k++) {
        if (z > end) { break; }
        var p: vec3f = o+z*d;
        var f: f32 = p.x/scale.x;
        var up: f32 = 0.584*f*f+0.783*sq(f*f);
        var y: f32 = p.y/scale.y-up;
        var taper: f32 = 1.0-0.903*sq(f);
        var q: vec2f = vec2f(y,p.z/scale.z/taper);
        var r: f32 = length(q);
        var tip: f32 = 1.0-smoothstep(0.803,1.0,abs(f));
        var gap: f32 = max(r-1.0,max(y-0.85,0.81-y-1.93*tip));
        if (gap < 0.012) {
            var n: vec3f = normalize(vec3f(-f*q.x*0.22,q.x,q.y/taper));
            if (y > 0.831) { n = normalize(vec3f(-0.29*f,1.0,0.0)); }
            var c: vec3f = timber(p,n,d);
            if (y > 0.595) { c = c*2.041+vec3f(0.534,0.157,0.036)*(0.17+1.26*sat(n.y)); }
            if (y > 0.819) { c = mix(c,vec3f(0.051,0.023,0.011),1.0-smoothstep(0.267,0.419,abs(q.y))); }
            return vec4f(c,z);
        }
        z += max(0.003,0.631*gap*min(scale.y,taper*scale.z));
    }
    return h;
}
fn spar(o: vec3f, d: vec3f, h: vec4f, a: vec3f, b: vec3f, r: f32) -> vec4f {
    var axis: vec3f = b-a;
    var p: vec3f = a-o;
    var proj: vec3f = axis-d*dot(d,axis);
    var u: f32 = sat(-dot(p,proj)/max(dot(proj,proj),0.00001));
    var v: vec3f = p+axis*u;
    var z: f32 = dot(v,d);
    var delta: vec3f = z*d-v;
    var gap: f32 = r*r-dot(delta,delta);
    if (gap < 0.0 || z > h.a+r) { return h; }
    var dist: f32 = z-sqrt(gap);
    var n: vec3f = normalize(dist*d-v);
    var c: vec3f = timber(o+dist*d,n,d)*1.71;
    if (u < 0.14 || u > 0.86) { c = vec3f(0.96,0.569,0.183)*(0.317+0.341*sin(u*199.7)+0.616*sat(n.y)); }
    if (dist > h.a || dist <= 0.0) { return h; }
    return vec4f(c,dist);
}
fn regatta(eye: vec3f, ray: vec3f, scene: vec4f, t: f32, count: i32) -> vec4f {
    var hit: vec4f = scene;
    for (var i: i32 = 0; i < 9; i++) {
        if (i >= count) { break; }
        var boat: vec4f = vessel(i,t);
        var w: vec3f = boat.xyz-eye;
        var mid: f32 = dot(w,ray);
        var delta: vec3f = w-mid*ray;
        if (mid > hit.a+5.81 || dot(delta,delta) > 32.1) { continue; }
        var rock: f32 = 0.026*sin(t*4.0+f32(i)*2.311)+0.019*sin(2.0*t);
        var o: vec3f = boatRay(-w,boat,rock);
        var d: vec3f = boatRay(ray,boat,rock);
        var obj: vec4f = vec4f(vec3f(0.0),hit.a);
        obj = cloth(o,d,obj,i,t);
        obj = hull(o,d,obj,0);
        if (i < 2) {
            obj = hull(o,d,obj,1);
            for (var k: i32 = 0; k < 2; k++) {
                var x: f32 = f32(k)*1.99-2.361;
                var a: vec3f = vec3f(x,0.237,0.03);
                var b: vec3f = vec3f(x-0.139,0.41,-1.431);
                var c: vec3f = vec3f(x-0.048,0.047,-2.018);
                obj = spar(o,d,obj,a,b,0.06);
                obj = spar(o,d,obj,b,c,0.059);
            }
            obj = spar(o,d,obj,vec3f(0.873,0.14,0.0),vec3f(0.871,0.56,0.0),0.043);
            obj = spar(o,d,obj,vec3f(-2.32,0.19,0.0),vec3f(-2.34,0.58,0.0),0.034);
            obj = spar(o,d,obj,vec3f(1.521,0.214,-0.184),vec3f(1.563,2.721,-0.131),0.0117);
            obj = spar(o,d,obj,vec3f(-3.19,0.443,0.0),vec3f(2.611,4.191,-0.21),0.0091);
        }
        if (obj.a < hit.a) {
            hit = vec4f(mix(obj.rgb,vec3f(0.247,0.627,1.06),1.0-exp(-max(0.0,obj.a-11.1)*0.0064)),obj.a);
        }
    }
    return hit;
}

// A flight of white terns, each banking on a different beat above the lagoon.
fn terns(p: vec2f, skyColor: vec3f, t: f32) -> vec3f {
    var col: vec3f = skyColor;
    if (p.y < 0.133 || p.x < 0.249) { return col; }
    for (var i: i32 = 0; i < 6; i++) {
        var f: f32 = f32(i);
        var a: f32 = hashCell(vec2f(f,6.0));
        var b: f32 = hashCell(vec2f(f,14.0));
        var phase: f32 = t+f*0.57;
        var center: vec2f = vec2f(0.597+0.247*sin(phase)+0.126*b,0.211+0.051*cos(phase)+0.131*a);
        var q: vec2f = turn(p-center,0.411*cos(phase)+0.31*sin(phase*2.0));
        var size: f32 = 0.014+0.009*b;
        q /= size;
        var flap: f32 = 0.18+0.26*sin(6.0*t+13.1*b);
        var w: f32 = abs(q.x);
        var ridge: f32 = w*flap+0.171*sin(3.27*w);
        var d: f32 = abs(q.y-ridge)-0.083*(1.0-w*w);
        d = min(d,length(q*vec2f(1.0,0.46))-0.097);
        var alpha: f32 = (1.0-smoothstep(-0.033,0.027,d))*(1.0-smoothstep(0.931,1.0,w));
        var wing: vec3f = mix(vec3f(0.039,0.079,0.146),vec3f(3.071,3.231,2.97),smoothstep(-0.052,0.011,q.y-ridge+0.057));
        col = mix(col,wing,alpha);
    }
    return col;
}

fn sky(p: vec2f, t: f32) -> vec3f {
    var h: f32 = max(p.y,0.0);
    var c: vec3f = mix(vec3f(0.286,0.811,1.527),vec3f(0.006,0.151,0.514),1.0-exp(-5.73*h));
    var q: vec2f = p+vec2f(0.039+0.024*sin(t),0.0);
    var f: f32 = fbm(q*8.91+vec2f(0.171*sin(t),0.193*cos(t)));
    var g: f32 = fbm(q*36.1+vec2f(1.61*f));
    var density: f32 = (0.159+0.151*uniforms.cloudsHigh)*bell(4.08*q.x)+0.071+0.141*(f-0.487)+0.091*(g-0.5)+0.041*bell((p.x-0.66)*8.31)-abs(q.y-0.117);
    var tone: f32 = sat(0.561+1.281*(q.y-0.201)-density*0.936+1.031*(g-0.417)+0.084*sin(14.3*p.x)+0.177*f);
    var clouds: vec3f = mix(vec3f(0.209,0.376,0.566),vec3f(2.031,1.819,1.641),sq(tone));
    var edge: f32 = smoothstep(-0.003,0.006,density);
    var light: f32 = 0.481*bell((density-0.009)*24.1)*sat(g+q.x)*smoothstep(0.073,0.344,q.y);
    clouds += light*vec3f(2.29,1.831,1.47);
    return mix(c,clouds,edge*smoothstep(0.014,0.086,p.y));
}

fn relief(p: vec2f) -> vec4f {
    var a: vec2f = p*768.0+vec2f(407.5,200.5);
    var b: vec2i = vec2i(floor(a));
    if (b.x < 0 || b.y < 0 || b.x >= 767 || b.y >= 383) { return vec4f(-0.1); }
    var f: vec2f = fract(a);
    var lo: vec4f = mix(textureLoad(peaksTex,b,0),textureLoad(peaksTex,b+vec2i(1,0),0),f.x);
    var hi: vec4f = mix(textureLoad(peaksTex,b+vec2i(0,1),0),textureLoad(peaksTex,b+vec2i(1),0),f.x);
    return mix(lo,hi,f.y);
}
fn jungle(eye: vec3f, p: vec2f, c: vec3f, t: f32) -> vec3f {
    if (p.y > 0.391 || p.x > 0.33 || p.x < -0.901) { return c; }
    var origin: vec3f = eye*0.0021+vec3f(0.171,0.0,-1.0);
    var d: vec3f = vec3f(p,1.0);
    var z: f32 = 0.741;
    for (var i: i32 = 0; i < 79; i++) {
        var v: vec3f = origin+d*z;
        if (v.z > 0.236) { break; }
        var a: vec4f = relief(v.xz);
        var delta: f32 = v.y-a.x;
        if (delta <= 0.0) {
            var low: f32 = z-0.009;
            for (var j: i32 = 0; j < 4; j++) {
                var mid: f32 = 0.5*(z+low);
                var q: vec3f = origin+d*mid;
                if (q.y < relief(q.xz).x) { z = mid; } else { low = mid; }
            }
            v = origin+d*z;
            a = relief(v.xz);
            var e: vec2f = vec2f(0.0027,0.0);
            var slope: vec2f = vec2f(relief(v.xz-e).x-relief(v.xz+e).x,relief(v.xz-e.yx).x-relief(v.xz+e.yx).x);
            var n: vec3f = normalize(vec3f(slope.x,0.0063,slope.y));
            var lit: f32 = sat(dot(n,vec3f(0.811,0.56,-0.167)));
            var shadow: f32 = 1.0;
            var radius: f32 = 0.0031;
            for (var j: i32 = 0; j < 8; j++) {
                var caster: f32 = relief(v.xz+radius*vec2f(0.914,-0.19)).x;
                shadow = min(shadow,smoothstep(-0.166,0.29,0.741+(v.y-caster)/radius));
                radius *= 1.649;
            }
            var foliage: f32 = noise2(943.0*vec2f(v.x+0.19*v.z,v.y-0.53*v.z));
            var forest: vec3f = mix(vec3f(0.013,0.091,0.011),vec3f(0.341,0.386,0.013),sat(a.z+foliage*0.661-0.48));
            var rock: vec3f = vec3f(0.497,0.271,0.136)*(0.38+a.w);
            var land: vec3f = mix(forest,rock,smoothstep(0.124,0.201,v.y-0.109*n.y+0.069*(foliage-0.5)));
            land *= (0.119+2.079*lit*(0.071+0.887*shadow))*(0.57+0.651*foliage);
            land += vec3f(0.011,0.079,0.154)*(0.49+1.72*(z-0.73)+0.71*a.z);
            var belt: f32 = fbm((p+vec2f(0.029*sin(t),0.0))*vec2f(16.3,83.0));
            var fog: f32 = smoothstep(0.509,0.904,belt)*bell((p.y-0.126)*21.1)*smoothstep(0.79,1.0,z);
            return mix(land,vec3f(1.36,1.913,2.171),fog);
        }
        z += clamp(delta*0.156,0.0037,0.0171);
    }
    return c;
}
fn coast(eye: vec3f, d: vec3f, back: vec4f, t: f32) -> vec4f {
    var hit: vec4f = back;
    for (var i: i32 = 0; i < 14; i++) {
        var f: f32 = f32(i);
        var a: f32 = hashCell(vec2f(f,5.0));
        var b: f32 = hashCell(vec2f(f,42.0));
        var z: f32 = 22.1+f*3.04;
        var x: f32 = -22.91-0.137*z+1.91*a;
        var height: f32 = 5.81+7.31*b;
        var dist: f32 = (z-eye.z)/d.z;
        if (dist >= hit.a) { break; }
        var q: vec2f = eye.xy+dist*d.xy-vec2f(x,0.23);
        var u: f32 = q.y/height;
        var lean: f32 = 1.71+6.071*a+0.89*sin(f*3.19);
        if (abs(q.x-lean) > 6.81 || u < 0.0) { continue; }
        var p: vec2f = q-vec2f(lean,height);
        if (length(p) < 6.31) {
            for (var j: i32 = 0; j < 12; j++) {
                var k: f32 = f32(j);
                var c: f32 = hashCell(vec2f(k,f));
                var dir: f32 = 4.0*fract(0.5*k)-1.0;
                var run: f32 = 1.31+4.01*c;
                var s: f32 = dir*p.x/run;
                if (s < 0.0 || s > 1.0) { continue; }
                var rise: f32 = 2.97-0.971*floor(k*0.5)+0.61*c+0.27*uniforms.wind*sin(t*2.0+k);
                var y: f32 = p.y-s*(rise+1.73*(1.0-s));
                var width: f32 = (0.423+0.273*c)*sqrt(4.0*s*(1.0-s));
                var pinna: f32 = 61.0*s+y*(1.7+1.331*s)+noise2(vec2f(s*17.0,f))*1.64;
                var tooth: f32 = fract(pinna);
                width *= 0.19+0.91*noise2(vec2f(floor(pinna),k+f));
                if (y < -width || y > width*0.29 || (tooth < 0.136 && abs(y) > 0.041)) { continue; }
                var leaf: vec3f = mix(vec3f(0.004,0.029,0.006),vec3f(0.877,0.831,0.057),sq(tooth)*(0.249+1.13*c)*sat(s+0.37+0.331*dir));
                if (abs(y) < 0.039) { leaf = vec3f(0.56,0.316,0.071); }
                hit = vec4f(leaf,dist);
                break;
            }
        }
        var trunk: f32 = q.x-lean*u*(1.561-0.561*u);
        var w: f32 = 0.254-0.147*u;
        if (abs(trunk) < w && u < 1.01) {
            var lit: f32 = sat(0.37+0.71*trunk/w);
            hit = vec4f(vec3f(0.871,0.461,0.196)*lit*(0.47+0.29*sin(q.y*33.17)),dist);
        }
    }
    return hit;
}
fn island(eye: vec3f, d: vec3f, t: f32) -> vec4f {
    var p: vec2f = d.xy/d.z;
    var c: vec3f = vec3f(0.009,0.194,0.317);
    if (p.y > -0.004) { c = jungle(eye,p,terns(p,sky(p,t),t),t); }
    var hit: vec4f = vec4f(c,500.0);
    if (p.x < -0.216 && p.y < 0.176) {
        var h: f32 = -0.079*sat(-p.x-0.241);
        if (p.y > h && p.y < 0.047+0.236*(-p.x-0.26)) {
            var a: f32 = fbm(p*91.7);

            if (p.y < h+0.026*sat(-p.x-0.341)+0.001*sin(p.x*23.73)) { hit = vec4f(vec3f(3.741,2.311,1.09)*(0.267+1.177*a+0.261*noise2(p*397.7)),27.0); }
            else if (p.y < h+smoothstep(0.216,0.604,-p.x)*(0.061+0.041*noise2(vec2f(p.x*27.61,1.0))+0.019*noise2(vec2f(p.x*93.71,1.0))+0.014*noise2(vec2f(p.x*281.7,2.0)))) { hit = vec4f(mix(vec3f(0.016,0.057,0.011),vec3f(0.371,0.471,0.009),sq(sat(2.37*a+0.516*noise2(p*597.0)-0.81))),39.0); }
        }
    }
    if (p.x < -0.061) { hit = coast(eye,d,hit,t); }
    return hit;
}

fn swell(p: vec2f) -> vec3f {
    var g: vec2f = fract(p/vec2f(12.0,8.0))*vec2f(768.0,512.0);
    var a: vec2i = vec2i(floor(g));
    var b: vec2i = (a+vec2i(1))%vec2i(768,512);
    var f: vec2f = fract(g);
    var u: vec3f = mix(textureLoad(seaTex,a,0),textureLoad(seaTex,vec2i(b.x,a.y),0),f.x).xyz;
    var v: vec3f = mix(textureLoad(seaTex,vec2i(a.x,b.y),0),textureLoad(seaTex,b,0),f.x).xyz;
    return mix(u,v,f.y)*(0.56+0.607*uniforms.wind);
}

fn roller(p: vec2f, t: f32) -> f32 {
    var across: f32 = p.x+1.721+0.21*sin(t*2.0);
    var ridge: f32 = p.y-2.071-0.601*sq(across)-0.411*cos(t)-0.079*sin(5.0*across+t*3.0);
    return bell(ridge*4.6)*bell(across*0.81)*uniforms.breakers;
}
fn waveY(p: vec2f, stepX: f32) -> f32 {
    return swell(p+vec2f(stepX,0.0)).x+0.146*roller(p,tau());
}
fn surface(eye: vec3f, ray: vec3f, stepX: f32) -> f32 {
    if (ray.y >= -0.0013) { return 501.0; }
    var z: f32 = (eye.y-0.321)/(-ray.y);
    var last: f32 = z;
    for (var i: i32 = 0; i < 19; i++) {
        var p: vec3f = eye+ray*z;
        var y: f32 = p.y-waveY(p.xz,stepX);
        if (y < 0.002) {
            for (var k: i32 = 0; k < 4; k++) {
                var m: f32 = 0.5*(z+last);
                var pm: vec3f = eye+ray*m;
                if (pm.y > waveY(pm.xz,stepX)) { last = m; } else { z = m; }
            }
            return z;
        }
        last = z;
        z += max(0.016+0.00051*z,y/(0.136-ray.y));
    }
    return z;
}
fn periodic(p: vec2f, n: f32) -> f32 {
    var q: vec2f = p*n/12.0;
    var x: f32 = fract(q.x/n);
    var s: f32 = smoothstep(0.29,0.71,x);
    q.x = 1.0+x*n;
    return mix(noise2(q),noise2(q-vec2f(n,0.0)),s);
}

fn outcrop(p: vec2f) -> vec4f {
    var g: vec2f = fract(p/vec2f(12.0,8.0))*vec2f(864.0,576.0);
    var a: vec2i = vec2i(floor(g));
    var b: vec2i = (a+vec2i(1))%vec2i(864,576);
    var f: vec2f = fract(g);
    var u: vec4f = mix(textureLoad(coralTex,a,0),textureLoad(coralTex,vec2i(b.x,a.y),0),f.x);
    var v: vec4f = mix(textureLoad(coralTex,vec2i(a.x,b.y),0),textureLoad(coralTex,b,0),f.x);
    return mix(u,v,f.y);
}
fn shallows(start: vec3f, bent: vec3f, t: f32) -> vec3f {
    var d: vec3f = bent/(-min(-0.3,bent.y));
    var z: f32 = start.y+0.281;
    var p: vec3f = start;
    var reef: vec4f = vec4f(0.0);
    for (var k: i32 = 0; k < 17; k++) {
        p = start+z*d;
        reef = outcrop(p.xz);
        var gap: f32 = p.y-reef.x;
        if (gap < 0.002) { break; }
        z += clamp(gap*0.501,0.003,0.094);
    }
    var e: f32 = 0.0139;
    var n: vec3f = normalize(vec3f(reef.x-outcrop(p.xz+vec2f(e,0.0)).x,e,reef.x-outcrop(p.xz+vec2f(0.0,e)).x));
    var sun: f32 = sat(dot(n,vec3f(0.63,0.73,0.241)));
    var shade: f32 = smoothstep(-0.137,0.037,p.y-outcrop(p.xz+vec2f(0.09,0.03)).x);
    var grain: f32 = periodic(p.xz,473.0);
    var sand: vec3f = vec3f(0.047,0.941,0.817)*(0.611+0.419*reef.z+0.261*grain);
    var coral: vec3f = mix(vec3f(0.014,0.146,0.061),vec3f(0.597,0.377,0.039),smoothstep(0.5,0.84,reef.w));
    coral *= sq(0.317+0.861*reef.z+0.537*grain);
    var web: f32 = periodic(p.xz+vec2f(0.607*swell(p.xz+vec2f(0.1,0.2)).x),26.0);
    var net: f32 = periodic(p.xz+vec2f(0.087*web),42.0);
    var filigree: f32 = bell((0.671*web+0.511*net-0.583)*33.7);
    var light: vec3f = vec3f(1.491,1.417,0.811)*filigree*sat(net*2.871)*sun;
    var base: vec3f = mix(sand,coral,smoothstep(0.041,0.41,reef.y));
    return base*(0.197+shade*sun*(0.86+uniforms.caustics*2.17*light))+vec3f(0.004,0.141,0.151);
}
fn wake(p: vec3f, t: f32, g: f32) -> f32 {
    var s: f32 = 0.0;
    for (var i: i32 = 0; i < 2; i++) {
        var b: vec4f = vessel(i,t);
        var k: vec2f = turn(p.xz-b.xz,-b.w);
        for (var j: i32 = 0; j < 2; j++) {
            var q: vec2f = k;
            var w: f32 = 0.41;
            var l: f32 = 3.431;
            if (j == 1) { q += vec2f(1.36,1.836); w = 0.19; l = 1.691; }
            var d: f32 = l-q.x;
            var ridge: f32 = abs(q.y)-w*sat(d*1.07)-0.289*d;
            var f: f32 = 0.941*bell((ridge+g*0.13)/(0.106+0.109*abs(d)))*exp(-abs(d)*0.107);
            f += 1.61*bell(q.y*1.417)*bell((d-0.64)*1.161);
            f += 0.81*bell(abs(q.y)*1.233)*bell((d-2.0*l)*0.327);
            s = max(s,f*smoothstep(-0.39,0.241,d));
        }
    }
    return s;
}
fn lagoon(eye: vec3f, ray: vec3f, dist: f32, t: f32) -> vec3f {
    var p: vec3f = eye+ray*dist;
    var q: vec2f = p.xz+vec2f(t*1.909859317,0.0);
    var h: vec3f = swell(q);
    var slope: vec2f = 0.671*h.yz+0.121*swell(q*3.0).yz;
    var channel: f32 = roller(p.xz,t);
    if (channel > 0.0001) {
        var e: vec2f = vec2f(0.009,0.0);
        slope += 12.71*(vec2f(roller(p.xz+e,t),roller(p.xz+e.yx,t))-vec2f(channel));
    }
    var n: vec3f = normalize(vec3f(-slope.x,1.0,-slope.y));
    var r: vec3f = reflect(ray,n);
    var col: vec3f = vec3f(0.006,0.263,0.376);
    if (dist < 33.0) {
        var bent: vec3f = refract(ray,n,0.751);

        col = mix(shallows(vec3f(q.x,p.y,q.y),bent,t),col,smoothstep(3.0,17.0,dist));
    }
    var fres: f32 = 0.041+0.729*pow(1.0-sat(-dot(n,ray)),4.0);
    var reflectance: vec3f = mix(vec3f(0.069,0.301,0.743),vec3f(0.931,1.341,1.741),sat(0.57-r.y+0.54*r.x));
    if (dist < 12.61 && r.y > 0.0 && r.z > 0.13) {
        var reflection: vec4f = regatta(p,r,vec4f(reflectance,200.0),t,2);
        if (reflection.a > 0.0 && reflection.a < 199.0) { reflectance = reflection.rgb; fres = 0.647+0.236*fres; }
    }
    var b: vec4f = vessel(0,t);
    var shadow: vec2f = turn(p.xz-b.xz,-b.w);
    col *= 1.0-0.54*bell((shadow.x+0.77)*0.389)*bell((shadow.y+0.531)*1.07);
    col = mix(col,reflectance,fres);
    var m: f32 = periodic(q,61.0);
    var g: f32 = periodic(q+vec2f(0.117*h.x),183.0);
    var w: f32 = wake(p,t,m);
    var tissue: f32 = abs(g+0.14*m-0.571);
    var foam: f32 = smoothstep(0.584,0.691,0.361*w+0.26*m+0.31*g+1.134*h.x+(0.163+0.41*channel)*bell(tissue*27.1)+0.391*channel);
    col = mix(col,vec3f(2.731,3.017,3.11)*(0.496+0.711*g),sat(uniforms.spray*foam*(0.317+0.97*g)));
    var glint: f32 = pow(sat(dot(r,normalize(vec3f(0.71,0.294,0.71)))),389.0);
    col += vec3f(7.71,6.631,4.734)*glint;
    col += vec3f(0.131,0.54,0.613)*sat(w)*sq(m)*uniforms.spray;
    return mix(col,vec3f(0.011,0.116,0.321),smoothstep(19.1,71.3,dist));
}

// Droplet trajectories start at the bow and the back of each float.
// The cell index is the emitter, not the position of the droplet.
fn spindrift(eye: vec3f, ray: vec3f, hit: vec4f, t: f32) -> vec3f {
    var glow: vec3f = vec3f(0.0);
    var b: vec4f = vessel(0,t);
    for (var i: i32 = 0; i < 3; i++) {
        var f: f32 = f32(i);
        var source: vec2f = vec2f(2.691,-0.311);
        if (i == 1) { source = vec2f(-3.27,-0.143); }
        if (i == 2) { source = vec2f(-2.821,-2.031); }
        var base: vec2f = b.xz+turn(source,b.w);
        var nearT: f32 = (base.y-eye.z)/ray.z;
        var proj: vec2f = eye.xy+nearT*ray.xy;
        if (abs(proj.x-base.x+0.397) > 2.13 || proj.y > 1.034 || proj.y < -0.311) { continue; }
        for (var k: i32 = 0; k < 4; k++) {
            var m: f32 = f32(k);
            var z: f32 = base.y-0.076-0.177*m;
            var depth: f32 = (z-eye.z)/ray.z;
            if (depth > hit.a+0.014) { continue; }
            var p: vec2f = eye.xy+ray.xy*depth-vec2f(base.x,0.0);
            var x: f32 = p.x+0.124+0.133*m;
            var s: f32 = 0.097+0.093*sin(4.0*t+f+2.31*x)+0.047*m;
            var crest: f32 = s*bell((x-0.137)*1.416);
            var q: vec2f = vec2f(x,p.y-crest);
            var weight: f32 = bell(q.y*7.831)*bell(x*1.831)*smoothstep(-0.079,0.069,p.y);
            var uv: vec2f = q*vec2f(38.0,47.0)+vec2f(43.0*f+72.0*m+3.31*sin(3.0*t+m),11.27*m-1.91*cos(t*4.0+f));
            uv += vec2f(noise2(q*6.913),noise2(7.17*q))*1.71;
            var cell: vec2f = floor(uv);
            var a: f32 = hashCell(cell);
            var delta: vec2f = fract(uv)-vec2f(0.5)-(vec2f(a,hashCell(cell+vec2f(4.0)))-vec2f(0.5))*0.841;
            var flicker: f32 = 0.201+0.811*sin(t*5.0+a*31.3+f);
            var gleam: f32 = exp(-dot(delta,delta)*(14.31+36.0*a))*sat(flicker);
            glow += vec3f(7.09,8.11,9.136)*gleam*weight;
        }
    }
    return glow;
}

fn draw(uv: vec2f) -> vec4f {
    var eye: vec3f = camera();
    var ray: vec3f = viewRay(uv);
    var t: f32 = tau();
    var z: f32 = surface(eye,ray,t*1.909859317);
    var hit: vec4f = vec4f(0.0,0.0,0.0,z);
    if (ray.y > -0.091) {
        var shore: vec4f = island(eye,ray,t);
        if (shore.a < hit.a) { hit = shore; }
    }
    hit = regatta(eye,ray,hit,t,9);
    if (hit.a == z) { hit = vec4f(lagoon(eye,ray,z,t),z); }
    return vec4f(hit.rgb+uniforms.spray*spindrift(eye,ray,hit,t),hit.a);
}

@fragment
fn main(@location(0) uv: vec2f) -> @location(0) vec4f {
    return draw(vec2f(uv.x,1.0-uv.y));
}
