// SPDX-FileCopyrightText: 2026 Noise Factor LLC
// SPDX-License-Identifier: MIT

struct Uniforms {
    resolution: vec2f,
    time: f32,
    travel: f32,
    approach: f32,
    altitude: f32,
    eruption: f32,
    wind: f32,
    charge: f32,
    river: f32,
    shimmer: f32,
    embers: f32,
}
@group(0) @binding(0) var<uniform> uniforms: Uniforms;
@group(0) @binding(1) var lightTex: texture_2d<f32>;
@group(0) @binding(2) var rimTex: texture_2d<f32>;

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

fn sat(a: f32) -> f32 {
    return clamp(a,0.0,1.0);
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

fn summit(pixel: vec2f) -> vec2f {
    return view(pixel)/(0.85+0.34*uniforms.approach)+vec2f(0.279*(uniforms.travel-0.5),0.091*(uniforms.altitude-0.5)+0.076);
}
fn blast(t: f32) -> f32 {
    return 0.31+0.39*uniforms.eruption+0.45*sq(sq(0.5+0.5*cos(3.0*t-0.24)));
}

fn rimEye() -> vec3f {
    var phase: f32 = 6.28318530718*fract(uniforms.time);
    return vec3f(0.178*(uniforms.travel-0.5)+0.026*sin(phase),0.244+0.057*(uniforms.altitude-0.5),0.147*(uniforms.approach-0.5));
}
fn draw(uv: vec2f) -> vec4f {
    var p: vec2f = summit(uv*uniforms.resolution);
    var t: f32 = 6.2831853*fract(uniforms.time);
    var power: f32 = blast(t);
    var eye: vec3f = rimEye();
    var slope: vec3f = (vec3f(p,1.0)-eye)/(1.0-eye.z);
    var through: f32 = 1.0;
    var c: vec3f = vec3f(0.0);
    var shear: f32 = 0.469*(uniforms.wind-0.43)-0.161;
    var bend: vec2f = 0.00591*(vec2f(fbm(131.0*p+unit(t)),fbm(76.0*p+unit(3.0*t)))-vec2f(0.5));
    var size: vec2i = vec2i(textureDimensions(rimTex,0));
    var clipZ: f32 = textureLoad(rimTex,clamp(vec2i(uv*vec2f(size)),vec2i(0),size-vec2i(1)),0).a;
    if (p.y> -0.223 && abs(p.x)<1.124) {
        for (var i: i32 = 0; i<48; i++) {
            var z: f32 = 0.686745+f32(i)*0.01333;
            if (z>clipZ+0.006665) { break; }
            var pt: vec2f = eye.xy+slope.xy*(z-eye.z)+bend;
            var uvw: vec2f = vec2f((pt.x-shear*pt.y)/1.024+0.5,(pt.y+0.071)/1.012);
            if (uvw.x<=0.0041 || uvw.y<=0.0041 || uvw.x>=0.9959 || uvw.y>=0.9959) { continue; }
            var f: vec2f = uvw*128.0-vec2f(0.5);
            var lo: vec2i = vec2i(f)+vec2i(i%8,i/8)*128;
            var fr: vec2f = fract(f);
            var a: vec4f = mix(textureLoad(lightTex,lo,0),textureLoad(lightTex,lo+vec2i(1,0),0),fr.x);
            var b: vec4f = mix(textureLoad(lightTex,lo+vec2i(0,1),0),textureLoad(lightTex,lo+vec2i(1),0),fr.x);
            var cloud: vec4f = mix(a,b,fr.y)*sat(0.5+(clipZ-z)/0.01333);
            c += through*cloud.rgb;
            through *= 1.0-cloud.w;
            if (through<0.008) { break; }
        }
    }
    if (through<0.99) {
        var q: vec2f = p*vec2f(31.7,41.1)+vec2f(0.71*sin(p.y*16.1-2.0*t),0.661*cos(t+21.3*p.x));
        var a: f32 = fbm(q);
        var b: f32 = fbm(q+vec2f(0.163,-0.21));
        var ridge: f32 = sat(0.411+3.17*(a-b));
        var lit: f32 = sat((c.x-c.z)*1.27);
        c *= (0.801+0.42*ridge)*(0.851+0.37*a);
        c += vec3f(0.491,0.059,0.012)*lit*sq(1.0-ridge);
    }
    var y: f32 = max(0.0,p.y);
    var roll: f32 = 0.5+0.5*sin(t*5.0+4.0*uniforms.wind);
    var discharge: f32 = 0.5+0.5*cos(5.0*t+1.27*sin(3.0*t)+0.26);
    var flash: f32 = sq(sq(sq(sq(discharge))))*uniforms.charge;
    var flicker: f32 = 0.37+0.63*sq(sq(0.5+0.5*sin(41.0*t)));
    var surge: f32 = flash*flicker;
    c += vec3f(0.913,0.066,0.017)*power*smoothstep(0.86,0.99,clipZ)*glow(length(p*vec2f(1.0,0.869)),0.063);
    // A fork propagates through the charged plume.
    if (p.y>0.024 && p.y<0.612 && flash>0.001) {
        var bend: f32 = 0.39*sin(2.0*t+0.71);
        var path: f32 = 0.051+shear*y+bend*(0.39-y);
        var strike: f32 = floor((5.0*t+1.27*sin(3.0*t)+3.40159)*0.15915494);
        var r: f32 = 7.03+5.0*fract(strike*0.2);
        var jitter: f32 = fbm(vec2f(11.6*y,r))-0.478;
        var split: f32 = fbm(vec2f(51.0*y,2.1*r))-0.49;
        var x: f32 = path+0.221*jitter+0.046*split;
        var d: f32 = abs(p.x-x);
        var leader: f32 = glow(d,0.0016)+0.28*glow(d,0.009);
        for (var j: i32 = 0; j<5; j++) {
            var id: f32 = f32(j);
            var dir: f32 = cos(3.14159265*id);
            var drop: f32 = 0.487-0.061*id-y;
            var tip: f32 = 0.147+0.094*sin(id*12.0+1.82);
            var crawl: f32 = noise2(vec2f(48.0*drop,19.0*id+r))-0.51;
            var crooked: f32 = 0.031*crawl+0.021*sin(drop*76.0+id*2.49)+0.063*split;
            var spread: f32 = drop*(0.37+0.51*roll+0.18*id+1.03*sin(id*9.0+roll));
            spread += crooked*smoothstep(0.0,0.041,drop)+2.1*drop*drop;
            var branch: f32 = abs(p.x-x+dir*spread);
            var envelope: f32 = smoothstep(-0.003,0.006,drop)*(1.0-smoothstep(0.066,0.125+tip,drop));
            leader += envelope*((0.73-0.089*id)*glow(branch,0.00221)+0.07*glow(branch,0.011));
        }
        var energy: f32 = surge*smoothstep(0.033,0.167,y)*ink(y-0.495,0.103);
        c += vec3f(0.967,0.873,1.39)*energy*(2.89*leader+0.19*glow(d,0.058));
    }
    return vec4f(c,through);
}

@fragment
fn main(@location(0) uv: vec2f) -> @location(0) vec4f {
    return draw(vec2f(uv.x,1.0-uv.y));
}
