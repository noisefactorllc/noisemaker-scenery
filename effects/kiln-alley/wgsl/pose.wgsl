// SPDX-FileCopyrightText: 2026 Noise Factor LLC
// SPDX-License-Identifier: MIT

struct Uniforms {
    resolution: vec2f,
    time: f32,
    travel: f32,
    approach: f32,
    altitude: f32,
    heat: f32,
    glaze: f32,
    focus: f32,
    motes: f32,
}
@group(0) @binding(0) var<uniform> uniforms: Uniforms;

fn hashCell(p: vec2f) -> f32 {
    var h: u32 = (u32(i32(p.x))*1597334677u) ^ (u32(i32(p.y))*3812015801u);
    h = (h ^ (h >> 16u))*2246822519u;
    h = (h ^ (h >> 13u))*3266489917u;
    return f32(h ^ (h >> 16u)) * 2.32830643654e-10;
}




// Store the local frame and the surface key once per solid.
fn draw(pixel: vec2f) -> vec4f {
    var t: f32 = 6.28318530718*fract(uniforms.time);
    var g: f32 = floor(pixel.y/8.0);
    var j: f32 = floor(pixel.y)-g*8.0;
    var a: f32 = hashCell(vec2f(g,j));
    var side: f32 = 1.0-4.0*fract(g*0.5);
    var key: f32 = a;

    var center: vec3f = vec3f(0.0);
    var direction: vec3f = vec3f(0.0,1.0,0.0);
    var extent: vec3f = vec3f(0.0);
    var yaw: f32 = 0.0;
    key = 1.0;
    if (g<6.0) {
        var z: f32 = 1.791+g*2.671;
        var h: f32 = z*0.117;
        if (j<2.0) {
            center = vec3f(1.361+1.011*j,1.419+h,z+1.261);
            if (g==0.0 && j==0.0) { center.x = 2.27; }
            extent = vec3f(0.079,1.551,0.091);
        } else if (j<5.0) {
            center = vec3f(1.931,h+0.369+0.689*(j-2.0),z);
            extent = vec3f(0.471,0.047,1.337);
            if (g==0.0) { center.x = 2.131; extent.x = 0.241; }
        } else if (j==5.0) {
            center = vec3f(1.71,h+2.839,z);
            direction = vec3f(-0.43,1.0,0.0);
            extent = vec3f(0.989,0.097,1.361);
            key = 2.0;
        } else if (j==6.0) {
            center = vec3f(2.481,h+1.611,z);
            extent = vec3f(0.093,1.891,1.337);
        } else {
            center = vec3f(1.791,h+0.019,z);
            extent = vec3f(0.871,0.319,1.337);
            key = 3.0;
        }
    } else if (g==6.0) {
        var stackId: f32 = floor(j/4.0);
        var stage: f32 = j-4.0*stackId;
        var z: f32 = 9.761+5.971*stackId;
        var top: f32 = 4.951+0.117*z+0.811*stackId;
        var w: f32 = 0.451-0.079*stage;
        center = vec3f(-3.711-0.417*stackId,top-3.278+1.25*stage,z);
        extent = vec3f(w,0.629,w);
        if (stage==3.0) {
            center.y = top-0.089;
            extent = vec3f(0.399,0.089,0.399);
        }
        key = 3.0;
    } else {
        var id: f32 = g-7.0;
        var z: f32 = 16.819+3.971*id;
        var site: vec3f = vec3f((4.071-0.431*id)*side,0.117*z-0.21+id*0.471,z);
        if (j<2.0) {
            center = site+vec3f(0.0,0.911+1.411*j,0.0);
            extent = vec3f(2.631-0.411*j,1.411-0.31*j+(1.0-j)*0.451*id,1.871);
            key = 4.0;
        } else if (j<4.0) {
            var dir: f32 = 2.0*j-5.0;
            center = site+vec3f(dir*1.417,3.311,0.0);
            extent = vec3f(1.821,0.149,2.491);
            direction = vec3f(dir*0.437,1.0,0.0);
            key = 2.0;
        } else if (j<7.0) {
            center = site+vec3f((j-5.0)*1.719,1.491,-1.891);
            extent = vec3f(0.071,1.911,0.091);
        } else {
            center = site+vec3f(0.0,1.719,0.0);
            extent = vec3f(2.491,0.071,2.011);
            key = 2.0;
        }
    }

    var axis: vec3f = normalize(direction);
    var right: vec3f = normalize(cross(axis,vec3f(sin(yaw),0.0,cos(yaw))));
    var front: vec3f = cross(right,axis);
    if (pixel.x < 1.0) { return vec4f(center,key); }
    if (pixel.x < 2.0) { return vec4f(right,extent.x); }
    if (pixel.x < 3.0) { return vec4f(axis,extent.y); }
    return vec4f(front,extent.z);
}

@fragment
fn main(@builtin(position) pos: vec4f) -> @location(0) vec4f { return draw(pos.xy); }
