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



fn sat(a: f32) -> f32 { return clamp(a,0.0,1.0); }

fn turnTime() -> f32 { return fract(uniforms.time)*6.28318530718; }
fn gradeY(z: f32) -> f32 { return 0.117*z; }
fn camera() -> vec3f {
    var t: f32 = turnTime();
    var z: f32 = -0.107+1.317*(uniforms.approach-0.5)+0.113*sin(2.0*t);
    return vec3f(0.517+0.651*(uniforms.travel-0.5),1.117+0.411*(uniforms.altitude-0.5)+gradeY(z),z);
}

// Radiused split timber, pot handles and autumn branches in camera space.
fn draw(pixel: vec2f) -> vec4f {
    var groupId: i32 = i32(pixel.y)/2;
    var i: i32 = i32(pixel.x);
    var k: f32 = f32(i);
    var g: f32 = f32(groupId);
    var v: f32 = floor(pixel.y)-2.0*g;
    var t: f32 = turnTime();
    var a: f32 = hashCell(vec2f(k,g));
    var b: f32 = hashCell(vec2f(k,g+43.0));
    var c: f32 = hashCell(vec2f(k,g+91.0));
    var r: f32 = 0.0;
    var p: vec3f = vec3f(0.0);
    if (groupId==0) {
        if (i<24) {
            var angle: f32 = ((k+v)/24.0-0.5)*4.89;
            p = vec3f(1.439,1.191,2.041)+vec3f(0.191*sin(angle),0.213*cos(angle),-0.037*sin(angle));
            r = 0.0341;
        } else {
            var u: f32 = f32((i-24)%14);
            var pile: f32 = floor((k-24.0)/14.0);
            var z: f32 = 5.597+3.371*pile+(f32(i32(u)%3)-1.0)*0.181;
            var layer: f32 = floor(u/3.0);
            p = vec3f(-1.84+0.691*v+0.179*c-0.053*layer,gradeY(z)+0.099+layer*0.151+v*0.061*(a-0.821),z+0.13*(b-0.5)*v);
            r = 0.069+0.031*a;
        }
    } else if (groupId<3) {
        var unit: f32 = f32(i%10);
        var block: f32 = floor(k/10.0);
        var z: f32 = 2.891+block*2.671;
        if (groupId==1) {
            p = vec3f(2.551-1.771*v,2.739+0.117*(z-1.10)+v*(-0.737)-0.047*sin(3.14159*v),z-unit*0.261);
            p.y += 0.371;
            r = 0.057;
            if (block>=6.0) {
                var slot: f32 = 1.0+floor(unit/2.0);
                var rackZ: f32 = 1.791+slot*2.671;
                var span: f32 = 1.214-2.428*(unit-2.0*floor(unit/2.0));
                var shelf: f32 = 0.369+0.689*(block-5.0);
                p = vec3f(2.389-0.211*v,0.117*rackZ+shelf-0.361*(1.0-v),rackZ+span);
                r = 0.031;
            }
        } else {
            var house: f32 = floor(k/20.0);
            var rid: f32 = f32(i%10)-4.5;
            var side: f32 = 1.0-4.0*fract((house+7.0)*0.5);
            var slope: f32 = -1.0+f32((i%20)/10)*2.0;
            var z: f32 = 16.819+3.971*house;
            var ridge: f32 = (4.071-0.431*house)*side;
            var h: f32 = 0.117*z-0.21+house*0.471;
            var span: f32 = rid*0.311;
            p = vec3f(ridge+slope*(1.417+span),h+3.171-0.437*span,z-2.23+4.51*v);
            r = 0.071;
        }
    } else if (groupId<11) {
        // A fork carries many short sprays. The gust displacement is shared at each joint.
        var u: f32 = (g-3.0)/8.0;
        var base: vec3f = vec3f(2.611,1.191,6.261);
        var elbow: vec3f = vec3f(1.413,3.891,6.391);
        var aim: vec3f = vec3f(-0.947+2.161*u,3.611+0.631*u,5.371+1.21*cos(16.371*u));
        var unit: f32 = floor((k-2.0)/13.0);
        var branch: vec3f = mix(elbow,aim,0.511+unit*0.091);
        var tip: vec3f = branch+vec3f(0.319*cos(unit*11.71+g)-0.197,0.331*sin(unit*3.91+g),0.431*cos(unit+g));
        if (i==0) {
            p = mix(base,elbow,v);
            r = 0.171-0.071*v;
        } else if (i==1) {
            p = mix(elbow,aim,v);
            r = 0.071-0.049*v;
        } else if ((i-2)%13==0) {
            p = mix(branch,tip,v);
            r = 0.026-0.021*v;
        } else {
            p = mix(branch,tip,0.191+0.811*a)+v*vec3f(0.259*cos(b*6.28),0.367*(c-0.617),0.271*sin(b*6.28));
            r = mix(0.019,0.053,v)*(0.631+0.431*b);
        }
        var wave: f32 = 0.071*sin(t*2.0+p.z*1.711)+0.042*sin(t*3.0+p.x*2.361);
        p.x += wave*sat((2.61-p.x)*0.711);
    } else {
        var z: f32 = 1.471+8.311*a;
        var x: f32 = mix(0.731,1.291,c);
        if (i%2==0) { x = -1.681+0.891*c; }
        p = vec3f(x+v*0.133*cos(k),gradeY(z)+0.051,z+v*0.133*sin(k));
        r = 0.016+0.019*b;
    }
    return vec4f(p-camera(),r);
}

@fragment
fn main(@builtin(position) pos: vec4f) -> @location(0) vec4f { return draw(pos.xy); }
