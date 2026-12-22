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
    energy: f32,
    transit: f32,
}
@group(0) @binding(0) var<uniform> uniforms: Uniforms;
@group(0) @binding(1) var fieldSampler: sampler;
@group(0) @binding(2) var vaporTex: texture_2d<f32>;
@group(0) @binding(3) var solarTex: texture_2d<f32>;

fn hashCell(p: vec2f) -> f32 {
    var h: u32 = (u32(i32(p.x))*1597334677u) ^ (u32(i32(p.y))*3812015801u);
    h = (h ^ (h >> 16u))*2246822519u;
    h = (h ^ (h >> 13u))*3266489917u;
    return f32(h ^ (h >> 16u)) * 2.32830643654e-10;
}

fn sat(a: f32) -> f32 { return clamp(a,0.0,1.0); }
fn sq(a: f32) -> f32 { return a*a; }
fn turn(p: vec2f, a: f32) -> vec2f {
    return p*cos(a)+vec2f(-p.y,p.x)*sin(a);
}
fn camera() -> vec3f {
    return vec3f(-0.437+0.73*(uniforms.travel-0.5),1.219+0.581*(uniforms.altitude-0.5),-1.39+2.31*(uniforms.approach-0.5));
}

fn viewRay(uv: vec2f) -> vec3f {
    var t: f32 = 6.28318530718*fract(uniforms.time);
    var tall: f32 = 1.0-smoothstep(0.641,1.47,uniforms.resolution.x/uniforms.resolution.y);
    var film: vec2f = (uv-vec2f(0.5))*uniforms.resolution/min(uniforms.resolution.y,uniforms.resolution.x*1.327);
    film = turn(film,0.013*sin(t));
    var yz: vec2f = turn(vec2f(film.y,0.973-0.127*tall),-0.149+0.061*(uniforms.altitude-0.5)+0.013*sin(t));
    var xz: vec2f = turn(vec2f(film.x,yz.y),0.079*(uniforms.travel-0.5)-0.071+0.27*tall);
    return normalize(vec3f(xz.x,yz.x,xz.y));
}
fn volumeAt(p: vec3f) -> vec2f {
    var q: vec3f = min(fract(p)*64.0,vec3f(63.99991));
    var z: f32 = floor(q.z);
    var tile: vec2f = vec2f(z-8.0*floor(z/8.0),floor(z/8.0));
    var coord: vec2f = q.xy+tile*65.0;
    let f = textureSampleLevel(vaporTex,fieldSampler,(coord+vec2f(0.5))/520.0,0.0);
    return mix(f.xz,f.yw,fract(q.z));
}
fn sun() -> vec3f { return normalize(vec3f(-0.42,0.28,1.0)); }
fn transmission(p: vec3f) -> f32 {
    var xy: vec2f = (p.xy-p.z*sun().xy/sun().z)/0.077+vec2f(255.5,127.5);
    if (min(xy.x,xy.y) < 0.0 || xy.x > 510.99 || xy.y > 254.99) { return 1.0; }
    var base: vec2i = vec2i(floor(xy));
    var f: vec2f = fract(xy);
    var z: vec4f = vec4f(textureLoad(solarTex,base,0).x,textureLoad(solarTex,base+vec2i(1,0),0).x,
                  textureLoad(solarTex,base+vec2i(0,1),0).x,textureLoad(solarTex,base+vec2i(1,1),0).x);
    var amount: vec4f = smoothstep(vec4f(-0.15),vec4f(0.36),vec4f(p.z)-z+vec4f(0.29));
    var light: f32 = mix(mix(amount.x,amount.y,f.x),mix(amount.z,amount.w,f.x),f.y);
    var border: f32 = min(min(xy.x,xy.y),min(511.0-xy.x,255.0-xy.y));
    return mix(1.0,light,smoothstep(0.0,19.0,border));
}
// Integrate steam between the railings, the bridge and the skyline.
// Each channel terminates at a different world-space distance.
fn draw(uv: vec2f) -> vec4f {
    var eye: vec3f = camera();
    var ray: vec3f = viewRay(uv);
    var u: f32 = fract(uniforms.time);
    var bins: vec4f = vec4f(0.0);
    for (var k: i32 = 0; k<3;k++) {
        var width: f32 = exp2(f32(k));
        for (var j: i32 = 0; j<5;j++) {
            var dist: f32 = 2.0+7.0*(width-1.0)+(f32(j)+0.5)*1.4*width;
            var p: vec3f = eye+ray*dist;
            var q: vec3f = p*vec3f(0.041,0.071,0.04);
            var field: vec2f = volumeAt(q-vec3f(u,u,0.0));
            var drag: f32 = 0.139*field.x+0.0058*field.y;
            var plume: vec2f = volumeAt(q*3.61+vec3f(drag)-vec3f(u,3.0*u,0.0));
            var rho: f32 = smoothstep(0.349,0.689,0.59*field.x+0.41*plume.x+0.0083*plume.y);
            var y: f32 = p.y;
            var low: f32 = exp(-0.61*abs(y-1.031+1.91*(field.x-0.5)));
            var burst: f32 = exp(-0.237*dot(p.xz-vec2f(-1.83,10.3),p.xz-vec2f(-1.83,10.3)));
            var hot: f32 = burst*exp(-0.41*abs(y-1.73));
            var shade: f32 = 0.391+0.739*transmission(p);
            var high: f32 = exp(-0.051*abs(y-4.17));
            bins[k] += rho*shade*(0.241*high+0.761*low+5.91*hot)*0.20;
        }
    }
    // Hot trackside vent with a cooler entrained outer rim.
    var mid: f32 = (11.71-eye.z)/max(0.01,ray.z);
    var anchor: vec3f = eye+mid*ray;
    var amount: f32 = 0.0;
    if (abs(anchor.x+1.241)<4.7 && anchor.y<6.39) {
        for (var j: i32 = 0; j<13; j++) {
            var p: vec3f = eye+(mid+(f32(j)-6.0)*0.31)*ray;
            var q: vec3f = p*vec3f(0.184,0.176,0.173);
            var curl: vec2f = volumeAt(q-vec3f(0.0,u,0.0));
            var y: f32 = p.y;
            var drag: f32 = 0.143*curl.x+0.0043*curl.y;
            var noise: vec2f = volumeAt(q*3.14+vec3f(drag)-vec3f(u,3.0*u,0.0));
            var v: f32 = 0.63*curl.x+0.37*noise.x+0.0071*noise.y;
            var bend: vec2f = vec2f(0.143*y+1.63*(curl.x-0.5),2.11*(noise.x-0.5));
            var d: f32 = length(p.xz-vec2f(-1.241,11.71)+bend);
            var radius: f32 = max(0.21,0.381+0.227*y);
            var core: f32 = exp(-sq(d/radius))*smoothstep(0.04,1.26,y)*(1.0-smoothstep(2.31,4.26,y));
            amount += core*smoothstep(0.367,0.663,v)*0.56;
        }
    }
    // Steam from the distant pressure stacks curls above the trestle.
    if (ray.x>0.101 && ray.y>0.106) {
        var dist: f32 = 86.0/max(ray.z,0.01);
        var pt: vec3f = eye+ray*dist;
        for (var j: i32 = 0; j<3; j++) {
            var f: f32 = f32(j);
            var h: f32 = pt.y-22.1-10.9*fract(0.781*f);
            var x: f32 = pt.x-31.1-16.01*f-0.269*h;
            if (h<0.0 || h>31.0 || abs(x)>17.0) { continue; }
            var wind: vec3f = pt*0.017-vec3f(u,u,0.0);
            var field: vec2f = volumeAt(wind);
            var drag: f32 = 0.181*field.x+0.0061*field.y;
            var fine: vec2f = volumeAt(pt*0.05423+vec3f(drag)+vec3f(-3.0*u,-3.0*u,u));
            var radius: f32 = 0.91+0.219*h;
            var chord: f32 = (x+13.31*(field.x-0.49))/radius;
            var fade: f32 = smoothstep(0.0,4.71,h)*(1.0-smoothstep(12.91,31.0,h));
            amount += exp(-sq(chord))*fade*smoothstep(0.317,0.71,0.69*field.x+0.31*fine.x);
        }
    }
    bins.w = amount;
    return bins;
}

@fragment
fn main(@location(0) uv: vec2f) -> @location(0) vec4f {
    return draw(vec2f(uv.x,1.0-uv.y));
}
