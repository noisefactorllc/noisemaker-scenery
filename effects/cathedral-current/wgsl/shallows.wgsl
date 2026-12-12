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
@group(0) @binding(1) var sceneTex: texture_2d<f32>;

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

fn draw(pixel: vec2f) -> vec4f {
    var p: vec2f = centered(pixel);
    var t: f32 = 6.2831853*fract(uniforms.time);
    var cam: vec2f = eyeShift();
    var px: f32 = max(1.0/uniforms.resolution.y,1.16/uniforms.resolution.x);
    var col: vec4f = textureLoad(sceneTex,vec2i(pixel),0);
    // Polyps and feather corals bend with the tide in the foreground.
    // Reject pixels above the tallest frond before evaluating the bank.
    for (var layer: i32 = 0; layer<4; layer++) {
        var k: f32 = f32(layer);
        var z: f32 = 3.45-0.61*k;
        var x: f32 = p.x+cam.x/z;
        var h: f32 = p.y+0.49+0.066*k+0.36*cam.y/z;
        h -= 0.17*smoothstep(0.33,0.94,abs(p.x));
        if (h>0.384) { continue; }
        h -= 0.114*noise2(vec2f(x*5.1,k*13.0));
        if (h>0.27) { continue; }
        var drift: f32 = 0.4*sin(8.0*h+t*2.0+x*9.0)+0.27*sin(13.0*h+t+11.7*x)+0.61*(uniforms.tide-0.5);
        var zoom: f32 = 28.0-5.1*k;
        var g: f32 = (x+drift*h)*zoom;
        var base: f32 = floor(g);
        var cover: f32 = 1.0-smoothstep(-0.012,0.016,h);
        var cold: vec3f = vec3f(0.002,0.028,0.044)*(1.0-0.28*k);
        col = vec4f(mix(col.rgb,cold,cover),col.a);
        for (var j: i32 = -1; j<2; j++) {
            var id: f32 = base+f32(j);
            var seed: f32 = hashCell(vec2f(id,k));
            var b: f32 = hashCell(vec2f(id+27.0,k));
            var c: f32 = hashCell(vec2f(id-44.0,k+89.0));
            var size: f32 = (0.056+0.19*seed*seed)*(0.91-0.10*k);
            var u: f32 = h/size;
            var d: f32 = g-id-0.5+0.61*(b-0.5)+0.42*u*(c-0.5);
            if (abs(d)>0.94 || u < -0.34 || u > 1.24) { continue; }
            var w: f32 = 0.103-0.074*u;
            var body: f32 = 1.0-smoothstep(w-0.024,w+0.045,abs(d));
            var stem: f32 = body*(1.0-smoothstep(0.96,1.025,u));
            var thickness: f32 = 0.35+0.63*seed;
            var v: f32 = u-abs(d)*(0.49+0.22*c);
            var leaves: f32 = v*(7.0+8.0*b);
            var lobes: f32 = abs(fract(leaves+0.38*step(0.0,d))-0.5);
            var span: f32 = (0.13+0.58*b)*sqrt(max(0.0,1.0-square(v*2.0-0.80)));
            var width: f32 = 0.13+0.09*sin(leaves);
            var branch: f32 = (1.0-smoothstep(width,width+0.13,lobes))*(1.0-smoothstep(span*0.48,span+0.054,abs(d)));
            branch *= smoothstep(-0.15,0.15,v)*(1.0-smoothstep(0.73,0.92,v));
            var opacity: f32 = max(stem,branch)*smoothstep(-0.32,-0.03,u)*(1.0-0.35*k/3.0);
            var pigment: vec3f = mix(vec3f(0.005,0.132,0.149),vec3f(0.13,0.015,0.061),smoothstep(0.53,0.81,b));
            var tissue: vec3f = pigment*(0.16+0.88*u)*thickness*(0.35+0.62*branch)*(1.0-0.21*k);
            // The brighter side of the plume faces the opening overhead.
            var rim: f32 = exp(-49.0*abs(d-w*0.69))*smoothstep(-0.12,0.64,u);
            tissue += vec3f(0.039,0.182,0.185)*rim*(0.29+0.69*uniforms.sunlight);
            col = vec4f(mix(col.rgb,tissue,opacity),col.a);
            var ember: vec3f = mix(vec3f(0.084,0.78,0.93),vec3f(1.63,0.16,0.046),smoothstep(0.31,0.64,c));
            var flame: f32 = uniforms.coral*(0.035+0.96*square(sin(13.0*seed+2.0*t)))*b;
            var distanceTip: f32 = length(vec2f(d,(u-1.0)*size*zoom));
            var tip: f32 = 1.0-smoothstep(0.015,0.067+0.07*b,distanceTip);
            var sparks: f32 = branch*square(smoothstep(0.03,0.52,abs(d)));
            var glow: f32 = tip+0.24*exp(-8.0*distanceTip)+0.61*sparks;
            // Pin lights fold around the stem, firing in waves from root
            // to tip. Backlit lobes glow through the nearer forest.
            var wave: f32 = 0.5+0.5*cos(8.2*u-4.0*t+2.2*x+5.0*seed);
            var impulse: f32 = square(square(wave));
            var bud: f32 = exp(-square((abs(d)-0.76*span)/0.10)-square(lobes/0.17));
            var fade: f32 = smoothstep(0.08,0.24,v)*(1.0-smoothstep(0.64,0.86,v));
            var flare: f32 = (0.85*bud+0.11*branch)*fade*(0.091+1.02*impulse);
            var spores: vec3f = mix(vec3f(0.063,0.55,0.72),vec3f(1.06,0.177,0.11),smoothstep(0.24,0.61,c));
            col = vec4f(col.rgb+ember*flame*glow+spores*uniforms.coral*flare*(0.66+0.23*b),col.a);
            cover = max(cover,opacity);
        }
        if (cover>0.57) { col.a = z; }
    }
    if (uniforms.particles>0.0) {
        for (var i: i32 = 0; i<14; i++) {
            var k: f32 = f32(i);
            var z: f32 = 0.92+0.34*k+0.058*k*k;
            if (z>=col.a) { break; }
            var pitch: f32 = 0.37+0.11*sin(k*4.6);
            var point: vec2f = p*z+cam;
            var drift: vec2f = vec2f(0.24*sin(t+0.53*k+point.y),0.36*cos(2.0*t+point.x+k));
            var grid: vec2f = (point+drift)/pitch;
            var id: vec2f = floor(grid)+vec2f(730.0*k,51.0*k);
            var seed: f32 = hashCell(id);
            if (seed>uniforms.particles*0.39) { continue; }
            var a: f32 = hashCell(id+vec2f(72.0,8.0));
            var b: f32 = hashCell(id+vec2f(13.0,37.0));
            var delta: vec2f = (fract(grid)-vec2f(0.5)-0.61*(vec2f(a,b)-vec2f(0.5)))*pitch;
            var d2: f32 = dot(delta,delta);
            var body: f32 = 0.0028+0.0055*pow(a,7.0);
            var blur: f32 = 0.0018*abs(z-8.0*uniforms.focus);
            var area: f32 = min(square(body)+square(blur)+square(px*z*0.53),square(0.074*pitch));
            var r: f32 = d2/area;
            var areaRate: f32 = square(body)/area;
            var sparkle: f32 = areaRate*(exp(-r)+0.08*exp(-0.19*r));
            var tint: vec3f = mix(vec3f(0.3,0.81,1.0),vec3f(1.0,0.48,0.12),smoothstep(0.83,0.95,b));
            col = vec4f(col.rgb+tint*(1.0-smoothstep(uniforms.particles*0.28,uniforms.particles*0.39,seed))*sparkle*(0.28+1.45*square(sin(2.0*t+33.0*b))),col.a);
        }
    }
    return col;
}

@fragment
fn main(@builtin(position) pos: vec4f) -> @location(0) vec4f { return draw(pos.xy); }
