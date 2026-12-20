// SPDX-FileCopyrightText: 2026 Noise Factor LLC
// SPDX-License-Identifier: MIT

struct Uniforms {
    resolution: vec2f,
    time: f32,
    travel: f32,
    approach: f32,
    altitude: f32,
    veil: f32,
    motes: f32,
    focus: f32,
    wind: f32,
    ember: f32,
}
@group(0) @binding(0) var<uniform> uniforms: Uniforms;
@group(0) @binding(1) var fieldTex: texture_2d<f32>;
@group(0) @binding(2) var lobesTex: texture_2d<f32>;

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

fn sat(a: f32) -> f32 { return clamp(a,0.0,1.0); }
fn sq(a: f32) -> f32 { return a*a; }
fn turn(p: vec2f, a: f32) -> vec2f {
    return p*cos(a)+vec2f(-p.y,p.x)*sin(a);
}

fn camera() -> vec3f {
    var phase: f32 = 6.28318530718*fract(uniforms.time);
    return vec3f(0.823*(uniforms.travel-0.5)+0.127*sin(phase),0.933+0.274*uniforms.altitude+0.21*sq(uniforms.approach),1.071*(uniforms.approach-0.5));
}

fn viewRay(uv: vec2f) -> vec3f {
    var film: vec2f = (uv-vec2f(0.5))*uniforms.resolution/min(uniforms.resolution.y,uniforms.resolution.x*1.24);
    var phase: f32 = 6.28318530718*fract(uniforms.time);
    film = turn(film,0.029*uniforms.wind*sin(2.0*phase+0.64));
    var yz: vec2f = turn(vec2f(film.y,0.946),0.046+0.061*uniforms.approach);
    var xz: vec2f = turn(vec2f(film.x,yz.y),0.087*sin(phase+0.48));
    return normalize(vec3f(xz.x,yz.x,xz.y));
}

fn bell(x: f32) -> f32 { return exp(-x*x); }
fn tau() -> f32 { return 6.28318530718*fract(uniforms.time); }

fn sundir() -> vec3f { return normalize(vec3f(-0.032,0.366,1.0)); }

fn cloudNoise(p: vec3f) -> f32 {
    var f: vec3f = fract(p);
    f = f*f*(vec3f(3.0)-2.0*f);
    var cell: vec2f = floor(p.xy)+floor(p.z)*vec2f(17.0,7.0);
    cell -= vec2f(128.0,16.0)*floor(cell/vec2f(128.0,16.0));
    var i: vec2i = vec2i(cell);
    var a: vec2f = mix(textureLoad(fieldTex,i,0).xy,textureLoad(fieldTex,i+vec2i(1,0),0).xy,f.x);
    var b: vec2f = mix(textureLoad(fieldTex,i+vec2i(0,1),0).xy,textureLoad(fieldTex,i+vec2i(1),0).xy,f.x);
    var pair: vec2f = mix(a,b,f.y);
    return mix(pair.x,pair.y,f.z);
}
fn density(p: vec3f, level: i32) -> f32 {
    var h: f32 = p.y-0.043;
    var x: f32 = p.x-0.066-h*0.571-0.011*sin(16.0*h+tau());
    var z: f32 = p.z-1.0+0.055*h;
    var width: f32 = 0.082+0.49*h;
    var r: f32 = length(vec2f(0.83*x,1.127*z))/max(0.043,width);
    if (r>1.54 || h< -0.032 || h>4.0) { return 0.0; }
    // Rising lobes expand along a logarithmic path. The lower billows
    // feed the shadowed core while the upper eddies roll into the wind.
    var height: f32 = max(h,0.0)+0.143;
    var cycle: f32 = 4.53*log(height/0.143)-3.0*fract(uniforms.time);
    var volume: f32 = 0.0;
    var offset: i32 = i32(floor(cycle))+6;
    for (var l: i32 = -1; l<=2; l++) {
        var core: vec4f = textureLoad(lobesTex,vec2i(offset+l,0),0);
        var d: vec3f = (vec3f(x,height,z)-core.xyz)*core.w;
        var w: f32 = length(d*vec3f(1.04,1.13,1.18));
        var piece: f32 = 1.0-smoothstep(0.11,0.359,w);
        var fin: vec3f = d-textureLoad(lobesTex,vec2i(offset+l,1),0).xyz;
        var edge: f32 = 1.0-smoothstep(0.068,0.221,length(fin));
        volume = max(volume,max(piece,edge));
    }
    var q: vec3f = vec3f(14.0*(x+0.421*h),18.4*h-16.0*fract(uniforms.time),13.2*z);
    var billow: f32 = cloudNoise(q);
    var coverage: f32 = 0.027+0.217*uniforms.veil+0.691*volume-0.182*r+0.789*(billow-0.42);
    if (level>0) {
        var roll: vec3f = 2.0*q+vec3f(6.7,8.51,5.31)+vec3f(billow*1.83);
        var tuft: f32 = cloudNoise(roll);
        coverage += 0.389*(tuft-0.51);
        if (level>1) {
            var fringe: vec3f = 2.0*roll-vec3f(2.0*tuft);
            coverage += 0.204*(cloudNoise(fringe)-0.53)+0.093*(cloudNoise(fringe*2.0)-0.5);
        }
    }
    return smoothstep(0.192,0.633,coverage)*smoothstep(-0.032,0.024,h)*(1.0-smoothstep(1.31,1.54,r));
}
fn draw(uv: vec2f) -> vec4f {
    var ray: vec3f = viewRay(uv);
    var eye: vec3f = camera()/49.0;
    var sun: vec3f = sundir();
    var t: f32 = tau();
    var cosine: f32 = sat(dot(ray,sun));
    var disk: f32 = length(ray-sun);
    var through: f32 = 1.0;
    var smoke: vec3f = vec3f(0.0);
    var z0: f32 = 0.661;
    var stepZ: f32 = 0.0176;
    var jitter: f32 = 0.127+0.746*hashCell(floor(uv*uniforms.resolution));
    if (ray.y>0.0) {
        for (var j: i32 = 0; j<38; j++) {
            var z: f32 = z0+(f32(j)+jitter)*stepZ;
            var p: vec3f = eye+ray*((z-eye.z)/ray.z);
            var d: f32 = density(p,2);
            if (d<=0.0002) { continue; }
            var side: vec3f = normalize(sun+vec3f(-1.021,0.553,-0.891));
            var shade: f32 = 1.09*density(p+side*0.025,1)+1.77*density(p+side*0.068,1)+1.31*density(p+side*0.163,0);
            var sunward: f32 = exp(-0.874*shade)*(0.63+0.331*pow(cosine,11.0));
            var scatter: f32 = 1.0-exp(-stepZ*93.0*d/ray.z);
            var cloud: vec3f = vec3f(0.089,0.09,0.112)*(0.41+0.74*d)+sunward*vec3f(0.83,0.767,0.738)*(1.0-0.701*d);
            cloud += vec3f(0.626,0.101,0.013)*uniforms.ember*bell(19.0*(p.y-0.054))*(1.0-d);
            smoke += through*scatter*cloud;
            through *= 1.0-scatter;
            if (through<0.008) { break; }
        }
    }
    var wisp: f32 = fbm(ray.xy*6.71+vec2f(cos(t)*0.213,sin(t)*0.167));
    var haze: f32 = fbm(ray.xy*16.1+vec2f(wisp)+vec2f(cos(t),sin(t))*0.539);
    var sky: vec3f = mix(vec3f(0.087,0.104,0.127),vec3f(0.639,0.654,0.68),sat(0.781*wisp+0.421*haze));
    sky += vec3f(1.0,0.818,0.704)*(0.26*exp(-4.81*disk)+0.63*exp(-22.0*disk)+2.71*(1.0-smoothstep(0.026,0.032,disk)));
    sky *= 0.742+0.471*haze;
    return vec4f(smoke+sky*through,through);
}

@fragment
fn main(@location(0) uv: vec2f) -> @location(0) vec4f {
    return draw(vec2f(uv.x,1.0-uv.y));
}
