// SPDX-FileCopyrightText: 2026 Noise Factor LLC
// SPDX-License-Identifier: MIT

struct Uniforms {
    resolution: vec2f,
    time: f32,
    travel: f32,
    approach: f32,
    altitude: f32,
    bloom: f32,
    fracture: f32,
    fissure: f32,
    power: f32,
    current: f32,
    spores: f32,
    focus: f32,
    hue: f32,
    gloss: f32,
    halo: f32,
    trailIntensity: f32,
}
@group(0) @binding(0) var<uniform> uniforms: Uniforms;
@group(0) @binding(1) var reefTex: texture_2d<f32>;
@group(0) @binding(2) var orbitTex: texture_2d<f32>;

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

fn spectrum(t: f32) -> vec3f {
    var a: f32 = 6.2831853*(t+uniforms.hue-0.5);
    var blue: f32 = 0.5+0.5*cos(a);
    var rose: f32 = pow(max(0.0,sin(a)),5.0);
    return mix(vec3f(0.32,0.018,1.0),vec3f(0.005,0.83,1.0),blue*blue)+rose*vec3f(0.93,0.008,0.07);
}

fn camera(phase: f32) -> vec3f {
    return vec3f(44.0*(uniforms.travel-0.5),2.1+4.8*uniforms.altitude,8.0*(uniforms.approach-0.5));
}

fn sight(uv: vec2f, phase: f32) -> vec3f {
    return normalize(vec3f(uv.x+0.105*sin(phase),uv.y+0.062-0.11*uniforms.altitude,1.08));
}
// The eddies control where sparks appear. Only their centres move with the
// current. Measure the light in an orthonormal plane so every head stays round.
fn streamField(p: vec2f, k: f32, period: f32, phase: f32) -> vec4f {
    var offsetX: f32 = 9.3*k+2.0*sin(phase+1.8*k)+2.5*uniforms.current;
    var offsetY: f32 = 4.2+1.9*sin(k*2.7+phase);
    var eddy: vec2f = vec2f(period*(fract((p.x-offsetX)/period+0.5)-0.5),p.y-offsetY);
    var twist: f32 = 1.0-smoothstep(0.0,0.46*period,length(eddy));
    var turn: f32 = (2.8+2.1*uniforms.current+1.1*sin(phase+2.0*k))*cos(3.14*k);
    var q: vec2f = p+spin(eddy,turn*twist*twist)-eddy;
    var u: f32 = 6.28318530718*(q.x-1.7*uniforms.current)/period-phase+2.4*k;
    var path: f32 = q.y-4.1-1.8*sin(u)-0.76*sin(2.0*u+0.9*k+phase)-1.35*cos(2.9*k);
    var filament: f32 = path+0.16*sin(6.0*u+phase)+0.08*sin(11.0*u-phase);
    return vec4f(exp(-1.9*path*path),exp(-49.0*filament*filament),
                0.19*k+0.23*sin(u)+0.13*cos(phase+k)+0.08*path,u);
}

fn flowAngle(k: f32, phase: f32) -> f32 {
    return 0.26*sin(phase+1.9*k)+0.11*sin(2.0*phase+k);
}

fn transport(k: f32, phase: f32) -> vec2f {
    return vec2f(phase*10.18591635788,3.1*sin(2.0*phase+k)+1.6*cos(phase+2.7*k));
}


// A row can slide past its neighbours. Its constant offset breaks vertical
// alignment even at the turning points of the current.
fn drift(row: f32, k: f32, phase: f32) -> f32 {
    var r: f32 = hashCell(vec2f(row,113.0+k));
    return 17.0*r+1.55*sin(2.0*phase+6.2831853*r);
}

fn orbitAt(id: vec2f, age: f32) -> vec2f {
    var sampleTime: f32 = age*62.5;
    var row: f32 = id.y-128.0*floor(id.y/128.0);
    var band: f32 = floor(sampleTime);
    var bandRow: f32 = floor(band*0.5);
    var ij: vec2i = vec2i(vec2f(id.x+64.0*(band-2.0*bandRow),row+128.0*bandRow));
    var pair: vec4f = textureLoad(orbitTex,ij,0);
    return mix(pair.xy,pair.zw,fract(sampleTime));
}

fn sparkId(column: f32, row: f32, k: f32) -> vec2f {
    return vec2f(column-64.0*floor(column/64.0),row+193.0*k);
}

// Evaluate past positions on the same world plane as the spark. The viewing
// ray selects a point once. No previous camera pose or screen image is used.
fn materialPoint(world: vec2f, k: f32, phase: f32) -> vec2f {
    return spin(world,-flowAngle(k,phase))-transport(k,phase);
}

fn worldTrail(p: vec2f, k: f32, pitch: f32, phase: f32, blur: f32, aa: f32) -> vec3f {
    if (uniforms.trailIntensity <= 0.0) { return vec3f(0.0); }
    var pivot: vec2f = vec2f(0.0,4.1);
    var world: vec2f = (p-pivot)/pitch;
    var start: vec2f = materialPoint(world,k,phase);
    var strength: f32 = uniforms.trailIntensity*0.01;
    // Fit a short quadratic arc in material coordinates. The camera is absent
    // from this fit. Limit its span by local speed to keep each step inside
    // the neighbourhood of a single lattice site.
    var probe: vec2f = materialPoint(world,k,phase-0.016);
    var speed: f32 = length(probe-start)/0.016;
    var duration: f32 = min(0.31*strength*strength,3.12*strength/(speed+4.0));
    var middle: vec2f = materialPoint(world,k,phase-0.5*duration);
    var last: vec2f = materialPoint(world,k,phase-duration);
    var bend: vec2f = 2.0*(last+start-2.0*middle);
    var stepDelta: vec2f = (last-start-bend)/8.0+bend/64.0;
    var acceleration: vec2f = bend/32.0;
    var dt: f32 = duration/8.0;
    // The luminous current modulates the entire local path. Sample it once
    // per layer, independently of the camera and the number of arc segments.
    var field: vec4f = streamField(p,k,pitch*64.0,phase);
    var density: f32 = uniforms.spores*(0.045+0.65*field.x+0.39*field.y);
    var light: vec3f = vec3f(0.0);
    for (var j: i32 = 0; j < 8; j++) {
        var now: f32 = phase-f32(j)*dt;
        var endPoint: vec2f = start+stepDelta;
        var mid: vec2f = 0.5*(start+endPoint);
        for (var y: i32 = 0; y < 2; y++) {
            var row: f32 = floor(mid.y)+f32(y);
            var slide0: f32 = drift(row,k,now);
            var slide1: f32 = drift(row,k,now-dt);
            for (var x: i32 = 0; x < 2; x++) {
                var column: f32 = floor(mid.x-0.5*(slide0+slide1))+f32(x);
                var id: vec2f = sparkId(column,row,k);
                var seed: f32 = hashCell(id);
                if (seed >= density+0.055) { continue; }
                var b: f32 = hashCell(id+vec2f(61.0,11.0));
                var d0: vec2f = start-vec2f(column+slide0,row)-orbitAt(id,f32(j)*dt);
                var d1: vec2f = endPoint-vec2f(column+slide1,row)-orbitAt(id,f32(j+1)*dt);
                var segment: vec2f = d1-d0;
                var f: f32 = clamp(-dot(d0,segment)/max(0.0000001,dot(segment,segment)),0.0,1.0);
                var delta: vec2f = d0+f*segment;
                var rr: f32 = dot(delta,delta);
                if (rr < 0.018+4.0*aa*aa) {
                    var life: f32 = (f32(j)+f)/8.0;
                    var fade: f32 = max(0.0,1.0-life);
                    var visibility: f32 = smoothstep(-0.055,0.055,density-seed);
                    var c: f32 = hashCell(id+vec2f(19.0,83.0));
                    var size: f32 = 0.012+0.014*c+0.023*pow(c,9.0);
                    var width2: f32 = (0.24*size*size+0.29*blur*blur)*(0.24+0.76*fade)+aa*aa;
                    var line: f32 = exp(-1.4*rr/width2);
                    // A line spreads its light across one dimension as its footprint widens.
                    var energy: f32 = sqrt(0.24*size*size*(0.24+0.76*fade)/width2);
                    var pigment: vec3f = spectrum(field.z+0.24*(b-0.5));
                    light = max(light,pigment*(2.19*strength*visibility*energy*line*fade*fade));
                }
            }
        }
        start = endPoint;
        stepDelta += acceleration;
    }
    return light;
}

// Trace the luminous paths separately. The reef depth clips each layer
// in the current view. Store that depth for edge-aware reconstruction.
fn draw(uv: vec2f) -> vec4f {
    var phase: f32 = 6.28318530718*fract(uniforms.time);
    let aspect = uniforms.resolution.x/uniforms.resolution.y;
    let framing = max(1.0,1.28/aspect);
    let px = framing*abs(dpdy(uv.y));
    var eye: vec3f = camera(phase);
    var ray: vec3f = sight((uv-0.5)*vec2f(aspect,1.0)*framing,phase);
    var dist: f32 = textureLoad(reefTex,vec2i(uv*vec2f(textureDimensions(reefTex,0))),0).a;
    var light: vec3f = vec3f(0.0);
    var focal: f32 = 0.72+23.0*uniforms.focus*uniforms.focus;
    if (uniforms.trailIntensity <= 0.0 || uniforms.spores <= 0.0) { return vec4f(light,dist); }
    for (var i: i32 = 0; i < 5; i++) {
        var k: f32 = f32(i);
        if (i > 0) { k = 2.0*k-1.0; }
        var z: f32 = 6.0-1.73*(k-3.0)+0.77*max(3.0-k,0.0)*max(3.0-k,0.0);
        var depth: f32 = z-eye.z;
        var t: f32 = depth/ray.z;
        if (depth < 0.22 || t >= dist) { continue; }
        var p: vec2f = eye.xy+t*ray.xy;
        var fade: f32 = smoothstep(0.22,0.95,depth)*smoothstep(0.0,0.44,dist-t);
        fade *= smoothstep(0.0,0.68,p.y)*(1.0-smoothstep(10.0,17.0,p.y));
        if (fade < 0.001) { continue; }
        var pitch: f32 = 0.29+0.08*sin(k*4.7);
        var blur: f32 = min(0.052,0.040*abs(1.0-depth/focal));
        var aa: f32 = 0.84*px*depth/(1.08*pitch);
        light += fade*worldTrail(p,k,pitch,phase,blur,aa);
    }
    return vec4f(light,dist);
}

@fragment
fn main(@location(0) uv: vec2f) -> @location(0) vec4f {
    return draw(vec2f(uv.x,1.0-uv.y));
}
