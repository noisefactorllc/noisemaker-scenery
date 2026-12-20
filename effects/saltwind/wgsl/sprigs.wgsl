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
@group(0) @binding(1) var townTex: texture_2d<f32>;

fn hashCell(p: vec2f) -> f32 {
    var h: u32 = (u32(i32(p.x))*1597334677u) ^ (u32(i32(p.y))*3812015801u);
    h = (h ^ (h >> 16u))*2246822519u;
    h = (h ^ (h >> 13u))*3266489917u;
    return f32(h ^ (h >> 16u)) * 2.32830643654e-10;
}



fn sat(a: f32) -> f32 { return clamp(a,0.0,1.0); }
fn sq(a: f32) -> f32 { return a*a; }

fn wave() -> f32 { return 6.28318530718*fract(uniforms.time); }
fn camera() -> vec3f {
    var t: f32 = wave();
    return vec3f(0.63*(uniforms.travel-0.5)+0.077*sin(2.0*t),1.671+0.471*(uniforms.altitude-0.5)-0.17*(uniforms.approach-0.5),1.811*(uniforms.approach-0.5));
}

fn trunk(id: f32, u: f32) -> vec3f {
    var root: f32 = 3.531+4.111*id;
    var z: f32 = root+0.113*sin(17.0*u+id)+0.391*u*u;
    var x: f32 = 1.077-0.171*u-0.11*cos(11.47*u+id);
    return vec3f(x,3.191*u-0.391-0.47*id,z);
}

fn branch(layer: f32, u: f32) -> vec3f {
    var t: f32 = wave();
    var id: f32 = max(0.0,floor(layer/8.0)-2.0);
    var az: f32 = layer*2.399+0.371*cos(t+layer*7.3);
    var h: f32 = 0.69+0.271*hashCell(vec2f(layer,73.0));
    var a: vec3f = trunk(id,h);
    var b: vec3f = vec3f(0.971+0.31*sin(az),2.491+0.39*sin(1.71*layer)-0.471*id,3.977+1.217*cos(az)+4.111*id);
    var curve: vec3f = vec3f(0.071*sin(az*3.1+u*5.1),0.13*cos(az+u*2.1),0.061*sin(az));
    return mix(a,b,u)+u*(1.0-u)*3.71*curve;
}
// Tangled flowering thyrses growing from twisting branches and terrace pots.
fn draw(pixel: vec2f) -> vec4f {
    var i: i32 = i32(pixel.x);
    var k: f32 = f32(i);
    var bundle: i32 = i/80;
    var groupId: f32 = f32(bundle);
    var j: f32 = f32(i%80);
    var a: f32 = hashCell(vec2f(k,71.0));
    var b: f32 = hashCell(vec2f(k,113.0));
    var c: f32 = hashCell(vec2f(k,49.0));
    var r: f32 = hashCell(vec2f(floor(k/10.0),91.0));
    var u: f32 = fract(j*0.1);
    var t: f32 = wave();
    var key: f32 = 0.0;
    var p: vec3f = vec3f(0.0);
    var e: vec3f = vec3f(0.0);
    if (bundle<7) {
        var layer: f32 = floor(k/10.0);
        var az: f32 = layer*2.399+0.371*cos(t+layer*7.3);
        var x: f32 = 0.971+0.31*sin(az);
        var y: f32 = 2.571+0.39*sin(1.71*layer)-0.611*sq(u);
        var z: f32 = 3.911+1.217*cos(az)+0.211*u;
        var size: f32 = 0.043+0.053*a;
        if (bundle>=3 && bundle<5) {
            var h: f32 = groupId-2.0;
            y -= 0.471*h;
            z += h*4.111;
        } else if (bundle>=5) {
            var id: f32 = floor((k-400.0)/20.0);
            x = -3.719-0.83*id+0.591*sin(az);
            y = -1.071+0.37*r-0.111*id;
            z = 7.771+id*2.711;
            var bed: vec3f = textureLoad(townTex,vec2i(136+i32(id),0),0).xyz+camera();
            x = bed.x+0.43*sin(az);
            y = bed.y+0.11+0.113*sin(az);
            z = bed.z-0.371;
            size *= 1.917;
        }
        var stem: f32 = 0.39+0.217*r;
        var offset: vec3f = vec3f(0.171*(b-0.5),0.171*(c-0.5),0.217*(a-0.5));
        offset += vec3f(0.11*u*cos(az),stem*(u-0.33),0.171*u*sin(az));
        offset += 0.071*u*vec3f(sin(t+layer),cos(2.0*t+az),sin(t*3.0+layer));
        p = vec3f(x,y,z)+offset;
        e = vec3f(1.0,0.79+0.31*c,0.911+0.31*b)*size;
        key = 0.01+0.971*sat(0.59*r+0.41*b);
    } else if (bundle==7) {
        var id: f32 = floor(j/20.0);
        var v: f32 = fract(j/20.0);
        var q: vec3f = trunk(id,v);
        var next: vec3f = trunk(id,v+0.05);
        p = 0.5*(q+next);
        e = abs(q-next)*0.5+vec3f(0.061-0.031*v);
        key = 1.0+id*0.21;
    } else if (bundle==8) {
        if (j<36.0) {
            var id: f32 = floor(j/12.0);
            var part: i32 = i32(j)%12;
            var middle: vec3f = vec3f(-1.21+id*0.731,-1.373,9.631+0.231*id);
            if (part<4) {
                p = middle+vec3f(0.191*(2.0*f32(part%2)-1.0),0.221,0.171*(f32(part/2)*2.0-1.0));
                e = vec3f(0.023,0.221,0.023);
            } else if (part<6) {
                p = middle+vec3f(0.191*(2.0*f32(part%2)-1.0),0.671,0.171);
                e = vec3f(0.023,0.27,0.023);
            } else if (part<9) {
                p = middle+vec3f(0.0,0.431,-0.131+0.131*f32(part-6));
                e = vec3f(0.231,0.031,0.061);
            } else {
                p = middle+vec3f(0.0,0.691+0.103*f32(part-9),0.171);
                e = vec3f(0.217,0.033,0.017);
            }
            key = 2.0;
        } else if (j<41.0) {
            p = vec3f(-0.481,-0.713,9.131);
            e = vec3f(0.731,0.037,0.331);
            if (j>36.0) {
                p = vec3f(-0.481+0.619*(f32(i%2)*2.0-1.0),-1.033,8.891+0.49*floor((j-37.0)*0.5));
                e = vec3f(0.037,0.369,0.037);
            }
            key = 3.0;
        } else if (j<64.0) {
            p = vec3f(-0.211,0.349,8.471+(j-41.0)*0.137);
            e = vec3f(2.199,0.027,0.057);
            key = 3.0;
        } else {
            var id: f32 = floor((j-64.0)/4.0);
            var offset: f32 = 4.101+id*4.111;
            var side: f32 = 2.0*f32(i%2)-1.0;
            p = vec3f(1.19,1.011-0.37*id,offset+0.51*side);
            e = vec3f(0.051,0.67,0.19);
            key = 2.0;
            if ((i/2)%2==1) {
                p = vec3f(1.221,1.011-0.37*id+0.623*side,offset);
                e = vec3f(0.079,0.051,0.381);
                key=4.0;
            }
        }
    }
    if (i>=720) {
        var layer: f32 = floor(f32(i-720)/4.0);
        var w: f32 = 0.25*f32(i%4);
        var start: vec3f = branch(layer,w);
        var tip: vec3f = branch(layer,w+0.25);
        p = (start+tip)*0.5;
        e = abs(start-tip)*0.5+vec3f(0.021-0.011*w);
        key = 1.0;
    }
    if (pixel.y<1.0) { return vec4f(p-camera(),key); }
    return vec4f(e,a);
}

@fragment
fn main(@builtin(position) pos: vec4f) -> @location(0) vec4f { return draw(pos.xy); }
