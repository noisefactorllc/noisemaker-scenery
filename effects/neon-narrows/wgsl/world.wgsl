// SPDX-FileCopyrightText: 2026 Noise Factor LLC
// SPDX-License-Identifier: MIT

struct Uniforms {
    resolution: vec2f,
    time: f32,
    travel: f32,
    approach: f32,
    altitude: f32,
    neon: f32,
    windows: f32,
    vapor: f32,
    traffic: f32,
    rain: f32,
    focus: f32,
}
@group(0) @binding(0) var<uniform> uniforms: Uniforms;
@group(0) @binding(1) var blocksTex: texture_2d<f32>;
@group(0) @binding(2) var sectorsTex: texture_2d<f32>;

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
    return vec3f(1.77*(uniforms.travel-0.5)+0.143*sin(2.0*t),1.921+1.064*uniforms.altitude+0.079*sin(t),1.217*(uniforms.approach-0.5));
}
fn viewRay(uv: vec2f) -> vec3f {
    var t: f32 = tau();
    var tall: f32 = 1.0-smoothstep(0.63,1.57,uniforms.resolution.x/uniforms.resolution.y);
    var p: vec2f = (uv-vec2f(0.5))*uniforms.resolution/min(uniforms.resolution.y,uniforms.resolution.x*1.271);
    p = turn(p,0.021*sin(t)+0.011*sin(3.0*t));
    var yz: vec2f = turn(vec2f(p.y,1.018-0.249*tall),0.121+0.118*uniforms.altitude+0.013*sin(2.0*t));
    var xz: vec2f = turn(vec2f(p.x,yz.y),-0.063*(uniforms.travel-0.5)+0.039*sin(t)+0.113*tall);
    return normalize(vec3f(xz.x,yz.x,xz.y));
}

fn reciprocal(d: vec3f) -> vec3f {
    return (2.0*step(vec3f(0.0),d)-vec3f(1.0))/max(abs(d),vec3f(0.000001));
}
fn slab(p: vec3f, inv: vec3f, dim: vec3f) -> vec4f {
    var a: vec3f = -inv*p;
    var b: vec3f = abs(inv)*dim;
    var lo: vec3f = a-b;
    var hi: vec3f = a+b;
    var h: f32 = max(max(lo.x,lo.y),lo.z);
    if (h < 0.012 || h >= min(min(hi.x,hi.y),hi.z)) { return vec4f(0.0,0.0,0.0,10000.0); }
    var n: vec3f = vec3f(0.0,0.0,-sign(inv.z));
    if (h == lo.x) { n = vec3f(-sign(inv.x),0.0,0.0); }
    if (h == lo.y) { n = vec3f(0.0,-sign(inv.y),0.0); }
    return vec4f(n,h);
}
fn thread(eye: vec3f, d: vec3f, a: vec3f, b: vec3f, r: f32) -> f32 {
    var axis: vec3f = b-a;
    var rel: vec3f = a-eye;
    var skew: vec3f = axis-d*dot(axis,d);
    var u: f32 = sat(-dot(rel,skew)/max(0.00001,dot(skew,skew)));
    var c: vec3f = rel+u*axis;
    var depth: f32 = dot(c,d);
    var v: vec3f = c-d*depth;
    var gap: f32 = r*r-dot(v,v);
    if (depth < r || gap < 0.0) { return 10000.0; }
    return depth-sqrt(gap);
}

fn air(base: vec3f, p: vec3f, dist: f32, t: f32) -> vec3f {
    var z: f32 = smoothstep(18.0,337.0,dist);
    var mist: f32 = fbm(p.xy*vec2f(0.036,0.07)+vec2f(0.834*sin(t)+0.002*p.z,0.446*cos(t)));
    var steam: f32 = sat(0.72*mist+0.631*sq(mist)+0.039);
    var fill: f32 = 1.0-smoothstep(0.0,75.0,p.y);
    var fog: f32 = (1.0-exp(-0.0041*dist))*(0.308+1.279*fill*steam)*(0.34+0.99*uniforms.vapor);
    var scatter: vec3f = mix(vec3f(0.013,0.093,0.191),vec3f(0.169,0.463,0.656),fill*steam);
    return mix(base,scatter,min(0.917,fog)) + vec3f(0.019,0.081,0.214)*z;
}
fn rooms(p: vec3f, d: vec3f, n: vec3f, box: vec4f, spec: vec4f, id: i32, dist: f32, t: f32) -> vec3f {
    var u: f32 = p.x-box.x;
    var hw: f32 = box.z;
    if (abs(n.x) > 0.5) { u = p.z-box.y; hw = box.w; }
    var seed: f32 = f32(id);
    var uv: vec2f = vec2f(u,spec.x-p.y);
    var w: f32 = 2.617+spec.z*0.714;
    var strip: f32 = (u+hw)/w;
    var grid: vec2f = vec2f(strip,uv.y/2.716);
    var floorID: vec2f = floor(grid)+vec2f(39.0*seed,27.0*seed);
    var f: vec2f = fract(grid);
    var r: f32 = hashCell(floorID);
    var b: f32 = hashCell(floorID+vec2f(17.0,11.0));
    var a: f32 = hashCell(floorID+vec2f(61.0,4.0));
    var damp: f32 = noise2(uv*vec2f(3.375,0.647));
    var leak: f32 = noise2(uv*vec2f(13.37,0.791));
    var pit: f32 = noise2(uv*50.73);
    var grain: f32 = 0.13+0.83*damp*leak+0.617*pit;
    var farA: f32 = smoothstep(51.0,187.0,dist);
    var wall: vec3f = mix(vec3f(0.009,0.011,0.017),vec3f(0.037,0.033,0.042),spec.w);
    wall *= (0.061+0.93*grain)*(0.46+0.59*abs(n.x));
    var hwid: f32 = 0.277+0.049*spec.z;
    var glass: vec2f = abs(f-vec2f(0.47,0.436))-vec2f(hwid,0.211);
    var gap: f32 = max(glass.x,glass.y);
    var sill: f32 = bell((gap-0.021)*55.71);
    wall *= 0.211+0.75*smoothstep(0.008,0.217,gap);
    wall += vec3f(0.014,0.023,0.044)*sill;
    var room: f32 = sat(0.228+0.177*spec.z+0.050*sin(seed+grid.x*2.26));
    var powered: f32 = step(r,room);
    if (id < 2) { powered = step(r,0.364); }
    var heat: f32 = 0.77+0.23*sin(2.0*t+19.47*r);
    var light: vec3f = mix(vec3f(0.21,0.633,1.217),vec3f(2.31,1.14,0.372),step(0.311,b));
    var inside: vec3f = light*powered*heat*(0.136+sq(a)*1.93)*(0.21+uniforms.windows*1.271);
    var bars: f32 = smoothstep(0.018,0.047,abs(fract(f.x*5.0)-0.5));
    bars *= smoothstep(0.006,0.029,abs(f.y-0.319));
    var blind: f32 = 0.19+0.81*smoothstep(0.134,0.22,f.x+0.119*d.x+0.04*sin(b*91.0));
    var roomAO: f32 = 0.247+0.59*damp+0.14*leak;
    var glassCol: vec3f = (vec3f(0.008,0.024,0.034)+inside*blind)*(0.63+0.571*roomAO)*mix(0.111+0.889*bars,0.88,farA);
    var aa: f32 = 0.003+0.11*farA;
    var base: vec3f = mix(wall,glassCol,1.0-smoothstep(-aa,aa,gap));
    base += inside*0.048*exp(-12.1*max(0.0,gap))*(0.26+damp);
    var sx: f32 = hw-u;
    var tint: vec3f = vec3f(0.004,0.864,1.741);
    if (box.x < 0.0) { tint = vec3f(1.553,0.004,0.244); }
    var nx: f32 = abs(sx-0.651);
    if (n.x > 0.5) { nx = abs(u+hw-3.11); }
    if (n.x < -0.5) { nx = abs(u+hw-2.23); }
    if (id < 2 || spec.z > 0.917) {
        var lamp: f32 = bell(nx/0.096)+0.39*bell((nx-0.19)/0.04);
        if (id == 1 && n.x < 0.0) { nx = abs(u+hw-5.11); lamp = bell(nx/0.117)+0.39*bell((nx-0.41)/0.055); }
        var live: f32 = 0.81+0.13*sin(3.0*t+0.71*uv.y);
        var glow: f32 = (0.64+4.9*uniforms.neon)*lamp+uniforms.neon*exp(-nx*1.741)*grain;
        var wireDepth: f32 = exp(-min(nx*0.571,7.0));
        base += tint*wireDepth*(0.061+0.414*sill+0.101*leak)*grain;
        base += tint*live*glow;
        base += tint*0.034*uniforms.neon*grain;
    }
    if (id < 2) {
        var wetEdge: f32 = bell((abs(f.x-0.49)-0.37)*46.31);
        var dirt: f32 = noise2(uv*vec2f(11.81,1.271));
        var bean: f32 = noise2(uv*vec2f(27.81,21.271));
        base += (vec3f(0.009,0.017,0.024)+tint*(0.123*wetEdge+0.039))*(0.177+1.471*dirt)*bean;
        base += vec3f(0.27,0.063,0.009)*powered*exp(-5.311*abs(gap))*sq(grain);
    }
    if (id == 8) {
        var line: f32 = min(fract(grid.y/4.0),1.0-fract(grid.y/4.0));
        base += vec3f(0.817,0.367,2.71)*(1.0-smoothstep(0.037,0.081,line))*uniforms.neon*6.1;
    }
    if (dist < 108.0) {
        var ledge: f32 = bell((f.y-0.794)/0.019);
        var rails: f32 = 1.0-smoothstep(0.016,0.043,abs(fract(f.x*13.0)-0.5));
        rails *= step(0.601,f.y)*step(f.y,0.815);
        var shutter: f32 = max(rails,bell((f.y-0.607)/0.013));
        base = mix(base,vec3f(0.009,0.012,0.021)+tint*(0.082*grain+0.19*exp(-nx)),shutter*0.92);
        base = mix(base,vec3f(0.021,0.026,0.047)+tint*(0.084+0.47*exp(-nx))*grain,ledge);
        var ac: vec2f = (f-vec2f(0.828,0.892))*vec2f(1.21,1.0);
        if (abs(ac.x) < 0.116 && abs(ac.y) < 0.081 && b > 0.32) {
            var vent: f32 = 1.0-smoothstep(0.046,0.061,length(ac+vec2f(0.033,0.0)));
            base = (vec3f(0.054,0.068,0.093)+tint*0.081)*grain*(1.0-0.94*vent);
        }
        var conduit: f32 = 1.0-smoothstep(0.01,0.023,abs(f.x-0.946));
        base = mix(base,(vec3f(0.041,0.053,0.076)+tint*0.046)*grain,conduit);
    }
    if (n.y > 0.5) {
        var boxes: f32 = step(0.619,noise2(p.xz*1.911));
        base = vec3f(0.012,0.027,0.049)*grain+vec3f(0.014,0.021,0.028)*boxes;
    }
    return base;
}
fn skyline(eye: vec3f, d: vec3f, t: f32) -> vec4f {
    var inv: vec3f = reciprocal(d);
    var slot: i32 = i32(clamp(floor(192.0*d.x/d.z)+256.0,0.0,511.0));
    var lens: vec3f = vec3f(0.0);
    var lensDist: f32 = 0.0;
    var best: f32 = 870.0;
    var id: i32 = -1;
    var boxHit: vec4f = vec4f(0.0);
    var towerData: vec4f = vec4f(0.0);
    var norm: vec3f = vec3f(0.0);
    var kind: i32 = 0;
    for (var page: i32 = 0; page < 2; page++) {
        var mask: vec4f = textureLoad(sectorsTex,vec2i(slot,page),0);
        for (var k: i32 = 0; k < 4; k++) {
            var bits: u32 = u32(mask[k]);
            for (var j: i32 = 0; j < 24; j++) {
                if (bits == 0u) { break; }
                var first: u32 = bits & (~bits+1u);
                var index: i32 = i32(bitcast<u32>(f32(first)) >> 23u)-127;
                bits = bits & (bits-1u);
                var i: i32 = page*96+k*24+index;
                var box: vec4f = textureLoad(blocksTex,vec2i(0,i),0);
                if (box.y-box.w > best*d.z+eye.z+4.0) { continue; }
                var info: vec4f = textureLoad(blocksTex,vec2i(1,i),0);
                var p: vec3f = eye-vec3f(box.x,info.x,box.y);
                var top: f32 = 6.09+11.66*info.z;
                if (i == 8) { top = 26.9; }
                var glow: vec2f = (p.xy+(-p.z/d.z)*d.xy-vec2f(0.0,top))/max(1.0,-p.z);
                var beacon: f32 = bell(length(glow)*416.0)+0.073*bell(length(glow)*176.1);
                var hot: vec3f = vec3f(1.239,0.013,0.077);
                if (i == 8) { hot = vec3f(1.59,1.277,3.14); }
                if (beacon > 0.001) {
                    lens = hot*beacon*(0.14+0.81*sq(0.5+0.5*sin(3.0*t+39.61*info.y)));
                    lensDist = -p.z/d.z;
                }
                var h: vec4f = slab(p+vec3f(0.0,172.0,0.0),inv,vec3f(box.z,172.0,box.w));
                var m: i32 = 0;
                if (p.y+(box.y-eye.z)*d.y*inv.z > -abs(d.y*inv.z)*box.w) {
                    var pent: vec4f = slab(p-vec3f(0.0,1.67,0.0),inv,vec3f(0.506*box.z,1.72,0.594*box.w));
                    if (pent.a < h.a) { h = pent; m = 1; }
                    var width: f32 = 0.081+0.000831*box.y;
                    var ht: f32 = 3.75+5.83*info.z;
                    if (i == 8) { ht = 14.0; }
                    var spire: vec4f = slab(p-vec3f(0.0,ht,0.0),inv,vec3f(width,ht,width));
                    if (spire.a < h.a) { h = spire; m = 2; }
                }
                if (h.a < best) {
                    best = h.a;
                    id = i;
                    boxHit = box;
                    towerData = info;
                    norm = h.xyz;
                    kind = m;
                }
            }
        }
    }
    if (id < 0) {
        var q: vec2f = d.xy/d.z;
        var clouds: f32 = fbm(q*vec2f(6.61,11.72)+vec2f(sin(t),cos(t))*0.349);
        return vec4f(mix(vec3f(0.007,0.039,0.073),vec3f(0.047,0.321,0.621),sat(0.596+clouds*0.571-1.881*q.y))+lens,870.0);
    }
    var pos: vec3f = eye+best*d;
    var col: vec3f = rooms(pos,d,norm,boxHit,towerData,id,best,t);
    if (kind == 1) { col *= 0.347; }
    if (kind == 2) {
        var height: f32 = 7.5+11.66*towerData.z;
        if (id == 8) { height = 28.0; }
        var beacon: f32 = smoothstep(height-2.69,height-1.08,pos.y-towerData.x);
        var blink: f32 = 0.48+0.52*sq(0.5+0.5*sin(3.0*t+39.61*towerData.y));
        col = vec3f(0.013,0.017,0.027)+vec3f(8.524,0.071,0.102)*blink*beacon;
    }
    return vec4f(air(col,pos,best,t)+lens*(1.0-smoothstep(1.0,4.0,lensDist-best)),best);
}

// Intersect projecting service decks in the two nearest towers' facade frames.
// The front and flank share the same space, so rails stand proud of windows.
fn serviceDecks(eye: vec3f, ray: vec3f, behind: vec4f, t: f32) -> vec4f {
    var hit: vec4f = behind;
    for (var i: i32 = 0; i < 3; i++) {
        var box: vec4f = textureLoad(blocksTex,vec2i(0,i),0);
        var info: vec4f = textureLoad(blocksTex,vec2i(1,i),0);
        if (ray.x*box.x <= 0.0) { continue; }
        var side: f32 = sign(box.x);
        var w: f32 = 2.617+info.z*0.714;
        for (var face: i32 = 0; face < 2; face++) {
            var o: vec3f = vec3f(eye.x-box.x+box.z,eye.y-info.x,box.y-box.w-eye.z);
            var d: vec3f = vec3f(ray.x,ray.y,-ray.z);
            var spanX: f32 = 2.0*box.z;
            if (face > 0) {
                o = vec3f(eye.z-box.y+box.w,eye.y-info.x,side*(box.x-eye.x)-box.z);
                d = vec3f(ray.z,ray.y,-side*ray.x);
                spanX = 2.0*box.w;
            }
            if (d.z >= -0.141) { continue; }
            var wallT: f32 = -o.z/d.z;
            var frontT: f32 = (0.881-o.z)/d.z;
            if (frontT >= hit.a) { continue; }
            var inv: vec3f = reciprocal(d);
            var front: vec3f = o+frontT*d;
            var rear: vec3f = o+wallT*d;
            if (min(front.x,rear.x) > spanX || max(front.x,rear.x) < 0.0) { continue; }
            var row: f32 = floor(-front.y/2.716);
            var unit: f32 = floor(front.x/w);
            var tint: vec3f = vec3f(0.029,0.379,0.701);
            if (side < 0.0) { tint = vec3f(1.113,0.007,0.194); }
            for (var a: i32 = 0; a < 3; a++) {
                var column: f32 = unit+f32(a)-1.0;
                var x: f32 = (column+0.481)*w;
                if (x > spanX-0.21 || x < 0.0) { continue; }
                for (var k: i32 = -1; k < 2; k++) {
                    var floorNum: f32 = row+f32(k);
                    var y: f32 = -(floorNum+0.791)*2.716;
                    var cell: vec2f = vec2f(column+39.0*f32(i),floorNum+27.0*f32(i));
                    var coin: f32 = hashCell(cell+vec2f(36.0,44.0));
                    var local: vec3f = o-vec3f(x,y,0.0);
                    if (coin < 0.321) {
                        var h: vec4f = slab(local-vec3f(0.491,-0.24,0.231),inv,vec3f(0.58,0.343,0.241));
                        if (h.a < hit.a) {
                            var pp: vec3f = local+d*h.a;
                            var vent: vec2f = pp.xy-vec2f(0.36,-0.227);
                            var r: f32 = length(vent);
                            var cover: f32 = 0.31+0.43*noise2(pp.xy*11.71);
                            if (r < 0.271 && h.z > 0.0) { cover = 0.14+0.31*sq(sin(119.3*r)); }
                            var col: vec3f = (vec3f(0.059,0.068,0.073)+0.11*tint)*cover*(1.0+0.69*h.y);
                            hit = vec4f(col,h.a);
                        }
                        continue;
                    }
                    var plate: vec4f = slab(local-vec3f(0.0,0.0,0.43),inv,vec3f(0.462*w,0.069,0.442));
                    var z: f32 = plate.a;
                    var lip: vec4f = slab(local-vec3f(0.0,0.961,0.797),inv,vec3f(0.461*w,0.027,0.029));
                    z = min(z,lip.a);
                    var z1: f32 = (0.797-o.z)/d.z;
                    var lattice: vec3f = local+d*z1;
                    if (lattice.y > 0.0 && lattice.y < 0.961 && abs(lattice.x) < 0.461*w) {
                        var rib: f32 = abs(fract(lattice.x*5.44)-0.5);
                        if (rib < 0.085 || abs(lattice.y-0.327) < 0.013) { z = min(z,z1); }
                    }
                    var post: f32 = 0.45*w*sign(lattice.x);
                    var postHit: vec4f = slab(local-vec3f(post,0.487,0.791),inv,vec3f(0.022,0.518,0.025));
                    z = min(z,postHit.a);
                    if (z < hit.a) {
                        var p: vec3f = local+z*d;
                        var wet: f32 = noise2(p.xy*43.712);
                        var grime: f32 = noise2(p.xz*5.76);
                        var inside: f32 = step(hashCell(cell),0.364);
                        var rim: f32 = bell((p.y-0.054)*91.6)+bell((p.y-0.968)*112.3);
                        var color: vec3f = vec3f(0.009,0.012,0.021)*(0.157+1.13*grime);
                        color += vec3f(0.207,0.075,0.009)*inside*rim;
                        color += tint*wet*(0.011+0.078*grime+0.309*rim);
                        hit = vec4f(color,z);
                    }
                }
            }
        }
    }
    return hit;
}

fn highwayX(z: f32) -> f32 {
    return 0.093*z+0.071*z*sin(z*0.048-4.38)+0.028*z*sin(z*0.025+1.38);
}
fn viaduct(eye: vec3f, d: vec3f, back: vec4f, t: f32) -> vec4f {
    if (d.y > -0.044 || abs(d.x) > 0.519) { return back; }
    var dist: f32 = (-34.5-eye.y)/d.y;
    if (dist*d.z > 351.0) { return back; }
    var p: vec3f = eye+d*dist;
    var x: f32 = p.x-highwayX(p.z);
    var base: vec3f = vec3f(0.0);
    if (abs(x) > 6.26 || dist > back.a) {
        var z: f32 = floor((p.z-2.0)/17.0)*17.0+2.0;
        var inv: vec3f = reciprocal(d);
        var best: f32 = back.a;
        for (var j: i32 = 1; j < 8; j++) {
            var sampleDist: f32 = (-34.5-0.236*f32(j)-eye.y)/d.y;
            var testPt: vec3f = eye+d*sampleDist;
            if (sampleDist < best && abs(testPt.x-highwayX(testPt.z)) < 6.26) { best = sampleDist; }
        }
        var beamLight: f32 = 0.0;
        for (var j: i32 = 0; j < 21; j++) {
            if (z > 341.0 || z-1.56 > eye.z+best*d.z) { break; }
            var h: vec4f = slab(eye-vec3f(highwayX(z),-99.0,z),inv,vec3f(1.421,64.5,1.521));
            var beam: vec4f = slab(eye-vec3f(highwayX(z),-36.27,z),inv,vec3f(5.761,1.317,1.224));
            if (beam.a < h.a) { h = beam; }
            if (h.a < best) {
                best = h.a;
                beamLight = h.x*0.48+0.523;
            }
            z += 17.0;
        }
        if (best == back.a) { return back; }
        return vec4f(air(vec3f(0.018,0.018,0.031)+beamLight*vec3f(0.157,0.048,0.036),eye+best*d,best,t),best);
    }
    var lane: f32 = abs(x);
    var edge: f32 = bell((lane-5.87)*5.7);
    var divider: f32 = bell(x*3.3);
    var wet: f32 = noise2(p.xz*vec2f(1.711,0.121));
    base = vec3f(0.013,0.021,0.032)+vec3f(0.047,0.062,0.081)*(wet+edge+divider);
    var tick: f32 = bell((fract(p.z/9.0)-0.5)*11.0);
    base += vec3f(1.64,0.561,0.216)*edge*(0.417+26.7*tick);
    for (var i: i32 = 0; i < 4; i++) {
        var f: f32 = f32(i);
        var speed: f32 = 3.0+f;
        var id: f32 = -sign(x)*(speed+1.0);
        var c: f32 = 0.849+1.331*f;
        var v: f32 = p.z/(11.72+f*1.91)+id*fract(uniforms.time)+3.44*f;
        var n: f32 = 0.33+0.476*sin(v*6.2831853)+0.16*cos(12.56637*v);
        n *= 0.57+0.49*sin(4.17*f+3.0*t+0.133*p.z);
        var q: f32 = abs(lane-c-0.177*sin(0.43*p.z+f*2.51+2.0*t));
        var core: f32 = bell((q-0.296)*7.81);
        var glow: f32 = bell(q*1.131);
        var light: vec3f = vec3f(9.31,0.031,0.096);
        if (x < 0.0) { light = vec3f(4.816,2.816,1.36); }
        var tail: f32 = 0.086+0.414*sat(n)+2.13*bell((fract(v)-0.58)*14.2);
        base += light*tail*(core+0.217*glow*(0.333+wet))*uniforms.traffic;
    }
    return vec4f(air(base,p,dist,t),dist);
}

fn hang(z: f32) -> f32 { return 7.11-0.202*z+0.000291*z*z; }
fn span(z: f32) -> f32 { return 5.371-0.051*z; }
fn tramZ(i: f32) -> f32 {
    var shift: f32 = 0.06640625+i/3.0-fract(uniforms.time);
    if (shift < 0.0) { shift += 1.0; }
    return -5.0+252.0*shift;
}
fn wire(eye: vec3f, d: vec3f, behind: vec4f) -> vec4f {
    var hit: vec4f = behind;
    for (var j: i32 = 0; j < 3; j++) {
        var h: f32 = f32(j)*0.157;
        var slope: f32 = d.x+0.051*d.z;
        if (slope <= 0.016) { continue; }
        var dist: f32 = (span(eye.z)-eye.x+h)/slope;
        if (dist > hit.a || dist < 1.0) { continue; }
        var p: vec3f = eye+d*dist;
        if (p.z > 247.0) { continue; }
        var delta: f32 = p.y-hang(p.z)+0.079*f32(j);
        var slide: f32 = d.y+(0.202-0.000582*p.z)*d.z;
        var width: f32 = abs(delta)*slope/length(vec2f(slope,slide));
        var pixel: f32 = 0.83*dist/uniforms.resolution.y;
        var alpha: f32 = (1.0-smoothstep(0.026-pixel,0.026+pixel,width))*(1.0-smoothstep(124.0,216.0,p.z));
        var steel: vec3f = vec3f(0.004,0.011,0.018)+vec3f(0.043,0.13,0.201)*smoothstep(0.009,0.021,delta);
        hit = vec4f(mix(hit.rgb,steel,alpha),mix(hit.a,dist,step(0.611,alpha)));
    }
    return hit;
}
fn tram(eye: vec3f, d: vec3f, back: vec4f, t: f32) -> vec4f {
    var result: vec4f = back;
    if (d.x < -0.272) { return result; }
    var inv: vec3f = reciprocal(d);
    for (var i: i32 = 0; i < 3; i++) {
        var z: f32 = tramZ(f32(i));
        var pivot: vec3f = vec3f(span(z)+0.144,hang(z)-0.081,z);
        var body: vec3f = pivot+vec3f(0.123*sin(3.0*t+0.024*z),-3.463,0.0);
        var o: vec3f = eye-body;
        var ahead: f32 = max(0.0,-o.z/d.z);
        var closest: vec3f = o+d*ahead;
        if (abs(closest.x) > 1.86+abs(d.x/d.z)*2.49 || abs(closest.y-0.873) > 3.077+abs(d.y/d.z)*2.49) { continue; }
        var turnA: f32 = -0.061+0.042*sin(2.0*t+z*0.021);
        var dir: vec2f = turn(d.xz,turnA);
        var pos: vec2f = turn(o.xz,turnA);
        var localRay: vec3f = vec3f(dir.x,d.y,dir.y);
        var localEye: vec3f = vec3f(pos.x,o.y,pos.y);
        var h: vec4f = slab(localEye,reciprocal(localRay),vec3f(1.143,1.169,1.861));
        var dist: f32 = h.a;
        var col: vec3f = vec3f(0.0);
        if (dist < result.a) {
            var p: vec3f = localEye+localRay*dist;
            var n: vec3f = h.xyz;
            var x: f32 = p.x;
            var hw: f32 = 1.143;
            var cells: f32 = 4.0;
            if (abs(n.x) > 0.5) { x = p.z; hw = 1.861; cells = 7.0; }
            var u: f32 = (x/hw+1.0)*0.5;
            var y: f32 = p.y;
            var pane: f32 = fract(cells*u);
            var run: f32 = noise2(vec2f(x*71.71,6.77*y));
            var bead: f32 = noise2(vec2f(x*117.11,y*77.36));
            var speck: f32 = 0.37*run+0.63*bead;
            var wet: f32 = pow(speck,6.0)*uniforms.rain;
            var edge: f32 = bell(29.37*(hw-abs(x)));
            var trim: vec3f = mix(vec3f(0.491,0.047,0.197),vec3f(0.067,0.527,0.947),u);
            if (n.x != 0.0) { trim = vec3f(0.494,0.042,0.201); }
            col = vec3f(0.481,0.007,0.019)*(0.291+0.917*sq(speck))*(0.37+0.73*abs(n.z));
            var seam: f32 = smoothstep(0.396,0.463,abs(pane-0.5));
            if (y > -0.256 && y < 0.873) {
                var curtain: f32 = noise2(vec2f(1.77*x-0.61*localRay.x,0.129*y));
                var pillar: f32 = bell(45.0*(fract(u*11.0+0.34*localRay.x)-0.51));
                var inside: vec3f = vec3f(2.81,1.461,0.337)*(0.029+0.608*sq(curtain)+0.27*y*y)*(0.41+uniforms.windows);
                inside += vec3f(5.8,3.37,1.059)*bell((y-0.753)*39.0);
                col = inside*(1.0-0.92*pillar)*(0.637+0.69*speck);
                seam = max(seam,bell(43.0*(y-0.621)));
                col += trim*wet;
            }
            var band: f32 = min(abs(y+0.263),abs(y-0.879));
            seam = max(seam,1.0-smoothstep(0.017,0.041,band));
            seam = max(seam,step(0.91,abs(y)));
            seam = max(seam,abs(n.y));
            var frame: f32 = bell((abs(y)-1.049)*37.0)+bell((abs(x)-hw+0.051)*41.0);
            var bolt: f32 = bell((abs(pane-0.5)-0.421)*57.0)*bell((fract(y*4.0)-0.5)*9.3);
            var metal: vec3f = vec3f(0.011,0.018,0.023)+trim*(0.123*edge+0.71*wet+0.037*speck);
            col = mix(col,metal,seam);
            col += (vec3f(0.076,0.17,0.24)+trim*0.19)*frame*(0.614+0.861*run)+trim*bolt;
            col *= 0.31+0.69*smoothstep(-1.21,-0.44,y);
            col += vec3f(0.81,0.013,0.004)*bell((y+0.731)*3.88)*sq(run)*abs(n.z);
            col += vec3f(0.241,0.917,1.481)*bell((y-1.142)*81.0)*(0.31+0.53*run);
            col += trim*(0.421*bell((band-0.038)*97.1)+0.17*seam*bell((pane-0.907)*71.1)+0.63*edge+wet);
            var tc: vec2f = vec2f(abs(x)-hw+0.213,y+1.018);
            var tail: f32 = max(abs(tc.x)-0.134,abs(tc.y)-0.045);
            col += vec3f(19.41,0.046,0.062)*(1.0-smoothstep(-0.021,0.017,tail)+0.11*exp(-11.3*length(tc)));
        }
        var support: f32 = 10000.0;
        if (closest.y > -1.431) {
            var beam: vec3f = pivot+vec3f(0.0,0.071,0.0);
            for (var j: i32 = 0; j < 2; j++) {
                var side: f32 = f32(j)*2.0-1.0;
                var top: vec3f = beam+vec3f(0.0,-0.15*side,0.738*side);
                var base: vec3f = body+vec3f(0.0,1.061,1.251*side);
                support = min(support,thread(eye,d,top,base,0.074));
                support = min(support,thread(eye,d,top,base+vec3f(0.534*side,0.0,0.0),0.051));
                support = min(support,thread(eye,d,base+vec3f(0.534*side,0.0,0.0),base+vec3f(-0.519*side,0.0,0.0),0.052));
                for (var k: i32 = 0; k < 6; k++) {
                    var stepY: f32 = f32(k)*0.139;
                    var start: vec3f = mix(base,top,stepY);
                    support = min(support,thread(eye,d,start,start+vec3f(0.534*(1.0-stepY)*side,0.0,0.0),0.021));
                }
                support = min(support,thread(eye,d,top,top+vec3f(0.0,-0.61,-0.726*side),0.049));
                support = min(support,thread(eye,d,beam,top,0.137));
                support = min(support,thread(eye,d,top,top+vec3f(0.049,0.0,0.0),0.198));
            }
            var roof: vec4f = slab(eye-body-vec3f(0.0,1.217,0.0),inv,vec3f(0.52,0.093,1.49));
            support = min(support,roof.a);
        }
        if (support < dist) {
            dist = support;
            var pp: vec3f = eye+d*dist-pivot;
            col = vec3f(0.004,0.012,0.026)+vec3f(0.093,0.061,0.027)*pow(noise2(pp.xy*18.0),2.0)+vec3f(0.011,0.027,0.057)*sq(sin(31.7*pp.y));
        }
        if (dist < result.a) {
            var c: vec3f = mix(air(col,eye+d*dist,dist,t),back.rgb,smoothstep(186.0,246.0,z));
            result = vec4f(c,dist);
        }
    }
    return result;
}

fn ledge(x: f32) -> f32 { return 4.473-0.1391*x; }
fn glints(p: vec2f, t: f32) -> vec3f {
    var uv: vec2f = p*2.113;
    var cell: vec2f = floor(uv);
    var start: f32 = hashCell(cell);
    var rel: vec2f = fract(uv)-vec2f(0.5)-0.473*(vec2f(start,hashCell(cell+vec2f(3.1,1.0)))-vec2f(0.5));
    var age: f32 = fract(3.0*fract(uniforms.time)+start);
    var r: f32 = length(rel);
    var dr: f32 = r-0.302*age;
    var ring: f32 = sin(128.9*dr)*bell(dr*11.7)*sin(3.14159*age);
    var drop: f32 = bell(19.71*r)*bell(15.3*(age-0.154));
    return vec3f(ring*rel/max(0.0001,r),drop);
}
fn rooftop(p: vec3f, d: vec3f, t: f32, kind: f32) -> vec3f {
    var q: vec2f = vec2f(p.x,p.z+0.1391*p.x);
    var splash: vec3f = glints(q,t)*uniforms.rain;
    var low: f32 = noise2(q*2.43);
    var pebble: f32 = noise2(q*25.7);
    var pore: f32 = noise2(q*171.1);
    var bead: f32 = pow(pore,5.0);
    var water: f32 = smoothstep(0.121,0.409,low+0.413*uniforms.rain-0.189);
    var micro: vec2f = vec2f(pebble-0.541,pore-0.534);
    var bump: vec2f = (micro*0.163+0.057*(vec2f(low)-vec2f(0.511)))*(1.0-0.741*water)+splash.xy*0.372;
    var joint: f32 = min(abs(fract(p.x*1.134)-0.5),abs(fract(q.y*1.79)-0.5));
    var line: f32 = 1.0-smoothstep(0.003,0.011,joint);
    var edge: f32 = bell(152.0*(joint-0.015));
    var seam: f32 = 0.761*line;
    bump.x += 0.22*edge;
    var n: vec3f = normalize(vec3f(bump.x,1.0,bump.y));
    var reflected: vec3f = reflect(d,n);
    var rx: f32 = reflected.x/max(reflected.z,0.01);
    var cyan: f32 = bell((rx-0.184)*9.163)+0.672*bell((rx-0.76)*13.37);
    var red: f32 = 0.217*bell((rx-0.471-0.117*sin(t))*11.2);
    var gold: f32 = 0.0;
    for (var i: i32 = 0; i < 3; i++) {
        var z: f32 = tramZ(f32(i));
        if (z < 5.0 || z > 71.0) { continue; }
        var scale: f32 = smoothstep(5.0,8.71,z)*(1.0-smoothstep(19.0,71.0,z));
        var closer: f32 = (span(z)-p.x)/max(z-p.z-1.4,0.3);
        var size: f32 = 0.037+0.54/z;
        red += scale*bell((abs(rx-closer)-0.973/z)/size);
        gold += scale*bell((rx-closer)/(size*1.461));
    }
    var rose: f32 = bell((rx+0.289)*5.3);
    var panel: vec3f = vec3f(0.014,0.069,0.119)*(0.48+low+0.53*pore);
    panel += vec3f(0.031,1.712,2.511)*cyan;
    panel += vec3f(2.174,0.032,0.129)*red;
    panel += vec3f(1.571,0.621,0.051)*gold*sq(pebble);
    panel += vec3f(1.327,0.006,0.39)*rose;
    var streak: f32 = noise2(q*vec2f(79.8,8.95)+splash.xy);
    var base: vec3f = vec3f(0.022,0.036,0.051)*(0.331+low)*(0.369+pebble)*pore;
    base += vec3f(0.141,0.076,0.026)*sq(low)*pebble;
    base += panel*(0.017+sq(streak)*0.132+water*(0.083+0.137*uniforms.neon))*(0.15+0.81*uniforms.rain);
    base += (vec3f(0.073,0.134,0.143)+panel)*(0.141*bead+0.27*edge+1.73*splash.z);
    base *= (1.0-seam)*(0.79+0.52*pore);
    if (kind == 1.0) { return base*(0.463+1.24*pore); }
    base += vec3f(0.037,0.331,0.571)*max(0.0,splash.y-splash.x)*water;
    var drain: vec2f = abs(q-vec2f(1.931,3.617));
    if (drain.x < 0.361 && drain.y < 0.173) {
        var bars: f32 = smoothstep(0.263,0.412,abs(fract(q.x*15.0)-0.5));
        if (drain.x > 0.336 || drain.y > 0.147) { bars = 1.0; }
        base *= 0.007+0.426*bars;
    }
    return base;
}
fn platform(eye: vec3f, d: vec3f, t: f32) -> vec4f {
    if (d.y > -0.051) { return vec4f(0.0,0.0,0.0,1000.0); }
    var wall: f32 = (ledge(eye.x)-eye.z)/(d.z+d.x*0.1391);
    var p: vec3f = eye+wall*d;
    if (p.y > 0.341+0.231*abs(d.y)/(d.z+d.x*0.1391)) { return vec4f(0.0,0.0,0.0,1000.0); }
    if (p.y <= 0.0) {
        var dist: f32 = -eye.y/d.y;
        return vec4f(rooftop(eye+dist*d,d,t,0.0),dist);
    }
    var y: f32 = p.y;
    y += 0.023*cos(7.285*p.x+0.01)+0.007*cos(13.971*p.x);
    var pipe: f32 = abs(fract((y-0.011)*14.61)-0.5);
    var holder: f32 = step(0.471,abs(fract(p.x*1.16)-0.5));
    var wire: f32 = (1.0-smoothstep(0.301,0.389,pipe))*step(y,0.197);
    var wet: f32 = noise2(p.xy*vec2f(163.1,33.75));
    var shine: f32 = bell((pipe-0.204)*16.0)*wire+0.36*holder+0.41*wet;
    var base: vec3f = vec3f(0.031,0.054,0.071)*wet*(1.0-0.94*wire);
    base += vec3f(0.092,0.341,0.316)*sq(shine)*wet;
    var dx: f32 = fract(p.x*1.16)-0.5;
    base *= 0.18+0.77*smoothstep(-0.05,0.29,y);
    base += vec3f(0.014,0.107,0.17)*bell((pipe-0.244)*21.1)*wire*(0.17+wet);
    if (abs(dx) > 0.47) {
        var glint: f32 = bell((abs(dx)-0.482)*261.2);
        base = vec3f(0.093,0.153,0.211)*wet*(0.147+0.64*y+glint);
    }
    var depth: f32 = (0.341-eye.y)/d.y;
    var q: vec3f = eye+depth*d;
    if (q.z-ledge(q.x) >= 0.0) { return vec4f(rooftop(q,d,t,1.0),depth); }
    return vec4f(base,wall);
}

fn exhaust(eye: vec3f, d: vec3f, back: vec4f, t: f32) -> vec4f {
    if (d.x > 0.33) { return back; }
    var hit: vec4f = back;
    var center: vec3f = vec3f(-3.014,1.097,2.171);
    var n: vec3f = normalize(vec3f(0.261,0.936,-0.414));
    var u: vec3f = normalize(cross(vec3f(0.0,1.0,0.0),n));
    var v: vec3f = cross(n,u);
    var p: vec3f = eye-center;
    var dp: f32 = dot(p,n);
    var ds: f32 = dot(d,n);
    if (ds > -0.0001) { return hit; }
    var z: f32 = -dp/ds;
    var local: vec3f = p+z*d;
    var q: vec2f = vec2f(dot(local,u),dot(local,v));
    var r: f32 = length(q);
    if (r < 1.109 && z > 0.0 && z < hit.a) {
        var theta: f32 = atan2(q.y,q.x+0.000001);
        var dirt: f32 = noise2(q*62.18);
        var fleck: f32 = noise2(q*212.7);
        var rainDrop: f32 = smoothstep(0.73,0.964,fleck)*uniforms.rain;
        var tint: vec3f = mix(vec3f(0.175,0.591,1.027),vec3f(1.913,0.011,0.391),smoothstep(-1.09,0.261,q.x+0.33*q.y));
        var rim: vec3f = tint*(0.053+dirt*0.096+0.728*rainDrop);
        var steel: vec3f = vec3f(0.024,0.028,0.039)*(dirt+fleck)+rim;
        var bolt: f32 = abs(fract(4.7746483*theta)-0.5);
        if (abs(r-1.061) < 0.024 && bolt < 0.098) { steel *= 0.083+sq(bolt*9.0); }
        steel += tint*(0.17+0.331*dirt)*(bell((r-1.007)*187.1)+bell((r-1.098)*271.0));
        if (r < 0.986) {
            var dist: f32 = (-0.104-dp)/ds;
            var a: vec3f = p+dist*d;
            var rotor: vec2f = vec2f(dot(a,u),dot(a,v));
            var rr: f32 = length(rotor);
            var phi: f32 = atan2(rotor.y,rotor.x+0.000001);
            var w: f32 = fract(1.1140846*phi+9.0*fract(uniforms.time)-0.419*rr);
            var vane: f32 = smoothstep(0.013,0.056,w)*(1.0-smoothstep(0.667,0.771,w));
            var spec: f32 = bell((w-0.292+0.18*cos(phi*2.0))*5.7);
            var light: f32 = 0.083+0.91*sq(cos(2.0*phi+0.414));
            var blade: vec3f = vec3f(1.33,0.002,0.243)*uniforms.neon*light*(0.034+vane*(0.101+2.46*spec));
            blade *= 0.209+0.53*fleck+0.716*dirt;
            blade += vec3f(2.317,0.733,1.047)*vane*spec*sq(sq(light))*0.227;
            if (rr > 0.961) { blade = rim*0.394; }
            var circle: f32 = abs(fract(13.41*r)-0.5)/13.41;
            var spoke: f32 = r*abs(sin(6.0*theta))/6.0;
            var cage: f32 = min(circle,spoke-0.004);
            var wire: f32 = 1.0-smoothstep(0.003,0.0069,cage);
            var rod: vec3f = vec3f(0.016,0.021,0.027)+rim*(0.091+1.019*rainDrop+0.251*bell((cage-0.003)*741.0));
            steel = mix(blade,rod,wire);
            if (r < 0.132) { steel = rod+rim*(0.193+bell((r-0.11)*177.0)); }
        }
        hit = vec4f(steel,z);
    }
    var radial: vec3f = p-n*dp;
    var secant: vec3f = d-n*ds;
    var len: f32 = max(0.0001,dot(secant,secant));
    var foot: f32 = -dot(radial,secant)/len;
    var nearest: vec3f = radial+foot*secant;
    var gap: f32 = sq(1.109)-dot(nearest,nearest);
    if (gap > 0.0) {
        var depth: f32 = foot-sqrt(gap/len);
        var h: f32 = dp+depth*ds;
        if (h < 0.0 && depth > 0.0 && depth < hit.a) {
            var m: vec3f = normalize(radial+depth*secant);
            var bead: f32 = noise2((eye+d*depth).xy*113.7);
            var rib: f32 = bell((fract(h*6.17)-0.21)*17.43);
            var steel: vec3f = vec3f(0.021,0.047,0.079)*(0.166+0.86*bead);
            steel += vec3f(1.29,0.031,0.181)*pow(sat(m.x),8.0)*sq(bead);
            hit = vec4f(steel*(0.537+1.146*rib),depth);
        }
    }
    for (var i: i32 = 0; i < 4; i++) {
        var j: f32 = f32(i);
        var radius: f32 = 0.113-0.03*j;
        var start: vec3f = vec3f(-1.281+0.237*j,0.184-0.021*j,0.841);
        var end: vec3f = vec3f(start.x,start.y,2.93+0.146*j);
        var depth: f32 = min(thread(eye,d,start,end,radius),thread(eye,d,end,end-vec3f(1.991,0.0,0.0),radius));
        if (depth < hit.a) {
            var point: vec3f = eye+depth*d;
            var wave: f32 = (point.x-start.x)/radius;
            if (point.x < end.x-radius) { wave = (point.z-end.z)/radius; }
            var h: f32 = point.z;
            if (point.x < end.x-radius) { h = point.x; }
            var groove: f32 = abs(fract(h*1.396)-0.5);
            var band: f32 = 0.13+0.63*smoothstep(0.081,0.126,groove)+bell((groove-0.041)*113.0);
            wave += 0.067*(noise2(point.xz*141.41)-0.5);
            var shine: vec3f = vec3f(1.741,0.031,0.283)*bell((wave+0.571)*9.381)+vec3f(0.039,0.561,0.971)*bell((wave-0.411)*7.14);
            hit = vec4f((vec3f(0.012,0.026,0.039)+shine*uniforms.neon+0.34*vec3f(pow(noise2(point.xz*153.1),4.0)))*band,depth);
        }
    }
    return hit;
}

fn draw(uv: vec2f) -> vec4f {
    var eye: vec3f = camera();
    var ray: vec3f = viewRay(uv);
    var t: f32 = tau();
    var hit: vec4f = platform(eye,ray,t);
    if (hit.a > 991.0) {
        hit = skyline(eye,ray,t);
        hit = viaduct(eye,ray,hit,t);
        hit = serviceDecks(eye,ray,hit,t);
        hit = wire(eye,ray,hit);
        hit = tram(eye,ray,hit,t);
    }
    hit = exhaust(eye,ray,hit,t);
    if (ray.x < -0.137) {
        var pos: vec2f = eye.xy+ray.xy*((2.01-eye.z)/ray.z);
        var q: vec2f = pos-vec2f(-2.497,0.99);
        var smoke: f32 = smoothstep(0.07,0.56,q.y)*(1.0-smoothstep(1.07,2.76,q.y))*bell(1.83*(q.x+0.18*q.y));
        if (smoke > 0.001) {
            var scroll: vec2f = vec2f(0.16*cos(t),0.83*sin(t));
            var w: f32 = fbm(q*1.77+scroll);
            var mist: f32 = fbm(q*4.17+vec2f(2.31*w)+scroll);
            var fade: f32 = smoothstep(1.571,3.85,hit.a);
            hit = vec4f(hit.rgb+vec3f(2.137,0.123,0.571)*sq(mist)*smoke*uniforms.vapor*fade,hit.a);
        }
    }
    return hit;
}

@fragment
fn main(@location(0) uv: vec2f) -> @location(0) vec4f {
    return draw(vec2f(uv.x,1.0-uv.y));
}
