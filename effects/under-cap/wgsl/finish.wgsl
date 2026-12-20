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
@group(0) @binding(1) var worldTex: texture_2d<f32>;
@group(0) @binding(2) var beadsTex: texture_2d<f32>;
@group(0) @binding(3) var binsTex: texture_2d<f32>;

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

fn expose(c: vec3f) -> vec3f {
    var light: vec3f = max(c,vec3f(0.0));
    var peak: f32 = max(light.r,max(light.g,light.b));
    var y: f32 = dot(light,vec3f(0.24,0.68,0.08));
    var hot: f32 = smoothstep(1.2,6.0,y);
    var x: vec3f = mix(light,vec3f(y),0.26*hot);
    var film: vec3f = x*(x+vec3f(0.046))/(x*(x+vec3f(0.25))+vec3f(0.32));
    var colorGain: vec3f = light*((peak+0.065)/(peak*(peak+0.29)+0.28));
    return sqrt(mix(film,colorGain,0.22-0.17*hot));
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

fn kernel(f: f32) -> vec4f {
    var g: f32 = 1.0-f;
    return vec4f(-0.5*f*g*g, g*(1.0+f*(1.0-1.5*f)), f*(1.0+g*(1.0-1.5*g)), -0.5*g*f*f);
}
fn reconstruct(uv: vec2f) -> vec4f {
    var size: vec2i = vec2i(textureDimensions(worldTex,0));
    var p: vec2f = uv*vec2f(size)-vec2f(0.5);
    var base: vec2i = vec2i(floor(p));
    var wx: vec4f = kernel(fract(p.x));
    var wy: vec4f = kernel(fract(p.y));
    var v: vec3f = vec3f(0.0);
    var hi: vec3f = vec3f(0.0);
    var lo: vec3f = vec3f(100.0);
    for (var j: i32 = 0; j < 4; j++) {
        for (var i: i32 = 0; i < 4; i++) {
            var pos: vec2i = clamp(base+vec2i(i-1,j-1),vec2i(0),size-vec2i(1));
            var c: vec3f = textureLoad(worldTex,pos,0).rgb;
            if (i > 0 && i < 3 && j > 0 && j < 3) {
                lo = min(lo,c);
                hi = max(hi,c);
            }
            v += c*wx[i]*wy[j];
        }
    }
    var z: f32 = textureLoad(worldTex,clamp(vec2i(p+vec2f(0.5)),vec2i(0),size-vec2i(1)),0).a;
    return vec4f(clamp(v,lo,hi),z);
}

// Young bracken within the near focal plane. Bend the rachis before
// measuring the individual pinnae and integrate their edges over the pupil.
fn frond(light: vec3f, pos: vec2f, t: f32, layer: f32) -> vec3f {
    var p: vec2f = pos;
    var reach: f32 = 0.821+0.09*sin(t+layer);
    p.y -= 0.114*sin(p.x*3.371+layer*0.43)+0.045*sin(t*2.0+p.x*1.871);
    var x: f32 = p.x-0.62*abs(p.y)-0.31*p.y*p.y;
    if (x < -0.51 || x > reach+0.09 || abs(p.y)>0.371) { return light; }
    var k: f32 = x*11.71+0.31*sign(p.y);
    var row: f32 = floor(k);
    var rand: f32 = hashCell(vec2f(row+11.0,23.0+2.0*layer+sign(p.y)));
    var width: f32 = 1.0-smoothstep(0.19,reach,x);
    var span: f32 = (0.211+0.131*rand)*width+0.006;
    var u: f32 = abs(p.y)/span;
    var offset: f32 = fract(k)-0.5+0.077*sin(11.71*u+row);
    var blade: f32 = 0.379*(1.0-u*u)*(0.83+0.17*rand);
    var coc: f32 = 0.004+0.027*uniforms.aperture;
    var d: f32 = max((abs(offset)-blade)*0.081,abs(p.y)-span);
    var spine: f32 = abs(p.y)-0.011*width;
    var mask: f32 = 1.0-smoothstep(-coc,coc,min(d,spine));
    mask *= (1.0-smoothstep(0.31,0.371,abs(p.y)))*(1.0-smoothstep(reach-0.041,reach,x))*smoothstep(-0.51,-0.25,x);
    var speck: f32 = bell(6.0*offset)*bell((u-0.53)*9.0)*uniforms.dew;
    var gold: f32 = (0.23+0.77*rand)*sat(u)*sat(0.53+offset);
    var col: vec3f = mix(vec3f(0.007,0.011,0.001),vec3f(0.391,0.331,0.041),gold);
    col += vec3f(0.61,0.479,0.133)*speck;
    return mix(light,col,0.977*mask);
}

// Trace both refractions through the bead. The ray leaving the rear
// interface samples the deflected backdrop, retaining off-axis highlights.
fn pearl(eye: vec3f, ray: vec3f, field: vec4f, uv: vec2f) -> vec4f {
    var best: f32 = field.a;
    var n: vec3f = vec3f(0.0);
    var size: f32 = 0.0;
    var tile: vec2i = vec2i(floor(24.0*ray.xy/max(ray.z,0.01)+vec2f(48.0,16.0)));
    if (tile.x < 0 || tile.x >= 96 || tile.y < 0 || tile.y >= 88) { return field; }
    for (var k: i32 = 0; k < 2; k++) {
        var words: vec4f = textureLoad(binsTex,tile+vec2i(96*k,0),0);
        if (dot(words,vec4f(1.0)) < 0.5) { continue; }
        for (var c: i32 = 0; c < 4; c++) {
            var bits: u32 = u32(words[c]);
            for (var j: i32 = 0; j < 14; j++) {
                if (bits == 0u) { break; }
                var i: i32 = k*56+c*14+i32(log2(f32(bits & (0u-bits)))+0.1);
                bits = bits & (bits-1u);
                var bead: vec4f = textureLoad(beadsTex,vec2i(i,0),0);
                var q: vec3f = bead.xyz-eye;
                var d: f32 = dot(q,ray);
                if (d-bead.w >= best) { continue; }
                var sep: vec3f = q-d*ray;
                var disc: f32 = bead.w*bead.w-dot(sep,sep);
                if (disc < 0.0) { continue; }
                var root: f32 = sqrt(disc);
                if (d-root > 0.041 && d-root < best) {
                    best = d-root;
                    n = (-sep-ray*root)/bead.w;
                    size = bead.w;
                }
            }
        }
    }
    if (size <= 0.0 || uniforms.dew <= 0.001) { return field; }
    var sun: vec3f = normalize(vec3f(-0.571,0.589,0.997));
    var inside: vec3f = refract(ray,n,0.751);
    var back: vec3f = n-2.0*dot(n,inside)*inside;
    var outRay: vec3f = refract(inside,-back,1.33156);
    var reflected: vec3f = reflect(ray,n);
    var off: vec2f = (outRay.xy-ray.xy)*min(uniforms.resolution.y,uniforms.resolution.x*1.271)/uniforms.resolution;
    var edge: vec2i = vec2i(textureDimensions(worldTex,0))-vec2i(1);
    var coord: vec2f = clamp(uv+off*0.143,vec2f(0.0),vec2f(1.0));
    var through: vec3f = textureLoad(worldTex,vec2i(coord*vec2f(edge)),0).rgb;
    var f: f32 = 0.071+0.781*pow(1.0-sat(dot(n,-ray)),3.91);
    var light: vec3f = mix(0.871*through+vec3f(0.091,0.063,0.071),vec3f(0.911,0.731,1.311),f);
    light += vec3f(8.111,4.31,1.37)*pow(sat(dot(sun,outRay)),19.0);
    light += vec3f(11.71,8.31,5.71)*pow(sat(dot(sun,reflected)),23.71);
    light += vec3f(1.77,1.141,0.641)*smoothstep(0.91,0.99,reflected.y);
    return vec4f(mix(field.rgb,light,smoothstep(0.01,0.471,uniforms.dew)),best);
}

fn spores(eye: vec3f, ray: vec3f, depth: f32, t: f32) -> vec3f {
    var light: vec3f = vec3f(0.0);
    for (var i: i32 = 0; i < 13; i++) {
        var id: f32 = f32(i);
        var z: f32 = 0.671+0.631*id;
        var d: f32 = (z-eye.z)/max(ray.z,0.07);
        if (d < 0.17 || d > depth) { continue; }
        var q: vec2f = eye.xy+d*ray.xy;
        var bank: f32 = q.y+q.x*0.53+0.147*sin(1.97*q.x+z+t);
        var stream: f32 = bell(2.19*(bank-1.591-0.33*sin(t+z)));
        var size: f32 = 0.083+0.117*hashCell(vec2f(id,7.0));
        var p: vec2f = (q+vec2f(0.671*cos(t+id),0.29*sin(t+id)+0.071*cos(t+q.x)))/size;
        var cell: vec2f = floor(p);
        var a: f32 = hashCell(cell);
        var b: f32 = hashCell(cell+vec2f(7.0,31.0));
        var delta: vec2f = fract(p)-vec2f(0.131)-vec2f(a,b)*0.741;
        var blur: f32 = min(0.061,0.0047*abs(d-2.1-4.71*uniforms.focus));
        var radius: f32 = 0.0017+0.0017*a+blur*0.53;
        var r: f32 = length(delta)*size/radius;
        var fade: f32 = smoothstep(0.17,0.691,d)*smoothstep(0.0,0.127,depth-d);
        var flicker: f32 = 0.461+0.53*sin(4.0*t+71.0*b);
        var weight: f32 = (0.047+stream*1.37)*fade*sq(flicker)/(1.0+blur*91.71);
        light += mix(vec3f(0.761,0.671,1.73),vec3f(2.711,1.169,0.31),a)*weight*bell(r);
    }
    return light*uniforms.drift;
}
fn draw(uv: vec2f) -> vec4f {
    var pixel: vec2i = vec2i(uv*vec2f(textureDimensions(worldTex,0)));
    var src: vec4f = reconstruct(uv);
    var drop: vec4f = pearl(camera(),viewRay(uv),src,uv);
    var light: vec3f = drop.rgb;
    var plane: f32 = 2.1+4.71*uniforms.focus;
    var coc: f32 = min(9.0,abs(1.0/max(0.171,src.a)-1.0/plane)*23.71)*uniforms.aperture;
    var w: f32 = 1.0;
    var edge: vec2i = vec2i(textureDimensions(worldTex,0))-vec2i(1);
    if (coc > 0.59 && drop.a >= src.a) {
        for (var i: i32 = 1; i < 18; i++) {
            var k: f32 = f32(i);
            var uv2: vec2f = vec2f(cos(k*2.399963),sin(k*2.399963))*coc*sqrt(k/17.0);
            var nearC: vec4f = textureLoad(worldTex,clamp(pixel+vec2i(round(uv2)),vec2i(0),edge),0);
            var trust: f32 = smoothstep(-0.147,0.0,(nearC.a-src.a)/max(src.a,0.13));
            light += trust*nearC.rgb;
            w += trust;
        }
    }
    var col: vec3f = light/w+spores(camera(),viewRay(uv),drop.a,phase());
    var ray: vec3f = viewRay(uv);
    var q: vec2f = ray.xy/max(0.07,ray.z)+0.197*(camera().xy-vec2f(-0.13,0.81));
    q *= 1.0-0.09*camera().z;
    if (q.x < 0.13 && q.y > 0.109) { col = frond(col,turn(q-vec2f(-1.13,0.861),0.171),phase(),0.0); }
    if (q.x > -0.13 && q.y < 0.53) { col = frond(col,turn(vec2f(1.127,-0.071)-q,-0.27),phase(),1.0); }
    return vec4f(expose(col),1.0);
}

@fragment
fn main(@location(0) uv: vec2f) -> @location(0) vec4f {
    return draw(vec2f(uv.x,1.0-uv.y));
}
