// SPDX-FileCopyrightText: 2026 Noise Factor LLC
// SPDX-License-Identifier: MIT

struct Uniforms {
    resolution: vec2f,
    time: f32,
    travel: f32,
    approach: f32,
    altitude: f32,
    azure: f32,
    dunes: f32,
    breach: f32,
    lift: f32,
    gilt: f32,
    sunburst: f32,
    spindrift: f32,
    focus: f32,
}
@group(0) @binding(0) var<uniform> uniforms: Uniforms;
@group(0) @binding(1) var saltTex: texture_2d<f32>;
@group(0) @binding(2) var poseTex: texture_2d<f32>;
@group(0) @binding(3) var peakTex: texture_2d<f32>;
@group(0) @binding(4) var sieveTex: texture_2d<f32>;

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

fn lap() -> f32 { return 6.28318530718*fract(uniforms.time); }
fn wrap(z: f32) -> f32 { return z-64.0*floor(z/64.0); }
fn runZ() -> f32 { return 64.0*fract(uniforms.travel); }

fn camera() -> vec3f {
    var t: f32 = lap();
    var sway: f32 = 0.67*sin(2.0*t)+0.12*sin(5.0*t);
    return vec3f(sway+1.358*(uniforms.approach-0.5),1.306+1.06*(uniforms.altitude-0.5)+0.085*sin(3.0*t),0.0);
}

fn viewRay(uv: vec2f) -> vec3f {
    var t: f32 = lap();
    var up: f32 = 1.0-smoothstep(0.56,1.61,uniforms.resolution.x/uniforms.resolution.y);
    var p: vec2f = (uv-vec2f(0.5))*uniforms.resolution/min(uniforms.resolution.y,uniforms.resolution.x*1.24);
    p = turn(p,0.041*sin(2.0*t)+0.019*sin(5.0*t));
    var yz: vec2f = turn(vec2f(p.y,0.94-0.321*up+0.033*cos(t)),-0.097-0.046*sin(2.0*t+0.3));
    var xz: vec2f = turn(vec2f(p.x,yz.y),0.079*sin(2.0*t)+0.061*(uniforms.approach-0.5));
    return normalize(vec3f(xz.x,yz.x,xz.y));
}
fn daylight() -> vec3f {
    return normalize(vec3f(0.817+0.134*sin(lap()),0.553+0.023*cos(lap()),1.0));
}
fn gauss(d: f32) -> f32 { return exp(-d*d); }

// Position the five wheel-thrown rims along a closed route. A moving
// coordinate frame keeps the same vessel visible until it passes behind.
fn kettle(i: f32) -> vec4f {
    var t: f32 = lap();
    var x: f32 = 1.11*sin(i*4.51)+0.47*cos(i*6.78);
    var y: f32 = -0.191-0.41*uniforms.lift*(0.5-0.5*sin(t+i));
    var z: f32 = 6.43+12.8*i+1.456*sin(4.01*i);
    var r: f32 = 4.97+0.724*cos(4.53*i)+0.24*sin(t+i);
    if (i == 0.0) { x = -0.262; r = 5.69; y = 0.081; z = 5.46; }
    if (i == 1.0) { z = 15.18; r = 5.871; x = -0.873; y -= 0.371; }
    if (i == 2.0) { z = 29.73; y -= 0.56; x = 0.631; r += 0.461; }
    if (i == 3.0) { r += 0.527; y -= 0.93; x = -1.371; }
    return vec4f(x,y,z,r);
}
fn band(i: f32) -> vec4f {
    var t: f32 = lap();
    var w: f32 = 1.412+0.358*cos(8.5*i);
    var halfZ: f32 = 0.453+0.121*sin(9.27*i);
    var yaw: f32 = 0.308*cos(3.07*i+0.35)+0.076*sin(t+2.91*i);
    var lean: f32 = 0.154*cos(4.41*i)+0.085*uniforms.lift*sin(2.0*t+3.33*i);
    if (i == 1.0) { yaw = 0.591; lean = -0.318; w = 1.761; }
    if (i == 2.0) { yaw = -0.31; lean = 0.213; w *= 0.71; }
    if (i == 3.0) { yaw = -0.328; lean = 0.32; }
    return vec4f(w,halfZ,yaw,lean);
}
fn rupture(i: f32) -> f32 {
    if (i == 1.0) { return 0.339+0.184*sin(lap()+0.2); }
    if (i == 2.0) { return -1.21+0.081*cos(lap()*2.0); }
    return 0.671*cos(3.89*i)-0.182*sin(7.2*i)+0.172*sin(lap()*2.0+2.55*i);
}
fn aperture(i: f32) -> f32 {
    if (i == 1.0) { return 0.251+0.211*uniforms.breach; }
    if (i == 3.0) { return 0.431+0.204*uniforms.breach; }
    if (i == 4.0) { return 0.24+0.26*uniforms.breach; }
    return 0.097+0.246*uniforms.breach+0.063*sin(3.0*lap()+1.123*i);
}
fn toArc(p: vec3f, frame: vec4f) -> vec3f {
    var a: vec2f = turn(p.xz,frame.z);
    return vec3f(a.x,turn(vec2f(p.y,a.y),frame.w));
}
fn fromArc(p: vec3f, frame: vec4f) -> vec3f {
    var a: vec2f = turn(p.yz,-frame.w);
    return vec3f(turn(vec2f(p.x,a.y),-frame.z),a.x).xzy;
}

fn tileNoise(p: vec2f, count: f32) -> f32 {
    var q: vec2f = vec2f(p.x,p.y*count/64.0);
    var i: vec2f = floor(q);
    var u: vec2f = fract(q);
    u = u*u*(vec2f(3.0)-2.0*u);
    var j: f32 = i.y-count*floor(i.y/count);
    var k: f32 = j+1.0-count*floor((j+1.0)/count);
    return mix(mix(hashCell(vec2f(i.x,j)),hashCell(vec2f(i.x+1.0,j)),u.x),
               mix(hashCell(vec2f(i.x,k)),hashCell(vec2f(i.x+1.0,k)),u.x),u.y);
}

fn airlight(col: vec3f, z: f32) -> vec3f {
    var mist: f32 = 1.0-exp(-0.000239*max(z-5.0,0.0)*max(z-5.0,0.0));
    mist *= 0.843;
    return mix(col,vec3f(0.673,0.822,1.18),mist);
}
// Layer distant snow shelves behind the salt. The finer wind wisps
// run along the high cloud filaments and across the clearcoat.
fn firmament(ray: vec3f) -> vec3f {
    var v: vec2f = ray.xz;
    var q: vec2f = v/max(0.0001,length(v));
    var h: f32 = ray.y;
    var t: f32 = lap();
    var uv: vec2f = v/(0.211+max(h,0.0));
    var wind: vec2f = vec2f(0.231*sin(t),0.17*cos(t));
    var cloud: vec2f = turn(uv,0.49)*vec2f(2.731,6.191)+wind;
    cloud.y += 0.491*sin(1.41*cloud.x+0.31*sin(t))+0.21*sin(2.17*cloud.x+1.13*uv.y)+1.117*(fbm(uv*3.79+wind)-0.5);
    var wisps: f32 = fbm(cloud);
    var sweep: f32 = fbm(vec2f(0.89*cloud.x+1.4*wisps,cloud.y+4.71*wisps));
    var grain: f32 = noise2(cloud*vec2f(4.17,9.73)+vec2f(3.1*sweep));
    var vapor: f32 = smoothstep(0.471,0.891,0.47*wisps+0.47*sweep+0.123*grain);
    var top: vec3f = mix(vec3f(0.057,0.167,0.611),vec3f(0.003,0.037,0.287),uniforms.azure);
    var color: vec3f = mix(vec3f(0.397,0.761,1.531),top,1.0-exp(-4.91*max(0.0,h)));
    color += vec3f(0.771,0.83,0.911)*vapor*(0.61+0.31*grain)*smoothstep(0.051,0.19,h);
    if (h<0.171) {
        for (var i: i32 = 0; i<3; i++) {
            var k: f32 = f32(i);
            var a: vec2f = q*(3.71+k)+vec2f(0.137*cos(t+k),11.71*k);
            var rise: f32 = fbm(a);
            var spire: f32 = 0.057*exp(-23.71*abs(q.x-0.501+0.17*k));
            spire += 0.041*exp(-19.11*abs(q.x+0.373+0.139*k));
            var peak: f32 = 0.019+0.061*rise+spire-0.021*k-0.043*gauss((q.x-0.061)*5.17);
            peak += 0.033*(fbm(a*7.1)-0.49)+0.013*(noise2(a*51.71)-0.5);
            var gap: f32 = peak-h;
            if (gap<=0.0) { continue; }
            var lean: f32 = 2.0*smoothstep(0.347,0.617,rise+0.173*sin(37.0*q.x+k))-1.0;
            var folded: vec2f = vec2f(q.x*159.31+147.73*h*lean+q.y*77.0,47.31*h+37.0*k);
            var slope: f32 = fbm(folded*0.237);
            var spur: f32 = fbm(folded+vec2f(3.31*slope,h));
            var sunward: f32 = smoothstep(0.341,0.683,0.674*slope+0.637*spur-0.139);
            var depth: f32 = smoothstep(0.01,0.087,gap);
            var snow: vec3f = mix(vec3f(0.181,0.31,0.61),vec3f(1.89,1.79,1.91),sunward);
            snow *= 0.81+0.37*spur;
            snow = mix(snow,vec3f(0.84,1.031,1.43),0.187+0.637*depth-0.11*k);
            color = mix(color,snow,smoothstep(0.0,0.0021,gap));
        }
    }
    var s: f32 = smoothstep(-0.21,0.011,h);
    var bed: vec3f = mix(vec3f(0.33,0.49,0.85),vec3f(1.11,1.19,1.37),s);
    return mix(bed,color,smoothstep(-0.019,0.014,h));
}
fn star(ray: vec3f) -> vec3f {
    var sun: vec3f = daylight();
    var d: f32 = length(ray-sun);
    var q: vec2f = ray.xy/ray.z-sun.xy/sun.z;
    var a: f32 = atan2(q.y,q.x+0.000001);
    var streak: f32 = pow(sq(cos(7.0*a+0.41)),6.0);
    var flare: f32 = 0.036/(0.042+5.19*d*d)+8.34*gauss(d/0.022);
    flare += 1.33*streak*exp(-d*19.8)+0.36*gauss(d*6.45);
    return vec3f(1.0,0.861,0.684)*flare*uniforms.sunburst;
}

fn flatland(p: vec2f) -> vec4f {
    var u: vec2f = vec2f(clamp(383.5+p.x*17.0,0.0,766.99),(p.y+runZ())*14.0-0.5);
    var f: vec2f = fract(u);
    var j: i32 = i32(floor(u.y));
    j = (j+896)%896;
    var a: vec2i = vec2i(i32(u.x),j);
    var b: vec2i = vec2i(a.x,(j+1)%896);
    var h: vec4f = mix(textureLoad(saltTex,a,0),textureLoad(saltTex,a+vec2i(1,0),0),f.x);
    var k: vec4f = mix(textureLoad(saltTex,b,0),textureLoad(saltTex,b+vec2i(1,0),0),f.x);
    return mix(h,k,f.y);
}

// Skip empty tiles. Within a cell the height along the ray is quadratic
// because the same bilinear floor is used for contact and shading.
fn floorHit(eye: vec3f, ray: vec3f) -> f32 {
    var gridOrigin: vec2f = vec2f(eye.x,eye.z+runZ())*vec2f(17.0,14.0)+vec2f(383.5,-0.5);
    var velocity: vec2f = ray.xz*vec2f(17.0,14.0);
    var dir: vec2f = step(vec2f(0.0),velocity);
    var inv: vec2f = (dir*2.0-vec2f(1.0))/max(abs(velocity),vec2f(0.0000001));
    var span: f32 = min(57.7/max(ray.z,0.00001),(22.33-abs(eye.x))/max(0.00001,abs(ray.x)));
    if (ray.x*eye.x<0.0) { span = min(57.7/max(ray.z,0.00001),(22.33+abs(eye.x))/max(0.00001,abs(ray.x))); }
    var a: f32 = 0.0;
    var checkTo: f32 = 0.0;
    for (var k: i32 = 0; k<1361; k++) {
        if (a>=span) { break; }
        var h: f32 = eye.y+ray.y*a;
        if (ray.y>0.0 && h>4.55) { break; }
        var g: vec2f = gridOrigin+velocity*(a+0.000026);
        if (a>=checkTo-0.000001) {
            var tile: vec2f = floor(g*0.125);
            var boundary: vec2f = ((tile+dir)*8.0-gridOrigin)*inv;
            checkTo = min(span,min(boundary.x,boundary.y));
            var ceiling: f32 = textureLoad(peakTex,vec2i(i32(tile.x),(i32(tile.y)+112)%112),0).x;
            if (min(h,eye.y+ray.y*checkTo)>ceiling) {
                a = max(a+0.00001,checkTo);
                continue;
            }
        }
        var cell: vec2f = floor(g);
        var next: vec2f = (cell+dir-gridOrigin)*inv;
        var b: f32 = min(span,min(next.x,next.y));
        var i: vec2i = (vec2i(cell)+vec2i(768,896))%vec2i(768,896);
        var j: vec2i = (i+vec2i(1))%vec2i(768,896);
        var h00: f32 = textureLoad(saltTex,i,0).x;
        var h10: f32 = textureLoad(saltTex,vec2i(j.x,i.y),0).x;
        var h01: f32 = textureLoad(saltTex,vec2i(i.x,j.y),0).x;
        var h11: f32 = textureLoad(saltTex,j,0).x;
        if (min(h,eye.y+ray.y*b)<=max(max(h00,h10),max(h01,h11))) {
            var uv: vec2f = gridOrigin+velocity*a-cell;
            var sl: vec2f = vec2f(h10-h00,h01-h00);
            var twist: f32 = h00-h10-h01+h11;
            var c: f32 = h-h00-dot(uv,sl)-twist*uv.x*uv.y;
            if (c<=0.0) { return a; }
            var m: f32 = ray.y-dot(velocity,sl)-twist*dot(uv,velocity.yx);
            var q: f32 = -twist*velocity.x*velocity.y;
            var disc: f32 = m*m-4.0*q*c;
            if (disc>=0.0) {
                var denom: f32 = sqrt(disc)-m;
                if (denom>0.0000001) {
                    var root: f32 = a+2.0*c/denom;
                    if (root<=b) { return root; }
                }
            }
        }
        a = max(a+0.00001,b);
    }
    return 132.0;
}
fn crystal(p: vec3f, ray: vec3f, d: f32) -> vec3f {
    var g: vec4f = flatland(p.xz);
    var e: f32 = 0.024 + d * 0.0020;
    var a: vec2f = vec2f(e, 0.0);
    var dx: f32 = flatland(p.xz + a).x - flatland(p.xz - a).x;
    var dz: f32 = flatland(p.xz + a.yx).x - flatland(p.xz - a.yx).x;
    var z: f32 = p.z + runZ();
    var s: f32 = 0.09817477 * z;
    var grain: f32 = tileNoise(vec2f(98.0 * p.x, z), 6876.0);
    var dust: f32 = tileNoise(vec2f(268.0 * p.x, z), 16931.0);
    var footprint: f32 = d/(min(uniforms.resolution.x,uniforms.resolution.y)*max(0.17,-ray.y));
    var filtered: f32 = smoothstep(0.0091,0.057,footprint);
    var angular: f32 = tileNoise(vec2f(51.0*p.x,z),2861.0);
    var facets: f32 = tileNoise(vec2f(23.1*p.x,z),1387.0);
    var nugget: f32 = mix(angular,facets,smoothstep(0.005,0.024,footprint));
    var grainLight: f32 = pow(sat(nugget*0.67+facets*0.463),11.0);
    var resolve: f32 = 1.0-smoothstep(0.021,0.077,footprint);
    grain = mix(grain,0.51,filtered*0.87);
    dust = mix(dust,0.49,filtered);
    var wave: f32 = 21.13 * p.x + 273.0 * s + 12.3 * g.z + 1.92 * g.w + 66.2 * sin(0.187 * p.x + 2.0 * s + 0.083 * g.z);
    var small: f32 = cos(2.0 * wave + 0.061 * sin(74.0 * s) + 0.6);
    var ripples: f32 = (sin(wave) + 0.26 * small) * (1.0 - smoothstep(2.2, 9.2, d));

    var normal: vec3f = normalize(vec3f(-dx, 2.0 * e, -dz) + e * vec3f(0.167, 0.0, 0.31) * ripples);
    var key: f32 = sat(0.96 * dot(normal, daylight()) + 0.22);
    var bed: f32 = 0.54 + 0.28 * grain + 0.26 * dust + 0.12 * g.w + 0.093 * ripples + resolve*0.41*(nugget-0.49);

    var sparkle: f32 = pow(sat(0.56 * grain + 0.64 * dust), 13.0);
    var flashes: f32 = sq(0.50 + 0.50 * sin(2.0 * lap() + grain * 15.0 + p.x * 13.0 + s * 317.0));
    var shadowBlue: vec3f = vec3f(0.139, 0.201, 0.411);
    var sunlitSalt: vec3f = vec3f(1.97, 1.83, 1.81) * key * (1.0 - 0.97 * g.y);
    var pearl: vec3f = (shadowBlue + sunlitSalt) * bed;
    pearl += vec3f(3.8, 3.4, 3.1) * sparkle * flashes * (1.0 - 0.72 * g.y);

    pearl += vec3f(2.9,2.73,2.59)*grainLight*resolve*(0.39+0.71*flashes)*(1.0-0.63*g.y);
    var bank: f32 = smoothstep(15.1, 22.31, abs(p.x));
    var closeGrain: f32 = 1.0-smoothstep(2.31,7.13,d);
    var sharp: f32 = tileNoise(vec2f(112.7*p.x,z),7331.0);
    pearl *= 1.0+closeGrain*0.337*(sharp-0.5);
    pearl += vec3f(5.73,5.57,4.73)*pow(sat(sharp*0.811+angular*0.41),18.0)*flashes*closeGrain*(1.0-g.y);
    return airlight(mix(pearl, vec3f(0.70, 0.84, 1.18), bank), p.z);
}

// Petals are nested rosettes. Ink pools in the hollows and wicks into
// the edge of the porcelain. Stamen filaments meet a gilded seed head.
fn peony(base: vec3f, p: vec2f, seed: f32) -> vec3f {
    var r: f32 = length(p);
    if (r > 1.049) { return base; }
    var a: f32 = atan2(p.y,p.x+0.00001);
    var result: vec3f = base;
    for (var j: i32 = 0; j < 5; j++) {
        var i: f32 = f32(j);
        var n: f32 = 9.0-i;
        var b: f32 = a*n+41.18*seed+2.781*i+1.31*r+0.31*sin(3.0*a+seed);
        var lip: f32 = sqrt(max(0.0,0.5+0.5*cos(b)));
        var petal: f32 = 0.733+0.257*lip+0.017*sin(3.0*b+seed)+0.029*sin(7.0*a+3.21*i);
        var scale: f32 = 1.0-i*0.179;
        var q: f32 = r/scale;
        var margin: f32 = petal-q;
        var line: f32 = gauss((margin-0.016)/0.037);
        var pool: f32 = 0.5+0.5*cos(37.0*b/n+4.61*petal+6.31*r);
        var veins: f32 = 0.5+0.5*sin(116.0*a+10.3*r+4.14*pool);
        var white: f32 = smoothstep(0.281,0.996,q+0.115*pool)*sat(0.736+0.386*sin(3.0*b/n+seed*74.62)+0.177*veins);
        var hue: vec3f = mix(vec3f(0.003,0.013,0.134),vec3f(0.588,0.672,1.065),sq(white));
        hue += vec3f(0.044,0.077,0.202)*veins*pool;
        hue *= 1.0-0.79*line;
        result = mix(result,hue,smoothstep(-0.008,0.025,margin));
    }
    var center: f32 = 0.124+0.043*cos(14.0*a);
    result = mix(result,vec3f(0.011,0.003,0.024),1.0-smoothstep(0.086,0.156,r));
    result += vec3f(2.697,1.282,0.19)*gauss((r-center)/0.023)*pow(sq(cos(7.0*a)),5.0);
    return result;
}

// Comb the wash into a breaking wave around an off-centre eye.
// The outline, foam and hairlines share the same curved field.
fn scrollwork(base: vec3f, p: vec2f, id: f32) -> vec3f {
    var q: vec2f = p-vec2f(0.084+0.132*id,-0.318);
    var r: f32 = length(q);
    if (r > 0.81) { return base; }
    var w: vec2f = turn(q,-5.91*exp(-r*3.04));
    var line: f32 = w.y+0.028*sin(11.41*w.x+id)+0.102*sin(3.49*w.x);
    var inside: f32 = 1.0-smoothstep(-0.02,0.004,line);
    var edge: f32 = gauss(line/0.009);
    var tail: f32 = 1.0-smoothstep(0.31,0.793,r);
    var stripe: f32 = sin(89.91*line+14.21*w.x+sin(83.1*line+6.931*w.x));
    var thin: f32 = sin(141.61*line+18.49*w.x);
    var cobalt: vec3f = vec3f(0.005,0.023,0.166);
    var foam: vec3f = vec3f(0.891,0.917,0.976);
    var wash: vec3f = mix(cobalt,foam,smoothstep(0.157,1.56,stripe+0.284*thin+0.212));
    var ink: vec3f = mix(base,wash,inside*tail);
    ink = mix(ink,cobalt,edge*tail);
    var dotline: f32 = fract(22.9*w.x)-0.5;
    var bead: f32 = length(vec2f(dotline*0.042,line-0.021-0.007*cos(59.8*w.x)));
    var border: f32 = 1.0-smoothstep(0.009,0.016,bead);
    ink = mix(ink,mix(foam,cobalt,smoothstep(0.006,0.011,bead)),border*tail);
    return ink;
}

fn painted(uv: vec2f, seed: f32) -> vec3f {
    var seep: f32 = noise2(uv*71.82);
    var p: vec2f = uv+vec2f(0.009*seep)+vec2f(seed*6.47,0.0);
    var k: f32 = floor(p.x/2.78);
    p = vec2f(p.x-k*2.78-1.39,p.y);
    var id: f32 = hashCell(vec2f(k,floor(seed*72.0)));
    var side: f32 = 1.0;
    if (id > 0.54) { side = -1.0; }
    p = vec2f(p.x,side*p.y);
    var blue: vec3f = vec3f(0.004,0.016,0.136);
    var milk: vec3f = vec3f(1.108,1.006,0.937)*(0.893+0.17*seep);
    var vine: f32 = p.y-0.26*sin(3.11*p.x)-0.039*sin(11.86*p.x);
    var curveA: f32 = abs(vine);
    var twig: f32 = abs(vine-0.138*sin(7.46*p.x+0.459));
    var ink: f32 = 1.0-smoothstep(0.012,0.021,min(curveA,1.96*twig));
    var base: vec3f = mix(milk,blue,ink);
    // Leaves on alternating sides of the stem with a comb of lateral veins.
    for (var j: i32 = 0; j < 2; j++) {
        var s: f32 = 2.0*f32(j)-1.0;
        var rank: f32 = floor(p.x*4.13+0.61*s);
        var x: f32 = (rank+0.5-0.61*s)/4.13;
        var wide: f32 = hashCell(vec2f(rank,s));
        var anchor: vec2f = vec2f(x,0.26*sin(3.11*x));
        var q: vec2f = turn(p-anchor,-s*(0.501+0.74*wide));
        var t: f32 = q.x/(0.149+0.119*wide);
        var keel: f32 = q.y+0.202*q.x*sin(t*3.14);
        var w: f32 = 0.053*sin(3.14*sat(t))*(0.571+wide);
        var vein: f32 = pow(sq(cos(107.0*q.x-87.21*abs(keel))),3.0);
        var leaf: vec3f = blue+vec3f(0.19,0.211,0.281)*(0.24+0.55*vein+0.843*gauss(keel/0.006));
        base = mix(base,leaf,smoothstep(0.0,0.011,w-abs(keel)));
    }
    base = scrollwork(base,p,id);
    if (p.y > 0.174) { base = scrollwork(base,vec2f(0.546-p.x,-p.y-0.087),1.0-id); }
    base = peony(base,(p-vec2f(-0.471,-0.142))/(0.421+0.259*id),id);
    base = peony(base,(p-vec2f(0.713,0.244))/0.227,id+0.17);
    base = peony(base,(p-vec2f(0.987,-0.079))/0.133,id+0.31);
    return base;
}

fn craquelure(uv: vec2f) -> vec2f {
    var p: vec2f = uv+vec2f(0.141*noise2(uv*3.7),0.171*noise2(uv*2.51))+vec2f(0.017*noise2(uv*19.9));
    var a: vec2f = floor(p);
    var f: vec2f = fract(p);
    var first: f32 = 5.0;
    var nextD: f32 = 5.0;
    var third: f32 = 5.0;
    for (var j: i32 = 0; j < 9; j++) {
        var offset: vec2f = vec2f(f32(j%3),f32(j/3))-vec2f(1.0);
        var id: vec2f = a+offset;
        var delta: vec2f = offset+vec2f(0.168)+0.673*vec2f(hashCell(id),hashCell(id+vec2f(8.0,14.0)))-f;
        var d: f32 = dot(delta,delta);
        third = min(third,max(nextD,d));
        nextD = min(nextD,max(first,d));
        first = min(first,d);
    }
    return vec2f(sqrt(nextD),sqrt(third))-vec2f(sqrt(first));
}
fn ceramic(uv: vec2f, n: vec3f, rd: vec3f, seed: f32, lip: f32, depth: f32, rim: bool, broken: bool) -> vec3f {
    var glaze: f32 = fbm(uv * 11.5);
    var grain: f32 = noise2(uv * 145.0);
    var age: f32 = craquelure(uv * 4.27 + vec2f(seed)).x;
    // A third neighbouring cell indicates a branching crack where
    // lacquer pools into a wider bead. Keep the outer lip in the glaze.
    var joint: vec2f = craquelure(uv * 0.942);
    var seam: f32 = joint.x;
    var pool: f32 = 1.0-smoothstep(0.033,0.157,joint.y);
    var spread: f32 = smoothstep(0.19,0.83,glaze+0.18*(grain-0.5));
    var w: f32 = (0.0089+0.021*uniforms.gilt)*(0.71+1.71*pool+0.717*spread);
    var metal: f32 = 1.0 - smoothstep(w * 0.48, w + 0.0028, min(seam, lip * 1.17));
    var crack: f32 = (1.0 - smoothstep(0.001, 0.021, age))*(1.0-smoothstep(5.1,18.0,depth));

    var col: vec3f = vec3f(0.003, 0.013, 0.119) * (0.68 + 0.95 * glaze);
    if (!rim) {
        var basePaint: vec3f = painted(uv, seed);
        var lum: f32 = dot(basePaint, vec3f(0.28, 0.58, 0.14));
        var pureChina: vec3f = vec3f(1.361, 1.323, 1.277);
        var royalCobalt: vec3f = vec3f(0.006, 0.021, 0.206);
        col = mix(royalCobalt, pureChina, smoothstep(0.08, 0.92, lum));
        col = mix(col, basePaint * 1.14, 0.48);
    } else {
        col += vec3f(0.008, 0.029, 0.21) * glaze * (0.45 + 0.55 * grain);
    }

    var skin: f32 = 0.015;
    if (broken) {
        skin = 0.307;
        var pore: f32 = noise2(uv*361.0+vec2f(11.0*glaze));
        var chips: f32 = smoothstep(0.31,0.741,0.59*grain+0.41*pore);
        col = vec3f(1.39,1.311,1.186)*(0.771+0.213*chips+0.119*glaze);
        col *= 1.0-0.273*smoothstep(0.711,0.947,pore);
        metal *= 0.18;
    }

    var sun: vec3f = daylight();
    var normal: vec3f = normalize(n + skin * vec3f(glaze - 0.5, grain - 0.5, age - 0.24));
    var light: f32 = sat(dot(normal, sun));
    var ray: vec3f = reflect(rd, normal);
    var fresnel: f32 = 0.04 + 0.96 * pow(1.0 - sat(-dot(normal, rd)), 4.0);
    var glint: f32 = pow(sat(dot(ray, sun)), 145.0);

    var diffuseLit: vec3f = vec3f(1.13, 1.116, 1.109) * 0.898 + vec3f(1.62, 1.48, 1.32) * light;
    diffuseLit += vec3f(0.317,0.30,0.27)*(0.31+0.69*sat(-normal.y*0.5+0.5));
    if (broken) { diffuseLit = mix(diffuseLit,vec3f(0.94,0.919,0.897),0.53); }
    var shade: vec3f = col * diffuseLit * (0.79 + 0.31 * glaze - 0.21 * crack);
    if (broken) { shade += vec3f(0.43,0.41,0.371)*(glint+0.51*fresnel); }
    if (!broken) {
        var environment: vec3f = firmament(ray);
        shade = mix(shade,environment,0.81*fresnel);
        var polish: f32 = gauss((ray.y-0.087+0.023*glaze+0.061*ray.x)/0.019);
        shade += vec3f(0.89,0.97,1.23)*polish*(0.067+0.831*fresnel);
        shade += vec3f(2.85, 2.65, 2.35) * glint * 2.4;
        var streak: f32 = gauss((ray.y + 0.26 * ray.x + 0.16) / 0.045);
        shade += vec3f(0.24, 0.44, 0.88) * streak * (0.24 + 0.48 * glaze) * (0.35 + 0.65 * fresnel);
    }

    if (metal<=0.0) { return shade; }
    // The raised bead of gold rolls away from the middle of the joint.
    var shift: vec2f = vec2f(0.0047,0.0);
    var rise: vec2f = vec2f(craquelure((uv+shift)*0.942).x,craquelure((uv+shift.yx)*0.942).x)-vec2f(seam);
    var referenceAxis: vec3f = vec3f(0.0,1.0,0.0);
    if (abs(n.y)>0.71) { referenceAxis = vec3f(1.0,0.0,0.0); }
    var tangent: vec3f = normalize(cross(n,referenceAxis));
    var bevel: vec3f = normalize(normal+141.0*(rise.x*tangent+rise.y*cross(n,tangent)));
    var spec: vec3f = reflect(rd,bevel);
    var sunGlint: f32 = pow(sat(dot(spec,sun)),49.0);
    var silver: f32 = smoothstep(-0.119,0.09,-spec.y);
    var edges: f32 = sat(min(seam,lip*1.17)/w);
    var grainLight: f32 = smoothstep(0.23,0.77,0.71*glaze+0.39*grain);
    var gold: vec3f = vec3f(1.681,0.711,0.037)*(0.079+0.31*grainLight+0.493*silver+light);
    gold += vec3f(4.19,2.63,0.91)*gauss((edges-0.31+0.13*grain)/0.21)*(0.151+0.71*grainLight);
    gold += vec3f(9.17,6.73,3.33)*(sunGlint+pow(grain,13.0));
    gold *= (0.27+1.19*uniforms.gilt)*(1.0-0.57*edges);
    return mix(shade,gold,metal);
}
fn safeAxis(d: vec3f) -> vec3f {
    return (2.0*step(vec3f(0.0),d)-vec3f(1.0))/max(abs(d),vec3f(0.0000001));
}
fn facing(d: f32) -> f32 { return 2.0*step(0.0,d)-1.0; }
// A thrown face swells between its two cobalt lips.
fn bevelDepth(r: f32, frame: vec4f) -> f32 {
    var c: f32 = 2.0*r/frame.x-1.0;
    return frame.y*(1.0-0.293*sq(c)-0.127*sq(sq(c)));
}
fn fractureEdge(q: vec3f, seed: f32) -> f32 {
    var p: vec2f = vec2f(length(q.xy),q.z);
    return 0.191*(noise2(p*2.921+vec2f(seed))-0.5)+0.031*(noise2(p*7.291)-0.5)+0.009*(noise2(p*17.17)-0.5);
}

// Intersect the slab and outer cylinder, cut away the inner cylinder,
// then test each broken end. This works on the underside, even at grazing
// angles, and keeps the blue glaze in perspective at close range.
fn archHit(eye: vec3f, rd: vec3f, limit: f32) -> vec3f {
    var hit: vec3f = vec3f(limit,-1.0,0.0);
    for (var j: i32 = 0; j < 5; j++) {
        var i: f32 = f32(j);
        var vessel: vec4f = kettle(i);
        var z: f32 = wrap(vessel.z-runZ()+4.0)-4.0;
        var frame: vec4f = band(i);
        var axialZ: f32 = cos(frame.z)*cos(frame.w);
        var extentZ: f32 = vessel.w*sqrt(max(0.0,1.0-axialZ*axialZ))+frame.y*abs(axialZ)+0.0001;
        if (z-eye.z < -extentZ || z-eye.z-extentZ > hit.x*rd.z) { continue; }
        var o: vec3f = toArc(eye-vec3f(vessel.xy,z),frame);
        var d: vec3f = toArc(rd,frame);
        var axial: f32 = facing(d.z)/max(0.0000001,abs(d.z));
        var t0: f32 = -o.z*axial-frame.y*abs(axial);
        var t1: f32 = -o.z*axial+frame.y*abs(axial);
        if (t0 > hit.x || t1 < 0.0) { continue; }
        var inv: f32 = 1.0/max(0.0000001,dot(d.xy,d.xy));
        var mid: f32 = -dot(o.xy,d.xy)*inv;
        var delta: vec2f = o.xy+d.xy*mid;
        var rr: f32 = dot(delta,delta);
        var out2: f32 = sq(vessel.w)-rr;
        if (out2 < 0.0) { continue; }
        var inner: f32 = vessel.w-frame.x;
        var dx: f32 = sqrt(out2*inv);
        var lo: f32 = max(t0,mid-dx);
        var hi: f32 = min(t1,mid+dx);
        if (lo > hi || hi <= 0.0 || lo >= hit.x) { continue; }
        var hole: f32 = sqrt(max(sq(inner)-rr,0.0)*inv);
        for (var k: i32 = 0; k < 2; k++) {
            var s: f32 = f32(k)*2.0-1.0;
            var angle: f32 = rupture(i)+s*aperture(i);
            var endFace: vec3f = vec3f(s*cos(angle),-s*sin(angle),0.24*s);
            var bias: f32 = 0.153*sin(i*4.39+s*2.573);
            var rate: f32 = dot(endFace,d);
            var cut: f32 = (bias-0.173-dot(endFace,o))*facing(rate)/max(abs(rate),0.0000001);
            var entry: f32 = lo;
            var last: f32 = hi;
            if (rate > 0.0) { entry = max(entry,cut); }
            else { last = min(last,cut); }
            if (entry > mid-hole && entry < mid+hole) { entry = mid+hole; }
            if (entry >= last || entry <= 0.01 || entry >= hit.x) { continue; }
            // Approach the curved glaze from the conservative slab.
            // The radial derivative bounds the axial displacement.
            var slopeBound: f32 = abs(d.z)+2.21*frame.y/frame.x*length(d.xy);
            // A chipped face can expose a second interval across the bore.
            // Resolve both inequalities at each step along the same ray.
            for (var m: i32 = 0; m<272; m++) {
                var q: vec3f = o+d*entry;
                var gap: f32 = abs(q.z)-bevelDepth(length(q.xy)-inner,frame);
                var stepSize: f32 = gap/max(slopeBound,0.000001);
                var plane: f32 = bias-dot(endFace,q);
                if (plane> -0.173) {
                    var fracture: f32 = plane+fractureEdge(q,i);
                    stepSize = max(stepSize,0.319*(fracture-0.00053));
                }
                if (stepSize<=0.00021) {
                    if (q.y>= -1.3) { hit = vec3f(entry,i,s); }
                    break;
                }
                entry += stepSize;
                if (entry > mid-hole && entry < mid+hole) { entry = mid+hole; }
                if (entry>=last || entry>=hit.x) { break; }
            }
        }
    }
    return hit;
}

fn archColor(p: vec3f, ray: vec3f, hit: vec3f) -> vec3f {
    var i: f32 = hit.y;
    var vessel: vec4f = kettle(i);
    var z: f32 = wrap(vessel.z-runZ()+4.0)-4.0;
    var frame: vec4f = band(i);
    var q: vec3f = toArc(p-vec3f(vessel.xy,z),frame);
    var r: f32 = length(q.xy);
    var a: f32 = atan2(q.x,q.y);
    var s: f32 = hit.z;
    var angle: f32 = rupture(i)+s*aperture(i);
    var endFace: vec3f = vec3f(s*cos(angle),-s*sin(angle),0.24*s);
    var cut: f32 = dot(q,endFace)-0.153*sin(i*4.39+s*2.573);
    var wall: f32 = min(vessel.w-r,r-vessel.w+frame.x);
    var u: f32 = r-vessel.w+frame.x;
    var zEnd: f32 = bevelDepth(u,frame)-abs(q.z);
    var edge: f32 = min(wall,zEnd);
    var side: bool = wall < zEnd;
    var torn: bool = edge > 0.00063 && cut < 0.121;
    var face: vec3f = vec3f(0.0,0.0,facing(q.z));
    var radial: vec3f = vec3f(q.xy/r,0.0)*facing(r-vessel.w+0.5*frame.x);
    var roll: f32 = u*2.0/frame.x-1.0;
    var slope: f32 = (1.172*roll+1.016*roll*roll*roll)*frame.y/frame.x;
    face = normalize(face+slope*vec3f(q.xy/r,0.0));
    var blend: f32 = smoothstep(-0.033,0.033,zEnd-wall);
    var n: vec3f = normalize(mix(face,radial,blend));
    var lip: f32 = wall;
    var uv: vec2f = vec2f(a*(vessel.w-frame.x*0.5),r-vessel.w+0.5*frame.x);
    if (side) {
        lip = zEnd;
        uv = vec2f(uv.x,q.z);
    }
    if (torn) {
        var unit: f32 = 0.006;
        var e: vec3f = vec3f(unit,0.0,0.0);
        var grad: vec3f = vec3f(fractureEdge(q+e,i),fractureEdge(q+e.yxz,i),fractureEdge(q+e.yzx,i))-vec3f(fractureEdge(q,i));
        n = normalize(grad-unit*endFace);
        uv = vec2f(r,q.z);
        lip = 0.12;
    }
    var normal: vec3f = fromArc(n,frame);
    var col: vec3f = ceramic(uv,normal,ray,i*0.231+0.174,lip,hit.x,side,torn);
    var foot: f32 = smoothstep(0.0,0.588,p.y-flatland(p.xz).x);
    col *= 0.59+0.41*foot;
    return airlight(col,p.z);
}

fn trace(eye: vec3f, ray: vec3f, limit: f32, light: bool) -> vec3f {
    var best: vec3f = vec3f(limit,-1.0,0.0);
    var coord: vec2f = (ray.xy/(abs(ray.xy)+vec2f(ray.z))+vec2f(1.0))*vec2f(40.0,32.0);
    if (light) { coord = eye.xz-eye.y*(ray.xz/ray.y)+vec2f(40.0,13.0); }
    var tile: vec2i = clamp(vec2i(floor(coord)),vec2i(0),vec2i(79,63));
    if (light) { tile.y += 64; }
    for (var page: i32 = 0; page<4; page++) {
        var words: vec4f = textureLoad(sieveTex,tile+vec2i(80*page,0),0);
        for (var lane: i32 = 0; lane<4; lane++) {
            var bits: u32 = u32(words[lane]);
            for (var j: i32 = 0; j<24; j++) {
                if (bits==0u) { break; }
                var i: i32 = 96*page+24*lane+i32(bitcast<u32>(f32(bits & (~bits+1u)))>>23u)-127;
                bits = bits & (bits-1u);
                var rel: vec3f = eye-textureLoad(poseTex,vec2i(0,i),0).xyz;
                var u: vec4f = textureLoad(poseTex,vec2i(1,i),0);
                var v: vec4f = textureLoad(poseTex,vec2i(2,i),0);
                var w: vec4f = textureLoad(poseTex,vec2i(3,i),0);
                var o: vec3f = vec3f(dot(u.xyz,rel),dot(v.xyz,rel),dot(w.xyz,rel));
                var d: vec3f = vec3f(dot(u.xyz,ray),dot(v.xyz,ray),dot(w.xyz,ray));
                var extent: vec3f = vec3f(u.w,v.w,w.w);
                var invLocal: vec3f = safeAxis(d);
                var m: vec3f = -o*invLocal;
                var r: vec3f = abs(invLocal)*extent;
                var a: vec3f = m-r;
                var b: vec3f = m+r;
                var nearT: f32 = max(a.x,max(a.y,a.z));
                var farT: f32 = min(b.x,min(b.y,b.z));
                // Clip the two bevel families and the sloping termination.
                var face: vec3f = vec3f(0.74*o.x+o.z,0.74*o.x-o.z,o.y+o.x*0.64+o.z*0.46);
                var rate: vec3f = vec3f(0.74*d.x+d.z,0.74*d.x-d.z,d.y+d.x*0.64+d.z*0.46);
                var halfSize: vec3f = vec3f(vec2f(0.55*extent.x+0.74*extent.z),extent.y-0.31*extent.x);
                var t0: vec3f = (-halfSize-face)*safeAxis(rate);
                var t1: vec3f = (halfSize-face)*safeAxis(rate);
                var ins: vec3f = min(t0,t1);
                var outs: vec3f = max(t0,t1);
                nearT = max(nearT,max(ins.x,max(ins.y,ins.z)));
                farT = min(farT,min(outs.x,min(outs.y,outs.z)));
                if (nearT > 0.0 && nearT < min(farT,best.x)) {
                    best = vec3f(nearT,f32(i),farT-nearT);
                }
            }
        }
    }
    return best;
}

fn chipColor(p: vec3f, ray: vec3f, hit: vec3f) -> vec3f {

    var i: i32 = i32(hit.y);
    var origin: vec4f = textureLoad(poseTex,vec2i(0,i),0);
    var u: vec4f = textureLoad(poseTex,vec2i(1,i),0);
    var v: vec4f = textureLoad(poseTex,vec2i(2,i),0);
    var w: vec4f = textureLoad(poseTex,vec2i(3,i),0);
    var rel: vec3f = p-origin.xyz;
    var q: vec3f = vec3f(dot(u.xyz,rel),dot(v.xyz,rel),dot(w.xyz,rel));
    var size: vec3f = vec3f(u.w,v.w,w.w);
    var st: vec3f = q/size;
    var key: f32 = origin.w;

    var edge: vec3f = size-abs(q);
    var normal: vec3f = u.xyz*facing(q.x);
    if (edge.y < edge.x) { normal = v.xyz*facing(q.y); }
    if (edge.z < min(edge.x,edge.y)) { normal = w.xyz*facing(q.z); }

    var cut: f32 = 0.55*size.x+0.74*size.z-abs(q.x)*0.74-abs(q.z);
    if (cut < min(edge.x,min(edge.y,edge.z))) {
        normal = normalize(0.74*facing(q.x)*u.xyz+facing(q.z)*w.xyz);
    }
    var tip: f32 = q.y+q.x*0.64+q.z*0.46;
    if (size.y-0.31*size.x-abs(tip) < min(cut,min(edge.x,min(edge.y,edge.z)))) {
        normal = facing(tip)*normalize(v.xyz+0.64*u.xyz+0.46*w.xyz);
    }

    var rim: bool = abs(dot(normal,w.xyz)) < 0.817;
    var lip: f32 = min(edge.x,edge.y);
    if (rim) { lip = edge.z; }
    var paintedUV: vec2f = q.xy+vec2f(key*11.37,0.0);
    if (i == 192) { paintedUV = q.xy*0.696+vec2f(-0.53,-0.323); }
    if (rim) { paintedUV = vec2f(q.x+q.y,q.z); }
    var c: vec3f = ceramic(paintedUV,normal,ray,key,lip,hit.x,rim,false);
    if (i >= 180) {
        var gap: f32 = p.y-flatland(p.xz).x;
        c *= 0.387+0.613*smoothstep(0.0,0.278,gap);
    }
    return airlight(c,p.z);
}

fn draw(uv: vec2f) -> vec4f {
    var eye: vec3f = camera();
    var ray: vec3f = viewRay(uv);
    var ground: f32 = floorHit(eye,ray);
    var arch: vec3f = archHit(eye,ray,ground);
    var shard: vec3f = trace(eye,ray,arch.x,false);
    var p: vec3f = eye+ray*shard.x;
    var col: vec3f = vec3f(0.0);
    if (shard.y >= 0.0) {
        col = chipColor(p,ray,shard);
    } else if (arch.y >= 0.0) {
        col = archColor(p,ray,arch);
    } else if (ground < 130.0) {
        col = crystal(p,ray,ground);
        if (ground < 37.0) {
            // Trace dry ceramic shards from the salt toward the sun.
            var towardSun: vec3f = trace(p,daylight(),7.8,true);
            if (towardSun.y >= 0.0) {
                var mask: f32 = (1.0-smoothstep(6.1,7.8,towardSun.x))*(1.0-smoothstep(18.0,37.0,ground));
                mask *= smoothstep(0.0,0.141,towardSun.z);
                col *= mix(vec3f(1.0),vec3f(0.203,0.265,0.517),mask);
            }
        }
    } else {
        col = firmament(ray)+star(ray);
    }
    // A distant vessel dissolves into the same piece of sky as the
    // salt below it. The whole body vanishes before the pose wraps.
    if (shard.x < 131.0) {
        var haze: f32 = max(smoothstep(37.0,53.0,p.z),smoothstep(16.42,22.26,abs(p.x)));
        if (haze > 0.0) {
            col = mix(col,firmament(ray)+star(ray),haze);
        }
    }
    return vec4f(col,shard.x);
}

@fragment
fn main(@location(0) uv: vec2f) -> @location(0) vec4f {
    return draw(vec2f(uv.x,1.0-uv.y));
}
