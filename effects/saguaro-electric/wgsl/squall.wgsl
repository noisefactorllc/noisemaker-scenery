// SPDX-FileCopyrightText: 2026 Noise Factor LLC
// SPDX-License-Identifier: MIT

struct Uniforms {
    resolution: vec2f,
    time: f32,
    travel: f32,
    approach: f32,
    altitude: f32,
    sunset: f32,
    lightning: f32,
    rain: f32,
    spines: f32,
    wind: f32,
    blossoms: f32,
    petals: f32,
    focus: f32,
}
@group(0) @binding(0) var<uniform> uniforms: Uniforms;
@group(0) @binding(1) var fieldSampler: sampler;
@group(0) @binding(2) var vaporTex: texture_2d<f32>;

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

fn fbm(q: vec2f) -> f32 {
    var p: vec2f = q;
    var a: f32 = 0.51;
    var v: f32 = 0.0;
    for (var i: i32 = 0; i < 6; i++) {
        v += a*noise2(p);
        p = vec2f(1.63*p.x-1.25*p.y,1.25*p.x+1.63*p.y)+vec2f(8.31,3.17);
        a *= 0.5;
    }
    return v;
}

fn sat(a: f32) -> f32 { return clamp(a,0.0,1.0); }
fn sq(a: f32) -> f32 { return a*a; }
fn turn(p: vec2f, a: f32) -> vec2f {
    return p*cos(a)+vec2f(-p.y,p.x)*sin(a);
}

fn tau() -> f32 { return 6.28318530718*fract(uniforms.time); }
fn bell(x: f32) -> f32 { return exp(-x*x); }
fn flash() -> f32 {
    var t: f32 = tau();
    var a: f32 = pow(sat(0.5+0.5*cos(t)),41.0);
    var b: f32 = pow(sat(0.5+0.5*cos(t-2.74)),74.0);
    var c: f32 = pow(sat(0.5+0.5*cos(t-4.22)),35.0);
    return (a+0.83*b+0.51*c)*uniforms.lightning;
}

fn viewRay(uv: vec2f) -> vec3f {
    var t: f32 = tau();
    var up: f32 = 1.0-smoothstep(0.56,1.43,uniforms.resolution.x/uniforms.resolution.y);
    var p: vec2f = (uv-vec2f(0.5))*uniforms.resolution/min(uniforms.resolution.y,uniforms.resolution.x*1.23);
    p = turn(p,0.019*sin(2.0*t)-0.016*sin(t));
    var yz: vec2f = turn(vec2f(p.y,0.971-0.289*up),0.032+0.088*uniforms.altitude-0.014*cos(3.0*t));
    var xz: vec2f = turn(vec2f(p.x,yz.y),0.19*(uniforms.travel-0.5)-0.026*sin(t)-0.102*up);
    return normalize(vec3f(xz.x,yz.x,xz.y));
}
fn sun() -> vec3f { return normalize(vec3f(-0.263,0.052+0.061*uniforms.sunset,1.0)); }
fn forkX() -> f32 { return 0.335+0.077*sin(tau())+0.116*(cos(tau())-1.0); }

fn volumeAt(p: vec3f) -> vec2f {
    var q: vec3f = min(fract(p)*64.0,vec3f(63.99991));
    var z: f32 = floor(q.z);
    var tile: vec2f = vec2f(z-8.0*floor(z/8.0),floor(z/8.0));
    var coord: vec2f = q.xy+tile*65.0;
    let f = textureSampleLevel(vaporTex,fieldSampler,(coord+vec2f(0.5))/520.0,0.0);
    return mix(f.xz,f.yw,fract(q.z));
}
// Integrate the underside of the anvil. Optical depth also masks
// branches on the far side of the bank in the full-size pass.
fn draw(uv: vec2f) -> vec4f {
    var ray: vec3f = viewRay(uv);
    if (ray.y < -0.039) { return vec4f(0.0); }
    var p: vec2f = ray.xy/ray.z;
    var t: f32 = tau();
    var shift: vec2f = vec2f(cos(t),sin(t));
    var sol: vec2f = p-sun().xy/sun().z;
    var ember: f32 = bell(3.37*sol.x)*bell(17.9*sol.y);
    var glow: f32 = bell(5.61*sol.x)*bell(89.7*sol.y);
    var bolt: f32 = flash();
    var strike: vec2f = p-vec2f(forkX(),0.351);
    var halo: f32 = bell(3.77*strike.x)*bell(4.47*strike.y);
    var gust: vec2f = vec2f(0.153*shift.y,0.047*shift.x);
    var band: f32 = fbm(vec2f(6.7*p.x,61.7*p.y)+gust);
    var fracture: f32 = fbm(vec2f(17.1*p.x,191.3*p.y)+vec2f(1.47*band)+0.61*gust);
    var slot: f32 = smoothstep(0.32,0.61,0.78*band+0.43*fracture);
    var air: vec3f = mix(vec3f(0.71,0.104,0.051),vec3f(0.073,0.028,0.111),smoothstep(0.051,0.219,p.y));
    air += vec3f(1.719,0.263,0.027)*ember+vec3f(5.87,1.94,0.031)*glow;
    air *= vec3f(0.119,0.057,0.063)+vec3f(0.91,0.81,0.96)*slot;
    air += vec3f(5.91,4.39,1.49)*bell(103.0*length(sol));
    air += vec3f(1.771,0.471,0.964)*bolt*halo;
    var slip: f32 = p.x-p.y*0.217+0.045*sin(0.94+3.17*p.x)+0.059*sin(t);
    var streak: f32 = fbm(vec2f(46.1*slip+0.38*shift.x,3.41*p.y+0.27*shift.y));
    var veil: f32 = noise2(vec2f(264.0*slip+0.94*shift.x,9.43*p.y+shift.y));
    var sheets: f32 = smoothstep(-0.031,0.23,p.x+0.139*streak)*(1.0-smoothstep(0.159,0.391,p.y+0.043*streak));
    var depth: f32 = uniforms.rain*sheets*(0.21+1.21*sq(streak)+0.29*veil);
    var spray: vec3f = vec3f(0.237,0.129,0.243)*(0.34+0.81*streak+0.13*veil);
    spray += vec3f(0.882,0.31,0.591)*bolt*bell(4.91*strike.x)*(0.131+sq(streak));
    air = mix(air,spray,1.0-exp(-2.86*depth));
    var trans: f32 = 1.0;
    var clear: f32 = 1.0;
    var integrated: vec3f = vec3f(0.0);
    if (p.y > 0.069) {
        var drift: vec3f = vec3f(0.26*sin(t),0.039*sin(t*2.0),0.21*cos(t));
        var low: f32 = max(0.61,0.22/max(0.07,p.y));
        var high: f32 = min(3.61,1.27/max(0.07,p.y));
        var stepD: f32 = (high-low)/21.0;
        var sliceD: f32 = stepD/4.0;
        var lastCloud: vec4f = vec4f(-1.0);
        var lastLight: vec3f = vec3f(0.0);
        var red: f32 = bell(3.71*sol.x)*bell(11.71*(p.y-0.138));
        var lamp: vec3f = vec3f(2.21*forkX(),0.83,2.21);
        for (var i: i32 = 0; i <= 21; i++) {
            var z: f32 = low+f32(i)*stepD;
            var pos: vec3f = z*vec3f(p,1.0);
            var q: vec3f = (pos+drift)*vec3f(0.411,0.79,0.484);
            q.y += 0.051*sin(q.x*6.17+q.z*4.81+0.391*sin(t));
            var front: vec2f = volumeAt(q);
            var small: vec2f = volumeAt(3.21*q+vec3f(0.024*front.x,0.071,0.11));
            var billow: f32 = front.x+0.197*small.x;
            var base: f32 = 0.29+0.06*pos.x+0.051*z+0.087*sin(3.7*q.x+5.3*q.z)-0.061*bell(2.11*strike.x);
            var height: f32 = pos.y-base+0.56*(billow-0.791);
            var toBolt: vec3f = lamp-pos;
            var r: f32 = max(0.01,length(toBolt));
            var toLight: vec3f = mix(vec3f(-0.51,0.44,0.74),toBolt/r,bolt);
            var blocker: f32 = volumeAt(q+toLight*0.073).x;
            var direct: f32 = sat(0.26+1.71*(front.x-blocker)+0.053*front.y+0.037*small.y);
            var cloud: vec4f = vec4f(height,billow,direct,small.x);
            var light: vec3f = vec3f(exp(-2.4*r),exp(-1.67*blocker),z);
            // Integrate extinction and the thin sunlit shell inside each
            // interval. Both endpoints contribute even at a crossing.
            if (i>0 && max(lastCloud.x,height)>-0.041 && max(lastCloud.y,billow)>0.424) {
                for (var j: i32 = 0; j < 4; j++) {
                    var f: f32 = (f32(j)+0.5)/4.0;
                    var opt: vec4f = mix(lastCloud,cloud,f);
                    var illum: vec3f = mix(lastLight,light,f);
                    var rho: f32 = smoothstep(-0.041,0.073,opt.x)*smoothstep(0.424,0.71,opt.y);
                    var rim: f32 = sat(0.06+opt.z*(1.0-0.79*rho)+0.61*bell((opt.x-0.053)*11.91));
                    var violet: vec3f = mix(vec3f(0.007,0.004,0.015),vec3f(0.157,0.114,0.189),sq(rim)+0.17*opt.z);
                    violet += vec3f(0.971,0.164,0.036)*red*(0.11+0.69*rim);
                    var bloom: f32 = (0.113*halo+2.193*illum.x)*(0.059+1.38*opt.z+sq(rim))*bolt;
                    var color: vec3f = violet+vec3f(2.11,0.491,0.93)*bloom*(0.12+illum.y);
                    var a: f32 = 1.0-exp(-11.61*sliceD*rho);
                    integrated += trans*a*color*(0.53+0.86*opt.w);
                    trans *= 1.0-a;
                    clear *= 1.0-a*(1.0-smoothstep(1.61,2.21,illum.z));
                }
            }
            lastCloud = cloud;
            lastLight = light;
            if (trans<0.008) { break; }
        }
    }
    var sky: vec3f = integrated+trans*air;
    sky += vec3f(0.71,0.217,0.53)*bolt*depth*bell(8.13*(strike.x-0.086*p.y));
    return vec4f(sky,clear);
}

@fragment
fn main(@location(0) uv: vec2f) -> @location(0) vec4f {
    return draw(vec2f(uv.x,1.0-uv.y));
}
