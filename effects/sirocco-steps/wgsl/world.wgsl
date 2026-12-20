// SPDX-FileCopyrightText: 2026 Noise Factor LLC
// SPDX-License-Identifier: MIT

struct Uniforms {
    resolution: vec2f,
    time: f32,
    travel: f32,
    approach: f32,
    altitude: f32,
    veil: f32,
    sunlight: f32,
    ripples: f32,
    wind: f32,
    motes: f32,
    focus: f32,
}
@group(0) @binding(0) var<uniform> uniforms: Uniforms;
@group(0) @binding(1) var stoneTex: texture_2d<f32>;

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
    var t: f32 = fract(uniforms.time)*6.28318531;
    return vec3f(4.74+0.69*(uniforms.travel-0.5)+0.081*cos(t*2.0),0.83+0.77*uniforms.altitude+0.055*cos(t*3.0),0.32+10.3*uniforms.approach+0.39*sin(t));
}

fn viewRay(uv: vec2f) -> vec3f {
    var t: f32 = fract(uniforms.time)*6.28318531;
    var film: vec2f = (uv-vec2f(0.5))*uniforms.resolution/min(uniforms.resolution.y,uniforms.resolution.x*1.33);
    film = turn(film,0.013*sin(t+1.1));
    var yz: vec2f = turn(vec2f(film.y,1.013),-0.064-0.049*(uniforms.altitude-0.5));
    var xz: vec2f = turn(vec2f(film.x,yz.y),0.197-0.084*(uniforms.travel-0.5));
    return normalize(vec3f(xz.x,yz.x,xz.y));
}

fn arch(p: vec2f, r: f32) -> f32 {
    var v: vec2f = vec2f(abs(p.x)+0.51*r,max(0.0,p.y));
    return length(v)-1.51*r;
}

fn stoneAt(uv: vec2f) -> vec4f {
    // Interpolate the periodic stone field explicitly for both texture backends.
    var texel: vec2f = fract(uv)*512.0-vec2f(0.5);
    var c: vec2i = vec2i(floor(texel));
    var f: vec2f = fract(texel);
    var p: vec2i = vec2i(fract((vec2f(c)+vec2f(0.5))/512.0)*512.0);
    var h: vec2i = vec2i(fract((vec2f(c)+vec2f(1.5))/512.0)*512.0);
    var a: vec4f = mix(textureLoad(stoneTex,p,0),textureLoad(stoneTex,vec2i(h.x,p.y),0),f.x);
    var b: vec4f = mix(textureLoad(stoneTex,vec2i(p.x,h.y),0),textureLoad(stoneTex,h,0),f.x);
    return mix(a,b,f.y);
}

fn triangle(a: f32) -> f32 { return abs(fract(a)-0.5); }
fn stepHeight(z: f32, bank: f32) -> f32 {
    return 0.189+3.84*bank+0.32*floor(24.0*triangle((z+4.4*bank)/8.8)+0.5);
}

// Ray distance, face, rounded edge, local cavity light.
// Walk the treads inside the short interval bounded by each gallery wall.
fn masonry(ro: vec3f, rd: vec3f, farT: f32) -> vec4f {
    var capT: f32 = min(farT,(48.0-ro.z)/rd.z);
    var side: f32 = sign(rd.x);
    var dx: f32 = max(0.0001,abs(rd.x));
    var inv: vec3f = vec3f(1.0)/max(abs(rd),vec3f(0.0001));
    for (var k: i32 = 0; k < 3; k++) {
        var bank: f32 = f32(k);
        var lo: f32 = (5.91+1.27*bank-side*ro.x)/dx;
        var hi: f32 = min(capT,lo+1.27/dx);
        if (lo >= capT) { break; }
        var q: vec3f = ro+rd*lo;
        var base: f32 = 0.189+3.84*bank;
        if (q.y > base+3.86 && rd.y >= 0.0) { continue; }
        var start: f32 = lo;
        var stride: f32 = 8.8/24.0;
        var index: f32 = floor((q.z+4.4*bank)/stride+0.5);

        if (q.y < base+0.05 && k > 0) {
            // Alcoves belonging to the tier just below this gallery.
            var center: f32 = (fract((q.z+4.4*bank)/8.8+0.5)-0.5)*8.8;
            var recess: f32 = arch(vec2f(center,q.y-base+1.44),0.74);
            if (recess < 0.0) {
                var inside: f32 = min(0.71,-recess/max(0.11,rd.z))*min(inv.x,1.9);
                if (lo+inside < capT) { return vec4f(lo+inside,4.0,-recess,0.071+0.19*exp(7.0*recess)); }
            }
            return vec4f(lo,1.0,min(abs(recess),abs(q.y-base)),0.71);
        }
        for (var i: i32 = 0; i < 25; i++) {
            if (start >= hi) { break; }
            var height: f32 = stepHeight(index*stride-4.4*bank,bank);
            var nextZ: f32 = (index+0.5)*stride-4.4*bank;
            var nextT: f32 = min(hi,(nextZ-ro.z)*inv.z);
            var y: f32 = ro.y+rd.y*start;
            if (y <= height) {
                var pos: vec3f = ro+rd*start;
                var edge: f32 = min(height-y,abs(pos.z-nextZ));
                var depth: f32 = abs(pos.x)-5.91-1.27*bank;
                var occlusion: f32 = 0.58+0.42*smoothstep(0.0,0.62,1.27-depth);
                if (i > 0) {
                    return vec4f(start,3.0,min(height-y,depth),occlusion);
                }
                var opening: f32 = 8.8*(fract((pos.z+4.4*bank)/8.8)-0.5);
                var arcade: f32 = arch(vec2f(opening,pos.y-base-1.41),0.96);
                if (arcade < 0.0 && pos.y < height-0.21) {
                    var recess: f32 = min(1.08,-arcade*1.51);
                    return vec4f(min(start+recess,capT),4.0,abs(arcade),0.09+0.31*exp(7.0*arcade));
                }
                return vec4f(start,1.0,min(height-y,abs(arcade)),occlusion);
            }
            if (rd.y < -0.0001) {
                var topT: f32 = (ro.y-height)*inv.y;
                if (topT >= start && topT < nextT) {
                    var pos: vec3f = ro+rd*topT;
                    var zEdge: f32 = stride*0.5-abs(pos.z+4.4*bank-index*stride);
                    var depth: f32 = abs(pos.x)-5.91-1.27*bank;
                    var ao: f32 = smoothstep(0.0,0.32,1.27-depth);
                    return vec4f(topT,2.0,min(zEdge,depth),0.44+0.56*ao);
                }
            }
            index += 1.0;
            start = nextT;
        }
    }
    for (var j: i32 = 0; j < 3; j++) {
        var layer: f32 = f32(j);
        var dist: f32 = (9.72+layer*0.51-side*ro.x)/dx;
        if (dist >= capT) { break; }
        var p: vec3f = ro+rd*dist;
        var z: f32 = p.z/5.13+0.5;
        var x: f32 = (fract(z)-0.5)*5.13;
        var top: f32 = 17.61+0.61*step(0.71,fract(z*5.0))+1.17*hashCell(vec2f(floor(z),side));
        var arc: f32 = arch(vec2f(x,p.y-14.03),1.66-0.14*layer);
        if (p.y < top && (p.y < 11.63 || arc > 0.0)) {
            return vec4f(dist,5.0,min(abs(arc),top-p.y),1.0-0.17*layer);
        }
    }
    // A stepped reveal, a deep vaulted throat, and an opening to the dunes.
    for (var i: i32 = 0; i < 6; i++) {
        var j: f32 = f32(i);
        var z: f32 = 48.0+0.38*j+0.14*j*j;
        var d: f32 = (z-ro.z)*inv.z;
        if (d <= 0.0) { continue; }
        if (d >= farT) { break; }
        var p: vec3f = ro+rd*d;
        var outer: f32 = abs(p.x);
        var cap: f32 = 20.81+0.71*step(0.51,fract(p.x*0.61))+0.26*noise2(p.xz);
        if (outer > 7.29) { cap -= 2.38; }
        if (outer > 10.51) { cap += 3.51; }
        var w: f32 = 4.64-0.26*min(3.0,j);
        var opening: f32 = arch(vec2f(p.x,p.y-9.36+0.38*min(j,3.0)),w);
        if (p.y < cap && opening > 0.0) { return vec4f(d,6.0,min(opening,cap-p.y),0.17+0.83*exp(-0.71*j)); }
    }
    return vec4f(farT,0.0,0.0,1.0);
}

fn quay(ro: vec3f, rd: vec3f, farT: f32) -> vec4f {
    var closest: vec4f = vec4f(farT,0.0,0.0,1.0);
    if (rd.y > 0.081 && ro.y > 1.26) { return closest; }
    var side: f32 = sign(rd.x);
    var distanceX: f32 = max(0.0001,abs(rd.x));
    var lateral: vec3f = vec3f(side*ro.x,ro.y,ro.z);
    var forward: vec3f = vec3f(distanceX,rd.y,rd.z);
    var inverseDir: vec3f = vec3f(1.0)/(forward+vec3f(0.00000017));
    for (var j: i32 = 0; j < 4; j++) {
        var tier: f32 = f32(j);
        var baseX: f32 = 5.033+0.315*tier;
        var rise: f32 = 0.177+tier*0.227;
        var lo: f32 = max(0.0,(baseX-0.067-lateral.x)/distanceX);
        if (rd.y < -0.001) { lo = max(lo,(ro.y-rise-0.043)/(-rd.y)); }
        if (lo > closest.x || ro.z+rd.z*lo > 48.0) { continue; }
        var span: f32 = 1.13+0.12*tier;
        var z0: f32 = floor((ro.z+rd.z*lo+0.29*tier)/span);
        for (var i: i32 = 0; i < 3; i++) {
            var id: f32 = z0+f32(i);
            var z: f32 = (id+0.5)*span-0.29*tier;
            if (z > 48.0) { break; }
            var r: f32 = hashCell(vec2f(id,11.0*tier+side));
            var chip: f32 = hashCell(vec2f(id+7.0,5.0*tier));
            var top: f32 = rise+0.069*(r-0.5);
            if (tier > 0.5 && triangle((z+3.46)/8.8) < 0.23) { continue; }
            var low: vec3f = vec3f(baseX-0.059*chip,-0.31,z-0.5*span+0.006);
            var width: f32 = 0.38;
            if (j == 0) { width = 1.06; }
            var high: vec3f = vec3f(baseX+width,top,z+0.5*span-0.002);
            var nearP: vec3f = min((low-lateral)*inverseDir,(high-lateral)*inverseDir);
            var farP: vec3f = max((low-lateral)*inverseDir,(high-lateral)*inverseDir);
            var d: f32 = max(nearP.x,max(nearP.y,nearP.z));
            var endT: f32 = min(farP.x,min(farP.y,farP.z));
            if (d < 0.0001 || d >= min(endT,closest.x)) { continue; }
            var pos: vec3f = lateral+d*forward;
            var wx: f32 = pos.x-low.x;
            var wy: f32 = top-pos.y;
            var wz: f32 = min(pos.z-low.z,high.z-pos.z);
            var rough: f32 = noise2((pos.xz+vec2f(pos.y))*19.53);
            var cut: f32 = 0.007+0.047*sq(rough)+0.018*chip;
            var erosion: f32 = max(0.0,cut-min(wx+wy,min(wz+wx,wz+wy)));
            var dt: f32 = erosion / max(0.32,distanceX-rd.y);
            if (d+dt >= endT) { continue; }
            var face: f32 = 7.0;
            var rim: f32 = min(wy,wz);
            if (nearP.y == d) { face = 8.0; rim = min(wx,wz); }
            if (nearP.z == d) { face = 9.0; rim = min(wx,wy); }
            closest = vec4f(d+dt,face,max(0.0,rim-cut*0.63),0.69+0.31*chip);
        }
    }
    return closest;
}

fn trace(ro: vec3f, rd: vec3f, farT: f32) -> vec4f {
    if (ro.z > 54.0) { return vec4f(farT,0.0,0.0,1.0); }
    var hit: vec4f = masonry(ro,rd,farT);
    var lip: vec4f = quay(ro,rd,hit.x);
    if (lip.x < hit.x) { return lip; }
    return hit;
}

fn filigree(q: vec2f) -> f32 {
    var p: vec2f = abs(fract(q)-vec2f(0.5));
    var star: f32 = min(abs(max(p.x,p.y)-0.34),abs((p.x+p.y)*0.7071-0.34));
    var dotwork: f32 = abs(length(p)-0.186);
    return 1.0-smoothstep(0.006,0.061,min(star,dotwork));
}

fn carved(p: vec3f, rd: vec3f, hit: vec4f, t: f32) -> vec3f {
    var m: f32 = hit.y;
    var n: vec3f = vec3f(-sign(p.x),0.0,0.0);
    var q: vec2f = p.zy;
    if (m == 2.0 || m == 8.0) { q = p.xz; n = vec3f(0.0,1.0,0.0); }
    if (m == 3.0 || m == 6.0 || m == 9.0) { q = p.xy; n = vec3f(0.0,0.0,-1.0); }
    var bank: f32 = floor((abs(p.x)-5.87)/1.27);
    var side: f32 = sign(p.x);
    var footprint: f32 = hit.x/(max(0.16,abs(dot(n,rd)))*uniforms.resolution.y);
    var brick: vec2f = q*vec2f(1.61,3.125);
    if (m > 6.0) { brick = vec2f(0.47,0.47); }
    brick.x += 0.47*floor(brick.y)+0.11*bank;
    var cell: vec2f = floor(brick);
    var id: f32 = hashCell(cell);
    var cut: vec4f = stoneAt(0.116*q+vec2f(0.64*id));
    var fade: f32 = smoothstep(0.004,0.059,footprint);
    var small: vec4f = stoneAt(0.37*q+vec2f(cut.g*0.009));
    small = mix(small,vec4f(0.51,0.51,0.50,0.031),0.71*fade);
    cut = mix(cut,vec4f(0.49,0.51,0.50,0.031),0.54*smoothstep(0.016,0.15,footprint));
    var bevel: vec2f = (vec2f(0.5)-abs(fract(brick)-vec2f(0.5)))*vec2f(0.621,0.32);
    var crack: f32 = min(bevel.x,bevel.y)+0.029*(cut.g-0.5);
    var edge: f32 = min(crack,hit.z+0.046*(small.x-0.61));
    var blur: f32 = min(0.041,footprint*0.57);
    var pointing: f32 = smoothstep(-0.004-blur,0.018+blur,edge);
    pointing = mix(pointing,0.91,0.44*fade);
    var wet: f32 = 1.0-smoothstep(0.19,0.58,p.y-0.11*cut.g);
    var chipped: f32 = 1.0-smoothstep(0.007,0.036,hit.z+0.041*(small.y-0.49));
    var broad: f32 = stoneAt(q*0.032).x;
    var carving: f32 = 0.0;
    var lip: f32 = 0.0;
    var ao: f32 = hit.w;
    if (m == 6.0) {
        var ring: f32 = arch(vec2f(p.x,p.y-9.36),4.64);
        var border: f32 = min(6.86-abs(p.x),19.99-p.y);
        var channel: f32 = min(ring,border);
        var em: f32 = abs(fract(channel*2.7)-0.5);
        var frieze: f32 = smoothstep(0.12,0.14,channel)*step(0.29,channel);
        carving = frieze*filigree(q*1.86);
        lip = exp(-13.0*em)+exp(-26.0*abs(ring-0.22));
        if (border < -0.09) { lip = exp(-13.0*abs(fract(q.y)-0.5)); carving = 0.0; }
    }
    if (m == 1.0 || m == 5.0 || m == 4.0) {
        var rise: f32 = p.y-0.189-3.84*bank;
        var band: f32 = abs(fract((p.y-0.16)/3.84+0.5)-0.5);
        var arc: f32 = arch(vec2f(8.8*(fract((p.z+4.4*bank)/8.8)-0.5),rise-1.41),0.96);
        if (m == 5.0) { arc = arch(vec2f(5.13*(fract(p.z/5.13+0.5)-0.5),p.y-14.03),1.66); }
        lip = 0.86*exp(-54.0*abs(band-0.061))+exp(-24.0*abs(arc-0.079));
        var belt: f32 = max(1.0-smoothstep(0.035,0.069,band),1.0-smoothstep(0.27,0.34,abs(arc)));
        carving = belt*filigree(q*3.15);
        if (m == 4.0) { carving = filigree(2.77*q); }
    }
    var warmth: f32 = 0.19+0.71*cut.x+0.13*id;
    var limestone: vec3f = mix(vec3f(0.41,0.18,0.061),vec3f(1.01,0.67,0.34),warmth);
    limestone *= (0.37+0.56*cut.g+0.47*small.g+0.31*id)*(0.36+0.64*pointing);
    limestone *= (1.0-0.44*cut.a)*(1.0-0.23*small.a)*(1.0-0.62*carving+0.51*lip);
    limestone *= 1.0-0.48*wet;
    var pore: f32 = smoothstep(0.22,0.43,small.g+0.12*cut.b);
    limestone *= 0.27+0.73*pore;
    var light: vec3f = normalize(vec3f(0.49,0.56,0.91));
    var scatter: f32 = 0.42*(cut.y-0.5)+0.31*(small.z-0.5);
    var normal: vec3f = normalize(n+vec3f(scatter,0.49*chipped+0.47*(small.g-0.47),-0.47*(cut.b-0.5)));
    var lit: f32 = sat(dot(normal,light));
    var occlusion: f32 = 1.0;
    if (p.x < -5.0 && p.z < 47.0) {
        var d: f32 = (9.72-p.x)/light.x;
        var projected: vec3f = p+light*d;
        var opening: f32 = arch(vec2f(5.13*(fract(projected.z/5.13+0.5)-0.5),projected.y-14.03),1.72);
        occlusion = max(smoothstep(17.21,17.86,projected.y),1.0-smoothstep(-0.035,0.28,opening));
        occlusion *= 1.0-smoothstep(43.0,51.0,projected.z);
        occlusion = 0.34+0.66*occlusion;
    }
    if (p.x > 0.0 && p.z < 47.0) {
        occlusion = 0.13+0.63*smoothstep(10.9,14.8,p.y);
    }
    if (m == 6.0) { lit = 0.034+0.11*chipped+0.057*lip; }
    var ambient: vec3f = mix(vec3f(0.122,0.174,0.247),vec3f(0.71,0.41,0.186),0.18+0.29*broad);
    ambient += vec3f(0.021,0.13,0.116)*exp(-0.63*p.y)*(0.56+0.44*sin(p.z*6.11+3.0*t));
    var tread: f32 = 0.0;
    if (m == 1.0 && bank >= 0.0) {
        var head: f32 = stepHeight(p.z,bank)-p.y;
        tread = 1.0-smoothstep(0.41,0.47,head);
        var gap: f32 = abs(0.49-head);
        limestone *= 0.43+0.57*smoothstep(0.013,0.064,gap);
        limestone *= 0.77+0.27*tread;
        occlusion *= 0.081+0.91*smoothstep(0.37,1.39,head)+0.84*tread;
    }
    if (m == 2.0) {
        occlusion = mix(0.47,0.87,step(p.x,0.0));
        limestone += vec3f(0.074,0.017,0.004)*wet;
    }
    if (m == 6.0) {
        var radius: f32 = arch(vec2f(p.x,p.y-9.36),4.64);
        var frame: f32 = min(6.86-abs(p.x),19.99-p.y);
        var ring: f32 = min(radius,frame);
        var bevelBand: f32 = abs(fract(ring*2.13)-0.5);
        if (frame > -0.12 && radius > -0.081) {
            limestone *= 1.0+0.75*filigree(q*2.99)*step(0.18,ring);
            limestone *= 0.57+0.48*smoothstep(0.12,0.19,bevelBand);
            limestone += vec3f(0.71,0.43,0.12)*smoothstep(0.36,0.46,bevelBand);
        }
    }
    if (m == 1.0 && p.x > 0.0) {
        var inlay: f32 = abs(fract((p.y+0.14)/3.84)-0.5);
        var motif: f32 = filigree(q*2.91);
        var band: f32 = 1.0-smoothstep(0.051,0.064,inlay);
        var strip: f32 = 1.0-smoothstep(0.002,0.006,abs(inlay-0.073));
        limestone *= 1.0-0.54*band*motif+0.98*strip;
        limestone += vec3f(0.03,0.021,0.017)*strip;
    }
    var shadow: f32 = 0.116+0.884*smoothstep(0.0,1.16,ao);
    var color: vec3f = limestone*(ambient*shadow+vec3f(5.49,2.63,0.83)*lit*occlusion*ao);
    color += vec3f(0.91,0.57,0.21)*(0.18+wet)*sq(chipped)*sq(small.z)*ao;
    color *= (0.73+0.41*small.z)*(0.71+0.61*broad);
    if (m > 6.0) {
        var erode: f32 = sat(sq(small.x)+sq(cut.g)+0.16*small.a);
        var sparkle: f32 = sq(sq(small.y))*sq(cut.z);
        var enamel: f32 = smoothstep(0.24,0.59,cut.g);
        limestone *= 0.47+0.46*enamel;
        sparkle *= 1.0-smoothstep(4.7,13.2,hit.x);
        var glint: f32 = 0.19+1.51*max(0.0,normal.y);
        color = limestone*(vec3f(0.09,0.123,0.19)+vec3f(0.82,0.43,0.25)*glint*erode);
        color *= 0.47+0.73*sq(1.0-cut.a)+0.25*broad;
        color += vec3f(1.82,1.11,0.69)*sparkle*(0.14+1.13*wet+1.61*chipped);
        color += vec3f(0.79,0.51,0.24)*sq(chipped)*cut.g*(0.11+0.57*small.z);
    }
    return color;
}

fn sun() -> vec3f { return normalize(vec3f(-0.076,0.189+0.068*uniforms.sunlight,1.0)); }
fn desert(eye: vec3f, ray: vec3f, t: f32) -> vec3f {
    var r: f32 = length(ray-sun());
    var q: vec2f = ray.xy/ray.z;
    var sky: vec3f = mix(vec3f(4.11,2.17,0.78),vec3f(0.97,0.53,0.27),smoothstep(0.13,0.81,q.y));
    sky += vec3f(1.81,1.14,0.76)*exp(-4.1*r);
    sky += vec3f(4.67,4.63,3.18)*exp(-73.0*max(0.0,r-0.017));
    if (q.y < 0.18) {
        for (var j: i32 = 0; j < 5; j++) {
            var k: f32 = f32(j);
            var x: f32 = eye.x+q.x*(186.0-27.0*k-eye.z);
            var y: f32 = 0.116-0.020*k+0.013*sin(x*0.19+4.74*k)+0.009*cos(0.43*x);
            if (q.y < y) {
                sky = mix(vec3f(3.33,1.54,0.41),vec3f(0.47,0.16,0.031),k*0.21);
                sky *= 0.71+0.41*sat(0.6+0.41*sin(x*0.19)+0.21*cos(0.43*x));
            }
        }
        for (var j: i32 = 0; j < 5; j++) {
            var k: f32 = f32(j);
            var seed: f32 = hashCell(vec2f(k,8.32));
            var x: f32 = -6.3+k*2.91+1.26*seed;
            var z: f32 = 62.0+k*1.01;
            var uv: vec2f = eye.xy+q*(z-eye.z)-vec2f(x,2.61);
            var h: f32 = 2.19+2.41*seed;
            var dx: f32 = uv.x+0.071*uv.y*uv.y/h;
            var leaf: f32 = 0.0;
            if (abs(dx) < 0.091 && uv.y < h && uv.y > -0.43) { leaf = 1.0; }
            var p: vec2f = vec2f(uv.x+0.071*h,uv.y-h);
            for (var i: i32 = 0; i < 11; i++) {
                var f: vec2f = turn(p,-f32(i)*0.36-0.19*k+0.056*sin(2.0*t+k+f32(i)));
                var y: f32 = f.y+0.53*f.x*f.x;
                if (f.x > 0.0 && f.x < 0.91+0.32*seed && abs(y) < 0.056+0.23*sin(f.x*2.5)*noise2(f*31.0)) { leaf = 1.0; }
            }
            sky = mix(sky,vec3f(0.45,0.18,0.053),leaf);
        }
    }
    if (q.y > 0.31) {
        for (var i: i32 = 0; i < 6; i++) {
            var fi: f32 = f32(i);
            var a: f32 = hashCell(vec2f(61.0,fi));
            var v: vec2f = q-vec2f(-0.41+0.034*fi+0.24*cos(t),0.423+0.047*a+0.038*sin(t+fi*0.43));
            v.x += 0.016*a;
            var chord: f32 = abs(v.x)/0.0061;
            if (chord < 1.0) {
                var wing: f32 = 0.0019*sin(chord*3.11)+0.0041*sin(7.0*t+fi*0.39)*chord;
                sky *= 0.001+0.999*smoothstep(0.00096,0.0024,abs(v.y-wing));
            }
        }
    }
    return sky;
}

fn haze(eye: vec3f, ray: vec3f, d: f32, col: vec3f, t: f32) -> vec3f {
    var pulse: f32 = fbm(vec2f(8.1*ray.x,17.4*ray.y)+vec2f(1.11*sin(t),0.67*cos(t)));
    var spray: f32 = exp(-7.4*abs(ray.y))*pulse;
    var flare: f32 = exp(-7.91*length(ray-sun()));
    var amount: f32 = (0.17+uniforms.veil)*(0.0036+0.045*spray*spray+0.0061*flare)*d;
    var warm: vec3f = vec3f(1.81,0.71,0.15)*(0.31+0.36*pulse+0.91*flare);
    var color: vec3f = mix(col,warm,1.0-exp(-amount));
    color += vec3f(2.11,0.86,0.13)*sq(flare)*smoothstep(0.3,16.0,d)*(0.11+0.31*uniforms.veil);
    // Integrate dust only where a ray can see the open arcade.
    var lengthT: f32 = min(d,43.0);
    var phase: f32 = 0.27*noise2(ray.xy*173.0);
    var shafts: f32 = 0.0;
    for (var i: i32 = 0; i < 16; i++) {
        var p: vec3f = eye+ray*(lengthT*(f32(i)+phase+0.36)/16.0);
        var w: f32 = p.x+9.78;
        var projected: vec2f = vec2f(p.z-0.47*w,p.y+0.93*w);
        var hole: f32 = arch(vec2f(5.13*(fract(projected.x/5.13+0.5)-0.5),projected.y-14.03),1.63);
        var shaft: f32 = (1.0-smoothstep(-0.41,0.71,hole))*smoothstep(10.92,12.37,projected.y);
        var sand: f32 = noise2(p.xy*0.66+p.yz*0.24+vec2f(sin(t),cos(t)));
        shafts += shaft*(0.17+sq(sand))*(0.41+0.93*pulse);
    }
    color += vec3f(1.98,0.84,0.19)*shafts*uniforms.veil*lengthT*0.0017;
    return color;
}

// Each cloth is parameterized by distance from its header and by drop.
// Follow the wind-displaced sheet along the eye ray before testing the hem.
fn linen(ro: vec3f, rd: vec3f, farT: f32, t: f32) -> vec4f {
    var result: vec4f = vec4f(0.0,0.0,0.0,farT);
    if (rd.y <= 0.0) { return result; }
    for (var i: i32 = 0; i < 10; i++) {
        var k: f32 = floor(f32(i)*0.5);
        var side: f32 = 1.0-4.0*fract(f32(i)*0.5);
        var z: f32 = 18.1+6.11*k+1.97*side;
        var dist: f32 = (z-ro.z)/rd.z;
        if (dist < 0.0 || dist > result.w+1.06) { continue; }
        var id: f32 = hashCell(vec2f(k,side));
        var width: f32 = 1.17+1.21*id;
        var header: vec3f = ro+rd*dist;
        if (side*header.x < -1.0 || header.y < 1.0 || header.y > 18.0) { continue; }
        var end: f32 = 9.91-side*header.x;
        var bar: f32 = abs(header.y-15.57);
        if (end > -0.13 && end < width+0.42 && bar < 0.059 && dist < result.a) {
            result = vec4f(vec3f(0.117,0.043,0.004)*(0.41+1.91*step(0.0,header.y-15.57)),dist);
        }
        if (length(vec2f(end-width-0.41,bar)) < 0.122 && dist < result.a) {
            result = vec4f(0.41,0.17,0.013,dist);
        }
        var amp: f32 = uniforms.wind*(0.54+0.46*id);
        var u: f32 = 0.0;
        var v: f32 = 0.0;
        var fold: f32 = 0.0;
        for (var j: i32 = 0; j < 4; j++) {
            var p: vec3f = ro+rd*dist;
            v = (15.57-p.y)/(7.38+2.11*id);
            var stream: f32 = amp*(0.61*sin(6.41*v-2.0*t+id*8.0)+0.51*sin(8.14*v-t+k));
            u = (9.71-side*p.x-v*(3.51+1.26*stream))/(1.17+1.21*id);
            fold = u*(10.31+11.31*id)+3.1*stream+1.21*sin(v*7.4+u*3.1+k-2.0*t)+0.41*cos(6.11*v+t+id);
            var wave: f32 = v*amp*(1.41+0.72*sin(6.14*v+u*0.81-t+k));
            dist = (z+smoothstep(0.0,0.23,v)*(0.109*sin(fold)+0.026*sin(2.91*fold))+wave-ro.z)/rd.z;
        }
        if (u < 0.0 || u > 1.0 || v < -0.006 || v > 1.13 || dist > result.w) { continue; }
        var thread: f32 = noise2(vec2f(u*121.0,id));
        var hem: f32 = 0.364+0.27*u+0.19*sin(1.04*k+u*1.73)+0.29*thread*thread+0.064*sin(21.0*u);
        if (v > hem || (thread < 0.096 && v > 0.38)) { continue; }
        var dye: vec3f = mix(vec3f(0.117,0.001,0.001),vec3f(1.26,0.113,0.007),id);
        var n: f32 = 0.57*cos(fold)+0.27*cos(2.91*fold)+0.31;
        var matte: f32 = 0.6+0.53*noise2(vec2f(48.0*u,138.0*v));
        var sunward: f32 = 0.28+0.83*step(side,0.0);
        var col: vec3f = dye*(0.069+1.71*sat(n)*sat(n))*matte*sunward;
        col += vec3f(0.81,0.13,0.021)*sunward*sq(thread)*sq(v);
        if (v < 0.012) { col = vec3f(0.12,0.033,0.003); }
        result = vec4f(col,dist);
    }
    return result;
}

fn basin(pos: vec3f, rd: vec3f, t: f32) -> vec3f {
    var flow: vec2f = vec2f(sin(t),cos(t));
    var x: vec2f = pos.xz*vec2f(3.91,9.71);
    var a: f32 = noise2(x+flow*1.29);
    var b: f32 = noise2(1.21*x-flow*2.4+vec2f(0.79*a));
    var wave: f32 = 0.16*sin(36.0*pos.z+3.1*a+4.0*t)+0.63*b+0.21*a;
    var n: vec3f = normalize(vec3f(0.056*(a-0.5)*uniforms.ripples,1.0,(wave-0.44)*0.18*uniforms.ripples));
    var bounce: vec3f = reflect(rd,n);
    bounce = normalize(vec3f(bounce.x,max(0.004,bounce.y),max(0.021,bounce.z)));
    var ro: vec3f = pos+vec3f(0.0,0.002,0.0);
    var h: vec4f = trace(ro,bounce,109.0);
    var light: vec3f = vec3f(0.0);
    if (h.y > 0.5) { light = carved(ro+bounce*h.x,bounce,h,t); }
    else { light = desert(ro,bounce,t); }
    var reflectedCloth: vec4f = linen(ro,bounce,h.x,t);
    if (reflectedCloth.a < h.x) { light = reflectedCloth.rgb; h.x = reflectedCloth.a; }
    light = haze(ro,bounce,min(h.x,46.0),light,t);
    var below: vec3f = refract(rd,n,0.75);
    var bed: vec2f = pos.xz+below.xz*(1.7/abs(below.y));
    var silt: f32 = fbm(3.63*bed);
    // Refract through the moving surface into a caustic network on the bed.
    var tile: vec2f = bed*1.73+vec2f(0.14*a,0.22*b);
    var nearD: f32 = 6.0;
    var nextD: f32 = 6.0;
    for (var k: i32 = 0; k < 9; k++) {
        var i: f32 = f32(k);
        var cell: vec2f = floor(tile)+vec2f(floor(i/3.0),i-floor(i/3.0)*3.0)-vec2f(1.0);
        var r: f32 = hashCell(cell);
        var point: vec2f = cell+vec2f(0.5)+0.42*vec2f(sin(r*81.0+t),cos(r*48.33+t));
        var d: f32 = dot(point-tile,point-tile);
        nextD = min(nextD,max(d,nearD));
        nearD = min(nearD,d);
    }
    var caustic: f32 = exp(-27.0*abs(nearD-nextD));
    var pool: vec3f = vec3f(0.002,0.184,0.138)*(0.21+2.4*silt*silt);
    pool += vec3f(0.11,1.24,0.26)*caustic*(0.21+silt);
    var fres: f32 = 0.12+0.83*pow(1.0-sat(-dot(rd,n)),3.5);
    var water: vec3f = mix(pool,light,fres);
    return water+vec3f(4.9,2.7,0.73)*exp(-93.0*length(bounce-sun()));
}
fn draw(uv: vec2f) -> vec4f {
    var t: f32 = 6.28318530718*fract(uniforms.time);
    var eye: vec3f = camera();
    var rd: vec3f = viewRay(uv);
    var waterT: f32 = (eye.y-0.01)/max(-rd.y,0.0001);
    var h: vec4f = trace(eye,rd,min(109.0,waterT));
    var p: vec3f = eye+rd*h.x;
    var color: vec3f = vec3f(0.0);
    if (h.y > 0.5) { color = carved(p,rd,h,t); }
    else if (waterT < 109.0 && p.z < 54.0) {
        // Resolve glints over the footprint of each water pixel. Sample each
        // reflected ray at its own intersection, without accumulating old frames.
        for (var i: i32 = 0; i < 3; i++) {
            var tap: vec2f = turn(vec2f(0.36,0.097),2.0943951*f32(i));
            var ray: vec3f = viewRay(uv+tap/uniforms.resolution);
            var d: f32 = (eye.y-0.01)/max(-ray.y,0.0001);
            color += basin(eye+ray*d,ray,t)/3.0;
        }
        if (p.z > 46.0) {
            var shore: f32 = smoothstep(46.0,54.0,p.z);
            color = mix(color,desert(eye,rd,t),shore);
            h.x = mix(h.x,109.0,shore);
        }
    }
    else { color = desert(eye,rd,t); }
    var cloth: vec4f = linen(eye,rd,h.x,t);
    if (cloth.a < h.x) { color = cloth.rgb; h.x = cloth.a; }
    color = haze(eye,rd,min(h.x,47.0),color,t);
    return vec4f(color,h.x);
}

@fragment
fn main(@location(0) uv: vec2f) -> @location(0) vec4f {
    return draw(vec2f(uv.x,1.0-uv.y));
}
