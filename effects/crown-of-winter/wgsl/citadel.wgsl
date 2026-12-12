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
@group(0) @binding(1) var mountainTex: texture_2d<f32>;
@group(0) @binding(2) var weatherTex: texture_2d<f32>;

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

// Snow crests, narrow lantern windows and a needle of pale metal above the nave.
fn spire(q: vec2f, seed: f32, width: f32, height: f32, aa: f32, back: vec3f) -> vec3f {
    var x: f32 = q.x/width;
    var y: f32 = q.y/height;
    var dx: f32 = abs(x);
    if (y<0.0 || y>1.06 || dx>1.16) { return back; }
    var eave: f32 = 0.52+0.14*seed;
    var roof: f32 = smoothstep(eave,1.0,y);
    var halfWidth: f32 = 0.82+0.23*smoothstep(eave-0.048,eave,y);
    if (y>eave) { halfWidth = 0.035+1.03*pow(max(0.0,(1.0-y)/(1.0-eave)),1.72); }
    var edge: f32 = (halfWidth-dx)*width;
    var col: vec3f = vec3f(0.009,0.026,0.066);
    var ph: f32 = phaseAngle();
    var facing: f32 = smoothstep(0.02,0.16,x+0.18);
    var stone: vec2f = field(q*vec2f(53.0,128.0)).rb;
    col *= (0.39+1.22*facing)*(0.61+stone.x*0.6);
    var amber: vec3f = vec3f(4.7,1.23,0.21)*uniforms.beacon;
    if (y>eave) {
        col *= 0.18;
        var snowlight: f32 = smoothstep(0.01,0.35,x)*(0.57+0.56*stone.y);
        col += vec3f(0.29,0.62,0.78)*snowlight;
        col += vec3f(0.05,0.24,0.25)*(1.0-roof);
        // Ribs, rows of overlapping shingles and snow along the ridge.
        var u: f32 = x/max(halfWidth,0.031);
        var metal: f32 = exp(-39.0*min(abs(u-0.04),abs(abs(u)-0.72)));
        var slates: f32 = fract((y-0.044*dx)*height*192.0);
        col *= 0.69+0.29*slates;
        col += vec3f(0.23,0.44,0.51)*metal+amber*metal*0.08;
        col += vec3f(0.036,0.096,0.11)*pow(max(0.0,1.0-abs(u-0.37)),6.0);
        col += amber*0.19*exp(-43.0*(y-eave));
        if (y>0.94) { col += amber*0.27; }
    } else {
        var split: f32 = floor((x+1.0)*4.0);
        var arched: vec2f = fract(vec2f(x*4.0,y*8.4));
        var h: f32 = hashCell(vec2f(split+seed*272.0,floor(y*8.4)));
        var pane: f32 = (1.0-smoothstep(0.09,0.29,abs(arched.x-0.5)))*smoothstep(0.1,0.21,arched.y);
        pane *= 1.0-smoothstep(0.64,0.77,arched.y+abs(arched.x-0.5));
        col += amber*pane*smoothstep(0.22,0.68,h)*(0.71+0.28*sin(h*49.0+ph*2.0));
        var pier: f32 = smoothstep(0.26,0.33,dx)*(1.0-smoothstep(0.36,0.43,dx));
        col = mix(col,vec3f(0.025,0.064,0.11)*(0.5+stone.x),pier*0.73);
        col += vec3f(0.13,0.20,0.24)*exp(-85.0*abs(dx-0.38));
        col += vec3f(0.16,0.29,0.4)*smoothstep(0.77,0.82,dx);
        col += vec3f(0.32,0.56,0.69)*(1.0-smoothstep(0.006,0.022,abs(y-eave+0.033)));
        col += amber*0.32*smoothstep(eave-0.104,eave-0.08,y)*(1.0-smoothstep(eave-0.075,eave-0.05,y));
    }
    var tip: f32 = length(q-vec2f(0.0,height));
    return mix(back,col,smoothstep(-aa,aa,edge))+amber*1.58*exp(-tip*850.0);
}

fn draw(pixel: vec2f) -> vec4f {
    var p: vec2f = projectView(pixel);
    var lateral: f32 = min(1.0,uniforms.resolution.x/(1.14*uniforms.resolution.y));
    var q: vec2f = p/zoom()+vec2f((0.142+0.426*(uniforms.travel-0.5))*lateral,0.0);
    var horizon: vec4f = textureLoad(mountainTex,vec2i(pixel),0);
    if (abs(q.x)>0.49 || q.y<0.0 || q.y>0.46) { return horizon; }
    var aa: f32 = 0.92/uniforms.resolution.y;
    var col: vec3f = horizon.rgb;
    var dist: f32 = horizon.a;
    var ax: f32 = abs(q.x);
    var arch: f32 = max(0.0,1.0-ax*2.52);
    var cliff: vec3f = field(vec2f(0.84*q.x,0.0)).rgb;
    var h: f32 = arch*(0.089+0.143*(cliff.r-0.5)+0.019*(field(vec2f(q.x*4.5,0.86)).r-0.5));
    if (q.y<h) {
        var rock: vec3f = field(q*vec2f(4.4,1.7)).rgb;
        var sill: f32 = smoothstep(0.48,0.84,rock.r+0.4*rock.b-4.2*(h-q.y));
        col = vec3f(0.0019,0.005,0.021)+vec3f(0.043,0.14,0.19)*sill;
        dist = 17.5;
    }
    // The curtain walls, then the cloisters, then a much taller central tower.
    for (var i: i32 = 0; i<4; i++) {
        var k: f32 = f32(i);
        var stepX: f32 = 0.068-0.016*k;
        var u: f32 = q.x/stepX+0.5+0.43*k;
        var idx: f32 = floor(u);
        var seed: f32 = hashCell(vec2f(idx+73.0,12.0+k));
        var cx: f32 = (idx-0.43*k)*stepX;
        var mound: f32 = max(0.0,1.0-abs(cx)*(3.4-0.14*k));
        var height: f32 = (0.08+0.193*seed)*mound*(1.0-0.16*k);
        var baseY: f32 = mound*(0.057-0.016*k);
        if (height<0.022) { continue; }
        if (idx==0.0 && i==0) { height = 0.353; }
        var prev: vec3f = col;
        col = spire(vec2f(q.x-cx,q.y-baseY),seed,stepX*(0.32+0.17*seed),height,aa,col);
        if (dot(col-prev,col-prev)>0.000001) { dist = 17.0-k*0.3; }
    }
    // Wind carries lanterns from the courtyards in a drifting spiral.
    // Sample only the altitude interval of the current fragment.
    if (uniforms.beacon>0.0 && q.y>0.018 && q.y<0.455) {
        var ph: f32 = phaseAngle();
        for (var j: i32 = 0; j<3; j++) {
            var lane: f32 = f32(j);
            var row: f32 = (q.y-0.04)*38.0-16.0*fract(uniforms.time)-0.36*lane;
            for (var n: i32 = -1; n<=1; n++) {
                var id: f32 = floor(row)+f32(n);
                var wrapped: f32 = id-16.0*floor(id/16.0);
                var key: vec2f = vec2f(wrapped,lane+108.0);
                var h0: f32 = hashCell(key);
                var h1: f32 = hashCell(key+vec2f(51.0));
                var y: f32 = 0.04+(id+16.0*fract(uniforms.time)+0.36*lane+0.67*h0)/38.0;
                var theta: f32 = y*17.0+lane*2.16+0.95*h0+0.23*sin(2.0*ph+y*6.0);
                var x: f32 = (0.238-0.19*y)*cos(theta)+0.10*(h1-0.5)+0.37*uniforms.wind*y;
                var offset: vec2f = q-vec2f(x,y);
                if (abs(offset.x)>0.028) { continue; }
                var front: f32 = sin(theta);
                var fade: f32 = smoothstep(0.042,0.127,y)*(1.0-smoothstep(0.296,0.431,y));
                if (dist<18.0) { fade *= smoothstep(-0.1,0.38,front); }
                var rad: f32 = (0.0011+0.0014*h1)*(1.0+0.29*front);
                var flame: f32 = (0.76+0.24*sin(8.0*ph+71.0*h0))*uniforms.beacon*fade;
                var radius: f32 = length(offset*vec2f(1.0,0.73));
                var core: f32 = 1.0-smoothstep(rad-aa,rad+aa,radius);
                var heat: f32 = exp(-length(offset)/(rad*2.51));
                col += flame*(vec3f(4.45,1.58,0.24)*core+vec3f(0.82,0.18,0.028)*heat);
            }
        }
    }
    var apex: vec2f = abs(q-vec2f(0.0,0.410));
    var star: f32 = exp(-84.0*length(apex))+exp(-810.0*min(apex.x,apex.y)-48.0*max(apex.x,apex.y));
    col += vec3f(4.0,1.68,0.27)*uniforms.beacon*star*smoothstep(0.0,0.024,0.46-q.y);
    if (dist<18.0) {
        var fog: f32 = exp(-q.y*26.0);
        col += vec3f(0.019,0.055,0.109)*fog;
    }
    return vec4f(col,dist);
}

@fragment
fn main(@builtin(position) pos: vec4f) -> @location(0) vec4f { return draw(pos.xy); }
