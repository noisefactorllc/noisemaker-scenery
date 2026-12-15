// SPDX-FileCopyrightText: 2026 Noise Factor LLC
// SPDX-License-Identifier: MIT

struct Uniforms {
    resolution: vec2f,
    time: f32,
    travel: f32,
    approach: f32,
    altitude: f32,
    eruption: f32,
    wind: f32,
    charge: f32,
    river: f32,
    shimmer: f32,
    embers: f32,
}
@group(0) @binding(0) var<uniform> uniforms: Uniforms;

fn hashCell(p: vec2f) -> f32 {
    var h: u32 = (u32(i32(p.x))*1597334677u) ^ (u32(i32(p.y))*3812015801u);
    h = (h ^ (h >> 16u))*2246822519u;
    h = (h ^ (h >> 13u))*3266489917u;
    return f32(h ^ (h >> 16u))*2.32830643654e-10;
}

fn noise2(p: vec2f) -> f32 {
    var i: vec2f = floor(p);
    var f: vec2f = fract(p);
    f = f*f*(vec2f(3.0)-2.0*f);
    return mix(mix(hashCell(i),hashCell(i+vec2f(1.0,0.0)),f.x),
               mix(hashCell(i+vec2f(0.0,1.0)),hashCell(i+vec2f(1.0)),f.x),f.y);
}

fn fbm(p: vec2f) -> f32 {
    var q: vec2f = p;
    var a: f32 = 0.52;
    var h: f32 = 0.0;
    for (var i: i32 = 0; i<5; i++) {
        h += a*noise2(q);
        q = vec2f(1.72*q.x-1.13*q.y,1.13*q.x+1.72*q.y)+vec2f(3.75);
        a *= 0.5;
    }
    return h;
}

fn sat(a: f32) -> f32 {
    return clamp(a,0.0,1.0);
}

fn sq(x: f32) -> f32 {
    return x*x;
}

fn unit(a: f32) -> vec2f {
    return vec2f(cos(a),sin(a));
}

fn ink(d: f32, aa: f32) -> f32 {
    return 1.0-smoothstep(-aa,aa,d);
}

fn glow(r: f32, s: f32) -> f32 {
    return 1.0/(1.0+sq(r/s));
}

fn scaleView() -> f32 {
    return max(1.0/uniforms.resolution.y,1.12/uniforms.resolution.x);
}

fn view(pixel: vec2f) -> vec2f {
    return (pixel-0.5*uniforms.resolution)*scaleView();
}

fn summit(pixel: vec2f) -> vec2f {
    return view(pixel)/(0.85+0.34*uniforms.approach)+vec2f(0.51*(uniforms.travel-0.5),0.17*(uniforms.altitude-0.5)+0.065);
}
fn blast(t: f32) -> f32 {
    return 0.31+0.39*uniforms.eruption+0.45*sq(sq(0.5+0.5*cos(3.0*t-0.24)));
}

// Curl the rising column back into itself. Evaluate the same turbulent field
// along the illumination direction to carve out the sunless side of the ash.
fn billow(q: vec2f, t: f32) -> f32 {
    // Fold the edges of the column around travelling vortices. The core
    // rises fastest while the cooler outer curls turn back down into it.
    var p: vec2f = q*vec2f(1.0,0.83);
    var plumeRadius: f32 = 0.085+0.54*max(p.y,0.0);
    var shear: f32 = p.x/plumeRadius;
    var roll: f32 = 19.0*p.y+1.9*abs(shear)-3.0*t;
    p.x += 0.17*plumeRadius*sin(roll)+0.031*sin(13.0*q.y-2.0*t);
    p.y += 0.053*cos(roll-1.7*shear);
    var eddy: vec2f = vec2f(fbm(4.9*p+0.33*unit(t)),fbm(5.4*p+0.52*unit(t+1.76)));
    var lift: f32 = 0.5+0.5*cos(3.0*t-14.0*q.y);
    var cell: vec2f = 11.7*p+1.64*eddy+0.53*unit(2.0*t);
    cell.y += 0.33*lift+0.26*sin(4.2*shear-5.0*t);
    return fbm(cell+vec2f(0.34*noise2(2.6*cell)));
}
fn draw(uv: vec2f) -> vec4f {
    var p: vec2f = summit(uv*uniforms.resolution);
    var t: f32 = 6.2831853*fract(uniforms.time);
    var power: f32 = blast(t);
    var env: vec2f = p-vec2f(0.38*(uniforms.travel-0.5),0.0);
    var n: f32 = fbm(env*vec2f(3.0,11.0)+unit(t)*0.53);
    var dusk: vec3f = vec3f(0.454,0.087,0.023)*exp(-abs(0.07+env.y)*7.0);
    var c: vec3f = vec3f(0.014,0.022,0.043)+dusk*(0.19+0.74*n);
    c *= 0.54+0.53*n;
    if (env.y<0.095) {
        for (var i: i32 = 0; i<3; i++) {
            var k: f32 = f32(i);
            var ridge: f32 = 0.28*fbm(vec2f((env.x+k*0.067*uniforms.travel)*5.2,11.0*k))-0.195-0.053*k;
            var rock: vec3f = vec3f(0.093,0.028,0.023)*(1.0-0.32*k)+0.27*dusk*glow(env.y-ridge,0.029);
            c = mix(c,rock,ink(env.y-ridge,0.002));
        }
    }
    // Incandescence reaches the top of the column after the vent fires.
    var y: f32 = max(0.0,p.y);
    var arrival: f32 = 0.5+0.5*cos(3.0*t-12.2*y);
    var roll: f32 = 0.5+0.5*sin(t*5.0+4.0*uniforms.wind);
    var discharge: f32 = 0.5+0.5*cos(5.0*t+1.27*sin(3.0*t)+0.26);
    var flash: f32 = sq(sq(sq(sq(discharge))))*uniforms.charge;
    var flicker: f32 = 0.37+0.63*sq(sq(0.5+0.5*sin(41.0*t)));
    var surge: f32 = flash*flicker;
    var q: vec2f = vec2f(p.x-y*(0.19+0.54*uniforms.wind),p.y);
    var width: f32 = 0.061+0.51*y+0.124*arrival*smoothstep(0.0,0.27,y)+0.26*smoothstep(0.201,0.473,y);
    var influence: f32 = 1.0-smoothstep(width+0.049,width+0.49,abs(q.x));
    var smoke: f32 = 0.48;
    if (influence>0.0 && p.y> -0.147) {
        var a: f32 = billow(q,t);
        var b: f32 = billow(q-vec2f(-0.005,0.012),t);
        smoke = mix(smoke,a,influence*smoothstep(-0.14,-0.041,p.y));
        var edge: f32 = abs(q.x)-width-0.87*(smoke-0.462)*(0.22+1.3*y);
        var column: f32 = ink(edge,0.034+0.048*y)*smoothstep(-0.07,0.126,p.y)*influence;
        var rim: f32 = sat(0.16+3.5*(a-b));
        var scatter: f32 = glow(q.x,0.068+0.23*y)*exp(-5.1*y);
        var gas: vec3f = vec3f(0.0028,0.0046,0.009)*sq(1.33-smoke);
        gas += vec3f(0.036,0.044,0.068)*rim*glow(edge,0.096);
        gas += vec3f(2.79,0.225,0.015)*power*scatter*(0.045+1.26*rim)*smoothstep(0.286,0.625,smoke);
        var depth: f32 = sat(0.35+0.67*smoke+0.24*rim);
        var front: f32 = glow(y-0.29,0.16)*glow(q.x,0.36);
        gas += vec3f(0.43,0.49,0.84)*surge*front*depth*(0.22+0.8*rim);
        gas += vec3f(0.093,0.022,0.017)*arrival*rim*glow(edge,0.16);
        gas += vec3f(0.069,0.047,0.038)*glow(edge,0.095)*sat(1.26*smoke-0.33);
        c = mix(c,gas,column);
        c += vec3f(0.229,0.023,0.001)*power*glow(edge,0.024)*scatter*influence;
    }
    c += vec3f(2.07,0.182,0.004)*power*glow(length(q*vec2f(1.03,0.792)),0.069)*(0.12+1.1*sq(smoke));
    // A fork propagates through the charged plume.
    if (p.y>0.024 && p.y<0.612 && flash>0.001) {
        var bend: f32 = 0.39*sin(2.0*t+0.71);
        var path: f32 = 0.051+0.55*uniforms.wind*y+bend*(0.39-y);
        var strike: f32 = floor((5.0*t+1.27*sin(3.0*t)+3.40159)*0.15915494);
        var r: f32 = 7.03+5.0*fract(strike*0.2);
        var jitter: f32 = fbm(vec2f(11.6*y,r))-0.478;
        var split: f32 = fbm(vec2f(51.0*y,2.1*r))-0.49;
        var x: f32 = path+0.221*jitter+0.046*split;
        var d: f32 = abs(p.x-x);
        var leader: f32 = glow(d,0.0016)+0.28*glow(d,0.009);
        for (var j: i32 = 0; j<5; j++) {
            var id: f32 = f32(j);
            var dir: f32 = cos(3.14159265*id);
            var drop: f32 = 0.487-0.061*id-y;
            var tip: f32 = 0.147+0.094*sin(id*12.0+1.82);
            var crawl: f32 = noise2(vec2f(48.0*drop,19.0*id+r))-0.51;
            var crooked: f32 = 0.031*crawl+0.021*sin(drop*76.0+id*2.49)+0.063*split;
            var spread: f32 = drop*(0.37+0.51*roll+0.18*id+1.03*sin(id*9.0+roll));
            spread += crooked*smoothstep(0.0,0.041,drop)+2.1*drop*drop;
            var branch: f32 = abs(p.x-x+dir*spread);
            var envelope: f32 = smoothstep(-0.003,0.006,drop)*(1.0-smoothstep(0.066,0.125+tip,drop));
            leader += envelope*((0.73-0.089*id)*glow(branch,0.00221)+0.07*glow(branch,0.011));
        }
        var energy: f32 = surge*smoothstep(0.033,0.167,y)*ink(y-0.495,0.103);
        c += vec3f(1.57,1.43,2.23)*energy*(2.89*leader+0.19*glow(d,0.058));
    }
    return vec4f(c,1.0);
}

@fragment
fn main(@location(0) uv: vec2f) -> @location(0) vec4f {
    return draw(vec2f(uv.x,1.0-uv.y));
}
