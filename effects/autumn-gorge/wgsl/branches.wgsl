// SPDX-FileCopyrightText: 2026 Noise Factor LLC
// SPDX-License-Identifier: MIT

struct Uniforms {
    resolution: vec2f,
    time: f32,
    travel: f32,
    drift: f32,
    rapids: f32,
    maple: f32,
    mist: f32,
    sunbeams: f32,
    leaves: f32,
    warmth: f32,
}
@group(0) @binding(0) var<uniform> uniforms: Uniforms;

const TAU: f32 = 6.28318530718;
const PERIOD_Z: f32 = 36.0;

fn sat(x: f32) -> f32 { return clamp(x, 0.0, 1.0); }
fn wrapMod(x: f32, m: f32) -> f32 { return x - m * floor(x / m); }

fn hash21(p: vec2f) -> f32 {
    var h: u32 = (u32(i32(floor(p.x*71.0+4.0)))*1597334677u) ^ (u32(i32(floor(p.y*83.0+3.0)))*3812015801u);
    h = (h^(h>>16u))*2246822519u;
    h = (h^(h>>13u))*3266489917u;
    return f32(h^(h>>16u))*2.32830643654e-10;
}
fn gorgeX(z: f32) -> f32 {
    var a: f32 = z*TAU/PERIOD_Z;
    return 0.71*sin(a)-0.36*cos(2.0*a+0.35)+0.13*cos(4.0*a);
}

fn boat() -> vec3f {
    var z: f32 = fract(uniforms.travel)*PERIOD_Z;
    var t: f32 = TAU*fract(uniforms.time);
    return vec3f(gorgeX(z)+1.15*(sat(uniforms.drift)-0.5)+0.091*sin(t),1.08+0.045*cos(2.0*t),z);
}

// Every fork inherits its parent's end point, bend and taper. Keep the
// coordinates unwrapped across the loop so no limb stretches over the seam.
fn draw(pixel: vec2f) -> vec4f {
    var id: i32 = i32(pixel.x);
    var slot: i32 = id%64;
    var station: i32 = id/128-2;
    var side: f32 = 2.0*f32((id/64)%2)-1.0;
    var cell: f32 = floor(boat().z/3.0)+f32(station);
    var key: vec2f = vec2f(wrapMod(cell,12.0),side);
    var a: f32 = hash21(key);
    var b: f32 = hash21(key+vec2f(0.0,8.0));
    var c: f32 = hash21(key+vec2f(3.0,2.0));
    var z: f32 = 3.0*cell+0.28+2.43*a;
    var rootX: f32 = gorgeX(z)+side*(3.55+0.62*b);
    var rise: f32 = 0.51+0.43*b+0.91*c;
    var root: vec3f = vec3f(rootX,0.065,z);
    var bend: vec3f = root+vec3f(-side*0.33,1.52+rise,0.52*a-0.21);
    var hub: vec3f = bend+vec3f(side*(0.27-0.88*c),0.86+0.32*b,0.52*c-0.19);
    var start: vec3f = root;
    var end: vec3f = bend;
    var r0: f32 = 0.23+0.077*a;
    var r1: f32 = 0.145;
    if (slot==1) {
        start = bend;
        end = hub;
        r0 = 0.155;
        r1 = 0.105;
    } else if (slot==2) {
        start = mix(root,bend,0.61);
        end = root+vec3f(-side*(0.18+0.38*c),-0.079,-0.73);
        r0 = 0.081;
        r1 = 0.023;
    } else if (slot>=4) {
        var groupId: i32 = slot-4;
        if (slot>=8) { groupId = (slot-8)/2; }
        if (slot>=16) { groupId = (slot-16)/4; }
        if (slot>=32) { groupId = (slot-32)/8; }
        var f: f32 = f32(groupId);
        var phi: f32 = (f-1.39)*1.27+0.83*(a-0.5);
        var seed: vec2f = key+vec2f(3.09*f);
        var j: f32 = hash21(seed+vec2f(4.7));
        var axis: vec3f = vec3f(-side*cos(phi),0.08+0.93*j,sin(phi));
        start = hub;
        if (groupId==0 || groupId==2) { start = bend; }
        end = start+axis*(0.67+0.56*b);
        r0 = 0.078+0.021*j;
        r1 = 0.047;
        for (var k: i32 = 0; k<3; k++) {
            if (slot<(8<<u32(k))) { break; }
            var bit: i32 = (slot>>u32(2-k))%2;
            if (slot<32) { bit = (slot>>u32(1-min(k,1)))%2; }
            if (slot<16) { bit = slot%2; }
            var m: f32 = 2.0*f32(bit)-1.0;
            seed += vec2f(17.3+7.2*m,3.4*m);
            j = hash21(seed);
            phi += m*(0.38+0.72*j);
            var pitch: f32 = 0.69*axis.y+0.73*(j-0.62);
            axis = vec3f(-side*cos(phi),pitch,sin(phi));
            start = end;
            end = start+axis*(0.634-0.127*f32(k))*(0.72+0.51*j);
            r0 = r1;
            r1 *= 0.54;
        }
    }
    // A low, pendulous fork grows down the bank beside the exposed roots.
    if (slot==3) {
        start = mix(root,bend,0.67);
        end = start+vec3f(-side*(0.57+0.52*c),0.085+0.38*b,0.61*a-0.35);
        r0 = 0.057;
        r1 = 0.014;
    }
    if (pixel.y<1.0) { return vec4f(start,r0); }
    return vec4f(end,r1);
}

@fragment
fn main(@builtin(position) pos: vec4f) -> @location(0) vec4f { return draw(pos.xy); }
