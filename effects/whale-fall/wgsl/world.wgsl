// SPDX-FileCopyrightText: 2026 Noise Factor LLC
// SPDX-License-Identifier: MIT

struct Uniforms {
    resolution: vec2f,
    time: f32,
    travel: f32,
    approach: f32,
    altitude: f32,
    erosion: f32,
    vents: f32,
    current: f32,
    plumes: f32,
    sunlight: f32,
    focus: f32,
    snow: f32,
}
@group(0) @binding(0) var<uniform> uniforms: Uniforms;
@group(0) @binding(1) var bedTex: texture_2d<f32>;
@group(0) @binding(2) var faunaTex: texture_2d<f32>;
@group(0) @binding(3) var tilesTex: texture_2d<f32>;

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
fn camera() -> vec3f {
    var t: f32 = tau();
    var z: f32 = 3.091*uniforms.approach-0.49;
    var x: f32 = 0.964*(uniforms.travel-0.29)+0.137*sin(2.0*t)-0.101*z;
    return vec3f(x,0.931+0.672*uniforms.altitude+0.057*sin(3.0*t),z);
}
fn viewRay(uv: vec2f) -> vec3f {
    var t: f32 = tau();
    var tall: f32 = 1.0-smoothstep(0.57,1.45,uniforms.resolution.x/uniforms.resolution.y);
    var p: vec2f = (uv-vec2f(0.5))*uniforms.resolution/min(uniforms.resolution.y,uniforms.resolution.x*1.19);
    p = turn(p,0.049*sin(t)-0.021*cos(2.0*t));
    var yz: vec2f = turn(vec2f(p.y,0.938-0.194*tall),0.118+0.058*uniforms.altitude-0.051*sin(t));
    var xz: vec2f = turn(vec2f(p.x,yz.y),0.011+0.103*uniforms.approach-0.069*sin(t));
    return normalize(vec3f(xz.x,yz.x,xz.y));
}

fn spine(z: f32) -> f32 {
    return 3.931*cos(0.143*z+0.271)-2.031;
}
fn trench(z: f32) -> f32 {
    return -0.024*z+0.127*sin(1.237*z);
}
fn smoothMin(a: f32, b: f32, r: f32) -> f32 {
    var h: f32 = max(r-abs(a-b),0.0);
    return min(a,b)-0.25*h*h/r;
}

fn seabed(p: vec2f) -> vec4f {
    var g: vec2f = vec2f(383.5+p.x/(0.0123+0.0041*p.y),log(0.5*(p.y+3.1))/0.00489-0.5);
    g = clamp(g,vec2f(0.0),vec2f(766.99,702.99));
    var a: vec2i = vec2i(floor(g));
    var f: vec2f = fract(g);
    var lo: vec4f = mix(textureLoad(bedTex,a,0),textureLoad(bedTex,a+vec2i(1,0),0),f.x);
    var hi: vec4f = mix(textureLoad(bedTex,a+vec2i(0,1),0),textureLoad(bedTex,a+vec2i(1),0),f.x);
    return mix(lo,hi,f.y);
}
fn hazeNoise(q: vec2f) -> f32 {
    var p: vec2f = q;
    var a: f32 = 0.51;
    var v: f32 = 0.0;
    for (var i: i32 = 0; i < 4; i++) {
        v += a*noise2(p);
        p = vec2f(1.63*p.x-1.25*p.y,1.25*p.x+1.63*p.y)+vec2f(8.31,3.17);
        a *= 0.5;
    }
    return v;
}


fn marine(c: vec3f, d: f32) -> vec3f {
    var absorption: vec3f = exp(-vec3f(0.162,0.104,0.071)*d);
    var haze: vec3f = vec3f(0.002,0.062,0.138)*(1.0-exp(-0.16*d));
    return c*absorption+haze;
}
fn caustic(p: vec3f, t: f32) -> f32 {
    var q: vec2f = (p.xz+vec2f(0.241,0.196)*p.y)*1.667;
    var w: f32 = noise2(0.831*q+vec2f(0.473*sin(t),0.381*cos(t)));
    var a: f32 = noise2(q+vec2f(2.041*w));
    var b: f32 = noise2(q*2.177+vec2f(a,0.138*sin(2.0*t)));
    return 0.396+0.721*w+1.08*bell(18.62*(a+0.431*b-0.679));
}
fn daylight(eye: vec3f, d: vec3f, dist: f32, t: f32) -> vec3f {
    var p: vec3f = eye+d*min(38.0,dist);
    var h: vec2f = (p.xy-vec2f(0.53,1.57))/max(2.0,p.z);
    var point: vec2f = vec2f(0.087,0.487);
    var w: f32 = noise2(h*vec2f(9.73,14.61)+vec2f(0.671*sin(t),0.53*cos(t)));
    var v: vec2f = h-point;
    var len: f32 = length(v);
    var slope: f32 = v.x/sqrt(0.004916+v.y*v.y);
    var q: vec2f = vec2f(7.71*slope+0.413*sin(t),len*1.54+0.561*cos(t));
    var l: f32 = hazeNoise(q);
    var beam: f32 = sq(sat(1.64*l-0.374))+0.59*pow(noise2(4.614*q),5.0);
    var shafts: vec3f = vec3f(0.006,0.394,0.891)*beam*bell(3.177*v.x)*(0.32+1.77*sq(sat(h.y+0.35)));
    shafts += vec3f(0.051,0.631,1.362)*exp(-4.967*len)*(0.77+0.663*w);
    shafts *= (1.0-exp(-dist*0.051))*(0.341+1.63*uniforms.sunlight);
    return shafts;
}
fn deep(d: vec3f, t: f32) -> vec3f {
    var uv: vec2f = d.xy/d.z;
    var delta: vec2f = uv-vec2f(0.087,0.487);
    var h: f32 = length(delta);
    var c: vec3f = mix(vec3f(0.001,0.018,0.041),vec3f(0.002,0.081,0.177),bell(3.1*uv.y));
    var w: f32 = hazeNoise(uv*vec2f(26.16,91.71)+vec2f(0.91*sin(t),0.67*cos(2.0*t)));
    c += vec3f(0.581,4.51,6.77)*uniforms.sunlight*bell(h*5.174)*sq(0.391+w);
    c += vec3f(1.831,2.271,3.71)*uniforms.sunlight*bell(h*9.13)*sq(w);
    return c;
}

fn hitBed(eye: vec3f, ray: vec3f) -> f32 {
    if (ray.y > 0.351) { return 99.0; }
    var d: f32 = 0.131;
    var last: f32 = d;
    for (var i: i32 = 0; i < 74; i++) {
        var p: vec3f = eye+ray*d;
        if (p.z >= 43.9 || (ray.y+0.024*ray.z >= 0.0 && p.y+0.024*p.z > 1.87)) { break; }
        var gap: f32 = p.y-seabed(p.xz).x;
        if (gap < 0.0) {
            for (var j: i32 = 0; j < 5; j++) {
                var m: f32 = 0.5*(last+d);
                var q: vec3f = eye+ray*m;
                if (q.y > seabed(q.xz).x) { last = m; } else { d = m; }
            }
            return d;
        }
        last = d;
        d += max(0.021+0.0177*d,0.431*gap);
    }
    return 99.0;
}
fn gravel(p: vec3f, ray: vec3f, t: f32, dist: f32) -> vec3f {
    var e: vec2f = vec2f(0.009+0.0017*dist,0.0);
    var g: vec4f = seabed(p.xz);
    var dx: f32 = seabed(p.xz-e).x-seabed(p.xz+e).x;
    var dz: f32 = seabed(p.xz-e.yx).x-seabed(p.xz+e.yx).x;
    var q: vec2f = p.xz+vec2f(0.49*p.y,-0.21*p.y);
    var grit: f32 = noise2(q*169.2);
    var crumbs: f32 = noise2(q*59.271);
    var n: vec3f = normalize(vec3f(dx,2.0*e.x,dz)+e.x*vec3f(grit-0.5,0.0,crumbs-0.5));
    var l: vec3f = normalize(vec3f(0.14,0.72,0.61));
    var k: f32 = sat(dot(n,l));
    var gleam: f32 = pow(sat(dot(l,reflect(ray,n))),23.0);
    var dark: f32 = smoothstep(0.284,0.471,g.y);
    var fragment: f32 = smoothstep(0.75,0.93,crumbs)*sq(grit);
    var sand: vec3f = mix(vec3f(0.287,0.517,0.841),vec3f(0.031,0.041,0.047),dark);
    sand *= (0.476+0.927*grit+0.671*crumbs)*g.y*sq(k);
    sand += vec3f(0.371,0.651,1.131)*gleam*sq(crumbs)*(0.481+dark);
    sand += vec3f(1.13,0.831,0.41)*fragment*(0.111+0.991*k);
    sand *= (0.361+uniforms.sunlight*caustic(p,t))*smoothstep(-0.121,0.411,abs(p.x-spine(p.z)));
    var shelf: f32 = smoothstep(1.21,3.734,abs(p.x-spine(p.z)+0.111*p.z));
    var wash: f32 = sq(1.0-shelf)*(0.176+0.95*fbm(p.xz*2.977))*(0.184+0.441*g.w+0.67*grit);
    sand += vec3f(0.194,0.329,0.411)*wash*(0.531+0.651*sq(k))*smoothstep(0.551,1.331,abs(p.x-spine(p.z)));
    return sand;
}

fn calcite(p: vec3f) -> f32 {
    var offset: vec2f = vec2f(41.0,73.0)*floor(p.z);
    var h: f32 = fract(p.z);
    return mix(noise2(p.xy+offset),noise2(p.xy+offset+vec2f(41.0,73.0)),h*h*(3.0-2.0*h));
}

// Elliptical arch segments, individually broken, leaning and thinning toward their tips.
fn ribDistance(q: vec3f, shape: vec4f, side: f32) -> vec2f {
    var uv: vec2f = vec2f(side*q.x,q.y)/shape.xy;
    var r: vec2f = normalize(max(uv,vec2f(0.0001)));
    if (r.x < shape.z) { r = vec2f(shape.z,sqrt(1.0-sq(shape.z))); }
    var taper: f32 = 1.0-0.57*sq(r.y);
    var width: f32 = shape.w*taper*(0.93+0.08*sin(27.4*r.y+side*7.3*r.x));
    var delta: vec2f = vec2f(q.x*side,q.y)-shape.xy*r;
    var d: f32 = length(vec3f(delta,q.z*1.289))-width;
    return vec2f(d,r.y);
}
fn ribs(eye: vec3f, ray: vec3f, limit: f32) -> vec4f {
    var result: vec4f = vec4f(0.0,0.0,0.0,limit);
    for (var i: i32 = 0; i < 24; i++) {
        var f: f32 = f32(i);
        var k: f32 = f32(i/2);
        var side: f32 = fract(f*0.5)*4.0-1.0;
        var a: f32 = hashCell(vec2f(f,22.0));
        var b: f32 = hashCell(vec2f(f,32.0));
        var z: f32 = 3.411+3.71*k+0.461*b;
        if (z > eye.z+result.a*ray.z+1.54) { break; }
        if (i == 1) { z += 1.439; }
        var bend: f32 = 0.114*(a-0.5);
        var lean: f32 = 0.269+0.264*b;
        var shrink: f32 = 1.0-0.029*k;
        var r: f32 = 0.274+0.136*a;
        if (i == 0) { r = 0.479; }
        var x: f32 = spine(z)*0.627;
        var shatter: f32 = 0.131+0.626*sq(a);
        if (i == 1) { shatter = 0.771; }
        if (i == 2) { shatter = 0.159; }
        if (i == 3) { shatter = 0.318; }
        var shape: vec4f = vec4f(shrink*(3.49+0.671*a),shrink*(3.861+0.416*b),shatter,r*shrink);
        var o: vec3f = eye-vec3f(x,trench(z)-0.231,z);
        var local: vec3f = vec3f(o.xy,o.z-lean*o.y-bend*o.x);
        var dir: vec3f = vec3f(ray.xy,ray.z-lean*ray.y-bend*ray.x);
        if (dir.z < 0.071) { continue; }
        var middle: f32 = -local.z/dir.z;
        var span: f32 = 0.917*r*shrink/dir.z;
        if (middle+span < 0.1 || middle-span >= result.a) { continue; }
        var close: vec3f = local+middle*dir;
        if (close.x*side < -0.491 || close.y < -0.761) { continue; }
        if (abs(length(close.xy/shape.xy)-1.0)*min(shape.x,shape.y) > span+r) { continue; }
        var d: f32 = max(0.064,middle-span);
        for (var j: i32 = 0; j < 15; j++) {
            var q: vec3f = local+d*dir;
            var gap: f32 = ribDistance(q,shape,side).x;
            if (gap < 0.042) {
                var rough: f32 = noise2(vec2f(q.x+q.z*0.371,q.y+q.z*0.75)*17.19);
                gap += 0.021*(rough-0.4);
            }
            if (gap < 0.0017+d*0.00027) {
                var h: f32 = 0.0089;
                var e: vec3f = vec3f(h,0.0,0.0);
                var s: f32 = ribDistance(q,shape,side).x;
                var m: vec3f = vec3f(ribDistance(q+e,shape,side).x,ribDistance(q+e.yxz,shape,side).x,ribDistance(q+e.yzx,shape,side).x)-vec3f(s);
                var norm: vec3f = normalize(vec3f(m.x-bend*m.z,m.y-lean*m.z,m.z));
                result = vec4f(norm,d);
                break;
            }
            d += gap*0.691;
            if (d > middle+span || d >= result.a) { break; }
        }
    }
    return result;
}
fn vertebra(p: vec3f) -> f32 {
    var id: f32 = floor(p.z/1.138);
    var z: f32 = (id+0.5)*1.138;
    var q: vec3f = p-vec3f(spine(z),trench(z)+0.031,z);
    q.x += 0.31*q.z;
    q.z -= 0.227*q.y;
    q.y -= 0.064*cos(z*0.918);
    q.x += 0.033*sin(4.223*q.y+z*3.125);
    var disc: f32 = length(q*vec3f(0.84,1.0,1.07))-0.386;
    var crest: vec3f = q-vec3f(0.0,clamp(q.y,0.117,0.736),0.0);
    var tower: f32 = length(crest*vec3f(1.061,1.0,0.726))-0.117-0.101*bell(3.561*q.y);
    var wing: vec3f = q;
    wing.x = abs(q.x);
    wing.y += 0.397*sq(q.x)-0.269;
    var process: f32 = length(vec3f(wing.x-clamp(wing.x,0.0,0.911),wing.y,wing.z*0.491))-0.109;
    var bone: f32 = smoothMin(smoothMin(disc,tower,0.264),process,0.187);
    var socket: vec3f = vec3f(abs(q.x)-0.644,q.y+0.056,q.z);
    var hollow: f32 = length(socket.xy)-0.154;
    var channel: f32 = length(vec2f(q.x,q.y-0.461))-0.041;
    var pocket: f32 = min(hollow,channel);
    return -smoothMin(-bone,pocket,0.054);
}
fn spire(eye: vec3f, ray: vec3f, back: vec4f) -> vec4f {
    var hit: vec4f = back;
    var slope: f32 = ray.y+0.024*ray.z;
    var high: f32 = eye.y+eye.z*0.024-1.134;
    if (slope >= 0.0 && high >= 0.0) { return hit; }
    var d: f32 = 0.09;
    if (high > 0.0) { d = max(d,-high/slope); }
    for (var i: i32 = 0; i < 91; i++) {
        var p: vec3f = eye+ray*d;
        if (p.z > 34.1 || d > hit.a || (slope > 0.0 && high+d*slope > 0.0)) { break; }
        var lateral: f32 = abs(p.x-spine(p.z));
        var bound: f32 = max(lateral-1.39,p.y-trench(p.z)-1.167);
        if (bound > 0.21) { d += bound*0.667; continue; }
        var s: f32 = vertebra(p);
        if (s < 0.061) { s += 0.029*uniforms.erosion*(noise2(vec2f(p.x+0.361*p.z,p.y-0.517*p.z)*10.91)-0.467); }
        if (s < 0.003+d*0.00039) {
            var e: vec3f = vec3f(0.006,0.0,0.0);
            s = vertebra(p);
            var norm: vec3f = normalize(vec3f(vertebra(p+e),vertebra(p+e.yxz),vertebra(p+e.yzx))-vec3f(s));
            hit = vec4f(norm,d);
            break;
        }
        d += 0.713*min(s,0.876);
    }
    return hit;
}
fn ivory(p: vec3f, normal: vec3f, ray: vec3f, d: f32, t: f32) -> vec3f {

    var low: f32 = calcite(p*3.47);
    var mid: f32 = calcite(p*17.31);
    var patches: f32 = 0.533*low+0.347*mid+0.12*calcite(p*53.14);
    var fibers: f32 = calcite(p*vec3f(47.8,23.81,33.71)+vec3f(1.71*patches));
    var grit: f32 = calcite(p*184.93);
    var c: f32 = calcite(p*21.71+vec3f(fibers*0.213));
    var pit: f32 = smoothstep(0.661,0.811,c+0.27*(mid-0.47));
    var dent: f32 = smoothstep(0.6,0.76,fibers*0.63+0.49*grit);
    var grain: vec3f = vec3f(c-0.5,grit-0.5,fibers-0.5);
    var n: vec3f = normalize(normal+grain*(0.217+0.68*dent+0.417*pit)*uniforms.erosion);
    var lower: f32 = 1.0-smoothstep(0.21,1.491,p.y+0.013*p.z);
    var crust: f32 = smoothstep(0.691,0.883,patches+0.044*lower+0.083*grit);
    var material: vec3f = mix(vec3f(0.914,0.856,0.697),vec3f(0.116,0.043,0.017),crust);
    var cavity: f32 = max(pit,dent*0.746)*uniforms.erosion;
    var porous: f32 = smoothstep(0.531,0.741,low+0.071*fibers);
    material *= 1.0-0.321*porous;
    material *= (0.44+0.598*grit+0.291*fibers)*(1.0-1.01*cavity);
    var l: vec3f = normalize(vec3f(0.071-p.x*0.187,0.89,0.561));
    var light: f32 = sat(dot(n,l));
    var rim: f32 = sq(1.0-sat(-dot(n,ray)));
    var ao: f32 = smoothstep(0.0,0.359,p.y-trench(p.z)+0.057);
    var weave: f32 = caustic(p,t);
    var spec: vec3f = vec3f(0.017,0.651,1.734)*(rim*light+0.33*sq(light))*weave;
    var lamp: vec3f = normalize(vec3f(-0.291,0.431,-0.85));
    var col: vec3f = material*(vec3f(0.138,0.211,0.281)*(0.41+sq(light))+vec3f(0.327,1.537,2.211)*light*uniforms.sunlight*weave);
    col += material*vec3f(1.131,0.961,0.814)*sq(sat(dot(lamp,n)))*exp(-0.111*d);
    col += vec3f(0.091,0.497,0.791)*material*sat(n.y+0.29)*bell((p.y-2.3)*0.87);
    col += vec3f(0.071,0.941,2.181)*rim*sat(n.y+0.41)*grit;
    col += spec*(1.0-cavity)*(0.411+0.491*uniforms.sunlight);
    col += vec3f(0.837,1.197,1.76)*pow(sat(dot(l,reflect(ray,n))),16.0)*fibers;
    return col*(0.261+0.739*ao);
}

fn fish(eye: vec3f, ray: vec3f, a: vec4f, b: vec4f, hit: vec4f, i: f32, t: f32) -> vec4f {
    var center: vec3f = 0.5*(a.xyz+b.xyz);
    var dir: vec3f = normalize(b.xyz-a.xyz);
    var right: vec3f = normalize(cross(dir,vec3f(0.0,1.0,0.0)));
    var up: vec3f = cross(right,dir);
    var v: vec3f = center-eye;
    var o: vec3f = vec3f(dot(v,dir),dot(v,up),dot(v,right));
    var d: vec3f = vec3f(dot(ray,dir),dot(ray,up),dot(ray,right));
    var mid: f32 = dot(o,d);
    if (mid < 0.0 || mid > hit.a+2.0*a.w || length(o-d*mid) > a.w*1.71) { return hit; }
    var scale: vec3f = vec3f(1.0,3.817,5.891);
    var rd: vec3f = scale*d;
    var ro: vec3f = scale*o;
    var depth: f32 = dot(ro,rd)/dot(rd,rd);
    var q: vec3f = rd*depth-ro;
    var gap: f32 = sq(a.w)-dot(q,q);
    if (gap > 0.0) {
        var z: f32 = depth-sqrt(gap/dot(rd,rd));
        if (z < hit.a) {
            var n: vec3f = (rd*z-ro)/a.w;
            var shimmer: f32 = pow(sat(0.81*n.y+0.51*sin(i+3.0*t)),6.0);
            var silver: vec3f = vec3f(0.023,0.296,0.783)*(0.31+sq(n.y)+0.671*n.y);
            silver += vec3f(1.413,2.981,4.631)*shimmer;
            silver *= 1.0-0.94*bell(13.71*length(n.xy-vec2f(0.711,0.217)));
            return vec4f(mix(hit.rgb,marine(silver,z),0.88),z);
        }
    }
    var flap: f32 = 0.451*sin(7.0*t+i);
    if (abs(d.z+d.x*flap) < 0.001) { return hit; }
    var z: f32 = (o.z+flap*(o.x-a.w*0.831))/(d.z+d.x*flap);
    var tail: vec2f = (d.xy*z-o.xy)/a.w;
    var x: f32 = -tail.x-0.838;
    if (x > 0.0 && x < 0.477+0.47*abs(tail.y) && abs(tail.y) < 0.661*x+0.031 && z < hit.a) {
        return vec4f(mix(hit.rgb,vec3f(0.129,0.413,0.781),0.63),z);
    }
    return hit;
}
fn colonies(eye: vec3f, ray: vec3f, behind: vec4f, t: f32) -> vec4f {
    var hit: vec4f = behind;
    var tile: vec2i = clamp(vec2i(floor(32.0*ray.xy/ray.z))+vec2i(48,40),vec2i(0),vec2i(95,79));
    for (var g: i32 = 5; g >= 0; g--) {
        var farZ: f32 = eye.z+hit.a*ray.z;
        if (g == 5 && farZ < 7.24) { continue; }
        if (g >= 2 && g < 5 && (farZ < 10.27 || ray.y < 0.0 || ray.x < 0.0)) { continue; }
        var mask: vec4f = textureLoad(tilesTex,tile+vec2i(96*g,0),0);
        if (dot(mask,vec4f(1.0)) < 0.5) { continue; }
        for (var k: i32 = 0; k < 4; k++) {
            var bits: u32 = u32(mask[k]);
            for (var j: i32 = 0; j < 24; j++) {
                if (bits == 0u) { break; }
                var first: u32 = bits & (~bits+1u);
                var slot: i32 = i32(bitcast<u32>(f32(first)) >> 23u)-127;
                bits = bits & (bits-1u);
                var i: i32 = g*96+k*24+slot;
                var a: vec4f = textureLoad(faunaTex,vec2i(0,i),0);
                var b: vec4f = textureLoad(faunaTex,vec2i(1,i),0);
                var f: f32 = f32(i);
                if (g >= 2 && g < 5) {
                    hit = fish(eye,ray,a,b,hit,f,t);
                    continue;
                }
                if (a.z-eye.z > hit.a*ray.z+1.747) { continue; }
                var p: vec3f = a.xyz-eye;
                var axis: vec3f = b.xyz-a.xyz;
                var tangent: vec3f = axis-ray*dot(ray,axis);
                var u: f32 = sat(-dot(p,tangent)/max(dot(tangent,tangent),0.00001));
                var v: vec3f = p+axis*u;
                if (i < 192 && u < 0.99 && length(v-ray*dot(ray,v)) > 2.93*b.w) { continue; }
                if (i < 192 && u > 0.99 && length(v-ray*dot(ray,v)) > 2.56*b.w) { continue; }
                if (i < 192) {
                    var bend: vec3f = vec3f(0.027*sin(3.18*f+t),0.014,0.037*cos(4.211*f+t));
                    var curve: vec3f = tangent+(bend-ray*dot(ray,bend))*(4.0-8.0*u);
                    var start: vec3f = v+4.0*u*(1.0-u)*bend;
                    u = sat(u-dot(curve,start)/max(0.0001,dot(curve,curve)));
                    v = p+axis*u+4.0*u*(1.0-u)*bend;
                }
                var z: f32 = dot(v,ray);
                var gap: vec3f = z*ray-v;
                var radius: f32 = length(gap);
                if (g == 5) {
                    if (z < 0.0 || z > hit.a+a.w || radius > a.w*1.29) { continue; }
                    var pt: vec3f = eye+z*ray;
                    var shell: f32 = noise2(pt.xy*4.61);
                    var grain: f32 = noise2(pt.xy*19.37);
                    var width: f32 = mix(a.w,b.w,u)*(0.341+0.768*shell+0.214*grain);
                    if (radius < width) {
                        var dist: f32 = z-sqrt(max(0.0,sq(width)-sq(radius)));
                        if (dist < hit.a) {
                            var n: vec3f = normalize(dist*ray-v);
                            var rim: f32 = sq(1.0-sat(-dot(n,ray)));
                            var stone: vec3f = vec3f(0.211,0.191,0.146)*grain*shell*sat(n.y+0.71);
                            stone += vec3f(1.821,3.61,5.361)*rim*grain*sq(shell);
                            stone += vec3f(0.394,0.447,0.516)*sq(grain)*shell;
                            hit = vec4f(marine(stone,dist)*0.906,dist);
                        }
                    }
                    continue;
                }
                if (z < -0.131 || z > hit.a+0.43 || radius > b.w*2.51) { continue; }
                var wrinkle: f32 = noise2(vec2f(39.71*u,f));
                var girth: f32 = a.w*(0.47+0.276*wrinkle+0.23*sq(1.0-u));
                if (radius < girth) {
                    var dist: f32 = z-sqrt(max(0.0,sq(girth)-sq(radius)));
                    if (dist < hit.a && dist > 0.09) {
                        var n: vec3f = normalize(dist*ray-v);
                        var fold: f32 = noise2(vec2f(n.x*13.741+n.z*11.471,u*123.61));
                        var rib: f32 = (0.51+0.211*sin(u*171.0+1.871*sin(u*91.1)+2.37*n.x))*(0.417+0.37*wrinkle+0.841*fold);
                        var lit: f32 = sat(dot(n,vec3f(-0.61,0.54,-0.361)));
                        var shade: vec3f = vec3f(1.164,0.817,0.519)*(0.317+1.37*lit)*rib;
                        shade += vec3f(0.083,0.101,0.141)*sat(n.y+0.21);
                        shade *= 0.17+0.83*smoothstep(0.0,0.49,u);
                        hit = vec4f(marine(shade,dist),dist);
                    }
                }
                var center: vec3f = b.xyz-eye;
                var mid: f32 = dot(center,ray);
                if (mid < 0.04 || mid > hit.a+0.319 || length(center-mid*ray) > 2.14*b.w) { continue; }
                var up: vec3f = normalize(axis);
                var right: vec3f = normalize(cross(up,vec3f(0.0,0.0,1.0)));
                var lateral: vec3f = cross(right,up);
                for (var l: i32 = 0; l < 9; l++) {
                    var m: f32 = f32(l);
                    var phi: f32 = m*2.399963+f+sin(t)*0.074;
                    var side: vec3f = right*cos(phi)+lateral*sin(phi);
                    var wave: f32 = uniforms.current*0.33*sin(3.0*t+f+m);
                    var stem: vec3f = normalize(up*(0.91+0.617*sin(m+f))+side*(0.866+wave));
                    var s: f32 = dot(stem,ray);
                    var v0: f32 = sat((s*mid-dot(stem,center))/(max(0.0001,1.0-s*s)*b.w*1.831));
                    var arch: vec3f = up*1.79;
                    for (var it: i32 = 0; it < 2; it++) {
                        var branch: vec3f = center+b.w*(stem*1.831*v0+arch*v0*(1.0-v0));
                        var grad: vec3f = stem*1.831+arch*(1.0-2.0*v0);
                        grad -= ray*dot(grad,ray);
                        v0 = sat(v0-dot(grad,branch)/(b.w*max(0.001,dot(grad,grad))));
                    }
                    var pos: vec3f = center+b.w*(stem*1.831*v0+arch*v0*(1.0-v0));
                    var depth: f32 = dot(pos,ray);
                    if (depth >= hit.a || depth <= 0.023) { continue; }
                    var q: vec3f = (depth*ray-pos)/b.w;
                    var spread: f32 = sin(3.1415926*v0);
                    var radial: f32 = length(q);
                    if (radial > 0.127+0.348*spread) { continue; }
                    var radiusB: f32 = 0.043+0.236*spread*(1.0-v0*0.33);
                    var rim: f32 = radial/radiusB;
                    if (rim > 1.0) { continue; }
                    var barb: f32 = noise2(vec2f(16.73*rim+v0*2.174,f+m*7.11+v0*4.23));
                    var fiber: f32 = abs(fract(8.17*rim+v0*1.813+barb*0.581)-0.5);
                    var foot: f32 = sat(9.3*depth/(b.w*uniforms.resolution.y));
                    var edge: f32 = 0.469-rim*0.217;
                    var alpha: f32 = 1.0-smoothstep(edge-0.101,edge+0.071,fiber);
                    var coverage: f32 = mix(alpha,0.816-0.281*rim,foot)*(1.0-smoothstep(0.724,1.0,rim));
                    var glint: f32 = pow(sat(barb*1.14),7.0);
                    var plume: vec3f = vec3f(3.716,0.009,0.007)*(0.156+0.717*barb)*(0.084+sq(v0+0.183))*uniforms.plumes;
                    plume += vec3f(0.631,0.271,0.109)*sq(rim)*glint;
                    plume += vec3f(0.027,0.161,0.319)*sq(rim)*v0*0.71;
                    hit = vec4f(mix(hit.rgb,marine(plume,depth),coverage),mix(hit.a,depth,step(0.579,coverage)));
                }
            }
        }
    }
    return hit;
}

fn ink(eye: vec3f, ray: vec3f, hit: vec4f, t: f32) -> vec3f {
    var col: vec3f = hit.rgb;
    var farZ: f32 = eye.z+hit.a*ray.z;
    if (farZ < 8.50 || ray.y < -0.323) { return col; }
    for (var i: i32 = 15; i >= 0; i--) {
        if (8.5+2.67*f32(i) > farZ) { continue; }
        var tip: vec4f = textureLoad(faunaTex,vec2i(1,480+6*i),0);
        var z: f32 = (tip.z-eye.z)/ray.z;
        if (z > hit.a) { continue; }
        var p: vec3f = eye+z*ray-tip.xyz;
        if (p.y < -0.191) { continue; }
        var width: f32 = 0.191+0.212*p.y;
        var x: f32 = p.x+0.231*sin(2.36*p.y+t)+0.109*p.y;
        if (abs(x) > 2.49*width) { continue; }
        var q: vec2f = vec2f(x/max(width,0.89),1.541*log(1.1+p.y));
        var shift: vec2f = vec2f(0.871*sin(t),0.67*cos(t));
        var eddy: f32 = hazeNoise(q*1.581+shift);
        var plume: f32 = hazeNoise(q*3.9+vec2f(1.731*eddy)+shift*2.0);
        var depth: f32 = smoothstep(0.14,0.47,eddy*0.68+plume*0.51-0.249*sq(x/width));
        var strength: f32 = smoothstep(-0.183,0.114,p.y)*depth;
        var cloud: vec3f = vec3f(0.002,0.016,0.039)*(0.11+0.71*plume);
        cloud += vec3f(0.087,0.221,0.391)*sq(1.0-depth)*eddy;
        col = mix(col,cloud,strength*0.853);
    }
    return col;
}

fn draw(uv: vec2f) -> vec4f {
    var eye: vec3f = camera();
    var ray: vec3f = viewRay(uv);
    var t: f32 = tau();
    var floorT: f32 = hitBed(eye,ray);
    var hit: vec4f = ribs(eye,ray,floorT);
    hit = spire(eye,ray,hit);
    var p: vec3f = eye+hit.a*ray;
    var color: vec3f = vec3f(0.0);
    if (hit.a < floorT) {
        color = marine(ivory(p,hit.xyz,ray,hit.a,t),hit.a);
    } else if (floorT < 98.0) {
        color = marine(gravel(p,ray,t,floorT),floorT);
    } else {
        color = deep(ray,t);
    }
    var object: vec4f = colonies(eye,ray,vec4f(color,hit.a),t);
    var ambient: vec3f = ink(eye,ray,object,t);
    return vec4f(ambient+daylight(eye,ray,object.a,t),object.a);
}

@fragment
fn main(@location(0) uv: vec2f) -> @location(0) vec4f {
    return draw(vec2f(uv.x,1.0-uv.y));
}
