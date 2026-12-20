// SPDX-FileCopyrightText: 2026 Noise Factor LLC
// SPDX-License-Identifier: MIT

struct Uniforms {
    resolution: vec2f,
    time: f32,
    travel: f32,
    approach: f32,
    altitude: f32,
    azure: f32,
    dunes: f32,
    breach: f32,
    lift: f32,
    gilt: f32,
    sunburst: f32,
    spindrift: f32,
    focus: f32,
}
@group(0) @binding(0) var<uniform> uniforms: Uniforms;
@group(0) @binding(1) var saltTex: texture_2d<f32>;
@group(0) @binding(2) var poseTex: texture_2d<f32>;
@group(0) @binding(3) var boundsTex: texture_2d<f32>;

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

fn lap() -> f32 { return 6.28318530718*fract(uniforms.time); }
fn wrap(z: f32) -> f32 { return z-64.0*floor(z/64.0); }
fn runZ() -> f32 { return 64.0*fract(uniforms.travel); }
fn cycle(n: f32) -> f32 { return n-5.0*floor(n/5.0); }

fn camera() -> vec3f {
    var t: f32 = lap();
    var sway: f32 = 0.67*sin(2.0*t)+0.12*sin(5.0*t);
    return vec3f(sway+1.358*(uniforms.approach-0.5),1.306+1.06*(uniforms.altitude-0.5)+0.085*sin(3.0*t),0.0);
}

fn viewRay(uv: vec2f) -> vec3f {
    var t: f32 = lap();
    var up: f32 = 1.0-smoothstep(0.56,1.61,uniforms.resolution.x/uniforms.resolution.y);
    var p: vec2f = (uv-vec2f(0.5))*uniforms.resolution/min(uniforms.resolution.y,uniforms.resolution.x*1.24);
    p = turn(p,0.041*sin(2.0*t)+0.019*sin(5.0*t));
    var yz: vec2f = turn(vec2f(p.y,0.94-0.321*up+0.033*cos(t)),-0.097-0.046*sin(2.0*t+0.3));
    var xz: vec2f = turn(vec2f(p.x,yz.y),0.079*sin(2.0*t)+0.061*(uniforms.approach-0.5));
    return normalize(vec3f(xz.x,yz.x,xz.y));
}
fn daylight() -> vec3f {
    return normalize(vec3f(0.817+0.134*sin(lap()),0.553+0.023*cos(lap()),1.0));
}
fn gauss(d: f32) -> f32 { return exp(-d*d); }

// Position the five wheel-thrown rims along a closed route. A moving
// coordinate frame keeps the same vessel visible until it passes behind.
fn kettle(i: f32) -> vec4f {
    var t: f32 = lap();
    var x: f32 = 1.11*sin(i*4.51)+0.47*cos(i*6.78);
    var y: f32 = -0.191-0.41*uniforms.lift*(0.5-0.5*sin(t+i));
    var z: f32 = 6.43+12.8*i+1.456*sin(4.01*i);
    var r: f32 = 4.97+0.724*cos(4.53*i)+0.24*sin(t+i);
    if (i == 0.0) { x = -0.262; r = 5.69; y = 0.081; z = 5.46; }
    if (i == 1.0) { z = 15.18; r = 5.642; x = -0.49; }
    if (i == 2.0) { z = 27.73; y -= 0.486; }
    if (i == 3.0) { r += 0.526; }
    return vec4f(x,y,z,r);
}
fn band(i: f32) -> vec4f {
    var t: f32 = lap();
    var w: f32 = 1.412+0.358*cos(8.5*i);
    var halfZ: f32 = 0.453+0.121*sin(9.27*i);
    var yaw: f32 = 0.308*cos(3.07*i+0.35)+0.076*sin(t+2.91*i);
    var lean: f32 = 0.154*cos(4.41*i)+0.085*uniforms.lift*sin(2.0*t+3.33*i);
    if (i == 1.0) { yaw = 0.493; lean = -0.22; }
    if (i == 2.0) { yaw = -0.054; w *= 0.61; }
    if (i == 3.0) { yaw = -0.328; lean = 0.32; }
    return vec4f(w,halfZ,yaw,lean);
}
fn rupture(i: f32) -> f32 {
    if (i == 1.0) { return 0.139+0.184*sin(lap()+0.2); }
    if (i == 2.0) { return -1.21+0.081*cos(lap()*2.0); }
    return 0.671*cos(3.89*i)-0.182*sin(7.2*i)+0.172*sin(lap()*2.0+2.55*i);
}
fn aperture(i: f32) -> f32 {
    if (i == 3.0) { return 0.431+0.204*uniforms.breach; }
    return 0.097+0.246*uniforms.breach+0.063*sin(3.0*lap()+1.123*i);
}
fn toArc(p: vec3f, frame: vec4f) -> vec3f {
    var a: vec2f = turn(p.xz,frame.z);
    return vec3f(a.x,turn(vec2f(p.y,a.y),frame.w));
}
fn fromArc(p: vec3f, frame: vec4f) -> vec3f {
    var a: vec2f = turn(p.yz,-frame.w);
    return vec3f(turn(vec2f(p.x,a.y),-frame.z),a.x).xzy;
}

fn tileNoise(p: vec2f, count: f32) -> f32 {
    var q: vec2f = vec2f(p.x,p.y*count/64.0);
    var i: vec2f = floor(q);
    var u: vec2f = fract(q);
    u = u*u*(vec2f(3.0)-2.0*u);
    var j: f32 = i.y-count*floor(i.y/count);
    var k: f32 = j+1.0-count*floor((j+1.0)/count);
    return mix(mix(hashCell(vec2f(i.x,j)),hashCell(vec2f(i.x+1.0,j)),u.x),
               mix(hashCell(vec2f(i.x,k)),hashCell(vec2f(i.x+1.0,k)),u.x),u.y);
}

fn ergs(p: vec2f) -> f32 {
    var crosswind: f32 = tileNoise(vec2f(0.146*p.x,p.y),6.0);
    var u: f32 = p.y*0.09817477;
    var bank: f32 = smoothstep(2.21,10.91,abs(p.x)+1.93*crosswind);
    var dune: f32 = 0.5+0.5*sin(0.854*p.x+4.0*u+4.11*crosswind);
    var drift: f32 = tileNoise(vec2f(0.436*p.x,p.y),22.0);
    var h: f32 = 0.213*(drift-0.34)+0.322*(crosswind-0.53);
    h += bank*(0.36+1.23*uniforms.dunes)*(0.145+0.947*sq(dune)+0.692*crosswind);
    h += 0.023*sin(3.561*p.x+12.0*u+4.2*drift);
    return h;
}

fn airlight(col: vec3f, z: f32) -> vec3f {
    var mist: f32 = 1.0-exp(-0.000239*max(z-5.0,0.0)*max(z-5.0,0.0));
    mist *= 0.843;
    return mix(col,vec3f(0.673,0.822,1.18),mist);
}
fn firmament(ray: vec3f) -> vec3f {
    var q: vec2f = ray.xy/ray.z;
    var p: vec2f = q+vec2f(0.023*sin(lap()),0.0);
    var t: f32 = lap();
    var wind: vec2f = vec2f(0.143*sin(t),0.037*cos(t));
    var uv: vec2f = p/max(p.y+0.22,0.175);
    var wisps: f32 = fbm(uv*vec2f(2.28,12.71)+wind);
    var swirl: f32 = fbm(uv*vec2f(5.737,24.97)+vec2f(0.61*wisps)+wind);
    var clouds: f32 = smoothstep(0.562,0.989,0.517*wisps+0.654*swirl);
    var blue: f32 = smoothstep(-0.092,0.51,ray.y);
    var top: vec3f = mix(vec3f(0.062,0.178,0.611),vec3f(0.006,0.065,0.347),uniforms.azure);
    var col: vec3f = mix(vec3f(0.307,0.628,1.187),top,sqrt(blue));
    col += vec3f(0.692,0.714,0.698)*clouds;
    if (p.y < 0.155) {
        var m: vec2f = vec2f(p.x*4.026,1.31);
        var h: f32 = 0.058-0.086*gauss((p.x-0.098)*2.31)+0.058*abs(fbm(m)-0.52);
        h += 0.047*(fbm(m*2.14)-0.49)+0.018*(fbm(m*10.89)-0.53);
        var drop: f32 = h-p.y;
        var folds: f32 = fbm(vec2f(61.39*p.x+42.7*drop,53.357*p.y));
        var light: f32 = smoothstep(0.328,0.69,folds+0.163*fbm(vec2f(m.x,p.y*25.7)));
        var spur: f32 = fbm(vec2f(p.x*121.37-126.0*drop,78.16*p.y));
        light = sat(light*(0.31+spur)+0.47*smoothstep(0.31,0.97,spur));
        var snow: vec3f = mix(vec3f(0.097,0.177,0.351),vec3f(1.461,1.392,1.527),light);
        col = mix(col,snow,smoothstep(-0.001,0.001,drop));
        col = mix(col,vec3f(0.673,0.822,1.18),1.0-smoothstep(0.0,0.028,p.y));
    }
    return col;
}

fn star(ray: vec3f) -> vec3f {
    var sun: vec3f = daylight();
    var d: f32 = length(ray-sun);
    var q: vec2f = ray.xy/ray.z-sun.xy/sun.z;
    var a: f32 = atan2(q.y,q.x+0.000001);
    var streak: f32 = pow(sq(cos(7.0*a+0.41)),6.0);
    var flare: f32 = 0.036/(0.042+5.19*d*d)+8.34*gauss(d/0.022);
    flare += 1.33*streak*exp(-d*19.8)+0.36*gauss(d*6.45);
    return vec3f(1.0,0.861,0.684)*flare*uniforms.sunburst;
}

fn flatland(p: vec2f) -> vec4f {
    var u: vec2f = vec2f(clamp(383.5+p.x*17.0,0.0,766.99),(p.y+runZ())*14.0-0.5);
    var f: vec2f = fract(u);
    var j: i32 = i32(floor(u.y));
    j = (j+896)%896;
    var a: vec2i = vec2i(i32(u.x),j);
    var b: vec2i = vec2i(a.x,(j+1)%896);
    var h: vec4f = mix(textureLoad(saltTex,a,0),textureLoad(saltTex,a+vec2i(1,0),0),f.x);
    var k: vec4f = mix(textureLoad(saltTex,b,0),textureLoad(saltTex,b+vec2i(1,0),0),f.x);
    return mix(h,k,f.y);
}

fn floorHit(eye: vec3f, ray: vec3f) -> f32 {
    if (ray.y > 0.39) { return 132.0; }
    var d: f32 = 0.16;
    var last: f32 = d;
    for (var i: i32 = 0; i < 87; i++) {
        var p: vec3f = eye+ray*d;
        if (p.z > 58.0 || abs(p.x) > 22.33 || p.y > 5.21) { break; }
        var h: f32 = flatland(p.xz).x;
        if (p.y < h) {
            for (var j: i32 = 0; j < 6; j++) {
                var m: f32 = 0.5*(d+last);
                var q: vec3f = eye+ray*m;
                if (q.y < flatland(q.xz).x) { d = m; } else { last = m; }
            }
            return 0.5*(d+last);
        }
        last = d;
        d += max(0.031+0.026*d,0.487*(p.y-h));
    }
    return 132.0;
}

fn crystal(p: vec3f, ray: vec3f, d: f32) -> vec3f {
    var g: vec4f = flatland(p.xz);
    var e: f32 = 0.025+d*0.0021;
    var a: vec2f = vec2f(e,0.0);
    var dx: f32 = flatland(p.xz+a).x-flatland(p.xz-a).x;
    var dz: f32 = flatland(p.xz+a.yx).x-flatland(p.xz-a.yx).x;
    var z: f32 = p.z+runZ();
    var s: f32 = 0.09817477*z;
    var grain: f32 = tileNoise(vec2f(96.8*p.x,z),6876.0);
    var dust: f32 = tileNoise(vec2f(267.4*p.x,z),16931.0);
    var wave: f32 = 21.13*p.x+273.0*s+12.3*g.z+1.92*g.w+66.2*sin(0.187*p.x+2.0*s+0.083*g.z);
    var small: f32 = cos(2.0*wave+0.061*sin(74.0*s)+0.6);
    var ripples: f32 = (sin(wave)+0.254*small)*(1.0-smoothstep(2.1,8.72,d));
    var normal: vec3f = normalize(vec3f(-dx,2.0*e,-dz)+e*vec3f(0.256,0.0,0.452)*ripples);
    var key: f32 = sat(0.944*dot(normal,daylight())+0.231);
    var bed: f32 = (0.435+0.381*grain+0.343*dust+0.114*g.w+0.12*ripples);
    var sheen: f32 = pow(sat(0.571*grain+0.641*dust),16.0);
    var flashes: f32 = sq(0.51+0.485*sin(2.0*lap()+grain*13.4+p.x*11.9+s*317.0));
    var pearl: vec3f = vec3f(0.156,0.195,0.385)+vec3f(1.388,1.148,1.003)*key*(1.0-0.961*g.y);
    pearl *= bed;
    pearl += vec3f(2.685,2.157,1.856)*sheen*flashes*(1.0-0.8*g.y);
    var bank: f32 = smoothstep(15.1,22.31,abs(p.x));
    return airlight(mix(pearl,vec3f(0.673,0.822,1.18),bank),p.z);
}

// Petals are nested rosettes. Ink pools in the hollows and wicks into
// the edge of the porcelain. Stamen filaments meet a gilded seed head.
fn peony(base: vec3f, p: vec2f, seed: f32) -> vec3f {
    var r: f32 = length(p);
    if (r > 1.049) { return base; }
    var a: f32 = atan2(p.y,p.x+0.00001);
    var result: vec3f = base;
    for (var j: i32 = 0; j < 5; j++) {
        var i: f32 = f32(j);
        var n: f32 = 13.0-i*2.0;
        var b: f32 = a*n+41.18*seed+2.414*i+1.94*r;
        var petal: f32 = 0.883+0.112*cos(b)+0.034*sin(3.0*b+seed)+0.02*sin(17.0*a);
        var scale: f32 = 1.0-i*0.179;
        var q: f32 = r/scale;
        var margin: f32 = petal-q;
        var line: f32 = gauss((margin-0.016)/0.037);
        var pool: f32 = 0.5+0.5*cos(37.0*b/n+4.61*petal+6.31*r);
        var veins: f32 = 0.5+0.5*sin(116.0*a+10.3*r+4.14*pool);
        var white: f32 = smoothstep(0.281,0.996,q+0.115*pool)*sat(0.736+0.386*sin(3.0*b/n+seed*74.62)+0.177*veins);
        var hue: vec3f = mix(vec3f(0.003,0.013,0.134),vec3f(0.588,0.672,1.065),sq(white));
        hue += vec3f(0.044,0.077,0.202)*veins*pool;
        hue *= 1.0-0.851*line;
        result = mix(result,hue,smoothstep(-0.008,0.025,margin));
    }
    var center: f32 = 0.124+0.043*cos(14.0*a);
    result = mix(result,vec3f(0.011,0.003,0.024),1.0-smoothstep(0.086,0.156,r));
    result += vec3f(2.697,1.282,0.19)*gauss((r-center)/0.023)*pow(sq(cos(7.0*a)),5.0);
    return result;
}

// Comb the wash into a breaking wave around an off-centre eye.
// The outline, foam and hairlines share the same curved field.
fn scrollwork(base: vec3f, p: vec2f, id: f32) -> vec3f {
    var q: vec2f = p-vec2f(0.084+0.132*id,-0.318);
    var r: f32 = length(q);
    if (r > 0.81) { return base; }
    var w: vec2f = turn(q,-5.91*exp(-r*3.04));
    var line: f32 = w.y+0.028*sin(11.41*w.x+id)+0.102*sin(3.49*w.x);
    var inside: f32 = 1.0-smoothstep(-0.02,0.004,line);
    var edge: f32 = gauss(line/0.009);
    var tail: f32 = 1.0-smoothstep(0.31,0.793,r);
    var stripe: f32 = sin(89.91*line+14.21*w.x+sin(83.1*line+6.931*w.x));
    var thin: f32 = sin(141.61*line+18.49*w.x);
    var cobalt: vec3f = vec3f(0.005,0.023,0.166);
    var foam: vec3f = vec3f(0.891,0.917,0.976);
    var wash: vec3f = mix(cobalt,foam,smoothstep(0.157,1.56,stripe+0.284*thin+0.212));
    var ink: vec3f = mix(base,wash,inside*tail);
    ink = mix(ink,cobalt,edge*tail);
    var dotline: f32 = fract(22.9*w.x)-0.5;
    var bead: f32 = length(vec2f(dotline*0.042,line-0.021-0.007*cos(59.8*w.x)));
    var border: f32 = 1.0-smoothstep(0.009,0.016,bead);
    ink = mix(ink,mix(foam,cobalt,smoothstep(0.006,0.011,bead)),border*tail);
    return ink;
}

fn painted(uv: vec2f, seed: f32) -> vec3f {
    var seep: f32 = noise2(uv*71.82);
    var p: vec2f = uv+vec2f(0.009*seep)+vec2f(seed*6.47,0.0);
    var k: f32 = floor(p.x/2.78);
    p = vec2f(p.x-k*2.78-1.39,p.y);
    var id: f32 = hashCell(vec2f(k,floor(seed*72.0)));
    var side: f32 = 1.0;
    if (id > 0.54) { side = -1.0; }
    p = vec2f(p.x,side*p.y);
    var blue: vec3f = vec3f(0.004,0.016,0.136);
    var milk: vec3f = vec3f(1.108,1.006,0.937)*(0.893+0.17*seep);
    var vine: f32 = p.y-0.26*sin(3.11*p.x)-0.039*sin(11.86*p.x);
    var curveA: f32 = abs(vine);
    var twig: f32 = abs(vine-0.138*sin(7.46*p.x+0.459));
    var ink: f32 = 1.0-smoothstep(0.012,0.021,min(curveA,1.96*twig));
    var base: vec3f = mix(milk,blue,ink);
    // Leaves on alternating sides of the stem with a comb of lateral veins.
    for (var j: i32 = 0; j < 2; j++) {
        var s: f32 = 2.0*f32(j)-1.0;
        var rank: f32 = floor(p.x*4.13+0.61*s);
        var x: f32 = (rank+0.5-0.61*s)/4.13;
        var wide: f32 = hashCell(vec2f(rank,s));
        var anchor: vec2f = vec2f(x,0.26*sin(3.11*x));
        var q: vec2f = turn(p-anchor,-s*(0.501+0.74*wide));
        var t: f32 = q.x/(0.149+0.119*wide);
        var keel: f32 = q.y+0.202*q.x*sin(t*3.14);
        var w: f32 = 0.053*sin(3.14*sat(t))*(0.571+wide);
        var vein: f32 = pow(sq(cos(107.0*q.x-87.21*abs(keel))),3.0);
        var leaf: vec3f = blue+vec3f(0.19,0.211,0.281)*(0.24+0.55*vein+0.843*gauss(keel/0.006));
        base = mix(base,leaf,smoothstep(0.0,0.011,w-abs(keel)));
    }
    base = scrollwork(base,p,id);
    if (p.y > 0.174) { base = scrollwork(base,vec2f(0.546-p.x,-p.y-0.087),1.0-id); }
    base = peony(base,(p-vec2f(-0.471,-0.142))/(0.421+0.259*id),id);
    base = peony(base,(p-vec2f(0.713,0.244))/0.227,id+0.17);
    base = peony(base,(p-vec2f(0.987,-0.079))/0.133,id+0.31);
    return base;
}

fn craquelure(uv: vec2f) -> f32 {
    var p: vec2f = uv+vec2f(0.141*noise2(uv*3.7),0.171*noise2(uv*2.51))+vec2f(0.017*noise2(uv*19.9));
    var a: vec2f = floor(p);
    var f: vec2f = fract(p);
    var first: f32 = 5.0;
    var nextD: f32 = 5.0;
    for (var j: i32 = 0; j < 9; j++) {
        var offset: vec2f = vec2f(f32(j%3),f32(j/3))-vec2f(1.0);
        var id: vec2f = a+offset;
        var delta: vec2f = offset+vec2f(0.168)+0.673*vec2f(hashCell(id),hashCell(id+vec2f(8.0,14.0)))-f;
        var d: f32 = dot(delta,delta);
        nextD = min(nextD,max(first,d));
        first = min(first,d);
    }
    return sqrt(nextD)-sqrt(first);
}
fn ceramic(uv: vec2f, n: vec3f, rd: vec3f, seed: f32, lip: f32, depth: f32, rim: bool, broken: bool) -> vec3f {
    var glaze: f32 = fbm(uv*13.4);
    var grain: f32 = noise2(uv*141.9);
    var age: f32 = craquelure(uv*4.27+vec2f(seed));
    var seam: f32 = craquelure(uv*0.942);
    var w: f32 = 0.009+0.021*uniforms.gilt;
    var metal: f32 = 1.0-smoothstep(w*0.52,w+0.003,min(seam,lip*0.63));
    var crack: f32 = 1.0-smoothstep(0.001,0.017,age);
    var col: vec3f = vec3f(0.003,0.009,0.091)*(0.62+1.24*glaze);
    if (!rim) { col = painted(uv,seed); }
    else { col += vec3f(0.004,0.013,0.143)*glaze*sq(grain); }
    var skin: f32 = 0.071;
    if (broken) {
        skin = 0.368;
        col = vec3f(0.856,0.847,0.838)*sq(0.683+0.611*grain);
        metal *= 0.19;
    }
    var sun: vec3f = daylight();
    var normal: vec3f = normalize(n+skin*vec3f(glaze-0.5,grain-0.51,age-0.24));
    var light: f32 = sat(dot(normal,sun));

    var silver: vec3f = vec3f(0.851,0.809,0.853)+vec3f(1.732,1.375,1.068)*light;
    var ray: vec3f = reflect(rd,normal);
    var fresnel: f32 = pow(1.0-sat(-dot(normal,rd)),4.48);
    var sky: f32 = smoothstep(-0.021,0.064,ray.y);
    var glint: f32 = pow(sat(dot(ray,sun)),96.0);
    var shade: vec3f = col*silver*(0.747+0.38*glaze+0.169*grain-0.314*crack);
    shade += vec3f(0.082,0.178,0.45)*(0.058+fresnel)*(0.167+sky);
    shade += vec3f(1.271,1.162,0.975)*(0.126*sq(fresnel)+4.6*glint);
    var gold: vec3f = vec3f(1.08,0.429,0.018)*(0.119+0.516*grain+0.732*glaze+light);
    gold += vec3f(3.17,1.784,0.613)*sq(grain)*sat(0.53+0.37*cos(64.4*seam+7.17*glaze));
    gold *= 0.113+1.053*uniforms.gilt;
    var shine: f32 = pow(sat(1.03*grain),7.0)*sq(sin(97.0*seam+glaze));
    gold += vec3f(5.6,3.7,1.46)*shine;
    var streak: f32 = gauss((ray.y+0.273*ray.x+0.168)/0.051);
    var scratch: f32 = gauss((glaze-0.561)/0.062)*gauss((grain-0.692)/0.117);
    shade += vec3f(0.268,0.409,0.798)*streak*(0.218+0.72*glaze);
    shade += vec3f(1.09,0.983,0.761)*scratch*(0.137+fresnel*0.81);
    return mix(shade,gold,metal);
}

fn fractureEdge(q: vec3f, seed: f32) -> f32 {
    var p: vec2f = vec2f(length(q.xy),q.z);
    return 0.236*(noise2(p*2.921+vec2f(seed))-0.5)+0.076*(noise2(p*16.41)-0.5)+0.017*(noise2(p*56.7)-0.5);
}

// Intersect the slab and outer cylinder, cut away the inner cylinder,
// then test each broken end. This works on the underside, even at grazing
// angles, and keeps the blue glaze in perspective at close range.
fn archHit(eye: vec3f, rd: vec3f, limit: f32) -> vec3f {
    var hit: vec3f = vec3f(limit,-1.0,0.0);
    for (var j: i32 = 0; j < 5; j++) {
        var i: f32 = f32(j);
        var vessel: vec4f = kettle(i);
        var z: f32 = wrap(vessel.z-runZ()+4.0)-4.0;
        if (z < -3.7 || z-3.7 > hit.x*rd.z) { continue; }
        var frame: vec4f = band(i);
        var o: vec3f = toArc(eye-vec3f(vessel.xy,z),frame);
        var d: vec3f = toArc(rd,frame);
        var axial: f32 = 1.0/(d.z+0.0000001);
        var t0: f32 = -o.z*axial-frame.y*abs(axial);
        var t1: f32 = -o.z*axial+frame.y*abs(axial);
        if (t0 > hit.x || t1 < 0.0) { continue; }
        var inv: f32 = 1.0/max(0.0000001,dot(d.xy,d.xy));
        var mid: f32 = -dot(o.xy,d.xy)*inv;
        var delta: vec2f = o.xy+d.xy*mid;
        var rr: f32 = dot(delta,delta);
        var out2: f32 = sq(vessel.w)-rr;
        if (out2 < 0.0) { continue; }
        var inner: f32 = vessel.w-frame.x;
        var dx: f32 = sqrt(out2*inv);
        var lo: f32 = max(t0,mid-dx);
        var hi: f32 = min(t1,mid+dx);
        if (lo > hi || hi <= 0.0 || lo >= hit.x) { continue; }
        var hole: f32 = sqrt(max(sq(inner)-rr,0.0)*inv);
        for (var k: i32 = 0; k < 2; k++) {
            var s: f32 = f32(k)*2.0-1.0;
            var angle: f32 = rupture(i)+s*aperture(i);
            var endFace: vec3f = vec3f(s*cos(angle),-s*sin(angle),0.24*s);
            var bias: f32 = 0.153*sin(i*4.39+s*2.573);
            var rate: f32 = dot(endFace,d);
            var cut: f32 = (bias-0.173-dot(endFace,o))/(rate+0.0000001);
            var entry: f32 = lo;
            var last: f32 = hi;
            if (rate > 0.0) { entry = max(entry,cut); }
            else { last = min(last,cut); }
            if (entry > mid-hole && entry < mid+hole) { entry = mid+hole; }
            if (entry >= last || entry <= 0.01 || entry >= hit.x) { continue; }
            // Displace the clipped plane through the depth of the rim.
            // Skip the bore if a chip opens onto the inner glaze.
            var q: vec3f = o+d*entry;
            if (dot(endFace,q)-bias < 0.173) {
                var found: bool = false;
                for (var m: i32 = 0; m < 26; m++) {
                    var gap: f32 = bias+fractureEdge(q,i)-dot(endFace,q);
                    if (gap < 0.002) { found = true; break; }
                    entry += max(0.003,gap*0.48);
                    if (entry > mid-hole && entry < mid+hole) { entry = mid+hole; }
                    if (entry >= last || entry >= hit.x) { break; }
                    q = o+d*entry;
                }
                if (!found) { continue; }
            }
            if (q.y < -1.3) { continue; }
            hit = vec3f(entry,i,s);
        }
    }
    return hit;
}

fn archColor(p: vec3f, ray: vec3f, hit: vec3f) -> vec3f {
    var i: f32 = hit.y;
    var vessel: vec4f = kettle(i);
    var z: f32 = wrap(vessel.z-runZ()+4.0)-4.0;
    var frame: vec4f = band(i);
    var q: vec3f = toArc(p-vec3f(vessel.xy,z),frame);
    var r: f32 = length(q.xy);
    var a: f32 = atan2(q.x,q.y);
    var s: f32 = hit.z;
    var angle: f32 = rupture(i)+s*aperture(i);
    var endFace: vec3f = vec3f(s*cos(angle),-s*sin(angle),0.24*s);
    var cut: f32 = dot(q,endFace)-0.153*sin(i*4.39+s*2.573);
    var wall: f32 = min(vessel.w-r,r-vessel.w+frame.x);
    var zEnd: f32 = frame.y-abs(q.z);
    var edge: f32 = min(wall,zEnd);
    var side: bool = wall < zEnd;
    var torn: bool = edge > 0.0002 && cut < 0.176;
    var face: vec3f = vec3f(0.0,0.0,sign(q.z));
    var radial: vec3f = vec3f(q.xy/r,0.0)*sign(r-vessel.w+0.5*frame.x);
    var blend: f32 = smoothstep(-0.038,0.038,zEnd-wall);
    var n: vec3f = normalize(mix(face,radial,blend));
    var lip: f32 = wall;
    var uv: vec2f = vec2f(a*(vessel.w-frame.x*0.5),r-vessel.w+0.5*frame.x);
    if (side) {
        lip = zEnd;
        uv = vec2f(uv.x,q.z);
    }
    if (torn) {
        var unit: f32 = 0.006;
        var e: vec3f = vec3f(unit,0.0,0.0);
        var grad: vec3f = vec3f(fractureEdge(q+e,i),fractureEdge(q+e.yxz,i),fractureEdge(q+e.yzx,i))-vec3f(fractureEdge(q,i));
        n = normalize(grad-unit*endFace);
        uv = vec2f(r,q.z);
        lip = 0.12;
    }
    var normal: vec3f = fromArc(n,frame);
    var col: vec3f = ceramic(uv,normal,ray,i*0.231+0.174,lip,hit.x,side,torn);
    var foot: f32 = smoothstep(0.0,0.588,p.y-flatland(p.xz).x);
    col *= 0.59+0.41*foot;
    return airlight(col,p.z);
}

fn trace(eye: vec3f, ray: vec3f, limit: f32) -> vec3f {
    var best: vec3f = vec3f(limit,-1.0,0.0);
    var inv: vec3f = vec3f(1.0)/(ray+vec3f(1e-8));
    for (var g: i32 = 0; g < 31; g++) {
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
            var invLocal: vec3f = vec3f(1.0)/(d+vec3f(1e-8));
            var m: vec3f = -o*invLocal;
            var r: vec3f = abs(invLocal)*extent;
            var a: vec3f = m-r;
            var b: vec3f = m+r;
            var nearT: f32 = max(a.x,max(a.y,a.z));
            var farT: f32 = min(b.x,min(b.y,b.z));
            // Clip the two bevel families and the sloping termination.
            var face: vec3f = vec3f(0.74*o.x+o.z,0.74*o.x-o.z,o.y+o.x*0.64+o.z*0.46);
            var rate: vec3f = vec3f(0.74*d.x+d.z,0.74*d.x-d.z,d.y+d.x*0.64+d.z*0.46);
            var halfSize: vec3f = vec3f(vec2f(0.55*extent.x+0.74*extent.z),extent.y-0.31*extent.x);
            var t0: vec3f = (-halfSize-face)/(rate+vec3f(1e-8));
            var t1: vec3f = (halfSize-face)/(rate+vec3f(1e-8));
            var ins: vec3f = min(t0,t1);
            var outs: vec3f = max(t0,t1);
            nearT = max(nearT,max(ins.x,max(ins.y,ins.z)));
            farT = min(farT,min(outs.x,min(outs.y,outs.z)));
            if (nearT > 0.0 && nearT < min(farT,best.x)) {
                best = vec3f(nearT,f32(i),farT-nearT);
            }
        }
    }
    return best;
}

fn chipColor(p: vec3f, ray: vec3f, hit: vec3f) -> vec3f {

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

    var cut: f32 = 0.55*size.x+0.74*size.z-abs(q.x)*0.74-abs(q.z);
    if (cut < min(edge.x,min(edge.y,edge.z))) {
        normal = normalize(0.74*sign(q.x)*u.xyz+sign(q.z)*w.xyz);
    }
    var tip: f32 = q.y+q.x*0.64+q.z*0.46;
    if (size.y-0.31*size.x-abs(tip) < min(cut,min(edge.x,min(edge.y,edge.z)))) {
        normal = sign(tip)*normalize(v.xyz+0.64*u.xyz+0.46*w.xyz);
    }

    var rim: bool = abs(dot(normal,w.xyz)) < 0.817;
    var lip: f32 = min(edge.x,edge.y);
    if (rim) { lip = edge.z; }
    var paintedUV: vec2f = q.xy+vec2f(key*11.37,0.0);
    if (i == 192) { paintedUV = q.xy*0.696+vec2f(-0.53,-0.323); }
    if (rim) { paintedUV = vec2f(q.x+q.y,q.z); }
    var c: vec3f = ceramic(paintedUV,normal,ray,key,lip,hit.x,rim,false);
    if (i >= 180) {
        var gap: f32 = p.y-flatland(p.xz).x;
        c *= 0.387+0.613*smoothstep(0.0,0.278,gap);
    }
    return airlight(c,p.z);
}

fn draw(uv: vec2f) -> vec4f {
    var eye: vec3f = camera();
    var ray: vec3f = viewRay(uv);
    var ground: f32 = floorHit(eye,ray);
    var arch: vec3f = archHit(eye,ray,ground);
    var shard: vec3f = trace(eye,ray,arch.x);
    var p: vec3f = eye+ray*shard.x;
    var col: vec3f = vec3f(0.0);
    if (shard.y >= 0.0) {
        col = chipColor(p,ray,shard);
    } else if (arch.y >= 0.0) {
        col = archColor(p,ray,arch);
    } else if (ground < 130.0) {
        col = crystal(p,ray,ground);
        if (ground < 37.0) {
            // Trace dry ceramic shards from the salt toward the sun.
            var towardSun: vec3f = trace(p,daylight(),7.8);
            if (towardSun.y >= 0.0) {
                var mask: f32 = (1.0-smoothstep(6.1,7.8,towardSun.x))*(1.0-smoothstep(18.0,37.0,ground));
                mask *= smoothstep(0.0,0.141,towardSun.z);
                col *= mix(vec3f(1.0),vec3f(0.203,0.265,0.517),mask);
            }
        }
    } else {
        col = firmament(ray)+star(ray);
    }
    // A distant vessel dissolves into the same piece of sky as the
    // salt below it. The whole body vanishes before the pose wraps.
    if (shard.x < 131.0) {
        var haze: f32 = max(smoothstep(37.0,53.0,p.z),smoothstep(16.42,22.26,abs(p.x)));
        if (haze > 0.0) {
            col = mix(col,firmament(ray)+star(ray),haze);
        }
    }
    return vec4f(col,shard.x);
}

@fragment
fn main(@location(0) uv: vec2f) -> @location(0) vec4f {
    return draw(vec2f(uv.x,1.0-uv.y));
}
