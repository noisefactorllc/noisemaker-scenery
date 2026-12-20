// SPDX-FileCopyrightText: 2026 Noise Factor LLC
// SPDX-License-Identifier: MIT

struct Uniforms {
    resolution: vec2f,
    time: f32,
    travel: f32,
    approach: f32,
    altitude: f32,
    ochre: f32,
    torch: f32,
    karst: f32,
    skylight: f32,
    embers: f32,
    pools: f32,
}
@group(0) @binding(0) var<uniform> uniforms: Uniforms;
@group(0) @binding(1) var paintTex: texture_2d<f32>;
@group(0) @binding(2) var rockTex: texture_2d<f32>;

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

fn cycle() -> f32 { return 6.28318530718*fract(uniforms.time); }
fn bell(x: f32) -> f32 { return exp(-x*x); }
fn cellAt(x: f32, d: f32) -> f32 { return (fract(x/d+0.5)-0.5)*d; }
fn camera() -> vec3f {
    var t: f32 = cycle();
    return vec3f(-0.197+0.891*(uniforms.approach-0.5)+0.181*sin(t*2.0),1.017+0.57*uniforms.altitude+0.031*cos(t*5.0),12.0*fract(uniforms.travel));
}
fn viewRay(uv: vec2f) -> vec3f {
    var portrait: f32 = 1.0-smoothstep(0.63,1.317,uniforms.resolution.x/uniforms.resolution.y);
    var p: vec2f = (uv-vec2f(0.5))*uniforms.resolution/min(uniforms.resolution.y,uniforms.resolution.x*1.23);
    p = turn(p,0.019*cos(cycle()));
    var yz: vec2f = turn(vec2f(p.y,0.967-0.31*portrait),-0.081-0.063*sin(cycle()*2.0));
    var xz: vec2f = turn(vec2f(p.x,yz.y),-0.683-0.059*cos(cycle())-0.157*portrait);
    return normalize(vec3f(xz.x,yz.x,xz.y));
}

fn tile(p: vec2f, size: f32) -> f32 {
    var l: vec2f = floor(p);
    var f: vec2f = fract(p);
    f *= f*(vec2f(3.0)-2.0*f);
    var a: vec2f = l-floor(l/size)*size;
    var b: vec2f = a+vec2f(1.0);
    b -= floor(b/size)*size;
    return mix(mix(hashCell(a),hashCell(vec2f(b.x,a.y)),f.x),
               mix(hashCell(vec2f(a.x,b.y)),hashCell(b),f.x),f.y);
}
fn mineral(p: vec2f, size: f32) -> f32 {
    var v: vec2f = vec2f(p*size/12.0);
    return 0.53*tile(v,size)+0.27*tile(v*2.0,size*2.0)+0.139*tile(v*4.0,size*4.0)+0.061*tile(v*8.0,size*8.0);
}

fn stoneAt(p: vec2f) -> vec4f {
    var q: vec2f = vec2f(clamp(p.x*84.0-0.5,0.0,586.99),fract(p.y/12.0)*768.0-0.5);
    var w: vec2f = fract(q);
    var i: i32 = i32(floor(q.x));
    var j: i32 = i+1;
    var a: i32 = i32(floor(q.y));
    if (a<0) { a = 767; }
    var b: i32 = a+1;
    if (b>767) { b = 0; }
    var lo: vec4f = mix(textureLoad(rockTex,vec2i(i,a),0),textureLoad(rockTex,vec2i(j,a),0),w.x);
    var hi: vec4f = mix(textureLoad(rockTex,vec2i(i,b),0),textureLoad(rockTex,vec2i(j,b),0),w.x);
    return mix(lo,hi,w.y);
}
fn clearance(p: vec3f) -> vec2f {
    var wall: f32 = 1.891-p.x;
    var floorD: f32 = p.y-0.921;
    var ceilD: f32 = 2.119-p.y;
    if (wall<0.97) { wall = stoneAt(p.yz).x-p.x; }
    if (min(floorD,ceilD)<0.291) {
        var v: vec4f = stoneAt(vec2f(p.x+2.7,p.z));
        floorD = p.y-v.y;
        ceilD = v.z-p.y;
    }
    var tunnel: f32 = min(floorD,ceilD);
    var side: f32 = 2.771+p.x-0.57*sin(1.57079633*p.z+0.71*p.y);
    if (wall<min(tunnel,side)) { return vec2f(wall,1.0); }
    if (side<tunnel) { return vec2f(side,3.0); }
    return vec2f(tunnel,2.0);
}
fn trace(eye: vec3f, ray: vec3f) -> vec2f {
    var t: f32 = 0.069;
    var low: f32 = t;
    var waterD: f32 = 39.91;
    if (ray.y < -0.001) { waterD = (0.163-eye.y)/ray.y; }
    for (var j: i32 = 0; j<91; j++) {
        var p: vec3f = eye+ray*t;
        var info: vec2f = clearance(p);
        if (info.x<0.0 || t>=waterD) {
            var high: f32 = min(t,waterD);
            var id: f32 = 0.0;
            if (t<waterD) { id = info.y; }
            for (var k: i32 = 0; k<6; k++) {
                var m: f32 = 0.5*(low+high);
                var test: vec2f = clearance(eye+ray*m);
                if (test.x<0.0) { high=m; id=test.y; } else { low=m; }
            }
            return vec2f(high,id);
        }
        if (t > 23.0) { break; }
        low = t;
        t += clamp(info.x*0.473,0.017+0.00187*t,0.831);
    }
    return vec2f(51.0,4.0);
}
fn readPaint(uv: vec2f) -> vec4f {
    var p: vec2f = clamp(uv*vec2f(896.0,448.0)-vec2f(0.5),vec2f(0.0),vec2f(894.99,446.99));
    var i: vec2i = vec2i(floor(p));
    var f: vec2f = fract(p);
    return mix(mix(textureLoad(paintTex,i,0),textureLoad(paintTex,i+vec2i(1,0),0),f.x),
               mix(textureLoad(paintTex,i+vec2i(0,1),0),textureLoad(paintTex,i+vec2i(1),0),f.x),f.y);
}
fn mural(pos: vec2f) -> vec4f {
    var z: f32 = 12.0*fract((pos.x-0.47)/12.0);
    var bay: f32 = floor(z/4.0);
    var phase: f32 = 4.0*fract(z/4.0);
    var altitudeY: f32 = 1.891+0.151*sin(2.517*bay);
    var u: f32 = 1.0-(phase-0.093)/3.814;
    var v: f32 = 0.5-(pos.y-altitudeY)/1.647;
    if (bay>0.5) {
        var h: f32 = max(0.0,0.39-v);
        v += (u-0.51)*(0.29-0.19*bay);
        v += 0.087*bay*smoothstep(0.83,1.0,u)*h;
        u += (bay-0.89)*smoothstep(0.61,1.0,v)*(0.51-u)*0.211*smoothstep(0.0,0.231,min(u,1.0-u));
        v -= 0.039*bay*bell((u-0.69)*17.0);
        v -= 0.031*bay*bell((u-0.891)*11.0);
        u += 0.051*bay*smoothstep(0.51,0.93,v)*bell((u-0.69)*13.0);
    }
    var uv: vec2f = vec2f(u,v);
    if (min(u,v)<0.0 || max(u,v)>=1.0) { return vec4f(0.0); }
    var ink: vec4f = readPaint(uv);
    var fade: vec2f = smoothstep(vec2f(0.0),vec2f(0.061),min(uv,vec2f(1.0)-uv));
    return ink*fade.x*fade.y;
}

fn handStroke(p: vec2f, root: vec2f, tip: vec2f) -> f32 {
    var q: vec2f = p-root;
    var axis: vec2f = tip-root;
    var t: f32 = sat(dot(q,axis)/dot(axis,axis));
    return length(q-axis*t)-mix(0.041,0.027,t);
}
fn stencil(p: vec2f) -> f32 {
    var q: vec2f = turn(p,0.19);
    var d: f32 = (length(q*vec2f(0.91,0.73))-0.131)*1.13;
    d = min(d,handStroke(q,vec2f(-0.079,0.009),vec2f(-0.233,0.113)));
    d = min(d,handStroke(q,vec2f(-0.091,0.091),vec2f(-0.147,0.359)));
    d = min(d,handStroke(q,vec2f(-0.031,0.117),vec2f(-0.031,0.401)));
    d = min(d,handStroke(q,vec2f(0.039,0.119),vec2f(0.079,0.367)));
    d = min(d,handStroke(q,vec2f(0.092,0.081),vec2f(0.171,0.291)));
    var mist: f32 = bell(length(q-vec2f(0.0,0.071))*3.1);
    return smoothstep(-0.011,0.017,d)*smoothstep(0.117,0.611,mist);
}
fn pigment(base: vec3f, p: vec3f, grain: f32, wet: f32) -> vec3f {
    var ink: vec4f = mural(p.zy);
    var upper: vec2f = vec2f(4.0*fract((p.z-2.91)/4.0)/2.57,(3.591-p.y)/1.169);
    if (min(upper.x,upper.y)>=0.0 && max(upper.x,upper.y)<1.0) {
        var older: vec4f = readPaint(upper);
        var age: f32 = 0.611*smoothstep(0.19,0.77,grain)*smoothstep(2.43,2.69,p.y);
        ink += older*age*(1.0-sat(ink.b));
    }
    var salt: f32 = mineral(p.yz+vec2f(p.x*0.11,0.0),279.0);
    var erosion: f32 = smoothstep(0.237,0.591,0.41*salt+0.39*grain+0.317*wet);
    var mask: f32 = 0.311+0.689*erosion;
    var c: vec3f = mix(base,vec3f(0.191,0.047,0.023),sat(ink.r*1.391*mask));
    c = mix(c,vec3f(0.009,0.011,0.017),sat(1.41*ink.g*mask));
    var printZ: f32 = cellAt(p.z-1.411,4.0);
    var q: vec2f = vec2f(-printZ,p.y-1.017)*1.13;
    var hand: f32 = stencil(q+vec2f(grain-0.5,salt-0.5)*0.031);
    var spot: vec2f = vec2f(cellAt(p.z-0.671,4.0),p.y-2.69);
    var id: f32 = hashCell(floor(spot*11.0));
    var d: vec2f = (fract(spot*11.0)-vec2f(0.5))*0.091;
    var dots: f32 = (1.0-smoothstep(0.017,0.039,length(d)))*bell(3.0*length(spot))*step(0.37,id);
    c = mix(c,vec3f(0.147,0.029,0.011),sat((hand+dots)*mask*uniforms.ochre));
    return c*(0.49+grain);
}
fn shade(eye: vec3f, ray: vec3f, hit: vec2f) -> vec3f {
    var p: vec3f = eye+ray*hit.x;
    var blue: vec3f = vec3f(0.113,0.279,0.611)*uniforms.skylight;
    if (hit.y>3.5) { return blue*0.71; }
    if (hit.y<0.5) { return vec3f(0.051,0.037,0.031); }
    var e1: f32 = 0.011+0.0011*hit.x;
    var e: vec3f = vec3f(e1,0.0,0.0);
    var n: vec3f = normalize(vec3f(
        clearance(p+e).x-clearance(p-e).x,
        clearance(p+e.yxz).x-clearance(p-e.yxz).x,
        clearance(p+e.yzx).x-clearance(p-e.yzx).x)+vec3f(0.000001));
    var q: vec2f = p.yz+p.x*vec2f(0.911,0.517);
    var streak: f32 = mineral(q+vec2f(p.y*0.137,0.0),19.0);
    var pit: f32 = tile(q*67.0,804.0);
    var grit: f32 = tile(q*191.0,2292.0);
    var flake: f32 = mineral(q+0.17*vec2f(streak,p.y),79.0);
    var ridges: f32 = abs(streak-0.531);
    var fissure: f32 = 1.0-smoothstep(0.001,0.013,ridges);
    var vein: f32 = 0.57+0.631*flake+0.231*grit;
    var wet: f32 = 0.31*pit+0.39*grit+0.31*flake;
    var stone: vec3f = mix(vec3f(0.177,0.081,0.041),vec3f(0.771,0.57,0.419),smoothstep(0.11,0.719,streak*0.611+0.591*flake));
    var c: vec3f = stone;
    if (hit.y<1.5) { c = pigment(c,p,grit,wet); }
    else { c *= 0.297; }
    c *= vein*(1.0-0.511*fissure);
    var t: f32 = cycle();
    var l: vec3f = camera()+vec3f(1.31+0.17*cos(7.0*t),0.191+0.157*sin(3.0*t),1.591+0.33*cos(4.0*t))-p;
    var dir: vec3f = normalize(l);
    var shadow: f32 = 1.0;
    var ambient: f32 = sat(clearance(p+0.157*n).x/0.141);
    for (var k: i32 = 0; k<6; k++) {
        var dist: f32 = 0.041+0.033*sq(f32(k));
        var space: f32 = clearance(p+dir*dist).x;
        shadow = min(shadow,smoothstep(-0.041,0.13,space/dist));
    }
    var glow: f32 = 0.911+0.071*sin(t*11.0)+0.057*sin(21.0*t+1.41)+0.021*cos(43.0*t);
    var ndl: f32 = sat(dot(n,dir)+0.31*(grit-0.47));
    var lit: f32 = ndl*shadow+0.161*ambient;
    var fire: vec3f = vec3f(17.17,8.11,2.741)*uniforms.torch*glow/(0.57+dot(l,l));
    var r: vec3f = reflect(ray,n);
    var sheen: f32 = pow(sat(dot(r,dir)),31.17);
    var fresnel: f32 = pow(1.0-sat(dot(-ray,n)),3.0);
    var rim: f32 = pow(sat(dot(r,normalize(vec3f(-0.47,0.37,0.831)))),11.91);
    var gloss: vec3f = fire*shadow*sheen*0.047+blue*rim*0.371;
    var edge: f32 = smoothstep(5.0,15.0,hit.x);
    var flank: f32 = smoothstep(2.51,4.17,hit.x)*smoothstep(0.33,0.73,n.y);
    var bounce: vec3f = vec3f(0.093,0.191,0.331)*flank*uniforms.skylight;
    var second: f32 = bell((hit.x-6.11)*0.61);
    fire += vec3f(0.819,0.417,0.171)*second*uniforms.torch;
    var color: vec3f = c*(bounce+fire*lit+ambient*(vec3f(0.037,0.031,0.051)+blue*edge));
    var base: f32 = smoothstep(0.13,1.47,p.y);
    var rimStone: f32 = bell((p.y-0.337)*1.93);
    var charcoal: f32 = 0.281+0.691*base;
    var formation: f32 = smoothstep(2.31,3.27,p.y);
    var fluting: f32 = sq(0.51+0.391*cos(137.11*(p.x+0.31*p.y)+17.0*flake));
    charcoal *= 1.0+0.47*formation*fluting;
    charcoal *= 1.0-0.49*smoothstep(2.31,3.711,p.y);
    var spark: f32 = pow(sat(dot(r,normalize(vec3f(-0.071,0.63,0.771)))),39.31);
    var caustic: f32 = pow(wet,4.0)*(0.51+2.71*flake);
    gloss += (blue*1.19*rim+vec3f(1.33,0.791,0.297)*spark)*caustic;
    var edgeLight: vec3f = vec3f(0.191,0.417,0.771)*uniforms.skylight*rimStone*wet*sq(fresnel);
    return color*charcoal+gloss*(0.19+sq(wet))*(1.0+1.17*rimStone)+edgeLight+blue*0.031*fresnel+0.063*c*(0.911+ambient);
}

// A glacial skylight between receding flowstone curtains.
fn chamber(ray: vec3f, t: f32) -> vec3f {
    var a: vec2f = ray.xy/max(0.21,ray.z);
    var p: vec2f = a-vec2f(0.091+0.033*sin(t),0.337);
    var broken: f32 = fbm(p*37.31);
    var cone: f32 = abs(p.x-0.29*p.y);
    var h: f32 = bell((p.y+0.041)*6.37);
    var shaft: f32 = bell(cone*11.37)*bell((p.y+0.13)*3.79)*(1.0-smoothstep(-0.07,0.011,p.y));
    var hole: f32 = 1.0-smoothstep(0.049,0.071,length(p*vec2f(1.17,1.43))-0.073*(broken-0.51));
    var flux: f32 = noise2(vec2f(131.71*(p.x-0.19*p.y),11.71));
    var ice: vec3f = vec3f(0.117,0.279,0.471);
    var background: vec3f = vec3f(0.007,0.017,0.037)+ice*(0.097*broken+h*0.17);
    background += vec3f(0.37,0.619,0.91)*(hole*(1.41+3.17*broken)+shaft*(0.091+0.217*flux));
    for (var i: i32 = 0; i < 3; i++) {
        var band: f32 = f32(i);
        var x: f32 = a.x+0.013*band*cos(t+band);
        var c: f32 = x*(63.0+11.0*band);
        var s: f32 = hashCell(vec2f(floor(c),71.0+band));
        var n: f32 = fbm(vec2f(x*11.0,7.0+band));
        var spike: f32 = pow(sat(1.0-2.0*abs(fract(c)-0.5)),2.31);
        var rim: f32 = -0.079+n*0.171-0.039*band+spike*0.071*s;
        var roof: f32 = 0.163+0.191*band+0.13*n+0.169*bell((x-0.091)*9.1)-spike*0.191*s;
        var depth: f32 = min(a.y-rim,roof-a.y);
        var terraces: f32 = noise2(a*vec2f(113.71,61.0)+vec2f(0.0,band*7.3));
        var scatter: f32 = exp(-13.0*abs(depth))*sq(terraces);
        var column: f32 = 0.13+0.87*sq(sin(c*3.14159));
        var cRock: vec3f = vec3f(0.017,0.031,0.051)*(0.33+broken)*sq(2.0-band);
        cRock += ice*(0.37*scatter+0.711*shaft)*column*(1.0+0.611*terraces);
        cRock += ice*(0.131+0.71*shaft)*bell(depth*137.71)*s;
        background = mix(background,cRock,1.0-smoothstep(-0.002,0.001,depth));
    }
    var mist: f32 = bell((a.y-0.017)*23.0)*fbm(a*vec2f(21.7,37.9)+vec2f(sin(t),cos(t)));
    return (background+ice*0.717*mist)*uniforms.skylight;
}
fn veil(eye: vec3f, ray: vec3f, hit: vec2f, color: vec3f) -> vec3f {
    var t: f32 = cycle();
    var c: vec3f = color;
    if (hit.x>5.61) {
        var aperture: vec3f = chamber(ray,t);
        c = mix(c,aperture,smoothstep(5.61,13.7,hit.x));
        var q: vec2f = ray.xy/max(0.271,ray.z);
        var d: f32 = q.x-0.29*q.y-0.033*sin(t);
        var veilEnd: f32 = 1.0-smoothstep(0.19,0.311,q.y);
        var light: f32 = bell((d-0.011)*9.1)*smoothstep(-0.13,0.19,q.y);
        var streak: f32 = (0.311+0.717*noise2(vec2f(103.71*d,0.17*cos(t))))*veilEnd;
        light *= veilEnd*(0.491+0.73*fbm(q*9.1+vec2f(sin(t),cos(t))));
        c += vec3f(0.131,0.279,0.471)*uniforms.skylight*light*(streak+0.17)*smoothstep(6.0,10.0,hit.x);
    }
    return c;
}
fn pool(eye: vec3f, ray: vec3f, depth: f32) -> vec3f {
    var p: vec3f = eye+ray*depth;
    var t: f32 = cycle();
    var q: vec2f = p.xz*vec2f(1.0,3.0);
    var surge: f32 = tile(q*4.0+vec2f(sin(t),cos(t)),144.0);
    var choppy: f32 = tile(q*7.0+vec2f(cos(t*2.0),sin(t*2.0)),252.0);
    var n: vec3f = normalize(vec3f(0.039*(surge-0.5),1.0,0.057*(choppy-0.5)));
    var bounce: vec3f = reflect(ray,n);
    var h: vec2f = trace(p,bounce);
    var c: vec3f = shade(p,bounce,h);
    c = veil(p,bounce,h,c);
    var fresnel: f32 = 0.119+0.811*pow(1.0-sat(-dot(ray,n)),3.13);
    var ripple: f32 = 1.0+0.047*sin(6.283185307*fract(q.y/36.0)*1782.0+surge*2.711+9.0*t);
    var edge: f32 = smoothstep(0.0,0.131,0.163-stoneAt(vec2f(p.x+2.7,p.z)).y);
    return vec3f(0.007,0.007,0.011)+c*uniforms.pools*(fresnel+0.391)*ripple*(0.61+0.39*edge);
}
fn draw(uv: vec2f) -> vec4f {
    var eye: vec3f = camera();
    var ray: vec3f = viewRay(uv);
    var h: vec2f = trace(eye,ray);
    var c: vec3f = vec3f(0.0);
    if (h.y<0.5) { c = pool(eye,ray,h.x); }
    else { c = shade(eye,ray,h); }
    // Reserve the sign of depth for the pool reconstruction footprint.
    var z: f32 = h.x;
    if (h.y < 0.5) { z = -z; }
    return vec4f(veil(eye,ray,h,c),z);
}

@fragment
fn main(@location(0) uv: vec2f) -> @location(0) vec4f {
    return draw(vec2f(uv.x,1.0-uv.y));
}
