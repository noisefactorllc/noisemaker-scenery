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

fn meadow(pix: vec2f) -> vec2f {
    var width: f32 = smoothstep(0.76,1.68,uniforms.resolution.x/uniforms.resolution.y);
    var lens: f32 = (0.84+0.16*width)*(0.86+0.28*uniforms.approach);
    return view(pix)/lens+vec2f((0.13+0.23*width)*(uniforms.travel-0.5),0.14*(uniforms.altitude-0.5));
}
fn flower() -> vec2f {
    return vec2f(0.213+0.092*(uniforms.breeze-0.5),-0.125+0.022*sin(12.566371*fract(uniforms.time)));
}

fn draw(uv: vec2f) -> vec4f {
    var p: vec2f = meadow(uv*uniforms.resolution);
    var t: f32 = 6.2831853*fract(uniforms.time);
    var sun: vec2f = p-vec2f(0.49,0.34);
    var sunBreak: f32 = fbm(p*vec2f(4.8,3.4)+0.23*unit(t));
    var c: vec3f = mix(vec3f(0.003,0.011,0.013),vec3f(0.091,0.153,0.047),smoothstep(0.16,0.92,sunBreak+0.27*p.y));
    var openingLight: f32 = smoothstep(-0.07,0.52,p.x+0.41*sunBreak);
    c = mix(c,vec3f(0.68,0.318,0.067),smoothstep(0.57,1.28,sunBreak+0.59*p.y)*openingLight);
    // Circles of confusion on distant seed heads.
    for (var i: i32 = 0; i<8; i++) {
        var l: f32 = f32(i);
        var s: f32 = 3.2+0.96*l;
        var q: vec2f = (p-vec2f(uniforms.travel*0.24,0.07*uniforms.altitude)/(1.0+l))*s+vec2f(19.3*l,63.0*l);
        q.x += 0.07*sin(t*2.0+l);
        var h: f32 = hashCell(floor(q));
        var d: vec2f = fract(q)-vec2f(0.41+0.18*h,0.48+0.079*sin(73.0*h));
        var r: f32 = length(d)-0.095-0.155*h;
        var soft: f32 = 0.035+0.132*uniforms.focus+0.04*(1.0-h);
        var light: vec3f = mix(vec3f(0.11,0.176,0.041),vec3f(1.0,0.636,0.24),h);
        c += light*sq(sq(h))*(0.163*ink(r,soft)+0.023*glow(r,soft*0.55)*ink(r-0.089,0.053))*(0.75+0.25*sin(3.0*t+l));
    }
    c *= (0.37+0.49*openingLight)*0.71+0.23*smoothstep(-0.4,0.33,p.y+0.32*sunBreak);
    c += vec3f(1.1,0.49,0.126)*glow(length(sun),0.126)*(0.34+uniforms.sunlight);
    return vec4f(c,1.0);
}

@fragment
fn main(@location(0) uv: vec2f) -> @location(0) vec4f {
    return draw(vec2f(uv.x,1.0-uv.y));
}
