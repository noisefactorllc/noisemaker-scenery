// SPDX-FileCopyrightText: 2026 Noise Factor LLC
// SPDX-License-Identifier: MIT

struct Uniforms {
    resolution: vec2f,
    time: f32,
    travel: f32,
    approach: f32,
    altitude: f32,
    swell: f32,
    sunlight: f32,
    mist: f32,
    motes: f32,
    focus: f32,
}
@group(0) @binding(0) var<uniform> uniforms: Uniforms;
@group(0) @binding(1) var skyTex: texture_2d<f32>;
@group(0) @binding(2) var chipTex: texture_2d<f32>;
@group(0) @binding(3) var organTex: texture_2d<f32>;
@group(0) @binding(4) var seaTex: texture_2d<f32>;

const TAU: f32 = 6.28318530718;
const PERIOD_Z: f32 = 7.48245949;

fn sat(x: f32) -> f32 { return clamp(x, 0.0, 1.0); }
fn sq(x: f32) -> f32 { return x * x; }
fn wrapMod(x: f32, m: f32) -> f32 { return x - m * floor(x / m); }

fn hash21(p: vec2f) -> f32 {
    var h: u32 = (u32(i32(floor(p.x*71.0+4.0)))*1597334677u) ^ (u32(i32(floor(p.y*83.0+3.0)))*3812015801u);
    h = (h^(h>>16u))*2246822519u;
    h = (h^(h>>13u))*3266489917u;
    return f32(h^(h>>16u))*2.32830643654e-10;
}

const HEX: f32 = 0.72;
const ROW: f32 = 0.62353829;

fn glide() -> f32 { return fract(uniforms.time)*PERIOD_Z; }
fn shear(p: vec3f) -> vec2f {
    return vec2f(p.x+0.072*p.y,p.z+glide()-0.087*p.y);
}
fn tileId(p: vec2f) -> vec2f {
    var r: vec2f = vec2f(HEX,2.0*ROW);
    var a: vec2f = round(p/r)*2.0;
    var b: vec2f = floor(p/r)*2.0+vec2f(1.0);
    var q: vec2f = p-a*r*0.5;
    var s: vec2f = p-b*r*0.5;
    if (dot(q,q)<dot(s,s)) { return a; }
    return b;
}
fn hashCell(p: vec2f) -> f32 {
    var h: u32 = (u32(i32(p.x)) * 1597334677u) ^ (u32(i32(p.y)) * 3812015801u);
    h = (h ^ (h >> 16u)) * 2246822519u;
    h = (h ^ (h >> 13u)) * 3266489917u;
    return f32(h ^ (h >> 16u)) * 2.32830643654e-10;
}

fn noise2(p: vec2f) -> f32 {
    var i: vec2f = floor(p);
    var f: vec2f = fract(p);
    f = f * f * (vec2f(3.0) - 2.0 * f);
    return mix(mix(hashCell(i), hashCell(i + vec2f(1.0, 0.0)), f.x),
               mix(hashCell(i + vec2f(0.0, 1.0)), hashCell(i + vec2f(1.0)), f.x), f.y);
}

fn turn(p: vec2f, a: f32) -> vec2f { return p * cos(a) + vec2f(-p.y, p.x) * sin(a); }

fn camera() -> vec3f {
    var t: f32 = 6.28318530718 * fract(uniforms.time);
    var bob: f32 = 0.09 * uniforms.swell * sin(2.0 * t + 0.5);
    return vec3f(1.05 * (uniforms.travel - 0.5), 1.56 + 0.36 * (uniforms.altitude - 0.5) + bob, 2.2 * (uniforms.approach - 0.5));
}

fn viewRay(uv: vec2f) -> vec3f {
    var t: f32 = 6.28318530718 * fract(uniforms.time);
    var film: vec2f = (uv - vec2f(0.5)) * uniforms.resolution / min(uniforms.resolution.y, uniforms.resolution.x * 1.24);
    film = turn(film, 0.018 * uniforms.swell * cos(t + 0.3));
    var yz: vec2f = turn(vec2f(film.y, 0.827), -(0.084 - 0.03 * (uniforms.altitude - 0.5)));
    var xz: vec2f = turn(vec2f(film.x, yz.y), -0.09 * (uniforms.travel - 0.5));
    return normalize(vec3f(xz.x, yz.x, xz.y));
}

fn sampleSky(ray: vec3f) -> vec4f {
    var az: f32 = atan2(ray.x, max(0.01, ray.z));
    var el: f32 = asin(clamp(ray.y, -0.99, 0.99));
    var uv: vec2f = vec2f(az / 2.4 + 0.5, (el + 0.10) / 1.15);
    var px: vec2f = clamp(uv * vec2f(864.0, 384.0) - vec2f(0.5), vec2f(0.0), vec2f(862.999, 382.999));
    var i: vec2i = vec2i(floor(px));
    var f: vec2f = fract(px);
    return mix(mix(textureLoad(skyTex, i, 0), textureLoad(skyTex, i + vec2i(1, 0), 0), f.x),
               mix(textureLoad(skyTex, i + vec2i(0, 1), 0), textureLoad(skyTex, i + vec2i(1, 1), 0), f.x), f.y);
}

fn mappedNoise(p: vec2f, period: f32) -> f32 {
    var i: vec2f = floor(p);
    var f: vec2f = fract(p);
    var u: vec2f = f*f*(vec2f(3.0)-2.0*f);
    var y0: f32 = wrapMod(i.y,period);
    var y1: f32 = wrapMod(i.y+1.0,period);
    return mix(mix(hash21(vec2f(i.x,y0)),hash21(vec2f(i.x+1.0,y0)),u.x),
               mix(hash21(vec2f(i.x,y1)),hash21(vec2f(i.x+1.0,y1)),u.x),u.y);
}

fn mineralAt(p: vec3f, cycles: f32) -> f32 {
    var v: vec3f = p*(cycles*64.0/PERIOD_Z);
    var y: f32 = floor(v.y);
    var f: f32 = fract(v.y);
    var q: vec2f = vec2f(v.x+113.0*y,v.z);
    return mix(mappedNoise(q,cycles*64.0),mappedNoise(q+vec2f(113.0,0.0),cycles*64.0),f*f*(3.0-2.0*f));
}

fn prism(id: vec2f) -> vec4f {
    return textureLoad(organTex,clamp(vec2i(id)+vec2i(28,8),vec2i(0),vec2i(55)),0);
}

fn weather(q: vec2f) -> f32 {
    var f: vec2f = fract(q);
    var i: vec2i = vec2i(vec2f(wrapMod(floor(q.x),512.0),wrapMod(floor(q.y),512.0)));
    var h: vec4f = textureLoad(chipTex,i,0);
    return mix(mix(h.x,h.y,f.x),mix(h.z,h.w,f.x),f.y);
}
// Work in the local cell after the exact six-plane traversal. Split
// cooling joints into the rock, chip the rim and plane off the arrises.
fn cleave(p: vec3f, center: vec2f, cell: vec4f) -> f32 {
    var q: vec2f = shear(p);
    var uv: vec2f = q-center;
    var w: vec2f = abs(uv);
    var sideA: f32 = w.x;
    var sideB: f32 = 0.5*w.x+0.8660254*w.y;
    var flank: f32 = max(max(sideA,sideB),0.5*(sideA+sideB)+0.021)-0.36;
    var y: f32 = p.y-dot(uv,(cell.zw-vec2f(0.5))*0.48);
    var face: f32 = min(y-cell.x,cell.y-y);
    var rim: f32 = max(max(flank,face),0.5*(flank+face)+0.031);
    var ore: f32 = weather(vec2f(q.x*34.6+p.y*31.1,q.y*512.0/PERIOD_Z-37.2*p.y));
    var salt: f32 = cell.w;
    var fault: f32 = p.y*(0.37+0.31*cell.w)+cell.z*4.96+0.19*uv.x+0.076*ore+0.051*salt;
    var split: f32 = 1.0-smoothstep(0.005,0.053,abs(fract(fault)-0.5));
    var chip: f32 = 0.018*split*(0.54+0.63*ore)+0.018*sq(ore)+0.006*salt;
    return rim+chip;
}

// Exit a hexagonal cell through its first forward-facing half-plane.
// The tilted end planes use the same sheared basis as the long facets.
fn cave(eye: vec3f, ray: vec3f, limit: f32) -> vec4f {
    var start: vec2f = shear(eye);
    var d: vec2f = ray.xz+vec2f(0.072,-0.087)*ray.y;
    var a: vec2f = vec2f(1.0,0.0);
    var b: vec2f = vec2f(0.5,0.866025404);
    var c: vec2f = vec2f(-0.5,0.866025404);
    if (dot(a,d)<0.0) { a = -a; }
    if (dot(b,d)<0.0) { b = -b; }
    if (dot(c,d)<0.0) { c = -c; }
    var reciprocal: vec3f = vec3f(1.0)/max(vec3f(0.000001),vec3f(dot(d,a),dot(d,b),dot(d,c)));
    var id: vec2f = tileId(start);
    var t: f32 = 0.0;
    var side: vec2f = vec2f(0.0);
    var end: f32 = limit;
    if (ray.z>0.001) { end = min(end,(15.78-eye.z)/ray.z); }
    for (var j: i32 = 0; j<42; j++) {
        if (t>=end || abs(id.x)>26.0 || id.y< -7.0 || id.y>46.0) { break; }
        var slab: vec4f = prism(id);
        var u: vec2f = start-id*vec2f(0.5*HEX,ROW);
        var h: vec3f = (vec3f(0.5*HEX)-vec3f(dot(u,a),dot(u,b),dot(u,c)))*reciprocal;
        var leave: f32 = min(h.x,min(h.y,h.z));
        var edge: vec2f = a;
        if (leave==h.y) { edge = b; }
        if (leave==h.z) { edge = c; }
        var slope: vec2f = vec2f(slab.z-0.5,slab.w-0.5)*0.48;
        var y0: f32 = eye.y-dot(u,slope);
        var rise: f32 = ray.y-dot(d,slope);
        var y: f32 = y0+t*rise;
        var probe: f32 = t;
        var flank: vec3f = vec3f(side.x,0.072*side.x-0.087*side.y,side.y);
        var normal: vec3f = normalize(flank+vec3f(0.000001));
        if (y>slab.x && y<slab.y) {
            var signY: f32 = 1.0;
            var boundary: f32 = slab.x;
            if (rise>0.0) { boundary = slab.y; signY = -1.0; }
            probe = end;
            if (abs(rise)>0.000001) { probe = (boundary-y0)/rise; }
            var plane: vec3f = vec3f(-slope.x,1.0-0.072*slope.x+0.087*slope.y,-slope.y);
            normal = normalize(plane)*signY;
        }
        var farT: f32 = min(leave,end);
        if (probe<farT && probe>=t) {
            var center: vec2f = id*vec2f(0.5*HEX,ROW);
            var speed: f32 = 0.58/max(0.71,-dot(normal,ray));
            for (var i: i32 = 0; i<256; i++) {
                var p: vec3f = eye+ray*probe;
                var h0: f32 = cleave(p,center,slab);
                if (h0<0.00017) {
                    var eps: vec2f = vec2f(0.003+0.00031*probe,0.0);
                    var bevel: vec3f = vec3f(cleave(p+eps.xyy,center,slab),cleave(p+eps.yxy,center,slab),cleave(p+eps.yyx,center,slab))-vec3f(h0);
                    var n: vec3f = normalize(bevel+0.0019*normal+vec3f(0.000001));
                    return vec4f(n,probe);
                }
                probe += max(0.00167,min(h0*speed,0.017));
                if (probe>=farT) { break; }
            }
        }
        t = max(t,leave);
        side = -edge;
        id += round(edge*vec2f(2.0,1.15470054));
    }
    return vec4f(0.0,0.0,0.0,limit);
}
// Thin basalt laminae split across the prismatic joints. Salt spray
// bleaches exposed lips and leaves the lower stone mirror-wet.
fn basalt(p: vec3f, n: vec3f, ray: vec3f, depth: f32, t: f32, reflected: bool) -> vec3f {
    var q: vec2f = shear(p+ray*0.00031);
    var id: vec2f = tileId(q);
    var cell: vec4f = prism(id);
    var uv: vec2f = q-id*vec2f(0.5*HEX,ROW);
    var u: vec2f = abs(uv);
    var edge: f32 = 0.5*HEX-max(u.x,0.5*u.x+0.8660254*u.y);
    var y: f32 = p.y-dot(uv,(cell.zw-vec2f(0.5))*0.48);
    var cap: f32 = min(abs(y-cell.x),abs(y-cell.y));
    var pos: vec3f = vec3f(q.x,p.y,q.y);
    var scale: f32 = mineralAt(pos,1.0);
    var crackle: f32 = mineralAt(pos,3.0);
    var grain: f32 = mineralAt(pos,7.0);
    var pores: f32 = mineralAt(pos,14.0);
    var dust: f32 = mineralAt(pos,23.0);
    var footprint: f32 = depth/max(320.0,uniforms.resolution.y);
    dust = mix(dust,0.5,smoothstep(0.002,0.009,footprint));
    pores = mix(pores,0.5,smoothstep(0.004,0.016,footprint));
    var fault: f32 = p.y*(0.37+0.31*cell.w)+cell.z*4.96+0.19*uv.x+0.076*scale+0.051*crackle;
    var f: f32 = fract(fault)-0.5;
    var joint: f32 = 1.0-smoothstep(0.008,0.026+0.021*grain,abs(f));
    var vein: f32 = abs(2.0*mineralAt(pos*vec3f(0.31,0.85,1.0),1.0)-1.0);
    var split: f32 = 1.0-smoothstep(0.012,0.069,vein);
    var lip: f32 = 1.0-smoothstep(0.001,0.037+0.021*grain,cap);
    if (abs(n.y)>0.51) { lip = 1.0-smoothstep(0.003,0.036,edge); }
    var rock: vec3f = mix(vec3f(0.047,0.058,0.069),vec3f(0.168,0.151,0.132),sq(cell.z));
    rock = mix(rock,vec3f(0.18,0.209,0.213),0.39*scale);
    var layer: f32 = 0.31+0.50*crackle+0.61*grain+0.35*pores;
    rock *= layer*sq(0.23+0.68*pores+0.63*dust)*(1.0-0.51*joint)*(1.0-0.51*split);
    var lightWell: f32 = smoothstep(0.33,14.81,p.z);
    var moist: f32 = 1.0-smoothstep(0.16,0.32+0.39*scale,p.y);
    var flake: vec3f = vec3f(grain-0.5,crackle+pores-1.0,scale-0.5);
    var micro: vec3f = normalize(n+flake*(0.225+0.31*joint+0.29*lip)+vec3f(0.0,0.28*joint*sign(f),0.0));
    var rim: f32 = pow(1.0-sat(dot(micro,-ray)),4.0);
    var sun: vec3f = normalize(vec3f(0.113,0.19,0.975));
    var opening: vec3f = normalize(vec3f(0.43,2.17,16.4)-p);
    var key: f32 = sat(dot(micro,opening));
    var axial: f32 = sat(dot(micro,sun));
    var jointEdge: f32 = 0.208-abs(dot(uv,normalize(vec2f(n.z,-n.x)+vec2f(0.001))));
    var crease: f32 = smoothstep(0.005,0.093,min(cap,jointEdge));
    var ao: f32 = mix(0.49,1.0,crease);
    if (abs(n.y)>0.5) { ao = 0.59+0.41*smoothstep(0.005,0.273,edge); }
    var sky: vec3f = vec3f(0.313,0.482,0.631)*(0.66+0.34*sat(0.57+micro.y*0.65));
    var direct: vec3f = vec3f(1.26,0.84,0.422)*(0.38+0.72*uniforms.sunlight)*(0.131+1.63*lightWell);
    var col: vec3f = rock*(sky+direct*(0.73*key+0.63*axial+0.19*lip))*ao;
    var glint: f32 = pow(sat(dot(reflect(ray,micro),opening)),21.0);
    var waterBounce: f32 = sin(p.x*6.7+12.1*p.y+4.6*scale+2.0*t);
    var caustic: f32 = sq(sat(0.41+0.39*waterBounce+0.61*grain));
    col += vec3f(0.006,0.022,0.026)*caustic*sat(1.9-p.y);
    col *= 1.0-0.52*moist;
    col += direct*(glint*(0.092+0.72*moist)+rim*(0.079+0.17*moist)+0.33*lip*key)*layer;
    col += vec3f(0.054,0.086,0.098)*moist*rim;
    var barnacle: f32 = smoothstep(0.68,0.91,0.51*pores+0.49*crackle)*moist;
    col += vec3f(0.29,0.24,0.18)*barnacle;
    var glitter: f32 = sq(sat((grain-0.43)*2.27))*sq(sat((crackle-0.29)*1.79));
    var rimLight: vec3f = normalize(vec3f(-0.074*p.x,0.17,0.978));
    var back: f32 = sat(dot(micro,rimLight)+0.17);
    var crust: f32 = min(1.0,1.42*lip+glitter*1.27+0.19);
    col += vec3f(0.74,0.49,0.28)*sq(back)*crust*(0.48+0.52*lightWell)*ao;
    // Gather warm light through the actual mouth. The fractional
    // clearance at the roof and terrace edges softens the penumbra.
    var toward: vec3f = normalize(vec3f(-1.52,3.38,16.8)-p);
    var sunVis: f32 = 1.0;
    for (var i: i32 = 0; i<12; i++) {
        var d: f32 = 0.48+f32(i)*1.18;
        var probe: vec3f = p+toward*d;
        if (probe.z>=15.76 || sunVis<0.001) { break; }
        var zone: vec4f = prism(tileId(shear(probe)));
        var gap: f32 = min(probe.y-zone.x,zone.y-probe.y);
        sunVis = min(sunVis,smoothstep(-0.27,0.18+0.065*d,gap));
    }
    var caul: f32 = pow(sat(dot(reflect(ray,micro),toward)),36.0);
    var received: f32 = sat(dot(micro,toward));
    var slant: f32 = 0.54+0.81*smoothstep(-1.9,2.41,p.x);
    var light: vec3f = vec3f(1.53,0.97,0.458)*sunVis*slant*(0.52+uniforms.sunlight*0.79);
    col += light*(rock*received*2.16+lip*0.21*received+caul*(0.18+0.87*moist));
    col += vec3f(0.019,0.027,0.031)*sq(sat(0.64+micro.y))*sat(1.18-p.y)*layer;
    var spray: f32 = smoothstep(0.31,0.83,crackle*0.69+pores*0.46-0.086*scale);
    var runup: f32 = 0.34+0.071*sin(3.0*t+pos.x*1.73+pos.z*TAU*4.0/PERIOD_Z)+0.12*grain;
    var foam: f32 = (1.0-smoothstep(-0.015,runup,p.y))*sq(spray)*uniforms.swell;
    col = mix(col,vec3f(0.78,0.83,0.796),0.58*foam);
    col *= 0.56+0.81*dust+0.22*crackle;
    return col;
}

fn sea(p: vec2f) -> vec3f {
    var q: vec2f = clamp(p*48.0+vec2f(319.5,95.5),vec2f(0.0),vec2f(638.999,958.999));
    var f: vec2f = fract(q);
    var i: vec2i = vec2i(q);
    return mix(mix(textureLoad(seaTex,i,0).xyz,textureLoad(seaTex,i+vec2i(1,0),0).xyz,f.x),
               mix(textureLoad(seaTex,i+vec2i(0,1),0).xyz,textureLoad(seaTex,i+vec2i(1),0).xyz,f.x),f.y);
}
fn waterDepth(eye: vec3f, ray: vec3f) -> f32 {
    if (ray.y>=-0.021) { return 48.0; }
    var a: f32 = (eye.y-0.224)/(-ray.y);
    var b: f32 = min(16.42,(eye.y+0.224)/(-ray.y));
    var edge: f32 = (6.45-sign(ray.x)*eye.x)/max(0.0001,abs(ray.x));
    b = min(b,edge-0.00001);
    if (a>=b) { return 48.0; }
    var d: f32 = a;
    var advance: f32 = 1.0/(0.791-ray.y);
    for (var j: i32 = 0; j<260; j++) {
        var p: vec3f = eye+ray*d;
        if (d>b || abs(p.x)>6.45) { break; }
        var h: f32 = p.y-sea(p.xz).x;
        if (h<0.0) {
            for (var i: i32 = 0; i<6; i++) {
                var mid: f32 = 0.5*(a+d);
                var q: vec3f = eye+mid*ray;
                if (q.y>sea(q.xz).x) { a = mid; } else { d = mid; }
            }
            return d;
        }
        a = d;
        if (d>=b) { break; }
        d = min(b,d+max(0.0024,h*advance));
    }
    return 48.0;
}
fn littoral(id: vec2f) -> f32 {
    return smoothstep(-0.48,0.23,prism(id).x);
}
fn water(p: vec3f, ray: vec3f, t: f32) -> vec3f {
    var wave: vec3f = sea(p.xz);
    var v: vec2f = p.xz+vec2f(0.051*sin(t),0.14*cos(t));
    var r: f32 = noise2(v*vec2f(11.7,22.33));
    var m: f32 = noise2(v*vec2f(31.1,46.5)+vec2f(r));
    var grain: f32 = noise2(v*vec2f(58.7,77.1)+vec2f(1.27*m));
    var n: vec3f = normalize(vec3f(-wave.y+0.082*(m-0.5),1.0,-wave.z+0.065*(grain-0.5)+0.061*(r-0.5)));
    var bounce: vec3f = reflect(ray,n);
    bounce.y = max(0.014,bounce.y);
    bounce = normalize(bounce);
    var reflected: vec3f = sampleSky(bounce).rgb;
    var start: vec3f = p+vec3f(0.0,0.008,0.0);
    var hit: vec4f = cave(start,bounce,24.0);
    if (hit.w<24.0) {
        var q: vec3f = start+bounce*hit.w;
        reflected = basalt(q,hit.xyz,bounce,hit.w,t,true);
        var haze: f32 = smoothstep(2.93,17.0,hit.w)*uniforms.mist;
        reflected += vec3f(0.173,0.115,0.065)*haze;
    }
    var fres: f32 = 0.153+0.64*pow(1.0-sat(-dot(ray,n)),3.67);
    var crest: f32 = smoothstep(-0.12,0.14,wave.x);
    var sun: f32 = pow(sat(dot(bounce,normalize(vec3f(0.048,0.238,0.971)))),193.0);
    var mouth: f32 = smoothstep(3.0,15.8,p.z);
    var emerald: vec3f = vec3f(0.004,0.057,0.061)*(0.39+0.82*crest+1.16*mouth);
    var col: vec3f = mix(emerald,reflected,fres);
    col += vec3f(2.86,2.03,1.06)*sun*uniforms.sunlight*(0.21+0.79*step(23.9,hit.w));
    var q: vec2f = shear(p);
    var id: vec2f = tileId(q);
    var u: vec2f = q-id*vec2f(0.5*HEX,ROW);
    var dx: f32 = sign(u.x);
    var dz: f32 = sign(u.y);
    var wall: f32 = littoral(id+vec2f(2.0*dx,0.0))*(1.0-smoothstep(0.046,0.39,0.36-abs(u.x)));
    var stepY: f32 = 0.36-0.5*abs(u.x)-0.866*abs(u.y);
    wall = max(wall,littoral(id+vec2f(dx,dz))*(1.0-smoothstep(0.012,0.34,stepY)));
    var foam: f32 = smoothstep(0.43,0.86,0.31*r+0.34*grain+0.29*m+0.28*crest);
    var lace: f32 = sat(0.69*wall+0.58*littoral(id));
    var ripple: f32 = pow(sat(dot(bounce,normalize(vec3f(0.07,0.52,1.0)))),26.0);
    var scatter: f32 = smoothstep(0.34,0.76,r*0.48+0.39*m+0.29*grain);
    col += vec3f(0.237,0.243,0.23)*ripple*scatter*scatter;
    col += vec3f(0.54,0.41,0.29)*smoothstep(8.5,17.3,p.z)*(0.32+0.68*r);
    return mix(col,vec3f(0.48,0.56,0.571)*(0.34+0.66*grain),lace*foam*(0.52+0.48*uniforms.swell));
}
fn beyond(eye: vec3f, ray: vec3f, t: f32) -> vec3f {
    var col: vec3f = sampleSky(ray).rgb;
    // Let the cached surf carry the waterline. Filter ground-plane
    // frequencies by the vertical projection of a pixel on the ocean.
    var dip: f32 = -ray.y;
    if (dip>0.005) {
        var d: f32 = eye.y/dip;
        var xz: vec2f = eye.xz+ray.xz*d;
        var dz: f32 = d/(0.827*dip*min(uniforms.resolution.y,uniforms.resolution.x*1.24));
        var band: f32 = smoothstep(0.005,0.036,dip);
        var wind: vec2f = vec2f(cos(t),sin(t));
        var swellLine: f32 = noise2(xz*vec2f(0.73,1.18)+wind*0.37)-0.5;
        var a: f32 = noise2(xz*vec2f(1.83,7.89)+wind*vec2f(0.39,0.65))-0.5;
        var b: f32 = noise2(xz*vec2f(4.41,17.3)+wind.yx*vec2f(0.65,0.61))-0.5;
        var ripple: f32 = 0.51*swellLine*inverseSqrt(1.0+sq(1.13*dz));
        ripple += 0.79*a*inverseSqrt(1.0+sq(4.89*dz));
        ripple += 0.57*b*inverseSqrt(1.0+sq(9.17*dz));
        var normal: vec3f = normalize(vec3f(0.087*band*ripple,1.0,-0.336*uniforms.swell*ripple));
        var bounce: vec3f = reflect(ray,normal);
        bounce.y = max(0.0,bounce.y);
        bounce = normalize(bounce);
        var sun: f32 = pow(sat(dot(bounce,normalize(vec3f(0.047,0.238,0.971)))),128.0);
        var fresnel: f32 = 0.153+0.64*pow(1.0-sat(-dot(ray,normal)),3.67);
        var body: vec3f = vec3f(0.008,0.113,0.124)*(1.0+0.47*swellLine*band);
        var distant: vec3f = mix(body,sampleSky(bounce).rgb,fresnel);
        distant *= 0.83+0.59*ripple;
        distant += vec3f(1.53,1.11,0.61)*sun*uniforms.sunlight;
        distant += vec3f(0.421,0.336,0.238)*(0.39+0.61*band);
        col = mix(col,distant,band);
    }
    col += vec3f(0.264,0.185,0.108)*exp(-abs(ray.y)*95.0)*uniforms.mist;
    return col;
}

fn fog(eye: vec3f, ray: vec3f, color: vec3f, depth: f32, t: f32) -> vec3f {
    var sun: vec3f = normalize(vec3f(0.11,0.212,0.963));
    var hot: f32 = pow(sat(dot(ray,sun)),21.0);
    var dist: f32 = max(0.0,min(16.3,depth)-2.97);
    var opacity: f32 = 1.0-exp(-dist*(0.009+0.021*uniforms.mist));
    var scatter: vec3f = vec3f(0.17,0.127,0.085)+vec3f(0.66,0.49,0.28)*hot*(0.49+uniforms.sunlight*0.51);
    var beams: f32 = 0.0;
    for (var i: i32 = 0; i<7; i++) {
        var d: f32 = (6.3+1.33*f32(i)-eye.z)/ray.z;
        if (d>=depth) { break; }
        var p: vec3f = eye+ray*d;
        var uv: vec2f = p.xy+(15.6-p.z)*vec2f(-0.072,0.265);
        var offset: f32 = uv.x-1.08+0.68*uv.y;
        var fine: f32 = noise2(vec2f(offset*7.51,uv.y*2.79)+vec2f(0.06*sin(t)));
        var beam: f32 = exp(-sq(2.53*offset))+0.41*exp(-sq(6.9*(offset+0.48)));
        beams += fine*beam*smoothstep(0.0,0.44,depth-d)*smoothstep(0.1,0.92,p.y);
    }
    return mix(color,scatter,opacity)+vec3f(0.36,0.237,0.115)*beams*uniforms.mist*uniforms.sunlight;
}

fn draw(uv: vec2f) -> vec4f {
    var t: f32 = TAU*fract(uniforms.time);
    var eye: vec3f = camera();
    var ray: vec3f = viewRay(uv);
    var waterT: f32 = waterDepth(eye,ray);
    var hit: vec4f = cave(eye,ray,waterT);
    var col: vec3f = vec3f(0.0);
    if (hit.w<waterT) {
        var p: vec3f = eye+ray*hit.w;
        col = basalt(p,hit.xyz,ray,hit.w,t,false);
    } else if (waterT<16.42) {
        col = water(eye+ray*waterT,ray,t);
        if (waterT>12.6) { col = mix(col,beyond(eye,ray,t),smoothstep(12.6,16.42,waterT)); }
    } else {
        col = beyond(eye,ray,t);
    }
    return vec4f(fog(eye,ray,col,hit.w,t),hit.w);
}

@fragment
fn main(@location(0) uv: vec2f) -> @location(0) vec4f {
    return draw(vec2f(uv.x,1.0-uv.y));
}
