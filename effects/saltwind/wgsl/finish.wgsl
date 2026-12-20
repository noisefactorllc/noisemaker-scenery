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
@group(0) @binding(1) var worldTex: texture_2d<f32>;
@group(0) @binding(2) var sprigsTex: texture_2d<f32>;
@group(0) @binding(3) var sprigBinsTex: texture_2d<f32>;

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

fn wave() -> f32 { return 6.28318530718*fract(uniforms.time); }
fn gauss(x: f32) -> f32 { return exp(-x*x); }
fn camera() -> vec3f {
    var t: f32 = wave();
    return vec3f(0.63*(uniforms.travel-0.5)+0.077*sin(2.0*t),1.671+0.471*(uniforms.altitude-0.5)-0.17*(uniforms.approach-0.5),1.811*(uniforms.approach-0.5));
}
fn viewRay(uv: vec2f) -> vec3f {
    var film: vec2f = (uv-vec2f(0.5))*uniforms.resolution/min(uniforms.resolution.y,1.31*uniforms.resolution.x);
    var narrow: f32 = 1.0-smoothstep(0.7,1.47,uniforms.resolution.x/uniforms.resolution.y);
    var t: f32 = wave();
    var p: vec2f = turn(film,0.009*cos(2.0*t));
    var yz: vec2f = turn(vec2f(p.y,1.021-0.111*narrow),0.021+0.037*sin(t-0.9)-0.063*narrow);
    var xz: vec2f = turn(vec2f(p.x,yz.y),0.217+0.019*cos(t)+0.051*sin(2.0*t)-0.101*narrow);
    return normalize(vec3f(xz.x,yz.x,xz.y));
}
fn windmill(k: i32) -> vec3f {
    if (k==0) { return vec3f(-0.971,0.119,16.1); }
    if (k==1) { return vec3f(-9.131,-0.93,27.1); }
    return vec3f(-19.1,-2.47,40.1);
}
fn sunshine() -> vec3f { return normalize(vec3f(-0.831,0.479,-0.331)); }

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
fn terraces(ray: vec3f, scene: vec4f) -> vec4f {
    var slope: vec2f = ray.xy/(abs(ray.xy)+vec2f(max(0.00001,ray.z)));
    var tile: vec2i = clamp(vec2i(floor((slope+vec2f(1.0))*vec2f(32.0,24.0))),vec2i(0),vec2i(63,47));
    var z: f32 = scene.a;
    var best: i32 = -1;
    var n: vec3f = vec3f(0.0);
    var hit: vec3f = vec3f(0.0);
    var tag: f32 = 0.0;
    var varA: f32 = 0.0;
    var inv: vec3f = vec3f(1.0)/(ray+vec3f(0.00000001));
    for (var g: i32 = 0; g<11; g++) {
        var words: vec4f = textureLoad(sprigBinsTex,tile+vec2i(g*64,0),0);
        if (dot(words,vec4f(1.0))<0.5) { continue; }
        for (var i: i32 = 0; i<4; i++) {
            var bits: u32 = u32(words[i]);
            for (var j: i32 = 0; j<20; j++) {
                if (bits==0u) { break; }
                var k: i32 = g*80+20*i+i32(bitcast<u32>(f32(bits & (~bits+1u)))>>23u)-127;
                bits = bits & (bits-1u);
                var o: vec4f = textureLoad(sprigsTex,vec2i(k,0),0);
                var e: vec4f = textureLoad(sprigsTex,vec2i(k,1),0);
                if (o.z-e.z>z) { continue; }
                var dist: f32 = 0.0;
                var normal: vec3f = vec3f(0.0);
                var coord: vec3f = vec3f(0.0);
                if (g<7) {
                    var a: vec3f = o.xyz/e.xyz;
                    var b: vec3f = ray/e.xyz;
                    var v: f32 = 1.0/dot(b,b);
                    var mid: f32 = dot(a,b)*v;
                    var foot: vec3f = mid*b-a;
                    var phase: f32 = 0.0;
                    if (dot(foot.xy,foot.xy)>0.00001) { phase=atan2(foot.y,foot.x); }
                    var lobe: f32 = 0.53+0.47*cos(3.0*phase+13.71*e.w);
                    var disc: f32 = 0.271+0.711*lobe-dot(foot,foot);
                    if (disc<=0.0) { continue; }
                    dist = mid-sqrt(disc*v)*0.53;
                    if (dist>=z) { continue; }
                    coord = foot;
                    normal = normalize(foot-ray*(0.39+0.41*lobe)+vec3f(0.141*cos(phase*3.0)));
                } else if (g==7 || g>=9) {
                    var id: f32 = floor(f32(k-560)/20.0);
                    var u: f32 = f32(k%20)*0.05;
                    var a: vec3f = trunk(id,u)-camera();
                    var b: vec3f = trunk(id,u+0.05)-camera();
                    var radius: f32 = 0.061-0.031*u;
                    if (g>=9) {
                        var layer: f32 = floor(f32(k-720)/4.0);
                        var w: f32 = 0.25*f32(k%4);
                        a = branch(layer,w)-camera();
                        b = branch(layer,w+0.25)-camera();
                        radius=0.021-0.011*w;
                    }
                    var dir: vec3f = b-a;
                    var axis: vec3f = dir-ray*dot(dir,ray);
                    var along: f32 = sat(-dot(a,axis)/max(0.00001,dot(axis,axis)));
                    var p: vec3f = mix(a,b,along);
                    var q: vec3f = ray*dot(ray,p)-p;
                    var disc: f32 = radius*radius-dot(q,q);
                    if (disc<0.0) { continue; }
                    dist = dot(ray,p)-sqrt(disc);
                    normal = normalize(ray*dist-p);
                    coord = q;
                } else {
                    var lo: vec3f = (o.xyz-e.xyz)*inv;
                    var hi: vec3f = (o.xyz+e.xyz)*inv;
                    var entry: vec3f = min(lo,hi);
                    var leave: vec3f = max(lo,hi);
                    dist = max(entry.x,max(entry.y,entry.z));
                    if (dist>min(leave.x,min(leave.y,leave.z))) { continue; }
                    coord = ray*dist-o.xyz;
                    normal = normalize(sign(coord)*step(vec3f(dist-0.00001),entry)+vec3f(0.000001));
                }
                if (dist>=z || dist<=0.011) { continue; }
                best=k;
                hit=coord;
                n=normal;
                z=dist;
                tag=o.w;
                varA=e.w;
            }
        }
    }
    if (best<0) { return scene; }
    var p: vec3f = camera()+ray*z;
    var light: f32 = sat(dot(n,sunshine()));
    var bark: f32 = noise2(vec2f(p.x+p.z,p.y)*vec2f(97.31,21.17));
    var c: vec3f = vec3f(0.171,0.077,0.031)*(0.371+0.811*bark);
    if (best<560) {
        var flower: f32 = smoothstep(0.47,0.61,tag+0.23*(uniforms.flowers-0.57));
        c = mix(vec3f(0.081,0.117,0.009),vec3f(0.991,0.003,0.177),flower);
        var y: f32 = dot(hit,hit);
        c *= (0.219+0.911*sq(varA)+0.49*y)*(0.711+0.71*bark);
        c += vec3f(0.91,0.301,0.051)*gauss(y*73.0)*flower;
        c += vec3f(0.21,0.011,0.039)*flower*sq(sat(y));
    } else if (tag==2.0) {
        c=vec3f(0.017,0.147,0.391)*(0.491+0.71*bark);
        if (best>=704) {
            var slat: f32 = fract(p.y*11.91);
            c *= 0.41+0.711*smoothstep(0.11,0.23,slat);
            c += vec3f(0.11,0.21,0.31)*(1.0-smoothstep(0.0,0.19,slat));
        }
    } else if (tag==3.0) {
        c=vec3f(0.431,0.231,0.077)*(0.417+bark);
    } else if (tag==4.0) {
        c=vec3f(0.91,0.81,0.61);
    }
    var sun: vec3f = vec3f(2.491,1.79,1.19)*light*uniforms.sunlight;
    return vec4f(c*(sun+vec3f(0.237,0.271,0.431)),z);
}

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
fn sails(ray: vec3f, scene: vec4f, k: i32) -> vec4f {
    var id: f32 = f32(k);
    var t: f32 = wave();
    var yaw: f32 = 0.673+0.119*sin(id*3.71);
    var axis: vec3f = vec3f(-sin(yaw),0.0,-cos(yaw));
    var across: vec3f = vec3f(cos(yaw),0.0,-sin(yaw));
    var hub: vec3f = windmill(k)+vec3f(0.0,3.691,0.0)+2.41*axis;
    var facing: f32 = dot(ray,axis);
    if (facing>=-0.0031) { return scene; }
    var z: f32 = dot(hub-camera(),axis)/facing;
    if (z<0.0 || z>=scene.a) { return scene; }
    var p: vec3f = camera()+z*ray-hub;
    var radius: f32 = 3.337;
    var q: vec2f = vec2f(dot(p,across),p.y)/radius;
    var r: f32 = length(q);
    if (r>1.031) { return scene; }
    var angle: f32 = (1.0+step(0.5,id))*t+0.47*id+0.891*uniforms.wind+0.113*sin(t*3.0+id);
    var u: vec2f = turn(q,-angle);
    var bearing: f32 = 0.0;
    if (r>0.0001) { bearing=atan2(u.y,u.x); }
    var sector: f32 = floor(bearing/0.523598776);
    var v: vec2f = turn(u,-sector*0.523598776);
    var spar: f32 = min(v.y,0.5*v.x-0.8660254*v.y);
    var size: f32 = z/(radius*min(uniforms.resolution.x,uniforms.resolution.y));
    var rim: f32 = 0.949-v.x-0.26794919*v.y;
    var beam: f32 = 0.0061+0.0051*(1.0-r);
    var timber: f32 = 1.0-smoothstep(beam,beam+size,spar);
    var roping: f32 = 1.0-smoothstep(0.0017,0.0017+size,abs(rim));
    var rope: f32 = roping*(0.39+0.61*sat(0.0031/size));
    var fibre: f32 = noise2(v*vec2f(21.71,117.0));
    var span: f32 = 0.419*(v.x-0.117);
    var sag: f32 = sin(3.14159265*sat((v.x-0.191)*1.31));
    var bow: f32 = sag*(0.041+0.011*sin(t*3.0+2.617993878*sector));
    var edge: f32 = min(v.y-0.011,span-v.y-bow);
    var hem: f32 = min(edge,rim-0.037-bow);
    var stay: f32 = min(abs(v.y-0.469*(v.x-0.051)),abs(v.y-0.073*(v.x-0.117)));
    rope = max(rope,(1.0-smoothstep(0.0011,0.0011+size,stay))*0.69);
    var cloth: f32 = smoothstep(-size,size,hem);
    var panel: f32 = sat(v.y/max(0.011,span));
    var crease: f32 = 0.31*sq(cos(13.71*panel+bow*13.0));
    var sail: vec3f = vec3f(2.711,1.431,0.781)*(0.49+crease+fibre*0.391);
    sail *= 0.63+0.37*smoothstep(0.0,0.023,hem);
    var wood: vec3f = vec3f(0.37,0.147,0.043)*(0.571+fibre);
    var center: f32 = 1.0-smoothstep(0.057,0.067+size,r);
    if (r<0.073) { wood *= 0.331+0.57*step(0.23,fract(r*41.0)); }
    var color: vec3f = mix(scene.rgb,sail,cloth);
    color = mix(color,wood,max(max(rope,timber),center));
    return vec4f(color,mix(scene.a,z,step(0.51,max(max(rope,timber),max(center,cloth)))));
}
fn draw(uv: vec2f) -> vec4f {
    var color: vec4f = textureLoad(worldTex,vec2i(uv*vec2f(textureDimensions(worldTex,0))),0);
    var ray: vec3f = viewRay(uv);
    color=terraces(ray,color);
    for (var k: i32 = 2; k>=0; k--) { color = sails(ray,color,k); }
    var grain: f32 = (hashCell(floor(uniforms.resolution*uv))-0.5)*0.013;
    return vec4f(clamp(expose(color.rgb)+vec3f(grain),vec3f(0.0),vec3f(1.0)),1.0);
}

@fragment
fn main(@location(0) uv: vec2f) -> @location(0) vec4f {
    return draw(vec2f(uv.x,1.0-uv.y));
}
