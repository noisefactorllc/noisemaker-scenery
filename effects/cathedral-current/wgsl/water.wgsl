// SPDX-FileCopyrightText: 2026 Noise Factor LLC
// SPDX-License-Identifier: MIT

struct Uniforms {
    resolution: vec2f,
    time: f32,
    travel: f32,
    approach: f32,
    altitude: f32,
    pulse: f32,
    tide: f32,
    radiance: f32,
    sunlight: f32,
    coral: f32,
    particles: f32,
    focus: f32,
}
@group(0) @binding(0) var<uniform> uniforms: Uniforms;

fn hashCell(p: vec2f) -> f32 {
    var h: u32 = (u32(i32(p.x))*1597334677u) ^ (u32(i32(p.y))*3812015801u);
    h = (h ^ (h >> 16u))*2246822519u;
    h = (h ^ (h >> 13u))*3266489917u;
    return f32(h ^ (h >> 16u))*2.32830643654e-10;
}

fn spin(p: vec2f, a: f32) -> vec2f {
    return vec2f(cos(a)*p.x-sin(a)*p.y,sin(a)*p.x+cos(a)*p.y);
}

fn noise2(p: vec2f) -> f32 {
    var i: vec2f = floor(p);
    var f: vec2f = fract(p);
    f = f*f*(vec2f(3.0)-2.0*f);
    return mix(mix(hashCell(i),hashCell(i+vec2f(1.0,0.0)),f.x),
               mix(hashCell(i+vec2f(0.0,1.0)),hashCell(i+vec2f(1.0)),f.x),f.y);
}


fn square(a: f32) -> f32 {
    return a*a;
}

fn centered(pixel: vec2f) -> vec2f {
    return (pixel-0.5*uniforms.resolution)/uniforms.resolution.y*max(1.0,1.16*uniforms.resolution.y/uniforms.resolution.x);
}

fn eyeShift() -> vec2f {
    return vec2f(1.65*(uniforms.travel-0.5),0.58*(uniforms.altitude-0.5));
}

// Refraction patterns on the underside of the waves and their projected light.
fn waveField(p: vec2f, t: f32) -> f32 {
    var drift: vec2f = vec2f(0.45*sin(t),0.74*cos(t));
    var w: f32 = noise2(p+drift);
    w += 0.44*noise2(2.2*p+vec2f(0.0,w)-drift);
    w += 0.18*noise2(5.8*p+vec2f(w)-0.7*drift);
    return w;
}

fn draw(pixel: vec2f) -> vec4f {
    var t: f32 = 6.2831853*fract(uniforms.time);
    var p: vec2f = centered(pixel);
    var cam: vec2f = eyeShift();
    var source: vec2f = vec2f(0.32-0.08*cam.x,0.6);
    var d: vec2f = p-source;
    var bright: f32 = exp(-3.8*length(d));
    var fog: f32 = noise2(3.7*p+0.14*cam+0.43*vec2f(cos(t),sin(t)));
    var c: vec3f = vec3f(0.0008,0.004,0.023)+vec3f(0.0015,0.03,0.105)*(0.43+fog)*smoothstep(-0.45,0.4,p.y);
    c += vec3f(0.014,0.31,0.53)*bright;
    // Compress the upper field smoothly in portrait crops so both
    // perspective projections stay below the water plane.
    var elevation: f32 = min(p.y,0.5)+0.18*(1.0-exp(-max(0.0,p.y-0.5)/0.18));
    var ray: f32 = (p.x-source.x)/(0.96-elevation);
    var f: f32 = 0.0;
    for (var i: i32 = 0; i<4; i++) {
        var k: f32 = f32(i);
        var q: vec2f = vec2f((ray+0.2*k+0.05*cam.x)*(4.6+3.1*k),k*4.5+0.38*sin(t+k));
        var w: f32 = waveField(q,t);
        f += square(max(0.0,w-0.45))+0.25*exp(-31.0*abs(w-0.83));
    }
    c += vec3f(0.058,0.64,0.87)*f*(0.094+1.84*bright)*smoothstep(-0.35,0.51,p.y);
    var q: vec2f = vec2f(2.3*p.x,1.2)/(0.74-elevation)+0.23*cam;
    var ripples: f32 = waveField(q*1.8,t);
    var shine: f32 = 0.04+0.22*ripples+exp(-21.0*abs(ripples-0.69))+exp(-43.0*abs(ripples-1.08));
    c += smoothstep(0.21,0.51,p.y)*vec3f(0.12,0.83,1.15)*shine*bright*7.0;
    // Nested caustic folds sweep through the upper water. The same
    // projection is sampled by the bell's grazing reflection.
    if (p.y>0.085) {
        var lens: f32 = ripples+0.21*sin(q.x*5.41+1.8*q.y+2.0*t)+0.094*cos(q.y*6.6-q.x*2.1+t);
        var cell: f32 = min(abs(lens-0.64),abs(lens-0.99));
        var line: f32 = exp(-24.0*cell)+0.35*exp(-8.0*cell);
        var flash: f32 = square(smoothstep(0.085,0.48,p.y))*(0.29+bright*1.95);
        c += vec3f(0.071,0.81,0.92)*flash*line;
    }
    c *= 0.43+0.98*uniforms.sunlight;
    for (var i: i32 = 0; i<3; i++) {
        var k: f32 = f32(i);
        var x: f32 = p.x+cam.x*(0.06+0.043*k);
        var distanceY: f32 = p.y+0.24+0.097*k+cam.y*0.11;
        var ridge: f32 = (noise2(vec2f(x*4.5,2.8*k))-0.35)*0.24;
        ridge += (noise2(vec2f(x*13.9,0.6*k))-0.65)*0.077+noise2(vec2f(x*133.0,k))*0.035;
        ridge += 0.079*abs(x);
        var blue: vec3f = vec3f(0.002,0.041,0.094)*(1.1-0.43*k)*(0.45+bright+0.65*fog);
        var summit: f32 = distanceY-ridge;
        var rim: f32 = exp(-46.0*abs(summit));
        blue += vec3f(0.005,0.083,0.113)*rim*(0.19+0.48*fog+0.67*bright)*uniforms.sunlight;
        c = mix(c,blue,1.0-smoothstep(0.0,0.016,summit));
    }
    return vec4f(c,100.0);
}

@fragment
fn main(@builtin(position) pos: vec4f) -> @location(0) vec4f { return draw(pos.xy); }
