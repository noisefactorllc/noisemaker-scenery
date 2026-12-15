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

fn streamPeriod(k: f32) -> f32 {
    return 64.0*(0.29+0.08*sin(k*4.7));
}

fn advance(phase: f32) -> f32 {
    return 176.0*fract(3.0*phase/6.28318530718);
}

// Undo the filament rotation. The radius times the angular derivative
// bounds the extra search width caused by shear around a tight bend.
fn bandSpace(p: vec2f, k: f32, period: f32, phase: f32) -> vec3f {
    var offsetX: f32 = 9.3*k+2.0*sin(phase+1.8*k)+2.5*uniforms.current;
    var offsetY: f32 = 4.2+1.9*sin(k*2.7+phase);
    var eddy: vec2f = vec2f(period*(fract((p.x-offsetX)/period+0.5)-0.5),p.y-offsetY);
    var r: f32 = min(1.0,length(eddy)/(0.46*period));
    var twist: f32 = 1.0-smoothstep(0.0,1.0,r);
    var turn: f32 = (2.8+2.1*uniforms.current+1.1*sin(phase+2.0*k))*cos(3.14*k);
    var shear: f32 = 12.0*r*r*(1.0-r)*twist;
    var stretch: f32 = 1.0+abs(turn)*(shear+0.05);
    return vec3f(p+spin(eddy,turn*twist*twist)-eddy,stretch);
}

fn bandHeight(u: f32, k: f32, phase: f32) -> f32 {
    return 4.1+1.8*sin(u)+0.76*sin(2.0*u+0.9*k+phase)+1.35*cos(2.9*k);
}

// Follow the wake backwards along the same strand, then measure
// the closest segment in the world plane before depth compositing.
fn worldTrail(p: vec2f, i: i32, k: f32, pitch: f32, phase: f32, blur: f32, aa: f32) -> vec3f {
    var period: f32 = streamPeriod(k);
    var band: vec3f = bandSpace(p,k,period,phase);
    var q: vec2f = band.xy;
    var u: f32 = 6.28318530718*(q.x-1.7*uniforms.current)/period-phase+2.4*k;
    if (abs(q.y-bandHeight(u,k,phase)) > 1.38) { return vec3f(0.0); }
    var strength: f32 = uniforms.trailIntensity*0.01;
    var light: vec3f = vec3f(0.0);
    var reach: f32 = 0.15+max(0.33,2.0*aa)*band.z;
    var grid: f32 = q.x/pitch-advance(phase);
    var first: i32 = i32(floor(grid-reach));
    var last: i32 = i32(floor(grid+reach+3.9*strength));
    for (var column: i32 = first; column <= last; column++) {
        var tile: i32 = i32(floor(f32(column)/176.0));
        var slot: i32 = column-176*tile;
        var point: vec2f = p-vec2f(f32(tile)*period,0.0);
        for (var lane: i32 = 0; lane < 8; lane++) {
            var strand: i32 = i*8+lane;
            var addr: vec2i = vec2i(slot,strand*4);
            var head: vec4f = textureLoad(orbitTex,addr,0);
            var visibility: f32 = head.z;
            if (visibility < 0.001) { continue; }
            var d0: vec2f = (head.xy-point)/pitch;
            var best: f32 = 0.018+4.0*aa*aa;
            var life: f32 = 1.0;
            for (var j: i32 = 0; j < 3; j++) {
                var pair: vec4f = textureLoad(orbitTex,addr+vec2i(0,j+1),0);
                for (var m: i32 = 0; m < 2; m++) {
                    var d1: vec2f = (mix(pair.xy,pair.zw,f32(m))-point)/pitch;
                    var segment: vec2f = d1-d0;
                    var f: f32 = clamp(-dot(d0,segment)/max(0.0000001,dot(segment,segment)),0.0,1.0);
                    var delta: vec2f = d0+f*segment;
                    var rr: f32 = dot(delta,delta);
                    if (rr < best) {
                        best = rr;
                        life = (f32(2*j+m)+f)/6.0;
                    }
                    d0 = d1;
                }
            }
            if (life >= 1.0) { continue; }
            var id: vec2f = vec2f(f32(slot),f32(strand));
            var b: f32 = hashCell(id+vec2f(61.0,11.0));
            var fade: f32 = 1.0-life;
            var c: f32 = hashCell(id+vec2f(19.0,83.0));
            var size: f32 = 0.023+0.028*c+0.050*pow(c,9.0);
            var width2: f32 = (0.24*size*size+0.29*blur*blur)*(0.24+0.76*fade)+aa*aa;
            var line: f32 = exp(-1.4*best/width2);
            // A line spreads its light across one dimension as its footprint widens.
            var energy: f32 = sqrt(0.24*size*size*(0.24+0.76*fade)/width2);
            var pigment: vec3f = spectrum(head.w+0.18*(b-0.5));
            light = max(light,pigment*(3.36*strength*visibility*energy*line*fade*fade));
        }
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
        var pitch: f32 = streamPeriod(k)/176.0;
        var blur: f32 = min(0.084,0.063*abs(1.0-depth/focal));
        var aa: f32 = 0.84*px*depth/(1.08*pitch);
        light += fade*worldTrail(p,i,k,pitch,phase,blur,aa);
    }
    return vec4f(light,dist);
}

@fragment
fn main(@location(0) uv: vec2f) -> @location(0) vec4f {
    return draw(vec2f(uv.x,1.0-uv.y));
}
