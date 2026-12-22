// SPDX-FileCopyrightText: 2026 Noise Factor LLC
// SPDX-License-Identifier: MIT

struct Uniforms {
    resolution: vec2f,
    time: f32,
    travel: f32,
    approach: f32,
    altitude: f32,
    filaments: f32,
    fluting: f32,
    spread: f32,
    undulation: f32,
    transmission: f32,
    dew: f32,
    veil: f32,
    focus: f32,
    aperture: f32,
    drift: f32,
}
@group(0) @binding(0) var<uniform> uniforms: Uniforms;
@group(0) @binding(1) var barkTex: texture_2d<f32>;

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

fn turn(p: vec2f, a: f32) -> vec2f {
    return p*cos(a)+vec2f(-p.y,p.x)*sin(a);
}

fn phase() -> f32 { return 6.28318530718*fract(uniforms.time); }

fn camera() -> vec3f {
    var t: f32 = phase();
    var z: f32 = (uniforms.approach-0.5)*1.131;
    return vec3f(-0.133+0.761*(uniforms.travel-0.5)+0.117*sin(2.0*t),0.611+0.381*uniforms.altitude-0.091*cos(t),z);
}
fn viewRay(uv: vec2f) -> vec3f {
    var t: f32 = phase();
    var tall: f32 = 1.0-smoothstep(0.67,1.439,uniforms.resolution.x/uniforms.resolution.y);
    var p: vec2f = (uv-vec2f(0.5))*uniforms.resolution/min(uniforms.resolution.y,1.271*uniforms.resolution.x);
    p = turn(p,0.033*sin(t+0.171)+0.013*cos(2.0*t));
    var yz: vec2f = turn(vec2f(p.y,0.891-0.151*tall),-0.177+0.077*(uniforms.altitude-0.5)-0.041*cos(t));
    var xz: vec2f = turn(vec2f(p.x,yz.y),-0.043-0.171*tall-0.091*(0.5-uniforms.travel));
    return normalize(vec3f(xz.x,yz.x,xz.y));
}

fn mainSun() -> vec3f { return normalize(vec3f(-0.617,0.641,0.997)); }
fn stand(p: vec2f) -> vec4f {
    var q: vec2f = clamp(p*24.0+vec2f(479.5,210.5),vec2f(0.0),vec2f(958.999,638.999));
    var f: vec2f = fract(q);
    var i: vec2i = vec2i(q);
    var a: vec4f = mix(textureLoad(barkTex,i,0),textureLoad(barkTex,i+vec2i(1,0),0),f.x);
    var b: vec4f = mix(textureLoad(barkTex,i+vec2i(0,1),0),textureLoad(barkTex,i+vec2i(1,1),0),f.x);
    return mix(a,b,f.y);
}
// Prefix integrals at increasing depths. For each sample project toward
// the sun through the same stand used by the camera.
fn draw(pixel: vec2f) -> vec4f {
    var eye: vec3f = camera();
    var ray: vec3f = viewRay(pixel/vec2f(448.0,288.0));
    var sun: vec3f = mainSun();
    var slope: vec2f = sun.xy/sun.z;
    var start: vec2f = eye.xy+(17.91-eye.z)*slope;
    var delta: vec2f = ray.xy-ray.z*slope;
    var density: f32 = 0.0;
    var weights: vec4f = vec4f(0.0);
    for (var j: i32 = 0; j<4; j++) {
        for (var i: i32 = 0; i<5; i++) {
            var d: f32 = (f32(5*j+i)+0.5)*1.071;
            var p: vec2f = start+d*delta;
            var branch: vec4f = stand(p);
            var mist: f32 = noise2(0.517*p+vec2f(0.271*sin(phase()),d*0.171));
            var openAir: f32 = 1.0-branch.w;
            density += openAir*(0.013+0.067*mist)*exp(-0.037*d);
        }
        weights[j] = density;
    }
    return weights;
}

@fragment
fn main(@builtin(position) pos: vec4f) -> @location(0) vec4f { return draw(pos.xy); }
