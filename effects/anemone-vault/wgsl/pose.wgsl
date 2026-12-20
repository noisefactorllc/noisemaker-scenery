// SPDX-FileCopyrightText: 2026 Noise Factor LLC
// SPDX-License-Identifier: MIT

struct Uniforms {
    resolution: vec2f,
    time: f32,
    travel: f32,
    approach: f32,
    altitude: f32,
    veil: f32,
    motes: f32,
    focus: f32,
    curl: f32,
    pulse: f32,
}
@group(0) @binding(0) var<uniform> uniforms: Uniforms;

fn hashCell(p: vec2f) -> f32 {
    var h: u32 = (u32(i32(p.x))*1597334677u) ^ (u32(i32(p.y))*3812015801u);
    h = (h ^ (h >> 16u))*2246822519u;
    h = (h ^ (h >> 13u))*3266489917u;
    return f32(h ^ (h >> 16u)) * 2.32830643654e-10;
}

fn tau() -> f32 { return 6.28318530718*fract(uniforms.time); }
fn driftX(z: f32) -> f32 {
    return 0.312*z-1.328*sin(z*0.267)-0.43+0.251*sin(0.743*z);
}

// Each crown anchors a spiral of roots behind the ceiling, flares
// outward and trails into an individual gravity-drawn pendant.
fn draw(pixel: vec2f) -> vec4f {
    var row: f32 = floor(pixel.y);
    var groupId: f32 = floor(row/48.0);
    var k: f32 = row-groupId*48.0;
    var t: f32 = tau();
    var rnd: f32 = hashCell(vec2f(row,89.0));
    var key: f32 = hashCell(vec2f(row,59.0));
    var r: f32 = sqrt((k+0.35)/48.0);
    var u: f32 = floor(pixel.x)/16.0;
    var angle: f32 = 2.3999632*k+1.41*groupId+0.32*rnd;
    var z: f32 = 5.312+max(groupId-2.0,0.0)*3.42;
    var x: f32 = driftX(z)+1.73*cos(groupId*2.73);
    if (groupId<0.5) { x = -1.843; z = 4.39; }
    if (groupId==1.0) { x = -1.104; z = 5.96; }
    if (groupId==2.0) { x = -3.211; z = 6.88; }
    var spread: f32 = 0.427+1.007*sin(1.853*u);
    var sway: f32 = 0.43+0.841*uniforms.curl;
    var roll: f32 = 3.236*u-t+0.86*groupId;
    var az: f32 = angle+0.42*cos(3.6*u+0.31*groupId)+0.19*sin(roll);
    var height: f32 = 0.43+1.331*rnd+1.079*r+0.092*sin(roll*2.0);
    var y: f32 = mix(6.11,height,u);
    x += (0.481*r*spread*cos(az)+sway*(0.65*sin(roll)+0.374*sin(9.3*u+2.0*t+groupId)))*smoothstep(0.0,0.48,u);
    x += 0.081*sin(11.14*u+1.47*angle+t)*u;
    z += 0.599*r*sin(angle)+0.267*key+0.181*u*cos(2.0*t+key*4.0);
    return vec4f(x,y,z,key);
}

@fragment
fn main(@builtin(position) pos: vec4f) -> @location(0) vec4f { return draw(pos.xy); }
