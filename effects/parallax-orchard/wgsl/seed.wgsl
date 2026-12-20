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

fn hashCell(p: vec2f) -> f32 {
    var h: u32 = (u32(i32(p.x))*1597334677u) ^ (u32(i32(p.y))*3812015801u);
    h = (h ^ (h >> 16u))*2246822519u;
    h = (h ^ (h >> 13u))*3266489917u;
    return f32(h ^ (h >> 16u)) * 2.32830643654e-10;
}



fn sq(a: f32) -> f32 { return a*a; }

fn sweep() -> f32 { return 6.28318530718*fract(uniforms.time); }
fn origin() -> f32 { return 42.0*fract(uniforms.travel); }
fn camera() -> vec3f {
    var t: f32 = sweep();
    return vec3f(1.471*(uniforms.approach-0.5)+0.419*cos(t),0.917+1.171*uniforms.altitude+0.117*sin(2.0*t),origin());
}

// Groups at different distances share one period. The far group drifts
// across the mountains, while the camera can pass underneath the others.
fn draw(pixel: vec2f) -> vec4f {
    var key: f32 = floor(pixel.x);
    var t: f32 = sweep();
    var id: f32 = key;
    var side: f32 = 1.0-4.0*fract((key+1.0)*0.5);
    var h: f32 = hashCell(vec2f(key,19.0));
    var a: f32 = hashCell(vec2f(key,11.0));
    var b: f32 = hashCell(vec2f(key,73.0));
    var cloud: f32 = floor(key/16.0);
    var z: f32 = 5.611+id*2.631+0.891*(h-0.51);
    var size: f32 = 0.331+0.471*a;
    var x: f32 = side*(4.171+5.631*b+0.31*cloud);
    var y: f32 = 1.611+0.71*a+2.471*h;
    if (key<8.0) {
        size = 0.79+0.671*h;
        z = 6.09+5.25*key;
        x = side*(3.37+2.371*b);
        y = 2.471+a*2.531;
    } else if (key>15.5) {
        x = side*(4.311+b*17.931);
        size *= 0.611+0.371*h;
        y += 6.71*sq(a);
    }
    var f: f32 = t+(11.7*key+0.29);
    x += uniforms.sway*(0.49*cos(f)+0.31*sin(t*2.0+17.3*key));
    z += uniforms.sway*0.71*sin(f);
    y += uniforms.buoyancy*(0.731*cos(t*2.0+31.0*a)+0.211*sin(t*3.0+key));
    var eye: vec3f = camera();
    var dz: f32 = 42.0*fract((z-eye.z+3.97)/42.0)-3.97;
    if (key>=40.0) { dz += 29.71; }
    if (key==0.0) {
        x = -2.791+0.271*uniforms.sway*cos(t);
        y = 2.571+0.371*uniforms.buoyancy*cos(2.0*t);
        size = 1.679;
    }
    var spin: f32 = 2.0*t*(1.0+floor(1.71*a))+a*11.73;
    var fade: f32 = 1.0-smoothstep(28.0,37.0,dz);
    if (key>=40.0) { fade = smoothstep(26.0,39.7,dz)*(1.0-smoothstep(56.11,66.0,dz)); }
    if (key>=17.0 && key<40.0 && b<0.641) { fade = 0.0; }
    if (key>=40.0) { size *= 0.711; }
    // Collapse distant silhouettes below a pixel before recycling.
    // Keeping shells opaque preserves depth ordering at overlaps.
    size *= max(fade,0.0001);
    if (pixel.y<1.0) { return vec4f(x-eye.x,max(size+0.711,y)-eye.y,dz,size); }
    return vec4f(fade,spin,0.113*sin(f)-0.097*side,b);
}

@fragment
fn main(@builtin(position) pos: vec4f) -> @location(0) vec4f { return draw(pos.xy); }
