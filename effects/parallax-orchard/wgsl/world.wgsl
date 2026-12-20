// SPDX-FileCopyrightText: 2026 Noise Factor LLC
// SPDX-License-Identifier: MIT

struct Uniforms {
    resolution: vec2f,
    time: f32,
    travel: f32,
    approach: f32,
    altitude: f32,
    sunset: f32,
    storm: f32,
    curl: f32,
    ferrous: f32,
    sway: f32,
    charge: f32,
    buoyancy: f32,
}
@group(0) @binding(0) var<uniform> uniforms: Uniforms;
@group(0) @binding(1) var skyTex: texture_2d<f32>;
@group(0) @binding(2) var sandTex: texture_2d<f32>;
@group(0) @binding(3) var seedTex: texture_2d<f32>;
@group(0) @binding(4) var maskTex: texture_2d<f32>;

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

fn sweep() -> f32 { return 6.28318530718*fract(uniforms.time); }
fn bell(d: f32) -> f32 { return exp(-d*d); }
fn origin() -> f32 { return 42.0*fract(uniforms.travel); }
fn camera() -> vec3f {
    var t: f32 = sweep();
    return vec3f(1.471*(uniforms.approach-0.5)+0.419*cos(t),0.917+1.171*uniforms.altitude+0.117*sin(2.0*t),origin());
}
fn viewRay(uv: vec2f) -> vec3f {
    var t: f32 = sweep();
    var tall: f32 = 1.0-smoothstep(0.731,1.491,uniforms.resolution.x/uniforms.resolution.y);
    var p: vec2f = (uv-vec2f(0.5))*uniforms.resolution/min(uniforms.resolution.y,1.23*uniforms.resolution.x);
    p = turn(p,0.017*sin(t));
    var yz: vec2f = turn(vec2f(p.y,1.03-0.291*tall),-0.011-0.057*sin(t*2.0)-0.109*tall);
    var xz: vec2f = turn(vec2f(p.x,yz.y),0.071*cos(t+1.1)+0.041*sin(2.0*t));
    return normalize(vec3f(xz.x,yz.x,xz.y));
}
fn west() -> vec3f { return normalize(vec3f(0.279,0.039,1.0)); }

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
    var v: vec2f = vec2f(p*size/42.0);
    return 0.53*tile(v,size)+0.27*tile(v*2.0,size*2.0)+0.139*tile(v*4.0,size*4.0)+0.061*tile(v*8.0,size*8.0);
}

fn sky(d: vec3f) -> vec3f {
    var theta: f32 = 0.0;
    if (dot(d.xz,d.xz)>0.00000001) { theta = atan2(d.x,d.z); }
    var h: f32 = sign(d.y)*(sqrt(0.271*0.271+2.916*abs(d.y))-0.271)/1.458;
    var p: vec2f = vec2f(864.0*(sign(theta)*(sqrt(1.183*1.183+7.8343706*abs(theta))-1.183)/3.9171853+1.0)-0.5,clamp(256.0*(h+1.0)-0.5,0.0,510.99));
    var f: vec2f = fract(p);
    var u: i32 = (i32(floor(p.x))+1728)%1728;
    var v: i32 = (u+1)%1728;
    var j: i32 = i32(floor(p.y));
    var top: vec3f = mix(textureLoad(skyTex,vec2i(u,j),0).rgb,textureLoad(skyTex,vec2i(v,j),0).rgb,f.x);
    var low: vec3f = mix(textureLoad(skyTex,vec2i(u,j+1),0).rgb,textureLoad(skyTex,vec2i(v,j+1),0).rgb,f.x);
    return mix(top,low,f.y);
}

fn relief(p: vec2f) -> vec4f {
    var q: vec2f = fract(p/42.0+vec2f(0.5,0.0))*768.0-vec2f(0.5);
    var f: vec2f = fract(q);
    var a: vec2i = (vec2i(floor(q))+vec2i(768))%vec2i(768);
    var b: vec2i = (a+vec2i(1))%vec2i(768);
    return mix(mix(textureLoad(sandTex,a,0),textureLoad(sandTex,vec2i(b.x,a.y),0),f.x),
               mix(textureLoad(sandTex,vec2i(a.x,b.y),0),textureLoad(sandTex,b,0),f.x),f.y);
}
fn distantLight(ray: vec3f) -> vec3f {
    var ridge: vec3f = sky(ray);
    var basin: f32 = 1.0-smoothstep(-0.131,-0.069,ray.y);
    var haze: f32 = 0.21*bell((ray.y+0.039)*19.31);
    return mix(ridge,vec3f(0.321,0.171,0.239),sat(basin+haze));
}
fn horizon(eye: vec3f, ray: vec3f) -> vec4f {
    var d: f32 = 0.19;
    var lo: f32 = d;
    if (ray.y < 0.057) {
        for (var i: i32 = 0; i<148; i++) {
            var p: vec3f = eye+d*ray;
            if ((p.y>1.731 && ray.y>0.0) || d>29.1) { break; }
            var gap: f32 = p.y-relief(p.xz).x;
            if (gap<0.0) {
                for (var j: i32 = 0; j<8; j++) {
                    var m: f32 = 0.5*(lo+d);
                    var r: vec3f = eye+ray*m;
                    if (r.y<relief(r.xz).x) { d=m; } else { lo=m; }
                }
                p = eye+ray*d;
                // Integrate unresolved iron dust into the broad reflection lobe.
                var pixelWidth: f32 = d/(min(uniforms.resolution.x,uniforms.resolution.y)*max(0.21,-ray.y));
                var eps: f32 = 0.027+0.001*d+min(0.031,pixelWidth*0.31);
                var e: vec2f = vec2f(eps,0.0);
                var data: vec4f = relief(p.xz);
                var nx: f32 = relief(p.xz-e).x-relief(p.xz+e).x;
                var nz: f32 = relief(p.xz-e.yx).x-relief(p.xz+e.yx).x;
                var dust: f32 = tile(p.xz*41.0,1722.0);
                var grain: f32 = tile(p.xz*83.0,3486.0);
                var scatter: f32 = smoothstep(0.003,0.039,pixelWidth);
                dust = mix(dust,0.5,0.711*scatter);
                grain = mix(grain,0.5,0.911*scatter);
                var n: vec3f = normalize(vec3f(nx,2.0*eps,nz)+vec3f(grain-0.5,0.0,dust-0.5)*0.011);
                var reflected: vec3f = reflect(ray,n);
                var light: vec3f = sky(reflected);
                var broad: vec3f = vec3f(0.31,0.201,0.371)*(0.11+0.49*smoothstep(-0.31,0.47,reflected.y));
                broad += vec3f(1.19,0.43,0.137)*bell(length(reflected-west())*3.31);
                var metal: f32 = 0.431+0.39*scatter;
                light = mix(light/(vec3f(1.0)+0.37*light),broad,metal);
                var glint: f32 = pow(sat(1.0+dot(ray,n)),3.17);
                var c: vec3f = vec3f(0.039,0.027,0.047)*(0.391+dust);
                c += light*(0.21+0.417*glint)*(0.27+0.73*grain);
                c += vec3f(0.871,0.019,0.007)*data.a*uniforms.charge*sq(dust)*sq(grain);
                var lightRim: f32 = 0.57+0.37*dust;
                var nearRidge: f32 = smoothstep(0.0,0.711,data.y);
                var scud: f32 = mineral(p.xz+vec2f(1.371*sin(sweep()),0.0),13.0);
                var veil: f32 = sat(0.337+1.17*sq(scud)+0.11*nearRidge);
                c = mix(c,vec3f(0.411,0.231,0.319),smoothstep(4.71,27.0,d)*veil);
                c += vec3f(0.391,0.271,0.37)*glint*lightRim*nearRidge*sq(scud);
                var spot: vec3f = vec3f(0.0);
                for (var k: i32 = 0; k<8; k++) {
                    var seed: vec4f = textureLoad(seedTex,vec2i(k,0),0);
                    var prop: vec4f = textureLoad(seedTex,vec2i(k,1),0);
                    var sep: vec2f = (p.xz-eye.xz-seed.xz)/seed.w;
                    var power: f32 = dot(sep-vec2f(0.9,0.0),sep-vec2f(0.9,0.0));
                    var spark: f32 = sq(data.a)*sq(grain)*1.79;
                    var flash: f32 = 0.391+0.61*sq(cos(2.0*sweep()+prop.w*27.31));
                    spot += vec3f(2.13,0.109,0.027)*exp(-1.91*power)*flash*(0.037+spark)*prop.x;
                }
                c += spot*uniforms.charge;
                return vec4f(mix(c,distantLight(ray),smoothstep(16.0,29.0,d)),d);
            }
            lo = d;
            d += min(1.71,max(0.571*gap,0.031+0.0031*d*d));
        }
    }
    var distant: vec3f = distantLight(ray);
    return vec4f(distant,111.0);
}

fn localFrame(p: vec3f, tilt: f32) -> vec3f {
    return vec3f(turn(p.xy,tilt),p.z);
}
// Axial ribs and the narrow swept calyx use a single continuous profile.
fn profile(p: vec3f, spin: f32) -> vec2f {
    var y: f32 = p.y;
    var crest: f32 = smoothstep(0.33,1.13,y);
    var neck: f32 = sq(crest);
    var q: vec2f = p.xz-vec2f((0.331+0.331*uniforms.curl)*neck-0.131*crest,0.19*neck);
    var u: f32 = sat((y+1.061)/2.191);
    var bearing: f32 = 0.0;
    if (dot(q,q)>0.00000001) { bearing = atan2(q.x,q.y); }
    var phase: f32 = 9.0*bearing+spin+(2.371+3.971*uniforms.curl)*y+0.371*sin(y*4.91+spin);
    var groove: f32 = 0.5+0.5*cos(phase);
    var r: f32 = pow(max(0.0,sin(3.14159265*u)),0.79)*(0.987+0.031*y);
    var lobe: f32 = r*(0.997-0.131*groove*groove*groove);
    var shell: f32 = length(q)-lobe;
    return vec2f(max(shell,max(y-1.13,-1.061-y)),groove);
}
fn chrome(p: vec3f, ray: vec3f, prop: vec4f, size: f32, d: f32) -> vec3f {
    var e: f32 = min(0.039,0.00171*d/size);
    var h: vec3f = vec3f(e,0.0,0.0);
    var n: vec3f = normalize(vec3f(
        profile(p+h,prop.y).x-profile(p-h,prop.y).x,
        profile(p+h.yxz,prop.y).x-profile(p-h.yxz,prop.y).x,
        profile(p+h.yzx,prop.y).x-profile(p-h.yzx,prop.y).x)+vec3f(0.000001));
    n = localFrame(n,-prop.z);
    var rim: f32 = 1.0-sat(dot(n,-ray));
    var r: vec3f = reflect(ray,n);
    var seam: f32 = profile(p,prop.y).y;
    var vein: f32 = smoothstep(0.571,0.99,seam);
    var ao: f32 = 1.0-0.84*vein;
    var c: vec3f = sky(r);
    var cloud: f32 = fbm(r.xy*6.71+vec2f(r.z*4.0));
    var bands: f32 = fbm(vec2f(r.x*4.11+r.z,23.71*r.y)+vec2f(1.39*cloud));
    var lower: f32 = 1.0-smoothstep(-0.191,0.011,r.y);
    var skyRim: f32 = bell((r.y-0.011+0.191*(bands-0.5))*13.711);
    skyRim *= (0.27+2.471*sq(bands));
    c *= 0.491+1.71*sq(bands+0.11);
    c += vec3f(2.271,0.391,0.071)*skyRim*(0.391+0.911*sq(cloud));
    c += lower*vec3f(0.061,0.051,0.093)*cloud;
    c += vec3f(0.417,0.39,0.571)*sq(cloud)*smoothstep(-0.11,0.391,r.y);
    var silver: vec3f = vec3f(0.871,0.911,1.013);
    var metal: vec3f = mix(vec3f(0.417,0.431,0.571),silver,sat(0.61+rim));
    var line: f32 = bell((seam-0.717)*31.31);
    var crack: f32 = fbm(p.xy*vec2f(127.31,47.31)+vec2f(7.91*p.z));
    var pin: f32 = pow(sat(crack+0.121),11.17);
    c += vec3f(1.21,0.71,1.71)*pin*sq(sat(0.711+r.y));
    c += vec3f(0.37,0.031,0.009)*pin*sq(sat(-r.y+0.47));
    var lamp: f32 = bell((r.y-0.019)*27.0)*bell((r.x-0.241)*3.0);
    var hot: f32 = smoothstep(0.217,0.931,-p.y);
    var red: vec3f = vec3f(3.711,0.046,0.011);
    var voltage: f32 = uniforms.charge*(0.731+0.371*sin(sweep()*3.0+prop.w*31.0));
    var edge: vec3f = vec3f(0.41,0.371,0.571)*sq(sq(rim));
    return c*metal*ao+edge+vec3f(1.31,0.417,0.17)*lamp+red*voltage*hot*(line+0.27*vein+1.17*pin);
}
fn orchard(ray: vec3f, bg: vec4f) -> vec4f {
    if (ray.z <= 0.0) { return bg; }
    var q: vec2f = ray.xy/(abs(ray.xy)+vec2f(ray.z));
    var uv: vec2i = clamp(vec2i(floor((q+vec2f(1.0))*vec2f(48.0,32.0))),vec2i(0),vec2i(95,63));
    var words: vec4f = textureLoad(maskTex,uv,0);
    var depth: f32 = bg.a;
    var pick: vec4f = vec4f(0.0);
    var point: vec3f = vec3f(0.0);
    var radius: f32 = 1.0;
    for (var i: i32 = 0; i<4; i++) {
        var bits: u32 = u32(words[i]);
        for (var j: i32 = 0; j<20; j++) {
            if (bits==0u) { break; }
            var k: i32 = i*20+i32(bitcast<u32>(f32(bits & (~bits+1u)))>>23u)-127;
            bits = bits & (bits-1u);
            var pod: vec4f = textureLoad(seedTex,vec2i(k,0),0);
            var dist: f32 = dot(ray,pod.xyz);
            if (dist<0.0 || dist-1.57*pod.w>depth) { continue; }
            var v: vec3f = (ray*dist-pod.xyz)/pod.w;
            var sqr: f32 = 2.31-dot(v,v);
            if (sqr<=0.0) { continue; }
            var prop: vec4f = textureLoad(seedTex,vec2i(k,1),0);
            if (prop.x<0.001) { continue; }
            var start: vec3f = localFrame(v,prop.z);
            var dir: vec3f = localFrame(ray,prop.z);
            var low: f32 = -sqrt(sqr);
            var high: f32 = min(-low,(depth-dist)/pod.w);
            var t: f32 = low;
            var bias: f32 = min(0.021,0.0011+0.00019*dist/pod.w);
            for (var s: i32 = 0; s<45; s++) {
                if (t>high) { break; }
                var f: f32 = profile(start+t*dir,prop.y).x;
                if (f < bias) {
                    for (var b: i32 = 0; b<4; b++) {
                        var m: f32 = 0.5*(low+t);
                        if (profile(start+m*dir,prop.y).x<bias) { t=m; } else { low=m; }
                    }
                    depth = dist+t*pod.w;
                    point = start+dir*t;
                    radius = pod.w;
                    pick = prop;
                    break;
                }
                low = t;
                t += max(0.0027,f*0.413);
            }
        }
    }
    if (pick.x<=0.0) { return bg; }
    var c: vec3f = chrome(point,ray,pick,radius,depth);
    var fog: f32 = 1.0-exp(-0.0271*max(0.0,depth-6.1));
    c = mix(c,vec3f(0.331,0.171,0.291),fog);
    return vec4f(c,depth);
}
fn draw(uv: vec2f) -> vec4f {
    var ray: vec3f = viewRay(uv);
    var bg: vec4f = horizon(camera(),ray);
    return orchard(ray,bg);
}

@fragment
fn main(@location(0) uv: vec2f) -> @location(0) vec4f {
    return draw(vec2f(uv.x,1.0-uv.y));
}
