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
@group(0) @binding(1) var bedTex: texture_2d<f32>;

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

fn sat(a: f32) -> f32 { return clamp(a,0.0,1.0); }
fn sq(a: f32) -> f32 { return a*a; }
fn turn(p: vec2f, a: f32) -> vec2f {
    return p*cos(a)+vec2f(-p.y,p.x)*sin(a);
}

fn turnTime() -> f32 { return fract(uniforms.time)*6.28318530718; }
fn bell(x: f32) -> f32 { return exp(-x*x); }
fn gradeY(z: f32) -> f32 { return 0.117*z; }
fn camera() -> vec3f {
    var t: f32 = turnTime();
    var z: f32 = -0.041+0.79*(uniforms.approach-0.5)+0.071*sin(2.0*t);
    return vec3f(0.503+0.399*(uniforms.travel-0.5),1.213+0.371*(uniforms.altitude-0.5)+gradeY(z),z);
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
            p = vec3f(1.373,1.308,2.261)+vec3f(0.207*sin(angle),0.273*cos(angle),-0.037*sin(angle));
            r = 0.0341;
        } else {
            var u: f32 = f32((i-24)%14);
            var pile: f32 = floor((k-24.0)/14.0);
            var z: f32 = 5.147+3.371*pile+(f32(i32(u)%3)-1.0)*0.181;
            var layer: f32 = floor(u/3.0);
            p = vec3f(-1.811+0.71*v+0.391*(c-0.317)-0.041*layer,gradeY(z)+0.071+layer*0.153+v*(0.11*(a-0.631)-0.019*layer)+0.057*c,z+0.171*(b-0.5)*v);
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
            var ridge: f32 = (4.471-0.29*house)*side;
            var h: f32 = 0.117*z+0.41+house*0.631;
            var span: f32 = rid*0.311;
            p = vec3f(ridge+slope*(1.417+span),h+3.47-0.437*span,z-2.23+4.51*v);
            r = 0.071;
        }
    } else if (groupId<11) {
        // A fork carries many short sprays. The gust displacement is shared at each joint.
        var u: f32 = (g-3.0)/8.0;
        var base: vec3f = vec3f(2.611,1.191,6.261);
        var elbow: vec3f = vec3f(1.413,3.891,6.391);
        var aim: vec3f = vec3f(-0.591+2.311*u,3.817+0.671*u,5.911+1.691*cos(16.371*u));
        var unit: f32 = floor((k-2.0)/13.0);
        var branch: vec3f = mix(elbow,aim,0.537+unit*0.091);
        var tip: vec3f = branch+vec3f(0.319*cos(unit*11.71+g)-0.197,0.331*sin(unit*3.91+g),0.431*cos(unit+g));
        if (i==0) {
            p = mix(base,elbow,v);
            r = 0.137-0.071*v;
        } else if (i==1) {
            p = mix(elbow,aim,v);
            r = 0.051-0.041*v;
        } else if ((i-2)%13==0) {
            p = mix(branch,tip,v);
            r = 0.026-0.021*v;
        } else {
            p = mix(branch,tip,0.191+0.803*a)+v*vec3f(0.177*cos(b*6.28),0.211*(c-0.617),0.173*sin(b*6.28));
            r = 0.119;
        }
        var wave: f32 = 0.071*sin(t*2.0+p.z*1.711)+0.042*sin(t*3.0+p.x*2.361);
        p.x += wave*sat((2.61-p.x)*0.711);
    } else {
        var z: f32 = 1.471+7.311*a;
        var x: f32 = mix(0.331,0.791,c);
        if (i%2==0) { x = -1.517+0.891*c; }
        if (i<4) { x = 0.989+0.097*c; z = 1.11+1.31*a; }
        var len: f32 = 0.107+0.081*b;
        var vein: vec2f = vec2f(cos(k),sin(k))*len;
        var loc: vec2f = vec2f(x,z)+(v-0.5)*vein;
        var cell: vec2i = vec2i(floor(loc*vec2f(80.0,48.0)+vec2f(192.5,0.5)));
        var base: f32 = textureLoad(bedTex,cell,0).x+gradeY(loc.y)+0.0091;
        if (i<4) { base = 0.6221; }
        p = vec3f(loc.x,base,loc.y);
        var there: vec2f = vec2f(x,z)+(0.5-v)*vein;
        var other: vec2i = vec2i(floor(there*vec2f(80.0,48.0)+vec2f(192.5,0.5)));
        var diff: f32 = textureLoad(bedTex,other,0).x+gradeY(there.y)+0.0091-base;
        if (i<4) { diff = 0.0; }
        r = 0.43*length(vec2f(len,diff));
    }
    return vec4f(p-camera(),r);
}

@fragment
fn main(@builtin(position) pos: vec4f) -> @location(0) vec4f { return draw(pos.xy); }
