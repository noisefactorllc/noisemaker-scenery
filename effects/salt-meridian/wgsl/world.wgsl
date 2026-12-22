// SPDX-FileCopyrightText: 2026 Noise Factor LLC
// SPDX-License-Identifier: MIT

struct Uniforms {
    resolution: vec2f,
    time: f32,
    travel: f32,
    approach: f32,
    altitude: f32,
    fan: f32,
    sunrise: f32,
    luster: f32,
    chop: f32,
    salinity: f32,
    motes: f32,
    focus: f32,
}
@group(0) @binding(0) var<uniform> uniforms: Uniforms;
@group(0) @binding(1) var poseTex: texture_2d<f32>;
@group(0) @binding(2) var boundsTex: texture_2d<f32>;
@group(0) @binding(3) var solarTex: texture_2d<f32>;
@group(0) @binding(4) var binsTex: texture_2d<f32>;
@group(0) @binding(5) var soilTex: texture_2d<f32>;
@group(0) @binding(6) var peakTex: texture_2d<f32>;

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

fn camera() -> vec3f {
    var phase: f32 = 6.28318530718*fract(uniforms.time);
    return vec3f(2.32*(uniforms.travel-0.5)+0.62*sin(phase*2.0),0.54+0.88*uniforms.altitude+0.32*sq(sin(phase)),4.22*(uniforms.approach-0.5));

}

fn viewRay(uv: vec2f) -> vec3f {
    var film: vec2f = (uv-vec2f(0.5))*uniforms.resolution/min(uniforms.resolution.y,uniforms.resolution.x*1.24);
    var phase: f32 = 6.28318530718*fract(uniforms.time);
    film = turn(film,0.036*sin(2.0*phase+0.41));
    var yz: vec2f = turn(vec2f(film.y,0.88),-(0.013+0.062*uniforms.fan));
    var xz: vec2f = turn(vec2f(film.x,yz.y),-(-0.47*(uniforms.travel-0.5)+0.107*sin(phase)));
    return normalize(vec3f(xz.x,yz.x,xz.y));
}

fn sun() -> vec3f { return normalize(vec3f(0.234,0.042+0.137*uniforms.sunrise,1.0)); }

fn reciprocal(d: vec3f) -> vec3f {
    return (2.0*step(vec3f(0.0),d)-vec3f(1.0))/max(abs(d),vec3f(0.000001));
}
fn clipSlabs(o: vec3f, d: vec3f, ext: vec3f, span: vec2f) -> vec2f {
    var inv: vec3f = reciprocal(d);
    var a: vec3f = (-ext-o)*inv;
    var b: vec3f = (ext-o)*inv;
    var enter: vec3f = min(a,b);
    var leave: vec3f = max(a,b);
    return vec2f(max(max(enter.x,enter.y),max(enter.z,span.x)),min(min(leave.x,leave.y),min(leave.z,span.y)));
}

fn cutCrystal(o: vec3f, d: vec3f, ext: vec3f) -> vec2f {
    var span: vec2f = clipSlabs(o,d,ext,vec2f(-4096.0,4096.0));
    if (span.y<=max(span.x,0.0)) { return span; }
    var face: vec3f = vec3f(0.74*o.x+o.z,0.74*o.x-o.z,o.y+o.x*0.64+o.z*0.46);
    var rate: vec3f = vec3f(0.74*d.x+d.z,0.74*d.x-d.z,d.y+d.x*0.64+d.z*0.46);
    var halfSize: vec3f = vec3f(vec2f(0.55*ext.x+0.74*ext.z),ext.y-0.31*ext.x);
    return clipSlabs(face,rate,halfSize,span);
}

fn trace(eye: vec3f, ray: vec3f, row: i32, start: f32, limit: f32, sunCell: vec2i) -> vec3f {
    var best: vec3f = vec3f(limit,-1.0,0.0);
    var dir: vec3f = ray;
    var slope: vec2f = dir.xy/max(vec2f(0.000001),abs(dir.xy)+vec2f(max(dir.z,0.0)));
    var cell: vec2i = clamp(vec2i((slope+vec2f(1.0))*vec2f(48.0,32.0)),vec2i(0),vec2i(95,63));
    if (row == 128) { cell = sunCell; }
    for (var g: i32 = 0; g<4; g++) {
        var bits: vec4f = textureLoad(binsTex,cell+vec2i(96*g,row),0);
        if (dir.z<=0.0 && row<128) { bits = vec4f(16777215.0); }
        if (dot(bits,vec4f(1.0))<0.5) { continue; }
        for (var lane: i32 = 0; lane<4; lane++) {
            var mask: u32 = u32(bits[lane]);
            for (var j: i32 = 0; j<24; j++) {
                if (mask==0u) { break; }
                var first: u32 = mask & (~mask+1u);
                mask = mask & (mask-1u);
                var i: i32 = 96*g+24*lane+i32(bitcast<u32>(f32(first))>>23u)-127;
                var center: vec4f = textureLoad(boundsTex,vec2i(0,i),0);
                var rel: vec3f = eye-center.xyz;
                var box: vec3f = textureLoad(boundsTex,vec2i(1,i),0).xyz;
                var test: vec2f = clipSlabs(rel,ray,box,vec2f(start,best.x));
                if (test.y<=test.x) { continue; }
                var u: vec4f = textureLoad(poseTex,vec2i(1,i),0);
                var v: vec4f = textureLoad(poseTex,vec2i(2,i),0);
                var w: vec4f = textureLoad(poseTex,vec2i(3,i),0);
                var o: vec3f = vec3f(dot(rel,u.xyz),dot(rel,v.xyz),dot(rel,w.xyz));
                var d: vec3f = vec3f(dot(ray,u.xyz),dot(ray,v.xyz),dot(ray,w.xyz));
                var slab: vec2f = cutCrystal(o,d,vec3f(u.w,v.w,w.w));
                if (slab.x>start && slab.x<min(slab.y,best.x)) {
                    best = vec3f(slab.x,f32(i),slab.y-slab.x);
                }
            }
        }
    }
    return best;
}

fn transmission(p: vec3f) -> f32 {
    var xy: vec2f = (p.xy-p.z*sun().xy/sun().z)/0.077+vec2f(255.5,127.5);
    if (min(xy.x,xy.y) < 0.0 || xy.x > 510.99 || xy.y > 254.99) { return 1.0; }
    var base: vec2i = vec2i(floor(xy));
    var f: vec2f = fract(xy);
    var z: vec4f = vec4f(textureLoad(solarTex,base,0).x,textureLoad(solarTex,base+vec2i(1,0),0).x,
                  textureLoad(solarTex,base+vec2i(0,1),0).x,textureLoad(solarTex,base+vec2i(1,1),0).x);
    var amount: vec4f = smoothstep(vec4f(-0.15),vec4f(0.36),vec4f(p.z)-z+vec4f(0.29));
    var light: f32 = mix(mix(amount.x,amount.y,f.x),mix(amount.z,amount.w,f.x),f.y);
    var border: f32 = min(min(xy.x,xy.y),min(511.0-xy.x,255.0-xy.y));
    return mix(1.0,light,smoothstep(0.0,19.0,border));
}

fn lattice(p: vec2f) -> vec2f {
    return p*32.0+vec2f(320.0,128.0);
}
// Skip empty tiles. Within a cell the height along the ray is quadratic
// because the same bilinear floor is used for contact and shading.
fn hill(eye: vec3f, ray: vec3f, limit: f32) -> f32 {
    var origin: vec2f = lattice(eye.xz);
    var velocity: vec2f = ray.xz/0.03125;
    var dir: vec2f = step(vec2f(0.0),velocity);
    var inv: vec2f = (dir*2.0-vec2f(1.0))/max(abs(velocity),vec2f(0.0000001));
    var span: f32 = min(28.0,limit);
    var a: f32 = 0.0;
    if (eye.y>0.509) {
        if (ray.y>=0.0) { return limit; }
        a = (eye.y-0.509)/(-ray.y);
    }
    var checkTo: f32 = 0.0;
    for (var k: i32 = 0; k<256; k++) {
        if (a>=span) { break; }
        var h: f32 = eye.y+ray.y*a;
        if (ray.y>0.0 && h>0.509) { break; }
        var g: vec2f = origin+velocity*(a+0.000015);
        if (min(g.x,g.y)<0.0 || g.x>=639.0 || g.y>=703.0) { break; }
        if (a>=checkTo-0.000001) {
            var tile: vec2f = floor(g*0.125);
            var boundary: vec2f = ((tile+dir)*8.0-origin)*inv;
            checkTo = min(span,min(boundary.x,boundary.y));
            var ceiling: f32 = textureLoad(peakTex,vec2i(tile),0).x;
            if (min(h,eye.y+ray.y*checkTo)>ceiling) {
                a = max(a+0.00001,checkTo);
                continue;
            }
        }
        var cell: vec2f = floor(g);
        var next: vec2f = (cell+dir-origin)*inv;
        var b: f32 = min(span,min(next.x,next.y));
        var i: vec2i = vec2i(cell);
        var h00: f32 = textureLoad(soilTex,i,0).x;
        var h10: f32 = textureLoad(soilTex,i+vec2i(1,0),0).x;
        var h01: f32 = textureLoad(soilTex,i+vec2i(0,1),0).x;
        var h11: f32 = textureLoad(soilTex,i+vec2i(1,1),0).x;
        if (min(h,eye.y+ray.y*b)<=max(max(h00,h10),max(h01,h11))) {
            var uv: vec2f = origin+velocity*a-cell;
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
    return limit;
}
fn crust(p: vec3f, ray: vec3f, depth: f32) -> vec3f {
    var coord: vec2f = lattice(p.xz);
    var i: vec2i = clamp(vec2i(coord),vec2i(0),vec2i(638,702));
    var a: vec4f = textureLoad(soilTex,i,0);
    var b: vec4f = textureLoad(soilTex,i+vec2i(1,0),0);
    var c: vec4f = textureLoad(soilTex,i+vec2i(0,1),0);
    var d: vec4f = textureLoad(soilTex,i+vec2i(1),0);
    var f: vec2f = fract(coord);
    var row: vec4f = mix(mix(a,b,f.x),mix(c,d,f.x),f.y);
    var dh: vec2f = vec2f(mix(b.x-a.x,d.x-c.x,f.y),mix(c.x-a.x,d.x-b.x,f.x));
    var uv: vec2f = p.xz+p.y*vec2f(0.5,0.27);
    var grit: f32 = noise2(uv*97.0);
    var rock: f32 = noise2(uv*43.0);
    var slope: vec2f = -32.0*dh+vec2f(grit-0.5,rock-0.5)*1.24;
    var n: vec3f = normalize(vec3f(slope.x,1.0,slope.y));
    var direct: f32 = transmission(p);
    var inner: f32 = sat(dot(sun(),n)*0.62+0.49);
    var shadow: f32 = textureLoad(soilTex,min(i+vec2i(1,5),vec2i(639,703)),0).x-p.y;
    var sunlit: f32 = inner*(1.0-0.89*smoothstep(0.0,0.092,shadow))*direct;
    var ao: f32 = (0.38+0.62*smoothstep(0.0,0.031,p.y))*(0.38+0.78*row.y);
    var frost: vec3f = mix(vec3f(0.23,0.22,0.39),vec3f(0.49,0.41,0.66),0.76*n.y+0.24*rock);
    frost += vec3f(2.16,1.04,0.53)*sunlit;
    frost += vec3f(3.5,2.6,1.41)*smoothstep(0.86,1.0,grit)*direct*n.y;
    var rim: f32 = sq(1.0-sat(-dot(n,ray)));
    return (frost*(0.76+0.53*grit)+vec3f(0.68,0.44,0.33)*rim)*ao;
}

fn haze(ray: vec3f) -> vec3f {
    var r: f32 = length(ray-sun());
    return vec3f(0.94,0.571,0.64)+vec3f(2.6,0.91,0.29)*exp(-6.8*r);
}
fn horizon(eye: vec3f, ray: vec3f, t: f32) -> vec3f {
    var h: f32 = max(0.0, ray.y);
    var r: f32 = length(ray - sun());
    var loc: vec2f = (ray.xy + vec2f(0.0, 0.030)) / max(0.14, ray.z);

    // Soft glowing apricot-peach horizon blending up into rosy coral and airy pale powder-blue zenith
    var horizonPeach: vec3f = vec3f(1.36, 0.71, 0.43);
    var midRose: vec3f = vec3f(1.03, 0.521, 0.59);
    var upperSky: vec3f = vec3f(0.25, 0.37, 0.77);
    var col: vec3f = mix(horizonPeach, midRose, smoothstep(0.02, 0.22, h));
    col = mix(col, upperSky, smoothstep(0.11, 0.57, h));

    // Feathery sunlit salmon-pink & warm gold morning cirrus clouds
    var q: vec2f = vec2f(loc.x, loc.y * 3.8 - loc.x * 0.63) + vec2f(0.035 * sin(t), 0.024 * cos(t));
    var mist: f32 = fbm(q * 3.2 + vec2f(noise2(q * 4.8)) * 0.35);
    var wisps: f32 = fbm(q * vec2f(7.6, 13.5) + vec2f(mist * 2.8));
    var cloudMask: f32 = smoothstep(0.44, 0.76, mist * 0.62 + wisps * 0.48) * smoothstep(0.02, 0.20, h);
    var cloudLit: vec3f = mix(vec3f(1.78, 0.58, 0.37), vec3f(1.48, 1.08, 0.78), exp(-r * 2.6));
    col = mix(col, cloudLit, cloudMask * 0.79);

    // Radiant low golden sun disk + broad warm golden-apricot atmospheric scatter
    col += vec3f(1.55, 0.71, 0.17) * (exp(-r * 8.7) * 0.73 + exp(-r * 28.0) * 2.6);
    col += vec3f(5.8, 4.4, 2.4) * (1.0 - smoothstep(0.013, 0.016, r));

    var spoke: vec2f = ray.xy-sun().xy;
    var angle: f32 = atan2(spoke.y,max(abs(spoke.x),0.000001));
    col += vec3f(2.8,1.61,0.51)*exp(-r*19.0)*pow(abs(cos(angle*7.0)),23.0);
    if (h<0.298) {
        for (var k: i32 = 0; k<4; k++) {
            var j: f32 = f32(k);
            var depth: f32 = 346.0-58.0*j;
            var x: f32 = eye.x+ray.x*(depth-eye.z)/max(ray.z,0.1);
            var terrain: f32 = fbm(vec2f(x*0.028,17.4*j+0.5));
            var level: f32 = (0.049+0.186*terrain-0.029*j)*(0.51+0.56*smoothstep(0.04,0.75,abs(loc.x-0.233)));
            var valley: f32 = level-h;
            if (valley< -0.002) { continue; }
            var channels: f32 = fbm(vec2f(0.141*x+h*6.0+fbm(vec2f(0.361*x,h*21.1)),131.0*h+0.75*j));
            var mountain: vec3f = mix(vec3f(0.067,0.061,0.19),vec3f(0.66,0.36,0.43),0.77-0.221*j);
            mountain *= 0.47+0.87*channels;
            var fog: f32 = exp(-h*(17.0+13.0*j))*(0.267+0.94*channels);
            mountain = mix(mountain,vec3f(1.01,0.81,0.91),sat(fog));
            mountain += vec3f(3.19,1.18,0.39)*exp(-r*10.7)*(0.3+0.7*exp(-max(0.0,valley)*59.0));
            col = mix(col,mountain,smoothstep(-0.0014,0.0014,valley));
        }
    }
    return col;
}

fn facet(q: vec3f, size: vec3f) -> vec3f {
    var edge: vec3f = size-abs(q);
    var side: vec3f = 2.0*step(vec3f(0.0),q)-vec3f(1.0);
    var n: vec3f = vec3f(side.x,0.0,0.0);
    if (edge.y<edge.x) { n = vec3f(0.0,side.y,0.0); }
    if (edge.z<min(edge.x,edge.y)) { n = vec3f(0.0,0.0,side.z); }
    var cut: f32 = 0.55*size.x+0.74*size.z-abs(q.x)*0.74-abs(q.z);
    if (cut<min(edge.x,min(edge.y,edge.z))) { n = normalize(vec3f(0.74*side.x,0.0,side.z)); }
    var tip: f32 = q.y+q.x*0.64+q.z*0.46;
    if (size.y-0.31*size.x-abs(tip)<min(cut,min(edge.x,min(edge.y,edge.z)))) {
        n = (2.0*step(0.0,tip)-1.0)*normalize(vec3f(0.64,1.0,0.46));
    }
    return n;
}
fn incidentSky(dir: vec3f) -> vec3f {
    var r: f32 = length(dir-sun());
    var color: vec3f = mix(vec3f(0.061,0.151,0.31),vec3f(0.61,0.72,1.16),smoothstep(0.036,0.41,dir.y));
    color += vec3f(1.38,0.61,0.26)*exp(-9.37*abs(dir.y-0.14));
    color += vec3f(3.19,1.64,0.53)*exp(-9.0*r);
    color += vec3f(12.0,9.0,4.61)*exp(-43.0*r);
    return color;
}
fn crystal(p: vec3f, ray: vec3f, hit: vec3f, t: f32) -> vec3f {

    var i: i32 = i32(hit.y);
    var origin: vec4f = textureLoad(poseTex,vec2i(0,i),0);
    var u: vec4f = textureLoad(poseTex,vec2i(1,i),0);
    var v: vec4f = textureLoad(poseTex,vec2i(2,i),0);
    var w: vec4f = textureLoad(poseTex,vec2i(3,i),0);
    var rel: vec3f = p-origin.xyz;
    var q: vec3f = vec3f(dot(u.xyz,rel),dot(v.xyz,rel),dot(w.xyz,rel));
    var size: vec3f = vec3f(u.w,v.w,w.w);
    var localFace: vec3f = facet(q,size);
    var normal: vec3f = localFace.x*u.xyz+localFace.y*v.xyz+localFace.z*w.xyz;
    var inside: vec3f = refract(ray,normal,0.651);
    var dir: vec3f = vec3f(dot(inside,u.xyz),dot(inside,v.xyz),dot(inside,w.xyz));
    var span: vec2f = cutCrystal(q,dir,size);
    var depth: f32 = clamp(span.y,0.0,6.0);
    var exitPoint: vec3f = q+depth*dir;
    var other: vec3f = facet(exitPoint,size);
    var rear: vec3f = other.x*u.xyz+other.y*v.xyz+other.z*w.xyz;
    var incidence: f32 = abs(dot(rear,inside));
    var critical: f32 = 1.0-2.36*(1.0-sq(incidence));
    var outgoing: vec3f = reflect(inside,rear);
    if (critical>0.0) { outgoing = 1.536*(inside-incidence*rear)+sqrt(critical)*rear; }
    var facing: f32 = sat(-dot(ray,normal));
    var fresnel: f32 = 0.054+0.88*pow(1.0-facing,4.1);
    var key: f32 = origin.w;
    var line: f32 = q.x+q.z*0.63+key*41.0;
    var stria: f32 = fbm(vec2f(line*57.0,q.y*1.24));
    var scratch: f32 = noise2(vec2f(line*291.0,q.y*1.3));
    var faceY: f32 = exitPoint.y+0.437*exitPoint.x+0.83*exitPoint.z+key*16.0;
    var veil: f32 = fbm(vec2f(faceY*3.2,exitPoint.x*3.1));
    var band: f32 = faceY+0.085*veil+0.012*stria;
    var facetY: f32 = floor(band*1.83);
    var fault: f32 = abs(fract(band*1.83)-0.21-0.57*hashCell(vec2f(facetY,floor(key*341.0))));
    var cleave: f32 = (0.016+1.15*sq(veil)*stria)*exp(-62.0*fault);
    var rainbow: vec3f = exp(-34.0*abs(vec3f(fault)-vec3f(0.103,0.171,0.231)));
    var blaze: f32 = smoothstep(0.59,0.87,veil+0.087*stria);
    var edge: vec3f = size-abs(q);
    var bevel: f32 = 0.55*size.x+0.74*size.z-abs(q.x)*0.74-abs(q.z);
    var tip: f32 = size.y-0.31*size.x-abs(q.y+0.64*q.x+0.46*q.z);
    var side: f32 = min(edge.x,edge.z);
    var rim: f32 = exp(-max(0.0,min(side+bevel,min(side,bevel)+min(edge.y,tip)))*188.0/max(0.16,size.x))*smoothstep(0.04,0.51,size.x);
    var tint: vec3f = exp(-vec3f(1.17,0.57,0.25)*depth*(0.31+0.91*stria));
    var sky: vec3f = incidentSky(outgoing);
    if (critical<=0.0) { sky *= vec3f(0.37,0.78,1.19); }
    var body: vec3f = sky*tint*(0.031+1.12*stria+0.43*scratch);
    var refracted: vec3f = incidentSky(normalize(mix(ray,inside,0.37)));
    body += refracted*vec3f(0.49,0.29,0.19)*(0.09+0.81*sq(veil));
    var light: vec3f = mix(body,incidentSky(reflect(ray,normal)),fresnel);
    var pulse: f32 = 0.52+0.48*cos(2.0*t-2.0*p.y+key*9.0);
    light += (vec3f(2.39,1.51,0.85)*(cleave+rim)+rainbow*blaze*(0.44+2.14*sq(pulse)))*(0.23+1.04*uniforms.luster);
    var lit: f32 = transmission(p);
    var reach: f32 = smoothstep(0.19,0.61,noise2(vec2f(line*3.41,q.y*0.59)));
    var windowLight: vec3f = haze(ray)*vec3f(1.18,0.73,0.58);
    windowLight += vec3f(4.79,1.49,0.29)*pow(facing,4.0)*sq(veil);
    var warmthMix: f32 = 0.051+0.37*sq(reach);
    light = mix(light,windowLight*(0.37+0.81*stria),warmthMix);
    var glint: f32 = noise2(vec2f(8.71*line,1.33*q.y+19.0*key));
    var plate: vec2f = vec2f(3.1*line+q.y*0.59,3.6*faceY+1.9*exitPoint.x);
    var flaw: f32 = fbm(plate+vec2f(7.93*key));
    var facets: f32 = fbm(vec2f(3.71*line,0.87*exitPoint.y+0.57*q.z));
    var layers: f32 = smoothstep(0.54,0.94,flaw+0.043*scratch)*sq(glint)*(0.22+1.59*facets);
    var depthHue: f32 = smoothstep(0.31,0.83,glint);
    var warmth: vec3f = mix(vec3f(0.011,0.54,1.46),vec3f(3.71,1.41,0.371),depthHue);
    light = mix(light,vec3f(0.018,0.121,0.36)*tint,0.62*sq(1.0-flaw));
    light += warmth*layers*(1.91+2.23*stria);
    light += vec3f(3.41,1.761,0.614)*pow(stria,5.0)*(0.19+0.63*lit+3.8*layers);
    var chips: f32 = noise2(vec2f(111.0*(q.x-q.z*0.771)+0.79*stria,q.y*16.3+2.71*glint));
    light += vec3f(2.17,1.39,0.91)*smoothstep(0.89,0.998,chips)*sq(flaw);
    var thread: f32 = abs(plate.y*0.034+exitPoint.x*1.68+0.061*flaw);
    light += vec3f(2.31,1.61,0.87)*exp(-82.0*abs(fract(thread*0.81)-0.5))*(0.011+0.41*sq(glint));
    light *= vec3f(0.63,0.69,0.83)+lit*vec3f(0.62,0.53,0.42);
    light += vec3f(0.43,0.19,0.086)*exp(-max(0.0,p.y)*1.72);
    return light;
}
fn distant(eye: vec3f, ray: vec3f, hit: vec3f, t: f32) -> vec3f {
    if (hit.y < 0.0) { return horizon(eye,ray,t); }
    var p: vec3f = eye+ray*hit.x;
    var fog: f32 = exp(-hit.x*(0.008+0.026*exp(-0.72*max(0.0,p.y))));
    return mix(haze(ray),crystal(p,ray,hit,t),fog);
}

fn brine(q: vec2f) -> f32 {
    var id: vec2f = floor(q);
    var f: vec2f = fract(q);
    var nearD: f32 = 8.0;
    var nextD: f32 = 8.0;
    for (var i: i32 = -1; i <= 1; i++) {
        for (var j: i32 = -1; j <= 1; j++) {
            var v: vec2f = vec2f(f32(i),f32(j));
            var d: vec2f = v+vec2f(0.2)+0.6*vec2f(hashCell(v+id),hashCell(v+id+vec2f(7.0,51.0)))-f;
            var r: f32 = dot(d,d);
            nextD = min(nextD,max(r,nearD));
            nearD = min(r,nearD);
        }
    }
    return sqrt(nextD)-sqrt(nearD);
}

fn poolRay(p: vec3f, ray: vec3f, t: f32, dist: f32) -> vec3f {
    var q: vec2f = p.xz*vec2f(1.73,8.47);
    var off: vec2f = vec2f(sin(t),cos(t));
    var swell: f32 = noise2(q*0.63+off);
    var ripple: f32 = noise2(q*3.1+off*2.0+vec2f(swell));
    var wind: f32 = uniforms.chop*(0.23+0.74*exp(-dist*0.086));
    var normal: vec3f = normalize(vec3f((swell-0.5)*0.057*wind,1.0,(ripple+swell-1.0)*0.086*wind));
    var reflected: vec3f = reflect(ray,normal);
    reflected.y = max(0.001,reflected.y);
    var ideal: vec3f = vec3f(ray.x,-ray.y,ray.z);
    var delta: vec3f = reflected-ideal;
    return normalize(ideal+delta*min(1.0,0.174/max(0.00001,dist*length(delta))));
}

fn draw(uv: vec2f) -> vec4f {
    var t: f32 = 6.28318530718*fract(uniforms.time);
    var eye: vec3f = camera();
    var ray: vec3f = viewRay(uv);
    var floorT: f32 = min(210.0,eye.y/max(0.00001,-ray.y));
    var hit: vec3f = trace(eye,ray,0,0.0,floorT,vec2i(0));
    var beach: f32 = hill(eye,ray,hit.x);
    if (beach<hit.x) { return vec4f(crust(eye+ray*beach,ray,beach),beach); }
    if (hit.y>=0.0 || floorT>=210.0) {
        return vec4f(distant(eye,ray,hit,t),hit.x);
    }
    var p: vec3f = eye+ray*floorT;
    var reflected: vec3f = poolRay(p,ray,t,floorT);
    var farHit: vec3f = trace(p,reflected,64,0.0,210.0,vec2i(0));
    var shelf: f32 = hill(p,reflected,farHit.x);
    var mirror: vec3f = vec3f(0.0);
    if (shelf<farHit.x) {
        mirror = crust(p+reflected*shelf,reflected,shelf);
    } else {
        mirror = distant(p,reflected,farHit,t);
    }
    var spec: f32 = exp(-length(reflected-sun())*71.0);
    var mineral: f32 = fbm(p.xz*2.74);
    var direct: f32 = transmission(p);
    var ground: vec3f = mix(vec3f(0.031,0.063,0.17),vec3f(0.37,0.171,0.19),mineral);
    var color: vec3f = mix(ground,mirror,0.302+0.58*sq(1.0+ray.y));
    var q: vec2f = p.xz*1.15+vec2f(0.06*sin(t),0.06*cos(t));
    var tide: f32 = noise2(q*3.19+vec2f(sin(t),cos(t)));
    q += vec2f(0.083*tide+0.27*mineral);
    var lines: vec3f = vec3f(brine(q+vec2f(0.016,0.0)),brine(q),brine(q-vec2f(0.016,0.01)));
    var prism: vec3f = exp(-43.0*lines);
    var scatter: f32 = exp(-0.174*floorT)*uniforms.luster*(0.13+2.41*sq(tide));
    color += prism*vec3f(1.21,0.93,1.62)*scatter;
    color *= vec3f(0.68,0.79,0.91)+direct*vec3f(0.43,0.24,0.12);
    color += vec3f(3.71,1.41,0.33)*spec*direct;
    return vec4f(color,floorT);
}

@fragment
fn main(@location(0) uv: vec2f) -> @location(0) vec4f {
    return draw(vec2f(uv.x,1.0-uv.y));
}
