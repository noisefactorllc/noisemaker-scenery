// SPDX-FileCopyrightText: 2026 Noise Factor LLC
// SPDX-License-Identifier: MIT

struct Uniforms {
    resolution: vec2f,
    time: f32,
    travel: f32,
    approach: f32,
    altitude: f32,
    filaments: f32,
    fluting: f32,
    spread: f32,
    undulation: f32,
    transmission: f32,
    dew: f32,
    veil: f32,
    focus: f32,
    aperture: f32,
    drift: f32,
}
@group(0) @binding(0) var<uniform> uniforms: Uniforms;
@group(0) @binding(1) var tissueTex: texture_2d<f32>;
@group(0) @binding(2) var bedTex: texture_2d<f32>;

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

fn phase() -> f32 { return 6.28318530718*fract(uniforms.time); }
fn bell(x: f32) -> f32 { return exp(-x*x); }
fn camera() -> vec3f {
    var t: f32 = phase();
    var z: f32 = (uniforms.approach-0.5)*1.571;
    return vec3f(-0.133+0.89*(uniforms.travel-0.5)+0.117*sin(2.0*t),0.611+0.381*uniforms.altitude-0.091*cos(t),z);
}
fn viewRay(uv: vec2f) -> vec3f {
    var t: f32 = phase();
    var tall: f32 = 1.0-smoothstep(0.67,1.439,uniforms.resolution.x/uniforms.resolution.y);
    var p: vec2f = (uv-vec2f(0.5))*uniforms.resolution/min(uniforms.resolution.y,1.271*uniforms.resolution.x);
    p = turn(p,0.033*sin(t+0.171)+0.013*cos(2.0*t));
    var yz: vec2f = turn(vec2f(p.y,0.91-0.211*tall),-0.249+0.117*(uniforms.altitude-0.5)-0.041*cos(t));
    var xz: vec2f = turn(vec2f(p.x,yz.y),-0.039-0.171*tall-0.091*(0.5-uniforms.travel));
    return normalize(vec3f(xz.x,yz.x,xz.y));
}

fn curl(a: f32, t: f32) -> f32 {
    return 0.127*sin(5.0*a+0.331*sin(t))+0.091*cos(8.0*a-0.471)+0.061*cos(13.0*a+0.31*sin(2.0*t))+0.043*sin(21.0*a);
}
fn border(a: f32) -> f32 {
    return 2.24+0.171*sin(3.0*a-0.971)+0.089*cos(7.0*a-1.31)+0.071*sin(13.0*a+1.0);
}
fn azimuth(v: vec2f) -> f32 { return atan2(v.y,v.x+0.0000001); }

fn folds(angle: f32, h: f32) -> vec4f {
    var q: vec2f = vec2f(fract(angle*0.15915494309)*1536.0-0.5,clamp(h*256.0-0.5,0.0,254.9));
    var f: vec2f = fract(q);
    var i: vec2i = vec2i(floor(q));
    var k: i32 = (i.x+1536)%1536;
    var j: i32 = (k+1)%1536;
    var a: vec4f = mix(textureLoad(tissueTex,vec2i(k,i.y),0),textureLoad(tissueTex,vec2i(j,i.y),0),f.x);
    var b: vec4f = mix(textureLoad(tissueTex,vec2i(k,i.y+1),0),textureLoad(tissueTex,vec2i(j,i.y+1),0),f.x);
    return mix(a,b,f.y);
}
fn cluster(i: i32) -> vec4f {
    if (i == 0) { return vec4f(1.391,0.0,4.071,1.0); }
    if (i == 1) { return vec4f(-4.391,0.361,7.81,0.721); }
    if (i == 2) { return vec4f(-3.117,0.071,9.711,0.61); }
    if (i == 3) { return vec4f(-1.61,0.0,13.761,0.391); }
    if (i == 4) { return vec4f(1.91,0.0,16.671,0.741); }
    return vec4f(5.171,0.0,9.11,0.631);
}
fn curved(p: vec3f, id: f32, t: f32) -> vec3f {
    var u: f32 = smoothstep(0.0,3.31,p.y);
    var s: f32 = 1.0-2.0*step(0.5,id);
    var lean: f32 = u*(0.27*s+0.139*sin(t+id)+0.139*sin(2.117*p.y+id));
    return vec3f(p.x+lean,p.y,p.z-0.111*u*sin(t+id));
}
// A quarter circle meets the stalk vertically and the cap horizontally.
// The distance is perturbed along its normal before intersecting the rim.
fn cap(local: vec3f, id: f32, t: f32) -> vec4f {
    var p: vec3f = curved(local,id,t);
    var r: f32 = length(p.xz);
    var angle: f32 = azimuth(p.xz)+id*2.13;
    var a: f32 = sat(0.219*(p.y-0.131)+0.173*(r-0.247));
    var leaf: vec4f = folds(angle,a);
    var swell: f32 = 0.851+0.257*uniforms.spread;
    var radius: f32 = leaf.w*swell;
    var ripples: f32 = leaf.z*(0.47+0.81*uniforms.undulation);
    var uplift: f32 = smoothstep(0.41,radius,r);
    var y: f32 = p.y-uplift*(ripples+0.137*cos(angle+1.13));
    var width: f32 = 0.421+0.083*sq(sat(1.0-y))+0.019*sin(6.0*angle+2.0*y);
    var extent: f32 = radius-width;
    var h: f32 = 2.891-extent;
    var radial: vec2f = vec2f(max(0.0,radius-r),max(y-h,0.0));
    var gills: f32 = extent-length(radial)-leaf.x;
    var skin: f32 = y-3.091+0.671*bell(r*1.171);
    var brim: f32 = r-radius;
    var d: f32 = max(max(skin,gills),brim);
    var corner: f32 = length(vec2f(max(skin+0.083,0.0),max(brim+0.083,0.0)))-0.083;
    if (max(skin,brim) > -0.081) { d = max(d,corner); }
    return vec4f(d,a,leaf.y,brim);
}
fn traceCap(eye: vec3f, ray: vec3f, limit: f32, t: f32) -> vec3f {
    var hit: vec3f = vec3f(limit,-1.0,0.0);
    for (var i: i32 = 0; i < 6; i++) {
        var seed: vec4f = cluster(i);
        var origin: vec3f = (eye-seed.xyz)/seed.w;
        var high: f32 = min(hit.x/seed.w,22.0/seed.w);
        var low: f32 = 0.071;
        if (abs(ray.y)>0.00001) {
            var top: f32 = (3.701-origin.y)/ray.y;
            var foot: f32 = (-0.671-origin.y)/ray.y;
            low = max(low,min(top,foot));
            high = min(high,max(top,foot));
        }
        var b: f32 = dot(origin.xz,ray.xz);
        var a: f32 = max(0.000001,dot(ray.xz,ray.xz));
        var c: f32 = dot(origin.xz,origin.xz)-sq(3.42);
        var disc: f32 = b*b-a*c;
        if (disc < 0.0) { continue; }
        var d: f32 = max(low,(-b-sqrt(disc))/a);
        high = min(high,(-b+sqrt(disc))/a);
        var pre: f32 = d;
        for (var j: i32 = 0; j < 96; j++) {
            if (d > high) { break; }
            var p: vec3f = origin+d*ray;
            var h: f32 = cap(p,f32(i),t).x;
            if (h < 0.0011+0.00033*d) {
                for (var k: i32 = 0; k < 5; k++) {
                    var mid: f32 = 0.5*(d+pre);
                    if (cap(origin+mid*ray,f32(i),t).x < 0.0011+0.00033*mid) { d = mid; } else { pre = mid; }
                }
                hit = vec3f(d*seed.w,f32(i),h);
                break;
            }
            pre = d;
            var advance: f32 = mix(0.281,0.561,smoothstep(0.047,0.191,h));
            d += max(h*advance,0.0021+0.00051*d);
        }
    }
    return hit;
}
fn mainSun() -> vec3f { return normalize(vec3f(-0.571,0.589,0.997)); }
fn flesh(p: vec3f, ray: vec3f, id: f32, t: f32) -> vec3f {
    var local: vec3f = curved(p,id,t);
    var e: f32 = 0.0117+0.00171*id;
    var dx: vec3f = vec3f(e,0.0,0.0);
    var h: vec4f = cap(p,id,t);
    var n: vec3f = vec3f(cap(p+dx,id,t).x,cap(p+dx.yxy,id,t).x,cap(p+dx.yyx,id,t).x)-vec3f(h.x);
    var opposite: vec3f = vec3f(cap(p-dx,id,t).x,cap(p-dx.yxy,id,t).x,cap(p-dx.yyx,id,t).x);
    n = normalize(n+vec3f(h.x)-opposite+vec3f(0.000001));
    var uv: vec2f = local.xz+vec2f(0.171,0.431)*local.y;
    var pigment: f32 = fbm(uv*2.37);
    var micro: f32 = noise2(uv*61.71);
    var speck: f32 = noise2(uv*47.7);
    var facing: f32 = sat(dot(n,mainSun()));
    var rim: f32 = pow(1.0-sat(abs(dot(n,-ray))),3.0);
    var back: f32 = sat(dot(ray,mainSun()));
    var fibers: f32 = h.z;
    var tissueLight: f32 = smoothstep(0.27,0.937,h.y);
    var through: f32 = uniforms.transmission*(0.191+0.871*pow(back,2.31)+0.279*facing);
    var stem: vec3f = mix(vec3f(0.373,0.117,0.043),vec3f(1.31,0.671,0.291),pigment);
    var apricot: vec3f = mix(vec3f(2.411,0.419,0.061),vec3f(3.131,1.231,0.217),pigment);
    var radiance: vec3f = stem*(0.211+facing*1.47+0.417*rim);
    radiance += apricot*tissueLight*through*(0.191+1.27*pow(1.0-fibers,2.0)+0.291*rim);
    radiance += vec3f(1.661,0.371,0.069)*uniforms.transmission*bell(9.331*h.w)*(0.61+back);
    radiance *= (0.791+0.37*micro)*(1.0-0.43*smoothstep(0.841,0.93,speck));
    radiance += vec3f(0.611,0.517,0.71)*pow(sat(dot(reflect(ray,n),mainSun())),51.31);
    var warm: f32 = bell((local.y-1.29)*1.31)*bell((local.x+0.317)*4.17);
    radiance += vec3f(1.041,0.361,0.071)*warm*(0.61+speck);
    return radiance;
}

fn humus(p: vec2f) -> vec4f {
    var pixel: vec2f = clamp(vec2f(p.x/0.0167+447.5,(p.y+1.07)/0.0247-0.5),vec2f(0.0),vec2f(894.99,718.99));
    var i: vec2i = vec2i(floor(pixel));
    var w: vec2f = fract(pixel);
    var a: vec4f = mix(textureLoad(bedTex,i,0),textureLoad(bedTex,i+vec2i(1,0),0),w.x);
    var b: vec4f = mix(textureLoad(bedTex,i+vec2i(0,1),0),textureLoad(bedTex,i+vec2i(1,1),0),w.x);
    return mix(a,b,w.y);
}
fn traceBed(eye: vec3f, ray: vec3f) -> f32 {
    if (ray.y > 0.491) { return 47.0; }
    var d: f32 = 0.17;
    var pre: f32 = d;
    for (var i: i32 = 0; i < 83; i++) {
        var p: vec3f = eye+d*ray;
        if (p.z > 16.47 || p.y > 1.471) { break; }
        var h: f32 = p.y-humus(p.xz).x;
        if (h < 0.0) {
            for (var j: i32 = 0; j < 5; j++) {
                var mid: f32 = 0.5*(pre+d);
                var v: vec3f = eye+ray*mid;
                if (v.y > humus(v.xz).x) { pre = mid; } else { d = mid; }
            }
            return d;
        }
        pre = d;
        d += clamp(0.37*h,0.016+0.0091*d,0.671);
    }
    return 47.0;
}
fn moss(p: vec3f, ray: vec3f, t: f32) -> vec3f {
    var s: vec2f = p.xz;
    var f: vec4f = humus(s);
    var a: f32 = humus(s+vec2f(0.019,0.0)).x;
    var b: f32 = humus(s+vec2f(0.0,0.019)).x;
    var fuzz: f32 = fbm(s*71.13);
    var n: vec3f = normalize(vec3f(f.x-a,0.019,f.x-b));
    var light: f32 = sat(dot(n,mainSun()));
    var grit: f32 = noise2(s*191.0);
    var glint: f32 = pow(sat(dot(reflect(ray,n),mainSun())),17.0);
    var green: vec3f = mix(vec3f(0.031,0.047,0.011),vec3f(0.573,0.647,0.117),sat(f.z*0.69+f.w*0.31+fuzz-0.541));
    var soil: f32 = smoothstep(0.49,0.67,f.y+f.w*0.19);
    green = mix(vec3f(0.117,0.053,0.019),green,soil);
    var shade: f32 = smoothstep(0.331,0.811,length(s-vec2f(1.391,4.071)));
    var dapple: f32 = smoothstep(0.19,0.671,fbm(s*1.311+vec2f(0.071*sin(t))));
    var lit: vec3f = vec3f(0.091,0.111,0.163)+vec3f(2.37,1.81,0.711)*light*dapple*shade;
    return green*lit*(0.41+0.831*grit)+vec3f(4.11,3.13,1.471)*glint*sq(grit)*uniforms.dew;
}
fn canopy(eye: vec3f, ray: vec3f, t: f32) -> vec3f {
    var q: vec2f = ray.xy/max(0.09,ray.z);
    var a: f32 = noise2(q*7.611+vec2f(0.131*cos(t),0.0));
    var fog: f32 = fbm(q*4.17+vec2f(0.117*sin(t)));
    var crown: f32 = smoothstep(0.21,0.591,q.y);
    var leaf: f32 = fbm(q*31.1+vec2f(0.073*cos(t),0.071*sin(t)));
    var c: vec3f = mix(vec3f(0.17,0.139,0.381),vec3f(0.731,0.69,1.317),fog);
    c *= 1.0+crown*(smoothstep(0.37,0.611,leaf)*2.3-0.83);
    for (var i: i32 = 0; i < 5; i++) {
        var id: f32 = f32(i);
        var z: f32 = 59.91-9.731*id;
        var p: vec2f = eye.xy+(z-eye.z)*q;
        var k: f32 = floor((p.x+1.61*p.y*0.041+11.91*id)/8.671);
        var shift: f32 = hashCell(vec2f(k,id));
        var x: f32 = p.x+11.91*id-(k+0.21+0.53*shift)*8.671;
        x += 0.11*p.y*sin(17.71*shift)+0.271*sin(0.471*p.y+id);
        var size: f32 = 0.491+0.671*shift+0.29*bell(p.y*0.391);
        var bark: f32 = fbm(vec2f(x*6.171,p.y*0.717));
        var mask: f32 = 1.0-smoothstep(size-0.19,size+0.171,abs(x)+0.271*(bark-0.49));
        var trunk: vec3f = mix(vec3f(0.013,0.009,0.031),vec3f(0.091,0.073,0.111),bark);
        c = mix(c,trunk,mask*(0.21+0.133*id));
    }
    var sun: f32 = length(ray-mainSun());
    c += vec3f(16.717,6.91,1.71)*bell(33.11*sun)+vec3f(2.891,1.27,0.537)*bell(sun*9.1);
    return c*(0.37+0.63*a);
}

fn webbing(eye: vec3f, ray: vec3f, src: vec4f, t: f32) -> vec4f {
    if (ray.x < -0.389 || ray.x > 0.78 || ray.y > 0.479 || ray.y < -0.551 || src.a < 1.411) { return src; }
    var sum: vec3f = vec3f(0.0);
    var sun: vec3f = mainSun();
    for (var i: i32 = 0; i < 15; i++) {
        var id: f32 = f32(i);
        var seed: f32 = hashCell(vec2f(id,21.0));
        var rand: f32 = hashCell(vec2f(id,5.0));
        var h: f32 = 1.171+0.691*seed;
        var point: vec3f = vec3f(1.081,h,3.869+0.091*rand);
        var d: vec3f = point-cluster(0).xyz;
        var anchor: vec3f = point+d-curved(d,0.0,t);
        var foot: vec2f = vec2f(-0.631+1.211*rand,2.711+1.17*rand+0.13*seed);
        var stalk: vec3f = vec3f(foot.x,humus(foot).x-0.046,foot.y);
        var axis: vec3f = anchor-stalk;
        var n: vec2f = vec2f(axis.z,-axis.x);
        var side: f32 = dot(ray.xz,n);
        if (abs(side) < 0.01) { continue; }
        var lengthZ: f32 = dot(stalk.xz-eye.xz,n)/side;
        if (lengthZ > src.a || lengthZ < 0.31) { continue; }
        var pos: vec3f = eye+ray*lengthZ-stalk;
        var s: f32 = dot(axis.xz,pos.xz)/max(0.001,dot(axis.xz,axis.xz));
        if (s < 0.0 || s > 1.0) { continue; }
        var droop: f32 = 4.0*s*(1.0-s)*(0.061+0.319*rand+0.011*sin(2.0*t+17.71*seed));
        var line: f32 = abs(pos.y-s*axis.y+droop);
        var wd: f32 = 0.0009+lengthZ/max(uniforms.resolution.y,171.0);
        var glitter: f32 = 0.73+2.13*pow(sat(0.5+0.5*sin(s*71.71+id+2.0*t)),11.0);
        sum += vec3f(1.731,0.917,0.371)*bell(line/wd)*glitter*(0.217+0.911*seed);
    }
    return vec4f(src.rgb+sum*uniforms.filaments,src.a);
}
// Sparse blades rise at irregular intervals on the shadowed bank.
// As the camera approaches, their tips bow toward the outer edge.
fn grass(eye: vec3f, ray: vec3f, src: vec4f, t: f32) -> vec4f {
    if (ray.y > 0.611) { return src; }
    var result: vec4f = src;
    for (var i: i32 = 0; i < 11; i++) {
        var id: f32 = f32(10-i);
        var z: f32 = 1.131+id*0.451;
        var d: f32 = (z-eye.z)/max(0.011,ray.z);
        if (d <= 0.151 || d > result.a+0.071) { continue; }
        var p: vec2f = eye.xy+ray.xy*d;
        var spacing: f32 = 0.419+0.041*sin(id*13.0);
        var cell: f32 = floor(p.x/spacing);
        var h: f32 = hashCell(vec2f(cell,id));
        var b: f32 = hashCell(vec2f(id,cell+17.0));
        var x: f32 = spacing*(cell+0.451+0.113*b);
        var base: f32 = humus(vec2f(x,z)).x-0.071;
        var bank: f32 = smoothstep(0.119,0.911,abs(x+0.41+0.29*sin(1.11*z)));
        var growth: f32 = (0.13+0.317*h)*bank;
        var v: f32 = (p.y-base)/max(growth,0.00001);
        if (v <= 0.0 || v > 1.0 || bank < 0.37) { continue; }
        var sway: f32 = 0.031*sin(2.0*t+1.371*x+z)+0.041*sign(x)*bell((z-eye.z)*0.831);
        var lean: f32 = 0.109*sin(cell*23.71+id);
        var mid: f32 = x+v*(lean+0.47*sway)+v*v*(sway-0.81*lean);
        mid += 0.37*lean*sin(2.91*v);
        var width: f32 = (0.005+0.009*b)*(1.0-v*v);
        var offset: f32 = p.x-mid;
        var aa: f32 = 0.00041+0.00071*d;
        var mask: f32 = (1.0-smoothstep(0.0,aa,abs(offset)-width))*smoothstep(0.151,0.371,d);
        if (mask > 0.001 && d < result.a) {
            var vein: f32 = bell(offset*491.0);
            var edge: f32 = bell((abs(offset)-width)*731.0);
            var green: vec3f = mix(vec3f(0.031,0.041,0.007),vec3f(0.537,0.513,0.061),v*h);
            var lit: vec3f = green*(0.219+0.781*b+0.179*vein)+vec3f(1.71,1.131,0.271)*edge*v*sq(h);
            var shine: f32 = bell((v-0.841)*71.71)*sq(b);
            lit += vec3f(5.17,4.71,2.11)*shine*uniforms.dew;
            result = vec4f(mix(result.rgb,lit,mask),mix(result.a,d,smoothstep(0.0,0.74,mask)));
        }
    }
    return result;
}
fn draw(uv: vec2f) -> vec4f {
    var eye: vec3f = camera();
    var ray: vec3f = viewRay(uv);
    var t: f32 = phase();
    var ground: f32 = traceBed(eye,ray);
    var hit: vec3f = traceCap(eye,ray,ground,t);
    var p: vec3f = eye+ray*hit.x;
    var c: vec3f = vec3f(0.0);
    if (hit.y >= 0.0) {
        var seed: vec4f = cluster(i32(hit.y));
        c = flesh((p-seed.xyz)/seed.w,ray,hit.y,t);
    } else if (ground < 40.0) { c = moss(p,ray,t); }
    else { c = canopy(eye,ray,t); }
    var fog: f32 = 1.0-exp(-0.0091*sq(max(0.0,hit.x-3.17))*uniforms.veil);
    if (hit.x < 40.0) { c = mix(c,vec3f(0.317,0.211,0.391),fog); }
    var diff: vec3f = ray-mainSun();
    var shaft: f32 = bell((0.81*diff.x+diff.y)*7.73);
    c += vec3f(0.911,0.43,0.171)*shaft*(1.0-exp(-0.087*hit.x))*uniforms.veil;
    return webbing(eye,ray,grass(eye,ray,vec4f(c,hit.x),t),t);
}

@fragment
fn main(@location(0) uv: vec2f) -> @location(0) vec4f {
    return draw(vec2f(uv.x,1.0-uv.y));
}
