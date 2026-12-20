// SPDX-FileCopyrightText: 2026 Noise Factor LLC
// SPDX-License-Identifier: MIT

struct Uniforms {
    resolution: vec2f,
    time: f32,
    travel: f32,
    approach: f32,
    altitude: f32,
    turquoise: f32,
    sunlight: f32,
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
    var g: f32 = floor(pixel.y/16.0);
    var j: f32 = floor(pixel.y)-g*16.0;
    var seed: f32 = hashCell(vec2f(g,17.0));
    var a: f32 = hashCell(vec2f(g,j));
    var b: f32 = hashCell(vec2f(g,j+23.0));
    var c: f32 = hashCell(vec2f(g,j+45.0));
    var side: f32 = 1.0-4.0*fract(g*0.5);
    var key: f32 = a;

    var center: vec3f = vec3f(0.0);
    var direction: vec3f = vec3f(0.0,1.0,0.0);
    var yaw: f32 = 0.0;
    var extent: vec3f = vec3f(0.0);
    key = 1.0;
    if (g<9.0) {
        var tier: f32 = floor(g/3.0);
        var k: f32 = g-tier*3.0;
        var z: f32 = 16.731+2.141*k;
        var y: f32 = 3.211*tier;
        var lane: f32 = floor(j/3.0)-1.5;
        var stage: f32 = j-3.0*floor(j/3.0);
        center = vec3f(lane*2.526,y+0.951,z+0.051);
        extent = vec3f(0.121,0.971,0.19);
        if (stage==1.0) {
            center.y = y+0.171;
            extent = vec3f(0.267,0.191,0.311);
        } else if (stage==2.0) {
            center.y = y+1.881;
            extent = vec3f(0.249,0.281,0.291);
        }
        if (j==12.0) {
            center = vec3f(0.0,y+3.111,z+0.911);
            extent = vec3f(4.141,0.101,1.479);
        } else if (j==13.0) {
            center = vec3f(0.0,y+2.967,z+0.891);
            extent = vec3f(3.979,0.057,1.239);
        } else if (j==14.0) {
            center = vec3f(0.0,y+3.279,z+0.871);
            extent = vec3f(4.031,0.077,1.311);
        } else if (j==15.0) {
            center = vec3f(0.0,y+3.701,z-0.391);
            extent = vec3f(3.971,0.047,0.061);
        }
    } else if (g<12.0) {
        var tier: f32 = g-9.0;
        center = vec3f((j-7.5)*0.521,3.531+3.211*tier,16.341);
        extent = vec3f(0.053,0.219,0.063);
        if (i32(j)%5==0) { extent.x=0.117; }
        key = 3.0;
    } else if (g==12.0) {
        var level: f32 = floor(j/8.0);
        var id: f32 = j-8.0*level;
        center = vec3f(-3.817,1.171+id*0.271+2.117*level,3.791);
        extent = vec3f(0.171,0.191,0.231);
        if (id==0.0 || id>5.0) { extent += vec3f(0.071,0.0,0.077); }
        yaw = 0.319;
    } else if (g==13.0) {
        var level: f32 = floor(j/8.0);
        var id: f32 = min(5.0,j-8.0*level);
        center = vec3f((2.0*level-1.0)*(5.471+floor(id/2.0)*1.191),2.931+floor(id/2.0)*2.691,10.0);
        extent = vec3f(0.131,0.081,11.19);
        if (i32(j)%2==1) { center.y -= 0.161; extent.x=0.103; }
    } else if (g==14.0) {
        center = vec3f(0.211,3.961,3.891);
        extent = vec3f(4.271,0.131,0.181);
        if (j==1.0) {
            center = vec3f(4.179,1.921,3.891);
            extent = vec3f(0.161,1.931,0.191);
        } else if (j>1.0) {
            var side: f32 = 2.0*floor((j-2.0)/7.0)-1.0;
            var k: f32 = f32(i32(j-2.0)%7);
            center = vec3f(0.187+side*(3.891-0.099*k),3.141+0.109*k,3.891);
            extent = vec3f(0.271+0.101*k,0.059,0.271);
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
