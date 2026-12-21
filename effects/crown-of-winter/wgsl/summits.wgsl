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
@group(0) @binding(3) var landTex: texture_2d<f32>;
@group(0) @binding(4) var spursTex: texture_2d<f32>;

fn phaseAngle() -> f32 {
    return 6.28318530718*fract(uniforms.time);
}

fn zoom() -> f32 {
    return mix(1.083,1.346,uniforms.approach);
}

fn projectView(pixel: vec2f) -> vec2f {
    var span: f32 = max(1.0,1.03*uniforms.resolution.y/uniforms.resolution.x);
    return (pixel-vec2f(0.5,0.211+0.052*uniforms.altitude)*uniforms.resolution)*span/uniforms.resolution.y;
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
    var sky: vec3f = mix(vec3f(0.042,0.098,0.195),vec3f(0.012,0.023,0.051),smoothstep(0.0,0.68,p.y));
    var air: vec3f = atmosphere(uv).rgb;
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
    var moon: vec2f = p-vec2f(min(0.544,0.366+0.215*max(0.0,uniforms.resolution.x/uniforms.resolution.y-0.72))-0.06*uniforms.travel,0.53+0.021*uniforms.altitude);
    var r: f32 = length(moon);
    sky += vec3f(0.16,0.36,0.50)*exp(-10.0*r)+vec3f(0.81,0.88,0.76)*exp(-32.0*r);
    // Moon dogs appear where the slanting ice crystals refract the crescent.
    var halo: vec2f = moon*vec2f(1.0,1.03);
    var frost: f32 = 0.48+field(vec2f(halo.x*3.4,halo.y)).r;
    var arc: f32 = length(halo);
    var dog: f32 = exp(-134.0*abs(halo.y));
    sky += (0.036+0.18*dog)*frost*vec3f(exp(-143.0*abs(arc-0.144)),exp(-128.0*abs(arc-0.15)),exp(-121.0*abs(arc-0.156)));
    if (r<0.046) {
        var m: vec2f = moon/0.044;
        var normal: vec3f = vec3f(m,sqrt(max(0.0,1.0-dot(m,m))));
        var atlas: vec2f = m/(0.66+normal.z);
        var crater: vec3f = field(atlas*0.29+vec2f(0.34,0.55)).rgb;
        var relief: f32 = field(atlas*0.083+vec2f(0.4,0.6)).r;
        var light: f32 = dot(normal,normalize(vec3f(0.84,-0.18,0.07)));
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
            var rel: vec2f = fract(grid)-vec2f(0.5)-0.26*(center-vec2f(0.5));
            var size: f32 = 0.071+0.212*rock;
            var range: f32 = length(rel);
            var d: f32 = (range-size)/size;
            var facing: f32 = dot(rel,vec2f(0.965,0.263))/max(0.001,range);
            var ridge: f32 = exp(-23.0*d*d)-0.79*exp(-14.0*(d+0.44)*(d+0.44));
            rimLight += ridge*facing*(0.22-0.092*k)*smoothstep(0.03,0.21,rock);
        }
        var maria: f32 = smoothstep(0.27,0.71,0.36*crater.r+0.64*relief);
        var day: f32 = max(0.0,light+smoothstep(-0.14,0.09,light)*(rimLight+0.27*(crater.r-0.48)));
        var mineral: f32 = 0.095+0.36*maria+0.14*shelf+0.31*crater.r+0.08*crater.b;
        var earthshine: vec3f = vec3f(0.032, 0.088, 0.165) * max(0.05, mineral + 0.42 * rimLight);
        var lunar: vec3f = earthshine + vec3f(2.85, 3.06, 3.38) * sqrt(day) * mineral;
        lunar += vec3f(0.46, 0.66, 0.86) * exp(-7.5 * normal.z);
        var moonEdge: f32 = 1.0 - smoothstep(0.042, 0.045, r);
        sky = mix(sky, lunar, moonEdge);
    }
    // Aurora and ice crystals scatter light in front of the lunar disc.
    sky += air;
    // A brief meteor shower. The luminous head travels down the same
    // path as its fading wake. Each event dies before its phase wraps.
    if (p.y>0.25) {
        for (var j: i32 = 0; j<4; j++) {
            var k: f32 = f32(j);
            var id: f32 = hashCell(vec2f(k,86.0));
            var age: f32 = fract(fract(uniforms.time)+0.286*k+0.09*id);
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
    var skyFog: vec3f = vec3f(0.231,0.316,0.436);
    var mist: f32 = field(p*vec2f(0.6,3.0)+vec2f(0.05*cos(ph),0.06*sin(ph))).r;
    // Slicing successive ridges gives sharp parallax and fine backlit edges.
    // March the nearest ridges first. Only another antialiased silhouette
    // can contribute once a mountain fills the ray.
    // Frontmost intersection of the piecewise linear profile. A bound
    // skips an entire group only when every endpoint lies below this ray.
    var ix: i32 = i32(pixel.x);
    var offset: i32 = -1;
    for (var band: i32 = 0; band < 12; band++) {
        var peaks: vec4f = textureLoad(spursTex,vec2i(ix,band),0);
        if (max(max(peaks.x,peaks.y),max(peaks.z,peaks.w))<p.y) { continue; }
        offset = 16*band;
        if (peaks.x>=p.y) { break; }
        offset += 4;
        if (peaks.y>=p.y) { break; }
        offset += 4;
        if (peaks.z>=p.y) { break; }
        offset += 4;
        break;
    }
    if (offset>=0) {
        var hit: i32 = offset;
        var hi: vec4f = textureLoad(landTex,vec2i(ix,offset),0);
        for (var i: i32 = 1; i<4; i++) {
            if (hi.r>=p.y) { break; }
            hit += 1;
            hi = textureLoad(landTex,vec2i(ix,hit),0);
        }
        var low: i32 = max(0,hit-1);
        var lo: vec4f = textureLoad(landTex,vec2i(ix,low),0);
        var t: f32 = clamp((p.y-lo.x)/max(0.000001,hi.x-lo.x),0.0,1.0);
        var contact: vec4f = mix(lo,hi,t);
        var z: f32 = (f32(low)+t)/191.0;
        var x: f32 = contact.y;
        var left: i32 = max(0,ix-1);
        var right: i32 = min(i32(uniforms.resolution.x)-1,ix+1);
        var a: vec2f = mix(textureLoad(landTex,vec2i(left,low),0).xy,textureLoad(landTex,vec2i(left,hit),0).xy,t);
        var b: vec2f = mix(textureLoad(landTex,vec2i(right,low),0).xy,textureLoad(landTex,vec2i(right,hit),0).xy,t);
        var depth: f32 = 0.97+0.68*z-0.065*uniforms.approach;
        var dx: f32 = depth*(b.x-a.x)/max(0.0001,b.y-a.y);
        var dz: f32 = 191.0*depth*(hi.x-lo.x)+0.68*p.y-0.68*p.x*dx;
        var faceN: vec3f = normalize(vec3f(-dx,1.0,-dz));
        var aspect: f32 = dot(faceN,vec3f(0.77,0.61,-0.18));
        var moonFace: f32 = smoothstep(-0.32,0.91,aspect);
        var q: vec2f = vec2f(x-0.28*z,p.y*depth+0.57*z);
        var flutes: f32 = field(q*vec2f(2.35,0.85)+vec2f(0.42,0.19)).r;
        var flakes: vec3f = field(q*vec2f(7.4,2.8)+vec2f(0.41,0.63)).rgb;
        var couloir: f32 = 1.0-abs(2.0*field(q*vec2f(4.2,2.21)+vec2f(0.13,0.77)).r-1.0);
        var crag: f32 = field(q*vec2f(16.0,8.2)+vec2f(0.29,0.11)).r;
        var snowBias: f32 = faceN.y+0.39*couloir+0.24*flutes+0.29*flakes.r+0.18*contact.z+0.17*crag;
        var mantle: f32 = smoothstep(1.20,1.42,snowBias);
        var rock: vec3f = mix(vec3f(0.006,0.015,0.036),vec3f(0.091,0.129,0.18),moonFace)*(0.55+0.89*crag);
        var powder: vec3f = mix(vec3f(0.081,0.133,0.219),vec3f(0.62,0.78,0.92),moonFace);
        var face: vec3f = mix(rock,powder,mantle*(0.64+0.33*flakes.r));
        var timber: f32 = (1.0-smoothstep(0.06,0.16,p.y))*smoothstep(0.24,0.61,contact.z+0.43*contact.w);
        face = mix(face,vec3f(0.009,0.024,0.042),timber*0.81);
        var vapor: f32 = exp(-p.y*15.0)*(0.21+0.92*mist);
        var stratiform: f32 = field(vec2f(0.69*x,6.36*p.y)+vec2f(0.032*cos(ph),0.031*sin(ph))).r;
        var haze: f32 = 0.37*z*z+0.32*vapor+0.83*exp(-34.0*abs(p.y-0.113+0.15*(mist-0.5)))*smoothstep(0.13,0.47,z);
        face = mix(face,skyFog,min(0.88,haze*(0.66+0.71*stratiform)));
        dist = 28.0+132.0*z;
        col = face;
    }

    // As the valley floor emerges from mist the treeline breaks into
    // distinct overlapping spruce crowns held in the same world coordinates.
    if (p.y<0.21) {
        for (var grove: i32 = 0; grove<4; grove++) {
            var k: f32 = f32(grove);
            var pitch: f32 = 0.0062+0.0029*k;
            var x: f32 = p.x+(0.222+0.029*k)*(uniforms.travel-0.5);
            var u: f32 = x/pitch+19.77*k;
            var salt: f32 = hashCell(vec2f(317.0+floor(u),223.0+k));
            var section: f32 = (floor(u)+0.5-19.77*k)*pitch;
            var rise: f32 = smoothstep(0.205,0.767,abs(section));
            var thicket: f32 = field(vec2f(0.44*section+0.31*k,0.24+0.23*k)).r;
            var y: f32 = 0.004+(0.091-0.029*k)*rise+0.063*(thicket-0.47);
            var height: f32 = (0.014+0.035*salt)*(0.09+0.91*rise);
            var t: f32 = (p.y-y)/height;
            if (t>=1.0 || t< -1.8) { continue; }
            var bough: f32 = fract(t*6.0+abs(fract(u)-0.5)*1.4+salt);
            var width: f32 = (0.37+0.31*bough)*clamp(1.0-t,0.0,1.0);
            var pine: f32 = smoothstep(-0.1,0.11,width-abs(fract(u)-0.5));
            var needle: vec3f = vec3f(0.011,0.024,0.043)*(0.5+salt)+vec3f(0.067,0.085,0.119)*bough*max(0.0,t);
            var cover: f32 = pine*rise*smoothstep(-1.8,-0.36,t)*smoothstep(0.0,0.084,p.y+0.042);
            col = mix(col,needle,cover*(0.52+0.13*k));
        }
    }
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
