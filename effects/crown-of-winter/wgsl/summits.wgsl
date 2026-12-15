// SPDX-FileCopyrightText: 2026 Noise Factor LLC
// SPDX-License-Identifier: MIT

struct Uniforms {
    resolution: vec2f,
    time: f32,
    travel: f32,
    approach: f32,
    altitude: f32,
    curtain: f32,
    braid: f32,
    power: f32,
    beacon: f32,
    ripples: f32,
    wind: f32,
    snow: f32,
    focus: f32,
}
@group(0) @binding(0) var<uniform> uniforms: Uniforms;
@group(0) @binding(1) var weatherTex: texture_2d<f32>;
@group(0) @binding(2) var skyTex: texture_2d<f32>;

fn phaseAngle() -> f32 {
    return 6.28318530718*fract(uniforms.time);
}

fn zoom() -> f32 {
    return mix(0.92,1.16,uniforms.approach);
}

fn projectView(pixel: vec2f) -> vec2f {
    var span: f32 = max(1.0,1.03*uniforms.resolution.y/uniforms.resolution.x);
    return (pixel-vec2f(0.5,0.277+0.055*uniforms.altitude)*uniforms.resolution)*span/uniforms.resolution.y;
}
fn hashCell(p: vec2f) -> f32 {
    var h: u32 = (u32(i32(p.x))*1597334677u) ^ (u32(i32(p.y))*3812015801u);
    h = (h ^ (h >> 16u))*2246822519u;
    h = (h ^ (h >> 13u))*3266489917u;
    return f32(h ^ (h >> 16u)) * 2.32830643654e-10;
}


fn field(p: vec2f) -> vec4f {
    var g: vec2f = fract(p)*512.0;
    var i: vec2i = vec2i(floor(g));
    var j: vec2i = (i+vec2i(1)) & vec2i(511);
    var f: vec2f = fract(g);
    return mix(mix(textureLoad(weatherTex,i,0),textureLoad(weatherTex,vec2i(j.x,i.y),0),f.x),
               mix(textureLoad(weatherTex,vec2i(i.x,j.y),0),textureLoad(weatherTex,j,0),f.x),f.y);
}

fn atmosphere(uv: vec2f) -> vec4f {
    var dims: vec2i = vec2i(textureDimensions(skyTex,0));
    var q: vec2f = uv*vec2f(dims)-vec2f(0.5);
    var base: vec2i = vec2i(floor(q));
    var t: vec2f = fract(q);
    var hi: vec2i = dims-vec2i(1);
    var i: vec2i = clamp(base,vec2i(0),hi);
    var j: vec2i = clamp(base+vec2i(1),vec2i(0),hi);
    return mix(mix(textureLoad(skyTex,i,0),textureLoad(skyTex,vec2i(j.x,i.y),0),t.x),
               mix(textureLoad(skyTex,vec2i(i.x,j.y),0),textureLoad(skyTex,j,0),t.x),t.y);
}

fn night(p: vec2f, uv: vec2f) -> vec3f {
    var sky: vec3f = mix(vec3f(0.10,0.30,0.43),vec3f(0.004,0.01,0.058),smoothstep(0.0,0.54,p.y));
    let air: vec3f = atmosphere(uv).rgb;
    var starPos: vec2f = (p+vec2f(0.08*(uniforms.travel-0.5),0.0))*126.0;
    var cell: vec2f = floor(starPos);
    var h: f32 = hashCell(cell);
    var delta: vec2f = (fract(starPos)-vec2f(0.105)-0.79*vec2f(hashCell(cell+vec2f(1.0)),hashCell(cell+vec2f(4.0))));
    var b: f32 = 0.75+0.25*sin(h*412.0+phaseAngle()*3.0);
    var bright: f32 = smoothstep(0.85,1.0,h);
    var d2: f32 = dot(delta,delta);
    var starlight: f32 = 1.0/(1.0+0.92*(sky.g+air.g));
    var disc: f32 = (1.37+0.91*h)*exp(-72.0*d2);
    var spectral: vec3f = mix(vec3f(0.52,0.80,1.0),vec3f(1.0,0.73,0.44),hashCell(cell+vec2f(7.0,14.0)));
    sky += spectral*b*bright*bright*starlight*disc;
    if (h>0.998) {
        sky += spectral*b*0.27*starlight*exp(-18.0*d2);
    }
    var moon: vec2f = p-vec2f(0.304-0.06*uniforms.travel,0.395+0.021*uniforms.altitude);
    var r: f32 = length(moon);
    sky += vec3f(0.16,0.36,0.50)*exp(-10.0*r)+vec3f(0.81,0.88,0.76)*exp(-32.0*r);
    // Moon dogs appear where the slanting ice crystals refract the crescent.
    var halo: vec2f = moon*vec2f(1.0,1.03);
    var frost: f32 = 0.48+field(vec2f(halo.x*3.4,halo.y)).r;
    var arc: f32 = length(halo);
    var dog: f32 = exp(-134.0*abs(halo.y));
    sky += (0.036+0.18*dog)*frost*vec3f(exp(-143.0*abs(arc-0.144)),exp(-128.0*abs(arc-0.15)),exp(-121.0*abs(arc-0.156)));
    if (r<0.062) {
        var m: vec2f = moon/0.060;
        var normal: vec3f = vec3f(m,sqrt(max(0.0,1.0-dot(m,m))));
        var atlas: vec2f = m/(0.66+normal.z);
        var crater: vec3f = field(atlas*0.29+vec2f(0.34,0.55)).rgb;
        var relief: f32 = field(atlas*0.083+vec2f(0.4,0.6)).r;
        var light: f32 = dot(normal,normalize(vec3f(-0.83,-0.36,-0.31)));
        var shelf: f32 = smoothstep(0.375,0.52,0.52*relief+0.48*crater.r);
        // Project crater bowls onto the sphere, so rims narrow towards
        // the limb. The sunward lip and the far interior catch opposite light.
        var rimLight: f32 = 0.0;
        for (var j: i32 = 0; j<2; j++) {
            var k: f32 = f32(j);
            var grid: vec2f = atlas*(3.69+6.5*k)+vec2f(7.83,18.15);
            var tile: vec2f = floor(grid);
            var rock: f32 = hashCell(tile);
            var center: vec2f = vec2f(hashCell(tile+vec2f(58.0)),hashCell(tile+vec2f(124.0)));
            var rel: vec2f = fract(grid)-0.5-0.26*(center-0.5);
            var size: f32 = 0.071+0.212*rock;
            var range: f32 = length(rel);
            var d: f32 = (range-size)/size;
            var facing: f32 = dot(rel,vec2f(-0.918,-0.396))/max(0.001,range);
            var ridge: f32 = exp(-23.0*d*d)-0.79*exp(-14.0*(d+0.44)*(d+0.44));
            rimLight += ridge*facing*(0.22-0.092*k)*smoothstep(0.03,0.21,rock);
        }
        var maria: f32 = smoothstep(0.27,0.71,0.36*crater.r+0.64*relief);
        var day: f32 = max(0.0,light+smoothstep(-0.14,0.09,light)*(rimLight+0.27*(crater.r-0.48)));
        var mineral: f32 = 0.095+0.36*maria+0.14*shelf+0.31*crater.r+0.08*crater.b;
        var earthshine: vec3f = vec3f(0.025,0.094,0.172)*max(0.04,mineral+0.38*rimLight);
        var lunar: vec3f = earthshine+vec3f(2.92,3.02,2.61)*sqrt(day)*mineral;
        lunar += vec3f(0.34,0.54,0.64)*exp(-8.0*normal.z);
        sky = mix(lunar,sky,smoothstep(0.058,0.061,r));
    }
    // Only the background and stars are occulted by the moon.
    sky += air;
    // A brief meteor shower. The luminous head travels down the same
    // path as its fading wake. Each event dies before its phase wraps.
    if (p.y>0.25) {
        for (var j: i32 = 0; j<4; j++) {
            var k: f32 = f32(j);
            var id: f32 = hashCell(vec2f(k,86.0));
            var age: f32 = fract(uniforms.time+0.286*k+0.09*id);
            if (age>=0.086) { continue; }
            var t: f32 = age/0.086;
            var flash: f32 = smoothstep(0.0,0.17,t)*(1.0-smoothstep(0.43,1.0,t));
            var start: vec2f = vec2f(0.67-0.337*k+0.05*(0.5-uniforms.travel),0.692-0.058*id);
            var path: vec2f = vec2f(-0.34-0.17*id,-0.218-0.10*id);
            var relative: vec2f = p-start-path*t;
            var forward: vec2f = normalize(path);
            var tail: f32 = -dot(relative,forward);
            var off: f32 = abs(dot(relative,vec2f(-forward.y,forward.x)));
            var burn: f32 = exp(-460000.0*dot(relative,relative));
            var streak: f32 = exp(-950.0*off-24.0*abs(tail))*smoothstep(-0.001,0.003,tail);
            sky += vec3f(0.57,1.16,1.66)*(burn*4.0+streak*1.8)*flash;
        }
    }
    return sky;
}

fn draw(pixel: vec2f) -> vec4f {
    var p: vec2f = projectView(pixel);
    if (p.y < -0.005) { return vec4f(0.0,0.0,0.0,36.0); }
    var col: vec3f = night(p,pixel/uniforms.resolution);
    var dist: f32 = 450.0;
    var ph: f32 = phaseAngle();
    var skyFog: vec3f = vec3f(0.105,0.335,0.47);
    var mist: f32 = field(p*vec2f(0.6,3.0)+vec2f(0.05*cos(ph),0.06*sin(ph))).r;
    // Slicing successive ridges gives sharp parallax and fine backlit edges.
    // March the nearest ridges first. Only another antialiased silhouette
    // can contribute once a mountain fills the ray.
    var transmittance: f32 = 1.0;
    var terrain: vec3f = vec3f(0.0);
    for (var i: i32 = 4; i>=0; i--) {
        var k: f32 = f32(i);
        var x: f32 = p.x/(0.93+0.026*k*uniforms.approach)+(uniforms.travel-0.5)*(0.107+0.068*k);
        var y: f32 = p.y+0.004*k*uniforms.altitude;
        var coord: vec2f = vec2f(x*0.32+0.46*k,0.42*k+0.125);
        var shard: f32 = abs(fract(1.7*x+0.37*k+0.4)-0.5)*2.0;
        var side: f32 = smoothstep(0.02,0.64,abs(x+0.07));
        var elevation: f32 = field(coord).r;
        var spur: f32 = field(coord*4.6).r;
        var tooth: f32 = field(coord*15.7).r;
        var h: f32 = 0.057+0.205*side+0.12*(1.0-shard)+0.43*(elevation-0.46);
        h = (h+0.14*(spur-0.4)+0.077*(tooth-0.47)+0.029*field(coord*32.3).r)*(0.93-0.172*k);
        if (y>h+0.003) { continue; }
        var deep: f32 = max(0.0,h-y);
        var q: vec2f = vec2f(x+0.23*y*(2.0*smoothstep(-0.56,0.56,sin(x*17.0+k*2.77))-1.0),y);
        var flutes: f32 = field(q*vec2f(2.13,0.63)+vec2f(k)).r;
        var flakes: vec3f = field(q*vec2f(6.84,2.11)+vec2f(0.44*k)).rgb;
        var fragment: f32 = field(q*vec2f(15.0,6.6)).r;
        var dx: f32 = field(coord+vec2f(0.003,0.0)).r-field(coord-vec2f(0.003,0.0)).r;
        var slope: f32 = smoothstep(-0.10,0.13,-dx+0.31*(flutes-0.5)+0.18*(fragment-0.5));
        var mantle: f32 = smoothstep(0.53,0.60,0.50*flutes+0.32*flakes.r+0.21*slope+0.11*fragment+0.065*flakes.b-deep*1.24);
        var rock: vec3f = vec3f(0.0025,0.006,0.026)*(0.5+0.4*flakes.r);
        var ice: vec3f = mix(vec3f(0.033,0.085,0.166),vec3f(0.35,0.63,0.77),slope);
        var face: vec3f = rock+ice*(0.039+0.19*flutes+0.85*mantle)*(1.12-0.215*k);
        face += ice*0.48*exp(-290.0*deep);
        var haze: f32 = 0.42*exp(-0.72*k)+0.78*exp(-y*16.0)*(0.28+mist*0.87);
        face += skyFog*haze*(1.12-0.18*k);
        var cover: f32 = 1.0-smoothstep(h-0.0015,h+0.0015,y);
        var rim: f32 = exp(-60.0*deep)*max(0.0,0.62-0.14*k);
        face += vec3f(0.09,0.32,0.32)*uniforms.power*rim*min(1.0,col.g);
        terrain += face*(cover*transmittance);
        if (cover>0.0 && dist>400.0) { dist = 160.0-31.0*k; }
        transmittance *= 1.0-cover;
        if (transmittance<=0.0) { break; }
    }
    col = terrain+col*transmittance;
    // Amber beacons mark another settlement against the far waterline.
    if (p.y < 0.044) {
        var x: f32 = p.x+0.26*(uniforms.travel-0.5);
        var cell: vec2f = vec2f(floor(x*213.0),17.0);
        var randomLight: f32 = hashCell(cell);
        var shore: f32 = field(vec2f(x*0.50,0.61)).r;
        var level: f32 = 0.004+0.016*shore*shore+0.006*randomLight;
        var lights: f32 = smoothstep(0.31,0.58,shore)*smoothstep(0.42,0.91,randomLight);
        var radius: f32 = length(vec2f((fract(x*213.0)-0.5)/213.0,p.y-level));
        col += vec3f(2.1,0.67,0.15)*lights*exp(-870.0*radius);
    }
    return vec4f(col,dist);
}

@fragment
fn main(@builtin(position) pos: vec4f) -> @location(0) vec4f { return draw(pos.xy); }
