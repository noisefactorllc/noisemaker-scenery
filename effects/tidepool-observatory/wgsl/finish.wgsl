// SPDX-FileCopyrightText: 2026 Noise Factor LLC
// SPDX-License-Identifier: MIT

struct Uniforms {
    resolution: vec2f,
    time: f32,
    travel: f32,
    approach: f32,
    altitude: f32,
    revolve: f32,
    tide: f32,
    basalt: f32,
    rain: f32,
    patina: f32,
    ember: f32,
    storm: f32,
}
@group(0) @binding(0) var<uniform> uniforms: Uniforms;
@group(0) @binding(1) var worldTex: texture_2d<f32>;
@group(0) @binding(2) var reefTex: texture_2d<f32>;
@group(0) @binding(3) var maskTex: texture_2d<f32>;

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

fn tauTime() -> f32 { return 6.28318530718*fract(uniforms.time); }
fn bell(x: f32) -> f32 { return exp(-x*x); }
fn camera() -> vec3f {
    var t: f32 = tauTime();
    return vec3f(1.671*(uniforms.travel-0.5)+0.091*cos(2.0*t),0.461+0.417*uniforms.altitude+0.037*sin(2.0*t),1.191*(uniforms.approach-0.5));
}
fn viewRay(uv: vec2f) -> vec3f {
    var t: f32 = tauTime();
    var narrow: f32 = 1.0-smoothstep(0.69,1.47,uniforms.resolution.x/uniforms.resolution.y);
    var film: vec2f = (uv-vec2f(0.5))*uniforms.resolution/min(uniforms.resolution.y,uniforms.resolution.x*1.231);
    var yz: vec2f = turn(vec2f(film.y,1.091-0.041*narrow),-0.059-0.011*cos(2.0*t)-0.11*narrow);
    var xz: vec2f = turn(vec2f(film.x,yz.y),0.181*(uniforms.travel-0.5)-0.133*narrow);
    return normalize(vec3f(xz.x,yz.x,xz.y));
}
fn center() -> vec3f { return vec3f(1.391,2.493,7.931); }
fn solar() -> vec3f { return normalize(vec3f(-0.649,0.057,1.0)); }
fn seaLevel() -> f32 { return 0.079*(uniforms.tide-0.5)+0.013*sin(tauTime()*2.0); }

fn expose(c: vec3f) -> vec3f {
    var light: vec3f = max(c,vec3f(0.0));
    var peak: f32 = max(light.r,max(light.g,light.b));
    var y: f32 = dot(light,vec3f(0.24,0.68,0.08));
    var hot: f32 = smoothstep(1.2,6.0,y);
    var x: vec3f = mix(light,vec3f(y),0.26*hot);
    var film: vec3f = x*(x+vec3f(0.046))/(x*(x+vec3f(0.25))+vec3f(0.32));
    var colorGain: vec3f = light*((peak+0.065)/(peak*(peak+0.29)+0.28));
    return sqrt(mix(film,colorGain,0.22-0.17*hot));
}

fn reef(eye: vec3f, ray: vec3f, scene: vec4f) -> vec3f {
    var closest: f32 = scene.a;
    var slope: vec2f = ray.xy/(abs(ray.xy)+vec2f(max(0.00001,ray.z)));
    var tile: vec2i = clamp(vec2i(floor((slope+vec2f(1.0))*vec2f(26.0,21.0))),vec2i(0),vec2i(51,41));
    var winner: i32 = -1;
    var along: f32 = 0.0;
    var n: vec3f = vec3f(0.0);
    for (var g: i32 = 0; g<16; g++) {
        var words: vec4f = textureLoad(maskTex,tile+vec2i(g*52,0),0);
        if (dot(words,vec4f(1.0))<0.5) { continue; }
        for (var i: i32 = 0; i<4; i++) {
            var bits: u32 = u32(words[i]);
            for (var j: i32 = 0; j<20; j++) {
                if (bits==0u) { break; }
                var k: i32 = g*80+i*20+i32(bitcast<u32>(f32(bits & (~bits+1u)))>>23u)-127;
                bits=bits&(bits-1u);
                var o: vec4f = textureLoad(reefTex,vec2i(k,0),0);
                var a: vec4f = textureLoad(reefTex,vec2i(k,1),0);
                if (o.z>eye.z+ray.z*closest+0.17) { continue; }
                var p: vec3f = eye-o.xyz;
                var scale: f32 = o.w/a.w-1.0;
                var u: vec3f = p+a.xyz*(scale*dot(p,a.xyz));
                var v: vec3f = ray+a.xyz*(scale*dot(ray,a.xyz));
                var h: f32 = 1.0/dot(v,v);
                var m: f32 = -dot(u,v)*h;
                var foot: vec3f = u+m*v;
                var disc: f32 = sq(o.w)-dot(foot,foot);
                if (disc<=0.0) { continue; }
                var t: f32 = m-sqrt(disc*h);
                if (t<0.0 || t>=closest) { continue; }
                winner=k;
                closest=t;
                var pos: vec3f = u+t*v;
                along=dot(a.xyz,pos)/o.w;
                n=normalize(pos+a.xyz*(scale*dot(a.xyz,pos)));
            }
        }
    }
    if (winner<0) { return scene.rgb; }
    var p: vec3f = eye+closest*ray;
    var r: vec3f = reflect(ray,n);
    var g: vec3f = normalize(center()-p);
    var kind: f32 = textureLoad(reefTex,vec2i(winner,2),0).w;
    var wet: f32 = 0.57+0.43*noise2(p.xz*79.0);
    var lamp: f32 = pow(sat(dot(g,r)),29.0);
    var stripe: f32 = 0.79+0.21*cos(along*37.3);
    var glow: f32 = bell((r.y-0.57)*11.11)*sq(wet);
    var c: vec3f = vec3f(0.017,0.021,0.057)*stripe+vec3f(0.231,0.311,0.491)*glow;
    if (kind==1.0) {
        var lip: f32 = 1.0-smoothstep(0.731,0.911,along);
        c = vec3f(0.517,0.419,0.319)*lip*(0.31+0.69*sat(n.y))*stripe*wet;
    }
    if (kind==2.0) {
        c = vec3f(0.01,0.317,0.71)*sq(sat(along+0.171))*(0.73+0.31*cos(2.0*tauTime()+p.z*4.71));
    }
    c += vec3f(2.171,0.719,0.111)*lamp*uniforms.ember;
    c += vec3f(0.311,0.179,0.137)*bell(length(r-solar())*5.11);
    var water: f32 = 1.0-smoothstep(0.0,0.051,p.y-seaLevel());
    c += vec3f(0.013,0.047,0.091)*water;
    return c*wet*(0.511+0.49*sat(along+0.371));
}

fn draw(uv: vec2f) -> vec4f {
    var c: vec4f = textureLoad(worldTex,vec2i(uv*vec2f(textureDimensions(worldTex,0))),0);
    var eye: vec3f = camera();
    var ray: vec3f = viewRay(uv);
    var shell: vec3f = reef(eye,ray,c);
    var line: vec3f = center()-eye;
    var t: f32 = dot(ray,line);
    var radial: f32 = length(line-ray*t);
    var glow: f32 = exp(-3.91*radial)*smoothstep(t-2.1,t-0.217,c.a);
    shell += vec3f(0.37,0.139,0.017)*glow*uniforms.ember;
    var grit: f32 = hashCell(floor(uv*uniforms.resolution))-0.5;
    return vec4f(clamp(expose(shell)+vec3f(grit*0.011),vec3f(0.0),vec3f(1.0)),1.0);
}

@fragment
fn main(@location(0) uv: vec2f) -> @location(0) vec4f {
    return draw(vec2f(uv.x,1.0-uv.y));
}
