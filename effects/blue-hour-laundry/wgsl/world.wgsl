// SPDX-FileCopyrightText: 2026 Noise Factor LLC
// SPDX-License-Identifier: MIT

struct Uniforms {
    resolution: vec2f,
    time: f32,
    travel: f32,
    approach: f32,
    altitude: f32,
    wind: f32,
    lamps: f32,
    wetness: f32,
    twilight: f32,
    focus: f32,
    motes: f32,
}
@group(0) @binding(0) var<uniform> uniforms: Uniforms;
@group(0) @binding(1) var loomTex: texture_2d<f32>;
@group(0) @binding(2) var extentTex: texture_2d<f32>;
@group(0) @binding(3) var binsTex: texture_2d<f32>;
@group(0) @binding(4) var shootTex: texture_2d<f32>;
@group(0) @binding(5) var sprigTex: texture_2d<f32>;
@group(0) @binding(6) var coverTex: texture_2d<f32>;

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

fn camera() -> vec3f {
    var t: f32 = 6.28318531*fract(uniforms.time);
    return vec3f(0.16*(uniforms.travel-0.5)+0.071*sin(2.0*t),1.46+0.33*(uniforms.altitude-0.5)+0.038*sin(3.0*t),0.83*(uniforms.approach-0.5));
}
fn viewRay(uv: vec2f) -> vec3f {
    var t: f32 = 6.28318531*fract(uniforms.time);
    var plane: vec2f = (uv-vec2f(0.5))*uniforms.resolution/min(uniforms.resolution.y,uniforms.resolution.x*1.29);
    plane = turn(plane,0.016*cos(2.0*t));
    var yz: vec2f = turn(vec2f(plane.y,0.892),0.023-0.034*(uniforms.altitude-0.5));
    var xz: vec2f = turn(vec2f(plane.x,yz.y),-0.111+0.061*(uniforms.travel-0.5)-0.043*sin(t));
    return normalize(vec3f(xz.x,yz.x,xz.y));
}

fn delta(p: f32) -> f32 { return abs(fract(p+0.5)-0.5); }
fn honey() -> vec3f { return vec3f(1.87,0.66,0.12)*(0.35+uniforms.lamps); }
fn primary() -> vec3f { return vec3f(-0.876,2.381,2.78); }
fn gradeAt(z: f32) -> f32 { return -0.141*floor(max(0.0,z-2.83)/0.589); }
fn castLight(p: vec3f) -> vec3f {
    var d: vec3f = primary()-p;
    var fall: f32 = 0.27/(0.074+dot(d,d));
    var z: f32 = clamp(floor((p.z-2.01)/3.39+0.5),1.0,6.0)*3.39+2.01;
    var q: vec3f = vec3f(-1.01,gradeAt(z)+1.96,z)-p;
    return honey()*(fall+0.146/(0.071+dot(q,q)));
}
fn box(eye: vec3f, rd: vec3f, center: vec3f, size: vec3f) -> vec4f {
    var inv: vec3f = sign(rd)/max(abs(rd),vec3f(0.000001));
    var m: vec3f = (center-eye)*inv;
    var h: vec3f = size*abs(inv);
    var a: vec3f = m-h;
    var b: vec3f = m+h;
    var d: f32 = max(a.x,max(a.y,a.z));
    if (d < 0.001 || d > min(b.x,min(b.y,b.z))) { return vec4f(0.0,0.0,0.0,180.0); }
    var n: vec3f = -sign(rd)*step(vec3f(d),a);
    return vec4f(n,d);
}
fn line(eye: vec3f, rd: vec3f, a: vec3f, b: vec3f) -> vec3f {
    var axis: vec3f = b-a;
    var p: vec3f = a-eye;
    var d: vec3f = axis-rd*dot(rd,axis);
    var u: f32 = sat(-dot(p,d)/max(0.00000001,dot(d,d)));
    var q: vec3f = p+axis*u;
    var t: f32 = dot(q,rd);
    return vec3f(length(q-rd*t),u,t);
}
fn orb(eye: vec3f, rd: vec3f, center: vec3f, r: vec3f) -> vec4f {
    var p: vec3f = (eye-center)/r;
    var d: vec3f = rd/r;
    var l: f32 = dot(d,d);
    var h: f32 = -dot(p,d)/l;
    var v: vec3f = p+h*d;
    var det: f32 = (1.0-dot(v,v))/l;
    if (det <= 0.0 || h <= 0.0) { return vec4f(0.0,0.0,0.0,180.0); }
    var f: f32 = sqrt(det);
    return vec4f(normalize((v-d*f)/r),h-f);
}

fn sky(rd: vec3f, t: f32) -> vec3f {
    var v: vec2f = rd.xy/rd.z;
    var h: f32 = v.y;
    var phase: f32 = 0.061*uniforms.twilight;
    var amber: vec3f = vec3f(1.39,0.514,0.247);
    var shore: vec3f = mix(vec3f(0.73,0.219,0.337),amber,sat(0.31+0.54*v.x));
    var violet: vec3f = mix(vec3f(0.414,0.256,0.54),vec3f(0.19,0.28,0.69),smoothstep(0.039,0.39,h));
    var col: vec3f = mix(shore,violet,smoothstep(0.0,0.29+phase,h));
    col = mix(col,vec3f(0.083,0.183,0.584),smoothstep(0.18,0.59,h));
    var u: vec2f = vec2f(v.x*4.8,h*69.0)+vec2f(sin(t)*0.21,cos(t)*0.076);
    var cirrus: f32 = smoothstep(0.46,0.68,fbm(u+vec2f(0.47*fbm(u*3.41))));
    col = mix(col,vec3f(0.126,0.074,0.209),cirrus*0.49*exp(-8.16*abs(h-0.069)));
    var d: f32 = length(v-vec2f(0.498,0.407));
    var e: f32 = length(v-vec2f(0.491,0.412));
    col += vec3f(1.91,1.81,1.39)*(1.0-smoothstep(0.0121,0.0147,d))*smoothstep(0.011,0.014,e);
    col += vec3f(0.47,0.36,0.21)*0.11*exp(-21.0*d);
    return col*(0.74+0.59*uniforms.twilight);
}

fn coast(eye: vec3f, rd: vec3f, t: f32) -> vec4f {
    var v: vec2f = rd.xy/rd.z;
    var h: f32 = v.y;
    if (h > 0.102) { return vec4f(sky(rd,t),159.0); }
    var col: vec3f = sky(rd,t);
    for (var j: i32 = 0; j < 3; j++) {
        var k: f32 = f32(j);
        var u: f32 = v.x*9.61+124.1*k;
        var edge: f32 = 0.013+0.029*(fbm(vec2f(u,11.0))-0.38)+0.026*sin(0.71*u);
        edge -= 0.021*k;
        if (h < edge) {
            var blue: vec3f = mix(vec3f(0.19,0.116,0.227),vec3f(0.043,0.041,0.117),k*0.45);
            col = blue*(0.73+0.49*noise2(vec2f(u*4.1,h*197.0)));
            var lampsAlong: f32 = hashCell(vec2f(floor(u*34.0),k));
            if (lampsAlong > 0.84 && abs(h+0.014*k+0.006*lampsAlong) < 0.0014 && h < edge-0.004) {
                col += honey()*lampsAlong;
            }
        }
    }
    if (h > -0.026) { return vec4f(col,149.0); }
    var dist: f32 = (-6.1-eye.y)/rd.y;
    var p: vec3f = eye+rd*dist;
    var wave: f32 = noise2(p.xz*vec2f(0.731,3.91)+vec2f(sin(t),cos(t)*1.31));
    var glint: f32 = fbm(p.xz*vec2f(1.3,5.91)+vec2f(0.46*cos(t*2.0),0.61*sin(t*3.0)));
    var sea: vec3f = mix(vec3f(0.009,0.019,0.089),vec3f(0.036,0.104,0.257),wave*0.84+0.14*glint);
    sea += vec3f(0.21,0.11,0.263)*exp(13.7*h)*glint;
    for (var j: i32 = 0; j < 6; j++) {
        var a: f32 = f32(j);
        var bx: f32 = 0.161+0.101*a+0.031*sin(a*13.01);
        var z: f32 = 41.0+18.0*cos(3.71*a+1.81);
        var q: vec3f = vec3f(bx*z,-6.1+0.121*sin(t*3.0+a),z);
        var s: f32 = (z-eye.z)/rd.z;
        var boat: vec3f = eye+s*rd-q;
        var dx: f32 = abs(boat.x);
        var beam: f32 = exp(-4.1*abs(boat.x+0.56*(wave-0.5)))*exp(-0.93*abs(boat.y));
        sea += honey()*beam*sq(glint)*step(boat.y,0.0);
        if (s > dist+0.61) { continue; }
        if (dx < 0.042 && boat.y < 2.17 && boat.y > 0.0) { sea = vec3f(0.047,0.031,0.039); }
        if (dx < 0.91+0.31*boat.y && boat.y > -0.081 && boat.y < 0.213+0.083*dx) {
            sea = vec3f(0.59,0.419,0.436)*(0.33+0.63*smoothstep(0.04,0.12,boat.y));
        }
        if (length(boat.xy-vec2f(0.0,0.31)) < 0.097) { sea += honey()*2.7; }
    }
    var fog: vec3f = mix(sea,col,smoothstep(-0.063,-0.026,h)*0.49);
    return vec4f(fog,min(138.0,dist));
}

// A tapering promontory, built in receding terraces of lime-washed roofs.
fn terraces(eye: vec3f, rd: vec3f, bg: vec4f) -> vec4f {
    if (rd.y > 0.056 || rd.x > 0.52*rd.z || bg.a < 13.0) { return bg; }
    var hit: vec4f = bg;
    var normal: vec3f = vec3f(0.0);
    var uv: vec3f = vec3f(0.0);
    var tile: f32 = 0.0;
    for (var i: i32 = 0; i < 17; i++) {
        var k: f32 = f32(i);
        var z: f32 = 16.19+2.86*k;
        var d: f32 = (z-eye.z)/rd.z;
        if (d > hit.a+3.41) { break; }
        var cursor: f32 = (eye.x+rd.x*d)/2.29;
        var shore: f32 = -2.41+0.57*k+0.091*sq(k-6.0);
        if (i < 4) { shore = -2.79; }
        if (cursor*2.29 > shore+3.97) { continue; }
        // A weathered foundation of interlocking footings above a basalt headland.
        var rise: f32 = -0.071*z-0.14*shore-1.69;
        if (k < 6.0) { rise -= 1.34; }
        var rock: vec3f = vec3f(shore-6.71,rise-3.31,z);
        var slab: vec4f = box(eye,rd,rock,vec3f(8.1+0.91*sin(k*2.31),3.31,1.72));
        if (slab.a < hit.a) {
            hit = vec4f(vec3f(0.0),slab.a);
            normal = slab.xyz;
            tile = -1.0;
        }
        for (var j: i32 = -1; j <= 1; j++) {
            var col: f32 = floor(cursor)+f32(j);
            var key: vec2f = vec2f(k,col);
            var a: f32 = hashCell(key);
            var b: f32 = hashCell(key+vec2f(51.0,91.0));
            var x: f32 = (col+0.49)*2.29;
            if (x > shore || b < 0.071) { continue; }
            var h: f32 = -0.059*z-0.161*x+2.93*a-0.483;
            if (k < 6.0) { h -= 1.34; }
            var center: vec3f = vec3f(x,h-3.19,z+0.36*b);
            var house: vec4f = box(eye,rd,center,vec3f(0.91+0.236*b,3.19,1.26+0.131*a));
            if (house.a < hit.a) {
                normal = house.xyz;
                hit = vec4f(vec3f(0.0),house.a);
                uv = eye+house.a*rd-center;
                tile = a;
            }
        }
    }
    if (dot(normal,normal) > 0.49) {
        if (tile < 0.0) {
            var p: vec3f = eye+rd*hit.a;
            var u: vec2f = vec2f(p.x+0.71*p.z,p.y+0.13*p.x);
            if (normal.y > 0.5) { u = p.xz; }
            var fault: f32 = fbm(u*vec2f(2.7,1.3)+vec2f(noise2(u*7.4)));
            var rock: vec3f = mix(vec3f(0.021,0.017,0.073),vec3f(0.141,0.093,0.151),fault);
            rock *= 0.39+0.81*noise2(u*6.41)+0.51*normal.y;
            rock += vec3f(0.106,0.102,0.171)*(1.0-smoothstep(0.0,0.27,p.y+6.13));
            return vec4f(rock,hit.a);
        }
        var x: f32 = uv.x;
        if (abs(normal.x) > 0.5) { x = uv.z; }
        var wall: vec3f = mix(vec3f(0.119,0.108,0.193),vec3f(0.441,0.42,0.591),tile);
        wall *= 0.51+0.36*normal.y+0.34*sat(-normal.z);
        var window: f32 = max(delta(x*1.312+tile)-0.129,delta(uv.y*0.861+0.528)-0.147);
        if (normal.y < 0.5) {
            var glow: f32 = smoothstep(0.41,0.62,hashCell(vec2f(floor(x*1.312+tile+0.5),floor(uv.y*0.861+1.028)*3.0+37.0*tile)));
            wall += honey()*0.19*exp(-12.0*abs(window))*glow;
            if (window < 0.0) { wall = vec3f(0.011,0.013,0.061)+honey()*2.76*glow; }
        }
        var p: vec3f = eye+rd*hit.a;
        var gap: f32 = 3.19-uv.y;
        wall *= 0.68+0.38*noise2(p.xy*8.97)+0.12*noise2(p.zy*18.4);
        wall *= 0.47+0.53*smoothstep(0.01,0.24,abs(gap-0.211));
        if (gap < 0.121) { wall += vec3f(0.19,0.181,0.229); }
        if (gap > 0.21 && delta(uv.y*0.861+0.746) < 0.053) { wall *= 0.446; }
        wall *= smoothstep(-6.4,-5.11,p.y);
        hit = vec4f(mix(wall,vec3f(0.119,0.099,0.196),0.44*smoothstep(13.0,73.0,hit.a)),hit.a);
    }
    return hit;
}

// Rough lime and exposed aggregate. Light pooling follows the window and lantern positions.
fn lime(p: vec3f, n: vec3f, u: vec2f, corner: f32) -> vec3f {
    var wear: f32 = fbm(u*4.17);
    var chips: f32 = fbm(u*37.0+vec2f(1.47*wear));
    var pore: f32 = noise2(u*271.0+vec2f(0.61*wear));
    var dry: f32 = 0.48*wear+0.389*chips+0.131*pore;
    var flake: f32 = smoothstep(0.617,0.711,dry+0.07*corner);
    var chalk: f32 = 0.36+0.58*chips+0.49*pore+0.39*wear;
    var base: vec3f = mix(vec3f(0.467,0.406,0.563),vec3f(0.196,0.146,0.122),flake);
    base *= 0.69+0.54*sat(n.x+0.46)+0.41*n.y;
    var rim: f32 = 1.0-smoothstep(0.003,0.036,abs(dry+0.07*corner-0.626));
    var sun: vec3f = castLight(p);
    var color: vec3f = (base*(0.47+0.52*uniforms.twilight)+sun*0.83)*chalk;
    var crag: f32 = fbm(u*14.41+vec2f(2.34*wear));
    var stain: f32 = smoothstep(0.466,0.79,crag+0.41*max(0.0,wear-0.47));
    color *= 0.88+0.33*crag-0.34*stain;
    color += vec3f(0.354,0.261,0.18)*rim*sat((chips-0.566)*11.0);
    color *= (1.0-0.44*flake-0.52*rim)*(1.0-0.17*corner);
    color += honey()*(0.017+0.27*sat(n.y+0.29))*sq(chips);
    return color;
}
fn wood(p: vec3f, q: vec2f) -> vec3f {
    var growth: f32 = fbm(q*vec2f(21.7,2.06));
    var flake: f32 = fbm(q*vec2f(64.0,23.1)+vec2f(growth));
    var chip: f32 = smoothstep(0.744,0.846,flake+0.193*growth);
    var enamel: vec3f = mix(vec3f(0.013,0.046,0.211),vec3f(0.46,0.28,0.119),chip);
    var dry: f32 = noise2(q*vec2f(191.0,67.0));
    enamel *= 0.35+1.19*dry;
    enamel += vec3f(0.059,0.054,0.039)*sq(dry)*sq(growth);
    return enamel*(0.36+1.46*sq(growth)+0.47*flake)+castLight(p)*(0.019+0.41*chip);
}
fn handle(p: vec3f, n: vec3f, rd: vec3f) -> vec3f {
    var r: vec3f = reflect(rd,n);
    var shine: f32 = pow(sat(dot(r,normalize(primary()-p))),17.0);
    var edge: f32 = sq(1.0-sat(-dot(n,rd)));
    return vec3f(0.193,0.097,0.036)*(0.26+0.65*sat(n.y))+honey()*(1.93*shine+0.27*edge+0.16*sq(sin(6.4*r.y)));
}
fn blueDoor(p: vec3f) -> vec3f {
    var q: vec2f = vec2f(p.z-1.99,p.y);
    var x: f32 = abs(q.x);
    var paint: vec3f = wood(p,q);
    var inset: f32 = min(0.379-x,0.471-delta((p.y-0.58)/1.201)*1.19);
    var frame: f32 = abs(inset-0.035);
    if (inset > 0.0) {
        paint *= 0.58+0.69*smoothstep(0.0,0.061,inset);
        if (inset > 0.083) { paint *= 0.31+0.69*smoothstep(0.0,0.049,delta(q.x*6.3)); }
        paint += vec3f(0.117,0.071,0.027)*exp(-241.0*frame);
    }
    paint *= 0.49+0.54*smoothstep(0.0,0.083,0.49-x);
    if (x > 0.491 || p.y > 2.461) { paint *= 0.6; }
    if (abs(x-0.501) < 0.008 || abs(p.y-2.46) < 0.013) { paint *= 0.11; }
    if (abs(q.x+0.324) < 0.046 && abs(p.y-1.29) < 0.183) {
        paint = vec3f(0.21,0.071,0.014)*(0.6+0.49*sq(sin(p.z*91.0)));
    }
    return paint;
}
fn walk(p: vec3f, rd: vec3f, t: f32) -> vec3f {
    var q: vec2f = p.xz*vec2f(1.94,2.81);
    q += 0.132*vec2f(noise2(q*3.4),noise2(q*4.3));
    var base: vec2f = floor(q);
    var first: f32 = 9.0;
    var second: f32 = 10.0;
    var id: f32 = 0.0;
    for (var j: i32 = -1; j <= 1; j++) {
        for (var i: i32 = -1; i <= 1; i++) {
            var key: vec2f = base+vec2f(f32(i),f32(j));
            var b: f32 = hashCell(key);
            var diff: vec2f = q-key-vec2f(0.13)-vec2f(b,hashCell(key+vec2f(71.0)))*0.74;
            var d: f32 = dot(diff,diff);
            if (d < first) { id = b; second = first; first = d; }
            else if (d < second) { second = d; }
        }
    }
    var w: f32 = sqrt(second)-sqrt(first);
    var grain: f32 = noise2(q*69.0);
    var relief: f32 = fbm(q*2.71);
    var mortar: f32 = 1.0-smoothstep(0.023,0.091,w+0.016*grain);
    var damp: f32 = smoothstep(0.018,0.61,uniforms.wetness*1.41-0.73*relief);
    var stone: vec3f = mix(vec3f(0.067,0.039,0.067),vec3f(0.29,0.205,0.251),id)*(0.23+0.86*relief+0.19*grain);
    var color: vec3f = mix(stone,vec3f(0.336,0.281,0.31)*(0.39+0.89*grain),mortar);
    var n: vec3f = normalize(vec3f(0.218*(grain-0.5)+0.29*(relief-0.47),1.0,0.29*(noise2(q*11.0)-0.5)));
    var r: vec3f = reflect(rd,n);
    var bounce: vec3f = vec3f(0.036,0.081,0.19)*(0.54+0.71*uniforms.twilight);
    for (var j: i32 = 0; j < 6; j++) {
        var z: f32 = f32(j)*3.39+2.01;
        var lamp: vec3f = vec3f(-1.01,gradeAt(z)+1.96,z);
        if (j == 0) { lamp = primary(); }
        var d: vec3f = lamp-p;
        var spec: f32 = pow(sat(dot(r,normalize(d))),143.0);
        bounce += honey()*spec*3.97/(1.0+0.047*dot(d,d));
    }
    var chipped: f32 = sq(sin(5.81*p.z+2.53*p.x));
    var edge: f32 = 1.0-smoothstep(0.0,0.076,delta((p.z-2.83)/0.589));
    var ao: f32 = 0.31+0.69*smoothstep(0.0,0.39,min(1.29+p.x,1.04-p.x));
    color += castLight(p)*vec3f(0.53,0.27,0.16);
    color += bounce*damp*(1.0-mortar*0.91)*(0.37+1.01*grain);
    color *= ao*(1.0-edge*chipped*0.57);
    var dt: vec2f = (p.xz-vec2f(-0.927,3.007))*vec2f(3.19,3.41);
    color *= 1.0-0.91*exp(-0.83*dot(dt,dt));
    color *= 1.0-0.41*exp(-1.11*dot(p.xz-vec2f(0.89,2.37),p.xz-vec2f(0.89,2.37)));
    var petal: f32 = noise2(q*7.1);
    if (petal > 0.86 && abs(p.x) > 0.41) { color = vec3f(0.48,0.008,0.071)*(0.51+0.41*id); }
    return color;
}

fn laneHit(eye: vec3f, rd: vec3f, t: f32, behind: vec4f) -> vec4f {
    var hit: vec4f = behind;
    var face: f32 = 0.0;
    var house: f32 = 0.0;
    var normal: vec3f = vec3f(0.0);
    var offset: f32 = 0.0;
    // The sloping lane is a stack of horizontal slabs. Start at the first reachable rise.
    if (rd.y < -0.001) {
        for (var i: i32 = 0; i < 38; i++) {
            var k: f32 = f32(i);
            var d: f32 = (-eye.y-0.141*k)/rd.y;
            if (d > hit.a) { break; }
            var p: vec3f = eye+rd*d;
            if (p.z < 3.419+0.589*k && abs(p.x+0.041*p.z) < 1.793) {
                hit = vec4f(vec3f(0.0),d); face = 1.0; break;
            }
        }
    }
    for (var i: i32 = 0; i < 7; i++) {
        var j: f32 = f32(i);
        var z: f32 = 2.013+3.39*j;
        if (z-2.51 > eye.z+rd.z*hit.a) { break; }
        var rise: f32 = gradeAt(z+1.69);
        var x: f32 = -1.233-0.151*j-0.19*hashCell(vec2f(j,67.0));
        var top: f32 = rise+2.41+1.19*hashCell(vec2f(j,7.0));
        if (i == 0) { x = -1.289; top = 4.61; }
        var wall: vec4f = box(eye,rd,vec3f(x-1.916,top-3.41,z),vec3f(1.916,3.41,1.699));
        if (wall.a < hit.a) {
            normal = wall.xyz;
            face = 2.0;
            hit = vec4f(vec3f(0.0),wall.a);
            house = j;
            offset = x;
        }
    }
    for (var i: i32 = 0; i < 21; i++) {
        var z: f32 = 1.11+1.178*f32(i);
        var rise: f32 = gradeAt(z);
        if (i == 0) { rise = 0.0; }
        var x: f32 = 1.123-0.041*z;
        var top: f32 = rise+0.767+0.071*sin(z*5.3);
        var wall: vec4f = box(eye,rd,vec3f(x+0.237,top-1.94,z),vec3f(0.237,1.94,0.592));
        if (wall.a < hit.a) {
            hit = vec4f(vec3f(0.0),wall.a);
            normal = wall.xyz;
            house = z;
            offset = x;
            face = 3.0;
        }
    }
    var door: vec4f = box(eye,rd,vec3f(-1.274,1.306,1.99),vec3f(0.069,1.296,0.558));
    if (door.a < hit.a) { hit = vec4f(vec3f(0.0),door.a); face = 4.0; normal = door.xyz; }
    for (var j: i32 = 0; j < 2; j++) {
        var y: f32 = 0.581+1.201*f32(j);
        for (var k: i32 = 0; k < 4; k++) {
            var size: vec3f = vec3f(0.025,0.031,0.417);
            var center: vec3f = vec3f(-1.201,y-0.49+0.98*f32(k),1.99);
            if (k > 1) {
                size = vec3f(0.026,0.463,0.031);
                center = vec3f(-1.201,y,1.601+0.778*f32(k-2));
            }
            var trim: vec4f = box(eye,rd,center,size);
            if (trim.a < hit.a) { hit = vec4f(vec3f(0.0),trim.a); face = 4.0; normal = trim.xyz; }
        }
    }
    var knob: vec4f = orb(eye,rd,vec3f(-1.136,1.322,1.774),vec3f(0.048,0.031,0.131));
    var shaft: vec4f = box(eye,rd,vec3f(-1.17,1.322,1.667),vec3f(0.067,0.028,0.029));
    if (shaft.a < knob.a) { knob = shaft; }
    if (knob.a < hit.a) { hit = vec4f(vec3f(0.0),knob.a); face = 5.0; normal = knob.xyz; }
    var p: vec3f = eye+rd*hit.a;
    var color: vec3f = hit.rgb;
    if (face == 1.0) { color = walk(p,rd,t); }
    if (face == 2.0) {
        var z: f32 = 2.013+3.39*house;
        var h: f32 = p.y-gradeAt(z);
        var u: vec2f = p.zy;
        if (normal.z < -0.5) { u = p.xy; }
        var d: f32 = 1.696-abs(p.z-z);
        color = lime(p,normal,u,exp(-3.81*abs(d)));
        var x: f32 = p.z-z-0.061;
        if (house == 0.0) { x = p.z-3.294; }
        var w: f32 = min(0.371-abs(x),0.553-abs(h-1.453));
        if (normal.x > 0.5 && w > -0.113) {
            color = wood(p,u);
            if (w > 0.0 && abs(x) > 0.031 && delta(h-1.453) > 0.029) {
                color = honey()*(0.17+0.81*noise2(vec2f(13.11*x,h*2.94)));
            }
            if (w > -0.051 && w < 0.027) { color *= 0.27; }
        }
        color *= 0.44+0.57*smoothstep(0.0,0.63,p.y-gradeAt(p.z));
    }
    if (face == 3.0) {
        var u: vec2f = p.zy;
        if (normal.z < -0.5) { u = p.xy; }
        if (normal.y > 0.5) { u = p.xz; }
        var d: f32 = min(abs(abs(p.z-house)-0.592),abs(p.x-offset));
        color = lime(p,normal,u,sat(1.0-6.0*d));
        var ivy: f32 = exp(-sq((p.z-2.81)*0.476));
        color *= 1.0-ivy*(0.21+0.58*fbm(p.xz*vec2f(9.1,6.7)));
        color *= 0.47+0.49*smoothstep(0.084,0.51,p.y-gradeAt(p.z));
    }
    if (face == 4.0) {
        color = blueDoor(p);
        if (abs(normal.x) < 0.51) { color = wood(p,p.xy)*(0.47+0.96*sat(normal.y)); }
        if (p.x > -1.187) { color += vec3f(0.043,0.031,0.018)*smoothstep(0.41,0.766,noise2(p.zy*26.1)); }
    }
    if (face == 5.0) { color = handle(p,normal,rd); }
    return vec4f(color,hit.a);
}

fn lampHit(eye: vec3f, rd: vec3f, bg: vec4f) -> vec4f {
    var hit: vec4f = bg;
    for (var k: i32 = 0; k < 6; k++) {
        var z: f32 = f32(k)*3.39+2.01;
        var lamp: vec3f = vec3f(-1.01-0.11*f32(k),gradeAt(z)+1.96,z);
        if (k == 0) { lamp = primary(); }
        var d: f32 = (lamp.z-eye.z)/rd.z;
        if (d > hit.a+0.94) { continue; }
        var proj: vec3f = eye+d*rd-lamp;
        if (abs(proj.x) > 1.021 || abs(proj.y) > 1.073) { continue; }
        var size: f32 = 1.0;
        if (k > 0) { size = 0.76; }
        var q: vec3f = (eye-lamp)/size;
        var rt: vec3f = proj/size;
        // Tapered glass housing, divided into panes by hammered brass ribs.
        var radius: f32 = 0.149+0.19*q.y;
        var a: f32 = dot(rd.xz,rd.xz)-sq(rd.y*0.19);
        var b: f32 = dot(rd.xz,q.xz)-radius*rd.y*0.19;
        var det: f32 = b*b-a*(dot(q.xz,q.xz)-radius*radius);
        if (det > 0.0 && a > 0.0001) {
            var t: f32 = (-b-sqrt(det))/a;
            var local: vec3f = q+rd*t;
            if (t*size < hit.a && abs(local.y) < 0.176) {
                var normal: vec3f = normalize(vec3f(local.x,-0.014,local.z));
                var az: f32 = atan2(local.z,local.x)*1.27323954;
                var depth: f32 = length(rt.xy);
                var brass: vec3f = handle(lamp+local*size,normal,rd)*0.39;
                var pane: f32 = 0.61+0.39*noise2(vec2f(az*13.0,local.y*113.0));
                var bulb: vec3f = honey()*(0.91+0.061/(0.004+depth*depth))*pane;
                bulb += vec3f(5.14,4.27,1.96)*exp(-429.0*depth*depth);
                var frame: f32 = min(0.164-abs(local.y),delta(az)*0.102);
                hit = vec4f(mix(brass,bulb,smoothstep(0.004,0.013,frame)),t*size);
            }
        }
        var cap: vec4f = orb(q,rd,vec3f(0.0,0.183,0.0),vec3f(0.202,0.079,0.202));
        if (cap.a < 180.0 && cap.a*size < hit.a) {
            var col: vec3f = handle(eye+cap.a*size*rd,cap.xyz,rd);
            var spokes: f32 = sq(sin(8.0*atan2(cap.z,cap.x)));
            hit = vec4f(col*(0.13+0.56*spokes),cap.a*size);
        }
        for (var j: i32 = 0; j < 3; j++) {

            var height: f32 = -0.243;
            if (j == 1) { height = 0.263; }
            if (j == 2) { height = -0.18; }
            var r: f32 = 0.034+0.014*f32(j);
            if (j == 2) { r = 0.102; }
            var stud: vec4f = orb(q,rd,vec3f(0.0,height,0.0),vec3f(r,0.041,r));
            if (stud.a < 180.0 && stud.a*size < hit.a) {
                var metal: vec3f = handle(eye+rd*stud.a*size,stud.xyz,rd);
                hit = vec4f(metal*(0.39+0.32*sq(sin(13.0*stud.y))),stud.a*size);
            }
        }
        if (d < hit.a && rt.x < 0.039) {
            var bar: f32 = max(abs(rt.y-0.361)-0.014,rt.x-0.011);
            var hook: f32 = max(abs(rt.x)-0.009,abs(rt.y-0.32)-0.09);
            var curl: f32 = abs(length(rt.xy-vec2f(-0.296,0.269))-0.051)-0.006;
            curl = min(curl,abs(length(rt.xy-vec2f(-0.323,0.424))-0.064)-0.008);
            var scroll: f32 = min(abs(length(rt.xy-vec2f(-0.271,0.251))-0.109),abs(length(rt.xy-vec2f(-0.126,0.41))-0.051))-0.008;
            var mount: f32 = max(abs(rt.x+0.381)-0.019,abs(rt.y-0.249)-0.219);
            if (min(min(hook,bar),min(min(scroll,curl),mount)) < 0.0) {
                hit = vec4f(vec3f(0.031,0.014,0.007)*(0.49+sq(sin(209.0*rt.y))),d);
            }
        }
        var glare: f32 = exp(-6.8*length(rt.xy));
        var fade: f32 = smoothstep(d-0.39,d+0.004,hit.a);
        hit = vec4f(hit.rgb+honey()*0.36*glare*fade,hit.a);
    }
    return hit;
}

// Barycentric thread coordinates stay on the cloth as the hem crosses itself.
fn sew(eye: vec3f, rd: vec3f, a: vec3f, b: vec3f, c: vec3f, limit: f32) -> vec4f {
    var ab: vec3f = b-a;
    var ac: vec3f = c-a;
    var p: vec3f = cross(rd,ac);
    var d: f32 = dot(ab,p);
    if (abs(d) < 0.00000001) { return vec4f(0.0,0.0,0.0,limit); }
    var o: vec3f = eye-a;
    var q: vec3f = cross(o,ab);
    var u: f32 = dot(o,p)/d;
    var v: f32 = dot(rd,q)/d;
    var t: f32 = dot(ac,q)/d;
    if (min(u,v) < -0.000001 || u+v > 1.000001 || t < 0.0 || t >= limit) {
        return vec4f(0.0,0.0,0.0,limit);
    }
    return vec4f(u,v,sign(d),t);
}

fn threadNormal(ij: vec2i, sheet: i32) -> vec3f {
    var start: i32 = sheet*25;
    var x: vec3f = textureLoad(loomTex,vec2i(min(48,ij.x+1),ij.y),0).xyz-textureLoad(loomTex,vec2i(max(0,ij.x-1),ij.y),0).xyz;
    var y: vec3f = textureLoad(loomTex,vec2i(ij.x,min(start+24,ij.y+1)),0).xyz-textureLoad(loomTex,vec2i(ij.x,max(start,ij.y-1)),0).xyz;
    return normalize(cross(x,y));
}

fn linen(eye: vec3f, rd: vec3f, behind: vec4f, t: f32) -> vec4f {
    var slope: vec2f = rd.xy/rd.z;
    var tile: vec2i = clamp(vec2i(floor(slope*32.0))+vec2i(40,20),vec2i(0),vec2i(79,63));
    var limit: f32 = behind.a;
    var uv: vec2f = vec2f(0.0);
    var fabricID: i32 = -1;
    var groups: u32 = u32(textureLoad(coverTex,tile,0).y);
    for (var g: i32 = 0; g < 3; g++) {
        if (groups == 0u) { break; }
        var occupied: u32 = groups & 1u;
        groups = groups >> 1u;
        if (occupied == 0u) { continue; }
        var bins: vec4f = textureLoad(binsTex,tile+vec2i(g*80,0),0);
        for (var c: i32 = 0; c < 4; c++) {
            var bits: u32 = u32(bins[c]);
            for (var j: i32 = 0; j < 24; j++) {
                if (bits == 0u) { break; }
                var on: u32 = bits & 1u;
                bits = bits >> 1u;
                if (on == 0u) { continue; }
                var block: i32 = g*96+c*24+j;
                var y: i32 = block/12;
                var x: i32 = block-12*y;
                var sheet: i32 = y/6;
                var ext: vec4f = textureLoad(extentTex,vec2i(x,y),0);
                if (slope.x < ext.x || slope.x > ext.z || slope.y < ext.y || slope.y > ext.w) { continue; }
                for (var row: i32 = 0; row < 4; row++) {
                    var h: i32 = 4*(y-6*sheet)+row;
                    var index: vec2i = vec2i(4*x,h+25*sheet);
                    var a: vec3f = textureLoad(loomTex,index,0).xyz;
                    var b: vec3f = textureLoad(loomTex,index+vec2i(0,1),0).xyz;
                    for (var col: i32 = 0; col < 4; col++) {
                        index += vec2i(1,0);
                        var p: vec3f = textureLoad(loomTex,index,0).xyz;
                        var q: vec3f = textureLoad(loomTex,index+vec2i(0,1),0).xyz;
                        var aHit: vec4f = sew(eye,rd,a,p,b,limit);
                        var bHit: vec4f = sew(eye,rd,q,b,p,aHit.a);
                        if (bHit.a < limit || aHit.a < limit) {
                            var w: vec2f = aHit.xy;
                            if (bHit.a < aHit.a) { w = vec2f(1.0)-bHit.xy; }
                            uv = vec2f(f32(4*x+col),f32(h))+w;
                            limit = min(aHit.a,bHit.a);
                            fabricID = sheet;
                        }
                        a = p;
                        b = q;
                    }
                }
            }
        }
    }
    if (fabricID < 0) { return behind; }
    var ij: vec2i = min(vec2i(47,23),vec2i(uv));
    ij.y += 25*fabricID;
    var f: vec2f = fract(uv);
    var nx: vec3f = mix(threadNormal(ij,fabricID),threadNormal(ij+vec2i(1,0),fabricID),f.x);
    var ny: vec3f = mix(threadNormal(ij+vec2i(0,1),fabricID),threadNormal(ij+vec2i(1,1),fabricID),f.x);
    var n: vec3f = normalize(mix(nx,ny,f.y));
    var st: vec2f = uv/vec2f(48.0,24.0);
    var p: vec3f = eye+rd*limit;
    var spot: f32 = noise2(st*vec2f(224.0,127.0));
    var weave: f32 = noise2(st*vec2f(431.0,21.0))*0.61+0.39*noise2(st*vec2f(16.0,391.0));
    var crinkle: f32 = fbm(st*vec2f(27.0,9.31)+vec2f(0.31*weave));
    var front: f32 = abs(dot(rd,n));
    var sun: f32 = sat(dot(n,normalize(vec3f(0.87,0.21,-0.44)))+0.36);
    var rim: f32 = sq(1.0-front);
    var cloth: vec3f = vec3f(0.491,0.361,0.501)*(0.35+0.49*sun);
    cloth += vec3f(0.921,0.434,0.241)*sq(sun)*(0.46+0.61*uniforms.twilight);
    var trim: f32 = abs(st.y-0.723);
    if (fabricID == 0) {
        cloth = vec3f(0.013,0.023,0.119)*(0.31+0.79*sun);
        if (trim < 0.012 || abs(trim-0.024) < 0.005 || abs(trim-0.037) < 0.0029) {
            cloth += vec3f(0.39,0.263,0.191)*(0.39+0.81*sun);
        }
    }
    var fringe: f32 = 0.973+0.027*noise2(vec2f(st.x*187.0,2.0));
    var seam: f32 = min(abs(0.979-st.y),min(st.x,1.0-st.x));
    var edge: f32 = 1.0-smoothstep(0.0,0.009,seam);
    var thin: f32 = sat(0.239*spot+0.151*weave-0.031)*front;
    cloth *= (0.29+0.63*crinkle+0.42*weave+0.314*spot)*(1.0-0.36*edge);
    cloth += vec3f(0.23,0.081,0.04)*rim*(0.193+0.71*sun);
    cloth += castLight(p)*0.031;
    var gauze: f32 = sq(sin(91.0*st.x+1.34*crinkle));
    cloth += cloth*(0.279*gauze-0.131);
    cloth += vec3f(0.211,0.117,0.081)*sq(1.0-front)*smoothstep(0.51,0.711,crinkle);
    var opacity: f32 = (1.0-thin)*(1.0-smoothstep(fringe,fringe+0.069,st.y));
    return vec4f(mix(behind.rgb,cloth,opacity),limit);
}
fn hang(x: f32) -> f32 {
    return 3.071-0.22*sin(0.81*(x+1.19));
}

fn ropes(eye: vec3f, rd: vec3f, bg: vec4f) -> vec4f {
    var hit: vec4f = bg;
    var d: f32 = (2.811+0.483*(eye.x+1.19)-eye.z)/max(0.031,rd.z-0.483*rd.x);
    var p: vec3f = eye+d*rd;
    var h: f32 = hang(p.x);
    var key: f32 = delta((p.x+0.83)/1.211);
    var mast: vec4f = box(eye,rd,vec3f(2.921,-1.54,4.797),vec3f(0.031,4.767,0.031));
    if (mast.a < hit.a) { hit = vec4f(vec3f(0.083,0.039,0.019),mast.a); }
    if (d > 0.0 && d < hit.a+0.027 && p.x > -1.38 && p.x < 2.931) {
        var strand: f32 = p.y-h;
        if (abs(strand) < 0.009) {
            hit = vec4f(vec3f(0.33,0.131,0.059)*(0.61+0.43*sin(151.0*p.x)+0.19*strand*97.0),d);
        }
        if (key < 0.014 && p.x < 2.876 && abs(strand) < 0.094) {
            hit = vec4f(vec3f(0.239,0.078,0.013)*(0.39+0.81*step(0.002,key)),d-0.022);
        }
    }
    return hit;
}

fn foliage(eye: vec3f, rd: vec3f, bg: vec4f, t: f32) -> vec4f {
    var hit: vec4f = bg;
    var slope: vec2f = rd.xy/rd.z;
    var tile: vec2i = clamp(vec2i(floor(slope*32.0))+vec2i(40,20),vec2i(0),vec2i(79,63));
    var normal: vec3f = vec3f(0.0);
    var kind: f32 = -1.0;
    var shade: f32 = 0.0;
    var ring: f32 = 0.0;
    var seed: f32 = 0.0;
    var vein: f32 = 0.0;
    var groups: u32 = u32(textureLoad(coverTex,tile,0).x);
    for (var g: i32 = 0; g < 14; g++) {
        if (groups == 0u) { break; }
        var occupied: u32 = groups & 1u;
        groups = groups >> 1u;
        if (occupied == 0u) { continue; }
        var bins: vec4f = textureLoad(sprigTex,tile+vec2i(g*80,0),0);
        for (var c: i32 = 0; c < 4; c++) {
            var bits: u32 = u32(bins[c]);
            for (var j: i32 = 0; j < 24; j++) {
                if (bits == 0u) { break; }
                var on: u32 = bits & 1u;
                bits = bits >> 1u;
                if (on == 0u) { continue; }
                var i: i32 = g*96+c*24+j;
                var extent: vec4f = textureLoad(shootTex,vec2i(2,i),0);
                if (slope.x < extent.x || slope.x > extent.z || slope.y < extent.y || slope.y > extent.w) { continue; }
                var a: vec4f = textureLoad(shootTex,vec2i(0,i),0);
                var b: vec4f = textureLoad(shootTex,vec2i(1,i),0);
                var axis: vec3f = normalize(b.xyz-a.xyz);
                var center: vec3f = b.xyz;
                var radius: f32 = a.w;
                if (b.w < 0.5) {
                    var foot: vec3f = line(eye,rd,a.xyz,b.xyz);
                    if (foot.x > radius || foot.z-radius*2.0-length(b.xyz-a.xyz) >= hit.a) { continue; }
                    // Solve the cylindrical body first, then the nearer spherical end if needed.
                    var start: vec3f = eye-a.xyz;
                    var vSide: vec3f = rd-axis*dot(rd,axis);
                    var oSide: vec3f = start-axis*dot(start,axis);
                    var den: f32 = max(0.0000001,dot(vSide,vSide));
                    var mid: f32 = -dot(oSide,vSide)/den;
                    var nearSide: vec3f = oSide+mid*vSide;
                    var d: f32 = mid-sqrt(max(0.0,(radius*radius-dot(nearSide,nearSide))/den));
                    var along: f32 = dot(start+d*rd,axis);
                    var len: f32 = length(b.xyz-a.xyz);
                    foot.y = sat(along/len);
                    if (along < 0.0 || along > len) {
                        var end: vec3f = mix(a.xyz,b.xyz,foot.y)-eye;
                        var span: f32 = dot(end,rd);
                        var offset: vec3f = end-rd*span;
                        var edge: f32 = radius*radius-dot(offset,offset);
                        if (edge < 0.0) { continue; }
                        d = span-sqrt(edge);
                    }
                    if (d >= hit.a) { continue; }
                    var n: vec3f = normalize(eye+rd*d-mix(a.xyz,b.xyz,foot.y));
                    hit = vec4f(vec3f(0.0),d);
                    normal = n;
                    kind = 0.0;
                    continue;
                }
                var stem: vec3f = line(eye,rd,a.xyz,b.xyz);
                if (stem.z < hit.a && stem.x < 0.0041+0.00039*stem.z) {
                    hit = vec4f(vec3f(0.0),stem.z);
                    normal = normalize(eye+rd*stem.z-mix(a.xyz,b.xyz,stem.y)+vec3f(0.000001));
                    kind = 0.0;
                }
                var d: f32 = dot(center-eye,rd);
                var q: vec3f = eye+rd*d-center;
                if (dot(q,q) > radius*radius || d-radius > hit.a) { continue; }
                var left: vec3f = normalize(cross(axis,vec3f(0.0,1.0,0.0)));
                var up: vec3f = cross(axis,left);
                var u: vec3f = vec3f(dot(q,left),dot(q,up),dot(q,axis));
                var v: vec3f = vec3f(dot(rd,left),dot(rd,up),dot(rd,axis));
                var size: vec3f = vec3f(0.603,0.296,1.0)*radius;
                if (b.w > 1.5) { size = vec3f(0.97,1.0,0.379)*radius; }
                var ray: vec3f = v/size;
                var p: vec3f = u/size;
                var h: f32 = -dot(p,ray)/dot(ray,ray);
                var offset: vec3f = p+ray*h;
                var det: f32 = 1.0-dot(offset,offset);
                if (det < 0.0) { continue; }
                // Carve bracts radially from the closest approach, retaining the solid core.
                var face: f32 = hashCell(vec2f(f32(i),46.0));
                var lobe: f32 = 0.0;
                var span: f32 = 1.0;
                if (b.w > 1.5) {
                    var param: f32 = atan2(offset.y,offset.x+0.000001)+face*6.28318531;
                    lobe = sin(3.0*param);
                    span = 0.808+0.191*lobe;
                    det = span*span-dot(offset,offset);
                    if (det < 0.0) { continue; }
                }
                var deltaT: f32 = h-sqrt(det/dot(ray,ray));
                d += deltaT;
                if (d >= hit.a) { continue; }
                var n: vec3f = (p+ray*deltaT)/span;
                var rr: f32 = length(n.xy);
                var bent: vec3f = normalize(n/size);
                normal = left*bent.x+up*bent.y+axis*bent.z;
                if (b.w < 1.5) { normal = normalize(normal+0.39*left*sin(n.z*23.0+abs(n.x)*7.0)); }
                kind = b.w;
                shade = lobe;
                seed = face;
                ring = rr;
                vein = abs(n.x);
                hit = vec4f(vec3f(0.0),d);
            }
        }
    }
    if (kind < 0.0) { return bg; }
    var p: vec3f = eye+hit.a*rd;
    var key: vec3f = normalize(vec3f(-0.81,0.73,0.49));
    var wrap: f32 = sat(0.28+0.83*dot(normal,key));
    var rim: f32 = sq(1.0-sat(-dot(normal,rd)));
    var bounce: vec3f = castLight(p);
    var col: vec3f = vec3f(0.0);
    if (kind == 0.0) {
        var uv: vec2f = vec2f((p.x-0.53*p.y)*124.0+p.z*37.0,16.0*p.y+p.z*12.0);
        uv += vec2f(2.83*noise2(uv*0.097),1.23*noise2(uv*0.24));
        var grain: f32 = fbm(uv+vec2f(2.41*noise2(uv*0.26)));
        var furrow: f32 = pow(sat(1.0-abs(grain-0.48)*2.0),4.0);
        col = mix(vec3f(0.067,0.031,0.023),vec3f(0.48,0.249,0.117),sq(grain));
        col *= (0.27+1.88*wrap+1.46*rim)*(0.161+1.01*furrow+0.34*noise2(uv*2.731));
        col += vec3f(0.39,0.176,0.039)*sq(rim)*wrap;
    } else if (kind < 1.5) {
        col = vec3f(0.069,0.113,0.019)*(0.23+0.99*wrap+0.41*rim)*(0.31+seed);
        col += vec3f(0.17,0.113,0.019)*wrap*(0.31*exp(-57.0*vein)+sq(rim));
    } else {
        var core: f32 = 1.0-smoothstep(0.049,0.141,ring);
        var fleck: f32 = noise2(vec2f(shade*7.1,ring*21.0));
        var bract: vec3f = mix(vec3f(0.32,0.001,0.071),vec3f(0.89,0.011,0.237),seed);
        if (kind > 2.5) { bract = vec3f(1.13,0.059,0.026)*(0.64+0.64*seed); }
        col = bract*(0.29+0.99*wrap+0.38*rim)*(0.46+0.27*shade+0.57*fleck);
        col += vec3f(1.21,0.661,0.18)*core*seed;
    }
    return vec4f(col+col*bounce*0.81,hit.a);
}

fn urn(eye: vec3f, rd: vec3f, bg: vec4f) -> vec4f {
    var hit: vec4f = bg;
    var pot: vec3f = vec3f(-0.934,0.337,3.017);
    var q: vec3f = eye-pot;
    var belly: vec4f = orb(q,rd,vec3f(0.0),vec3f(0.273,0.396,0.271));
    // Truncate the belly under a thrown clay lip with a recessed bed of soil.
    if (q.y+rd.y*belly.a > 0.261) { belly.a = 180.0; }
    var neck: vec4f = vec4f(0.0,0.0,0.0,180.0);
    var den: f32 = max(0.000001,dot(rd.xz,rd.xz));
    var mid: f32 = -dot(rd.xz,q.xz)/den;
    var closest: vec2f = q.xz+rd.xz*mid;
    for (var j: i32 = 0; j < 2; j++) {
        var signSide: f32 = 1.0-2.0*f32(j);
        var radius: f32 = 0.222+0.026*signSide;
        var disc: f32 = radius*radius-dot(closest,closest);
        if (disc <= 0.0) { continue; }
        var d: f32 = mid-signSide*sqrt(disc/den);
        var loc: vec3f = q+rd*d;
        if (d > 0.0 && d < neck.a && loc.y >= 0.246 && loc.y <= 0.329) {
            var n: vec2f = normalize(loc.xz)*signSide;
            var bevel: f32 = 0.69*smoothstep(0.313,0.329,loc.y)-0.46*(1.0-smoothstep(0.246,0.257,loc.y));
            neck = vec4f(normalize(vec3f(n.x,bevel,n.y)),d);
        }
    }
    if (rd.y < -0.00001) {
        var rim: f32 = (0.329-q.y)/rd.y;
        var r: f32 = length(q.xz+rd.xz*rim);
        if (r <= 0.248 && r >= 0.196 && rim > 0.0 && rim < neck.a) { neck = vec4f(0.0,1.0,0.0,rim); }
        var depth: f32 = (0.296-q.y)/rd.y;
        var at: vec2f = q.xz+rd.xz*depth;
        if (length(at) <= 0.196 && depth > 0.0 && depth < hit.a) {
            var soil: vec3f = vec3f(0.061,0.026,0.019)*(0.24+sq(noise2(at*127.0)));
            hit = vec4f(soil,depth);
        }
    }
    var foot: vec4f = orb(q,rd,vec3f(0.0,-0.281,0.0),vec3f(0.22,0.061,0.22));
    if (neck.a < belly.a) { belly = neck; }
    if (foot.a < belly.a) { belly = foot; }
    if (belly.a < hit.a) {
        var p: vec3f = eye+rd*belly.a;
        var uv: vec2f = vec2f(atan2(p.z-pot.z,p.x-pot.x)*0.63661977,p.y);
        if (belly.y > 0.99) { uv = p.xz; }
        var salts: f32 = fbm(uv*vec2f(9.0,47.0));
        var chip: f32 = smoothstep(0.61,0.73,salts);
        var grain: f32 = noise2(p.xy*246.0);
        var ring: f32 = 0.79+0.23*sq(sin(407.0*p.y+3.67*salts));
        var lit: f32 = 0.31+0.89*sat(belly.x*0.81+0.49*belly.y);
        if (dot((p-pot).xz,belly.xz) < 0.0) { lit *= 0.29; }
        var clay: vec3f = mix(vec3f(0.291,0.073,0.032),vec3f(0.491,0.293,0.17),chip);
        var color: vec3f = clay*(vec3f(lit)+castLight(p))*ring*(0.63+0.79*grain);
        color += vec3f(0.053,0.042,0.071)*sat(-belly.z);
        hit = vec4f(color,belly.a);
    }
    return hit;
}

// A second small line between the houses halfway down the flight.
fn backyard(eye: vec3f, rd: vec3f, bg: vec4f, t: f32) -> vec4f {
    var hit: vec4f = bg;
    var d: f32 = (7.23-eye.z)/rd.z;
    var p: vec3f = eye+d*rd;
    var post: vec4f = box(eye,rd,vec3f(0.938,0.56,7.23),vec3f(0.029,1.61,0.039));
    if (post.a < hit.a) { hit = vec4f(vec3f(0.073,0.046,0.021)*(0.71+0.31*post.z),post.a); }
    if (p.x < -1.96 || p.x > 0.959 || p.y < 0.31 || p.y > 2.14 || d > hit.a+0.31) { return hit; }
    var height: f32 = 1.59+0.14*sq(p.x+0.51);
    if (d < hit.a && abs(p.y-height) < 0.014) { hit = vec4f(vec3f(0.053,0.026,0.014),d); }
    var v: f32 = height-p.y;
    var u: f32 = (p.x+1.41-v*(0.19+0.096*uniforms.wind*sin(t*2.0+v*7.1)))/0.49;
    var k: f32 = floor(u);
    if (k < 0.0 || k > 2.0) { return hit; }
    u = fract(u);
    var fold: f32 = 12.7*u+t*2.0+4.76*v+1.41*sin(t+4.1*v+k);
    var h: f32 = 0.73+0.09*k+0.047*sin(fold);
    if (v > 0.0 && v < h && u > 0.046 && u < 0.954 && d < hit.a) {
        var linen: vec3f = vec3f(0.449,0.357,0.471)*(0.71+0.29*sin(fold));
        if (k == 2.0 && abs(abs(v/h-0.69)-0.033) < 0.019) { linen *= vec3f(0.027,0.071,0.231); }
        hit = vec4f(linen+0.23*castLight(p),d);
    }
    return hit;
}

fn draw(uv: vec2f) -> vec4f {
    var t: f32 = 6.28318531*fract(uniforms.time);
    var rd: vec3f = viewRay(uv);
    var eye: vec3f = camera();
    var hit: vec4f = laneHit(eye,rd,t,vec4f(0.0,0.0,0.0,180.0));
    if (hit.a >= 180.0) { hit = coast(eye,rd,t); }
    hit = lampHit(eye,rd,hit);
    hit = terraces(eye,rd,hit);
    hit = backyard(eye,rd,hit,t);
    hit = urn(eye,rd,hit);
    hit = foliage(eye,rd,hit,t);
    hit = linen(eye,rd,hit,t);
    hit = ropes(eye,rd,hit);
    return hit;
}

@fragment
fn main(@location(0) uv: vec2f) -> @location(0) vec4f {
    return draw(vec2f(uv.x,1.0-uv.y));
}
