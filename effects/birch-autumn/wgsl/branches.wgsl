// SPDX-FileCopyrightText: 2026 Noise Factor LLC
// SPDX-License-Identifier: MIT

struct Uniforms {
    resolution: vec2f,
    time: f32,
    travel: f32,
    drift: f32,
    altitude: f32,
    canopy: f32,
    sunbeams: f32,
    leaves: f32,
    mist: f32,
    warmth: f32,
}
@group(0) @binding(0) var<uniform> uniforms: Uniforms;
@group(0) @binding(1) var rootTex: texture_2d<f32>;

const TAU: f32 = 6.28318530718;
const PERIOD_Z: f32 = 32.0;

fn hash21(p: vec2f) -> f32 {
    var h: u32 = (u32(i32(floor(p.x*71.0+4.0)))*1597334677u) ^ (u32(i32(floor(p.y*83.0+3.0)))*3812015801u);
    h = (h^(h>>16u))*2246822519u;
    h = (h^(h>>13u))*3266489917u;
    return f32(h^(h>>16u))*2.32830643654e-10;
}

fn trail(z: f32) -> f32 {
    var a: f32 = z*TAU/PERIOD_Z;
    return 1.66*sin(a-0.16)-0.691*cos(2.0*a+0.62)+0.236*cos(3.0*a+0.74);
}
fn walker() -> vec3f {
    var z: f32 = PERIOD_Z*fract(uniforms.travel);
    var t: f32 = TAU*fract(uniforms.time);
    var x: f32 = trail(z)+1.18*(uniforms.drift-0.5)+0.045*sin(2.0*t);
    return vec3f(x,1.371+0.051*cos(3.0*t)+0.67*(uniforms.altitude-0.5),z);
}

// The same lean defines the visible silver stem and its light-space projection.
fn axis(plant: vec4f) -> vec3f {
    var k: vec2f = plant.xz*vec2f(1.0,0.0)+vec2f(0.0,plant.w*53.0);
    return vec3f(0.147*(hash21(k)-0.5),1.0,0.123*(hash21(k+vec2f(7.3))-0.5));
}

// Tapered pieces describe each path-side birch. Outlying
// trees keep the same stem and subdivide less in the distant crowns.
fn draw(pixel: vec2f) -> vec4f {
    var id: i32 = i32(pixel.x)+1536*(i32(pixel.y)/2);
    var s: i32 = id%64;
    var station: i32 = id/128-3;
    var row: i32 = i32(floor(walker().z*0.5))+station;
    var rank: i32 = 0;
    if (s>=32) { rank = 1+(s-32)/8; s = s%8; }
    var side: i32 = (id/64)%2;
    var slot: i32 = 2*rank+side;
    var ring: i32 = (row+16)%16;
    var plant: vec4f = textureLoad(rootTex,vec2i(slot,ring),0);
    var root: vec3f = plant.xyz+vec3f(0.0,0.0,2.0*f32(row-ring));
    var seed: vec2f = vec2f(f32(slot),f32(ring));
    var a: f32 = hash21(seed+vec2f(9.53));
    var b: f32 = hash21(seed+vec2f(11.29));
    var c: f32 = hash21(seed+vec2f(16.97));
    var lean: vec3f = axis(plant);
    var h: f32 = 3.17+2.34*b;
    var base: vec3f = root+0.94*lean;
    var elbow: vec3f = root+h*lean;
    var fork: vec3f = elbow+lean*(1.39+1.56*a)+vec3f(0.53*(b-0.5),0.0,0.38*(a-0.5));
    var head: vec3f = fork+lean*(2.19+1.93*c)+vec3f(0.86*(c-0.5),0.0,0.72*(b-0.5));
    var start: vec3f = root;
    var end: vec3f = base;
    var r: f32 = plant.w;
    var r0: f32 = r*1.76;
    var r1: f32 = r;
    if (s==1) {
        start = base;
        end = elbow;
        r0 = r;
        r1 = r*0.813;
    } else if (s==2) {
        start = elbow;
        end = fork;
        r0 = r*0.82;
        r1 = r*0.54;
    } else if (s==3) {
        start = fork;
        end = head;
        r0 = r*0.55;
        r1 = r*0.16;
    } else if (s>=4 && s<8 && rank==0) {
        var rot: f32 = 1.571*f32(s)+6.28*c;
        start = mix(root,base,0.553+0.093*cos(rot));
        end = root+vec3f(0.492*cos(rot),0.13+0.083*sin(rot),0.463*sin(rot));
        r0 = r*0.44;
        r1 = r*0.161;
    } else if (s>=4) {
        var branch: i32 = (s-8)/3;
        var depth: i32 = s%3;
        if (rank==0) { depth = (s-8)%3; }
        else { branch = s-4; depth = 0; }
        var f: f32 = f32(branch);
        seed += vec2f(7.37*f,5.73*f);
        var j: f32 = hash21(seed+vec2f(1.36));
        var k: f32 = hash21(seed+vec2f(7.38));
        var angle: f32 = 2.39996*f+5.67*a;
        var v: vec3f = vec3f(cos(angle),0.558+0.598*j,sin(angle));
        start = mix(elbow,fork,(f+k)*0.15);
        if (rank==0 && branch>=6) { start = mix(fork,head,0.28+0.52*k); }
        var knee: vec3f = start+v*(0.73+0.83*k);
        if (rank!=0) { knee += vec3f(0.0,0.16,0.0); }
        end = knee;
        r0 = r*(0.198+0.174*j);
        r1 = r0*0.49;
        if (depth>0) {
            var yaw: f32 = angle+(f32(depth)-1.52)*(0.37+1.17*j);
            start = knee;
            var slope: f32 = v.y*0.61+0.47*(k-0.52)-0.46*f32(depth-1);
            end = start+vec3f(cos(yaw),slope,sin(yaw))*(0.69+0.33*j);
            r0 = r1;
            r1 = r0*0.21;
        }
    }
    if (i32(pixel.y)%2==0) { return vec4f(start,r0); }
    return vec4f(end,r1);
}

@fragment
fn main(@builtin(position) pos: vec4f) -> @location(0) vec4f { return draw(pos.xy); }
