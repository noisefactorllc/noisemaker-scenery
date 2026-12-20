// SPDX-FileCopyrightText: 2026 Noise Factor LLC
// SPDX-License-Identifier: MIT

struct Uniforms {
    resolution: vec2f,
    time: f32,
    travel: f32,
    approach: f32,
    altitude: f32,
    sunlight: f32,
    flowers: f32,
    wind: f32,
    clouds: f32,
    chop: f32,
}
@group(0) @binding(0) var<uniform> uniforms: Uniforms;

fn hashCell(p: vec2f) -> f32 {
    var h: u32 = (u32(i32(p.x))*1597334677u) ^ (u32(i32(p.y))*3812015801u);
    h = (h ^ (h >> 16u))*2246822519u;
    h = (h ^ (h >> 13u))*3266489917u;
    return f32(h ^ (h >> 16u)) * 2.32830643654e-10;
}




fn wave() -> f32 { return 6.28318530718*fract(uniforms.time); }
fn camera() -> vec3f {
    var t: f32 = wave();
    return vec3f(0.63*(uniforms.travel-0.5)+0.077*sin(2.0*t),1.671+0.471*(uniforms.altitude-0.5)-0.17*(uniforms.approach-0.5),1.811*(uniforms.approach-0.5));
}
fn windmill(k: i32) -> vec3f {
    if (k==0) { return vec3f(-0.971,0.119,16.1); }
    if (k==1) { return vec3f(-9.131,-0.93,27.1); }
    return vec3f(-19.1,-2.47,40.1);
}
fn side(z: f32) -> f32 { return -2.91-0.591*z+0.971*sin(0.391*z); }

// Offset landings and stepped foundations follow the falling headland.
fn draw(pixel: vec2f) -> vec4f {
    var i: i32 = i32(pixel.x);
    var n: f32 = f32(i);
    var a: f32 = hashCell(vec2f(n,11.0));
    var b: f32 = hashCell(vec2f(n,21.0));
    var c: f32 = hashCell(vec2f(n,37.0));
    var p: vec3f = vec3f(0.0);
    var e: vec3f = vec3f(1.0);
    var kind: f32 = 0.0;
    if (i<20) {
        p = vec3f(0.21,-1.317-0.089*n,-2.1+0.551*n);
        e = vec3f(1.71,1.581,0.281);
    } else if (i<30) {
        var k: f32 = n-20.0;
        p = vec3f(-1.117+0.071*cos(k),-0.219-0.177*k,-1.81+1.102*k);
        e = vec3f(0.221+0.021*c,1.193+0.037*a,0.559);
        kind = 1.0;
    } else if (i<35) {
        var k: f32 = n-30.0;
        p = vec3f(3.751+0.37*b,-1.49-0.611*k,2.751+k*4.111);
        e = vec3f(2.371+0.39*b,4.531+0.79*a,2.091);
        kind = 2.0;
    } else if (i<41) {
        var j: i32 = (i-35)/2;
        p = windmill(j);
        if (i%2==1) {
            p.y += 1.811;
            e = vec3f(2.051,2.891,2.051);
            kind = 3.0;
        } else {
            p.y += 5.431;
            e = vec3f(2.183,0.75,2.183);
            kind = 4.0;
        }
    } else if (i<44) {
        p = windmill(i-41)+vec3f(0.0,-4.0,1.0);
        e = vec3f(3.117,4.0,5.171);
        kind = 5.0;
    } else if (i<80) {
        var k: f32 = f32((i-44)/3);
        var row: f32 = f32((i-44)%3);
        var z: f32 = 6.91+3.47*k+1.617*row+0.91*b;
        var x: f32 = side(z)+2.337+2.651*row+0.39*a;
        var roof: f32 = -3.491+row*1.071+1.419*b-0.051*z;
        if (i==44) { x = -3.811; roof = -2.171; }
        if (i==45) { x = -2.791; roof = -1.671; }
        if (i==46) { x = 0.441; z = 10.41; roof = -1.38; }
        p = vec3f(x,roof-3.71,z);
        e = vec3f(1.319+0.71*c,3.71,1.51+0.79*a);
        kind = 2.0;
        if (i==46) { kind=0.0; }
    } else if (i<96) {
        var k: f32 = n-80.0;
        var z: f32 = 1.841+3.13*k;
        var x: f32 = side(z)+1.391;
        var y: f32 = -2.211+0.931*a-0.031*z;
        p = vec3f(x,y-3.71,z);
        e = vec3f(3.111+0.79*b,3.71,2.371+0.31*c);
        kind = 6.0;
    } else if (i<100) {
        var k: f32 = n-96.0;
        p = vec3f(1.117,-0.271-0.391*k,3.441+2.731*k);
        e = vec3f(0.41,0.51,0.419);
        kind = 1.0;
    } else if (i<104) {
        var k: f32 = n-100.0;
        p = vec3f(1.079,0.613-0.391*k,3.441+2.731*k);
        e = vec3f(0.279,0.379,0.279);
        kind = 7.0;
    } else if (i<110) {
        var k: f32 = n-104.0;
        p = vec3f(-2.231+k*0.801,0.241,10.011);
        e = vec3f(0.071,0.077,1.611);
        kind = 8.0;
    } else if (i<114) {
        p = vec3f(-2.231+4.011*f32(i%2),-0.571,8.511+2.971*f32((i-110)/2));
        e = vec3f(0.063,0.87,0.061);
        kind = 8.0;
    } else if (i<116) {
        p = vec3f(-0.211,0.191,8.511+2.971*f32(i%2));
        e = vec3f(2.241,0.071,0.081);
        kind = 8.0;
    } else if (i<136) {
        var k: f32 = f32((i-116)/5);
        var f: f32 = f32((i-116)%5);
        var z: f32 = 4.171+4.311*k;
        p = vec3f(1.079+0.23*(b-0.5)+0.119*sin(wave()+n),2.237+0.23*f-0.417*k,z-1.517+0.541*f);
        e = vec3f(0.237+0.17*a,0.219+0.14*b,0.271+0.11*c);
        kind = 9.0;
    } else {
        var j: i32 = (i-136)%24+44;
        var k: f32 = f32((j-44)/3);
        var row: f32 = f32((j-44)%3);
        var z: f32 = 7.13+3.47*k+1.617*row;
        p = vec3f(side(z)+0.141+2.771*row,-3.391+row*1.071+1.419*hashCell(vec2f(f32(j),21.0))-0.051*z,z);
        if (j<47) { p = vec3f(-2.671+0.117*n-16.117,-1.37,8.71+0.131*n-17.79); }
        e = vec3f(0.671+0.417*a,0.531+0.221*b,0.671+0.511*c);
        kind = 9.0;
    }
    if (pixel.y<1.0) { return vec4f(p-camera(),kind); }
    return vec4f(e,a);
}

@fragment
fn main(@builtin(position) pos: vec4f) -> @location(0) vec4f { return draw(pos.xy); }
