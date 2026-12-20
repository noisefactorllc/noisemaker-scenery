// SPDX-FileCopyrightText: 2026 Noise Factor LLC
// SPDX-License-Identifier: MIT

struct Uniforms {
    resolution: vec2f,
    time: f32,
    travel: f32,
    approach: f32,
    altitude: f32,
    fill: f32,
    pressure: f32,
    lamps: f32,
    weather: f32,
    focus: f32,
    motes: f32,
}
@group(0) @binding(0) var<uniform> uniforms: Uniforms;
@group(0) @binding(1) var stoneTex: texture_2d<f32>;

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

fn fbm(q: vec2f) -> f32 {
    var p: vec2f = q;
    var a: f32 = 0.51;
    var v: f32 = 0.0;
    for (var i: i32 = 0; i < 6; i++) {
        v += a*noise2(p);
        p = vec2f(1.63*p.x-1.25*p.y,1.25*p.x+1.63*p.y)+vec2f(8.31,3.17);
        a *= 0.5;
    }
    return v;
}

fn sq(a: f32) -> f32 { return a*a; }

fn tide() -> f32 { return 6.28318530718*fract(uniforms.time); }
fn bell(x: f32) -> f32 { return exp(-x*x); }
fn camera() -> vec3f {
    var t: f32 = tide();
    return vec3f(-2.041+0.981*(uniforms.travel-0.5)+0.171*cos(t),2.061+0.571*(uniforms.altitude-0.5),0.19+1.919*(uniforms.approach-0.5));
}

// Atmospheric panorama projected onto a plane behind the lock.
// Wind-driven ragged cloud deck, hanging valley fog and independently carved ridges.
fn crags(q: vec2f) -> f32 {
    var st: vec2f = abs(fract(q*0.043)*2.0-vec2f(1.0));
    var field: vec4f = textureLoad(stoneTex,vec2i(st*767.99),0);
    return 0.87*field.x+0.131*field.y;
}
fn ridge(x: f32, i: f32) -> f32 {
    var n: f32 = crags(vec2f(x*4.31,71.1*i+11.31));
    var cut: f32 = abs(x-0.379+0.061*sin(13.11*i));
    var m: f32 = 0.17+0.161*smoothstep(0.0,0.59,cut)+0.049*sin(7.11*x+2.4*i);
    return m+0.087-0.033*i+0.131*(n-0.511)+0.031*(noise2(vec2f(x*71.71,i))-0.5);
}
fn draw(pixel: vec2f) -> vec4f {
    var st: vec2f = pixel/vec2f(1440.0,360.0);
    var x: f32 = -1.091+2.911*st.x;
    var y: f32 = st.y*0.891;
    var t: f32 = tide();
    var wind: vec2f = vec2f(sin(t),cos(t));
    var glow: f32 = bell((x-0.417)*4.17)*bell((y-0.331)*31.1);
    var alpenglow: f32 = bell(11.71*(y-0.311))*bell(2.171*(x-0.37));
    var light: vec3f = vec3f(0.69,0.251,0.119)*alpenglow+vec3f(1.171,0.439,0.141)*glow;
    var c: vec3f = vec3f(0.087,0.159,0.319)+light;
    var uv: vec2f = vec2f(x*6.37,y*27.19)+wind*0.179;
    var clouds: f32 = fbm(uv+vec2f(0.31*noise2(uv*2.0)));
    var cover: f32 = smoothstep(0.291,0.547,clouds+2.11*(y-0.39));
    var blush: f32 = bell((y-0.301+0.009*(clouds-0.41))*51.31)*bell((x-0.411)*4.73);
    light += vec3f(1.11,0.541,0.131)*blush;
    cover *= 1.0-0.931*blush;
    var storm: vec3f = vec3f(0.111,0.19,0.36)*sq(1.11-clouds);
    c = mix(c,storm+0.071*light,cover);
    for (var k: i32 = 0; k<6; k++) {
        var i: f32 = f32(k);
        var q: f32 = x+camera().x*(0.001+0.0011*i);
        var peak: f32 = ridge(q,i);
        var dz: f32 = peak-y;
        var snow: f32 = smoothstep(0.32,0.519,y)*smoothstep(0.619,0.751,crags(vec2f(q*37.11,y*37.39))+dz*0.117);
        var detail: f32 = crags(vec2f(q*19.71+0.47*i,y*6.91)+vec2f(0.53*dz));
        var hill: vec3f = vec3f(0.107,0.177,0.319)*(0.371+detail*0.63)*exp(-0.41*i);
        hill += vec3f(0.241,0.391,0.511)*snow;
        if (k>=3) { dz += 0.011*noise2(vec2f(q*317.17,i)); }
        c = mix(c,hill,smoothstep(-0.001,0.001,dz));
        var wisp: f32 = crags(vec2f(q*6.31+13.71*i,y*71.39)+wind*0.371);
        var veil: f32 = bell(43.1*(dz-0.057-0.077*(wisp-0.5)))*smoothstep(0.329,0.73,wisp);
        c += vec3f(0.079,0.123,0.219)*veil;
        var bank: f32 = bell((y-0.271+0.023*i+0.037*(wisp-0.51))*61.0);
        c += vec3f(0.027,0.057,0.091)*bank*wisp;
    }
    return vec4f(c,1.0);
}

@fragment
fn main(@builtin(position) pos: vec4f) -> @location(0) vec4f { return draw(pos.xy); }
