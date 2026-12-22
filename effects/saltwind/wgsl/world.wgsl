// SPDX-FileCopyrightText: 2026 Noise Factor LLC
// SPDX-License-Identifier: MIT

struct Uniforms {
    resolution: vec2f,
    time: f32,
    travel: f32,
    approach: f32,
    altitude: f32,
    sunlight: f32,
    flowers: f32,
    wind: f32,
    clouds: f32,
    chop: f32,
}
@group(0) @binding(0) var<uniform> uniforms: Uniforms;
@group(0) @binding(1) var townTex: texture_2d<f32>;
@group(0) @binding(2) var shadeTex: texture_2d<f32>;
@group(0) @binding(3) var contactTex: texture_2d<f32>;
@group(0) @binding(4) var sprigBinsTex: texture_2d<f32>;
@group(0) @binding(5) var sprigsTex: texture_2d<f32>;
@group(0) @binding(6) var sectorsTex: texture_2d<f32>;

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

fn wave() -> f32 { return 6.28318530718*fract(uniforms.time); }
fn gauss(x: f32) -> f32 { return exp(-x*x); }
fn camera() -> vec3f {
    var t: f32 = wave();
    return vec3f(0.791*(uniforms.travel-0.5)+0.121*sin(2.0*t),1.761+0.41*(uniforms.altitude-0.5)-0.17*(uniforms.approach-0.5),1.57*(uniforms.approach-0.5)-0.621);
}
fn viewRay(uv: vec2f) -> vec3f {
    var film: vec2f = (uv-vec2f(0.5))*uniforms.resolution/min(uniforms.resolution.y,1.31*uniforms.resolution.x);
    var narrow: f32 = 1.0-smoothstep(0.7,1.47,uniforms.resolution.x/uniforms.resolution.y);
    var t: f32 = wave();
    var p: vec2f = turn(film,0.009*cos(2.0*t));
    var yz: vec2f = turn(vec2f(p.y,0.913-0.071*narrow),0.052+0.033*sin(t-0.9)-0.063*narrow);
    var xz: vec2f = turn(vec2f(p.x,yz.y),0.227+0.033*cos(t)+0.051*sin(2.0*t)-0.101*narrow);
    return normalize(vec3f(xz.x,yz.x,xz.y));
}
fn windmill(k: i32) -> vec3f {
    if (k==0) { return vec3f(0.079,0.23,14.31); }
    if (k==1) { return vec3f(-7.71,-0.51,26.71); }
    return vec3f(-21.17,-1.17,41.17);
}
fn sunshine() -> vec3f { return normalize(vec3f(-0.871,0.713,-0.239)); }
fn side(z: f32) -> f32 { return -2.91-0.591*z+0.971*sin(0.391*z); }

fn millShade(p: vec3f, j: i32) -> f32 {
    var id: f32 = f32(j);
    var yaw: f32 = 0.731+0.085*sin(id*3.71);
    var axis: vec3f = vec3f(-sin(yaw),0.0,-cos(yaw));
    var across: vec3f = vec3f(cos(yaw),0.0,-sin(yaw));
    var hub: vec3f = windmill(j)+vec3f(0.0,3.691,0.0)+2.41*axis;
    var sun: vec3f = sunshine();
    var depth: f32 = dot(hub-p,axis)/dot(sun,axis);
    if (depth<=0.0) { return 1.0; }
    var r: vec3f = p+depth*sun-hub;
    var t: f32 = wave();
    var angle: f32 = (1.0+step(0.5,id))*t+0.47*id+0.891*uniforms.wind+0.113*sin(t*3.0+id);
    var u: vec2f = turn(vec2f(dot(r,across),r.y)/3.091,-angle);
    if (length(u)>1.037) { return 1.0; }
    if (length(u)<0.057) { return 0.11; }
    var sector: f32 = floor(atan2(u.y,u.x)/0.523598776);
    var v: vec2f = turn(u,-sector*0.523598776);
    var spar: f32 = min(v.y,0.5*v.x-0.8660254*v.y);
    var panel: f32 = min(v.y-0.011,0.339*(v.x-0.117)-v.y-0.031);
    var edge: f32 = min(panel,0.891-v.x-0.26794919*v.y);
    return 1.0-0.73*max(smoothstep(-0.011,0.011,edge),1.0-smoothstep(0.0,0.019,spar));
}

fn portal(xy: vec2f) -> f32 {
    var door: f32 = length(vec2f(xy.x+0.117,max(0.0,xy.y-1.37)))-0.59;
    var glass: f32 = max(abs(xy.x-1.349)-0.397,abs(xy.y-1.317)-0.591);
    return max(min(door,glass),-xy.y);
}

fn pottery(p: vec3f) -> f32 {
    var radial: f32 = length(p.xz);
    var y: f32 = p.y;
    var r: f32 = 0.111+0.089*sqrt(sat(1.0-sq((y+0.041)/0.371)));
    r -= 0.071*smoothstep(0.131,0.271,y);
    var jar: f32 = max(radial-r,max(-y-0.377,y-0.339));
    jar = max(jar,min(0.079-radial,y-0.191));
    var lip: f32 = length(vec2f(radial-0.091,y-0.337))-0.023;
    var ear: vec2f = turn(p.xz,0.571);
    var loopRing: f32 = length(vec2f(length(vec2f(abs(ear.y)-0.179,p.y-0.179))-0.077,ear.x))-0.019;
    return min(loopRing,min(lip,jar));
}

// The drum, thatched roof and pots use the same clipped conic section.
fn section(start: vec3f, dir: vec3f, extent: vec3f, taper: f32, top: f32) -> f32 {
    var h: f32 = 0.5*(1.0+start.y/extent.y);
    var r: f32 = extent.x*(1.0-taper*h);
    var dr: f32 = -0.5*extent.x*taper*dir.y/extent.y;
    var a: f32 = dot(dir.xz,dir.xz)-dr*dr;
    var b: f32 = dot(start.xz,dir.xz)-r*dr;
    var c: f32 = dot(start.xz,start.xz)-r*r;
    var disc: f32 = b*b-a*c;
    if (disc<0.0) { return 1000.0; }
    var t: f32 = c/(-b+sqrt(disc)+0.0000001);
    if (t<top-0.0001) {
        var p: vec3f = start+top*dir;
        var cap: f32 = r+top*dr;
        if (dot(p.xz,p.xz)>cap*cap) { return 1000.0; }
        return top;
    }
    return t;
}
// Split a stratum with oblique joints and a battered crown.
// Each opposing plane pair narrows the same ray interval.
fn cragFrame(p: vec3f, key: f32) -> vec3f {
    var q: vec2f = turn(p.xz,0.309+key*3.19);
    return vec3f(q.x+p.y*(key-0.47)*0.38,p.y+0.131*q.x-0.097*q.y,q.y+p.y*0.12);
}
fn joints(h: vec3f) -> vec3f {
    return vec3f(h.x*0.57+h.z,h.x-h.z*0.659,h.y+0.17*h.z+0.231*h.x);
}
fn facets(p: vec3f, d: vec3f, e: vec3f, span: vec2f) -> vec2f {
    var inv: vec3f = (2.0*step(vec3f(0.0),d)-vec3f(1.0))/max(abs(d),vec3f(0.000001));
    var a: vec3f = (-e-p)*inv;
    var b: vec3f = (e-p)*inv;
    var lo: vec3f = min(a,b);
    var hi: vec3f = max(a,b);
    return vec2f(max(span.x,max(max(lo.x,lo.y),lo.z)),min(span.y,min(min(hi.x,hi.y),hi.z)));
}
fn cut(p: vec3f, key: f32) -> f32 {
    var a: vec3f = cragFrame(p,key);
    var b: vec3f = max(abs(a)-vec3f(0.673,0.949,0.741),abs(joints(a))-vec3f(0.739,0.739,0.911));
    var q: vec3f = max(abs(p)-vec3f(1.0),b);
    var plane: f32 = max(max(q.x,q.y),q.z);
    // Fractures penetrate on intersecting bedding and cross-joint
    // planes. Neither noise projection runs along a cliff face.
    var r: vec3f = a*vec3f(3.71,6.19,3.27)+vec3f(31.91,4.41,17.23)*key;
    var band: f32 = noise2(r.xy+vec2f(0.43,-0.29)*r.z);
    var split: f32 = noise2(r.zy+vec2f(-0.83,0.37)*r.x+vec2f(band));
    var seam: f32 = abs(noise2(r.xz*1.73+vec2f(0.81,-0.97)*r.y+vec2f(0.79*split))-0.51);
    var wash: f32 = 0.11*band+0.081*split+0.119*(1.0-smoothstep(0.009,0.141,seam));
    return plane+wash+0.003;
}

fn crag(o: vec3f, d: vec3f, key: f32, span: vec2f) -> f32 {
    var a: vec3f = cragFrame(o,key);
    var b: vec3f = cragFrame(d,key);
    var h: vec2f = facets(a,b,vec3f(0.673,0.949,0.741),span);
    var j: vec2f = facets(joints(a),joints(b),vec3f(0.739,0.739,0.911),h);
    if (j.x>=j.y) { return span.y; }
    // Clip the convex hull first. Intersect the broken planes
    // inside it for both the camera ray and the sunlight.
    var t: f32 = j.x;
    var stepD: f32 = min((j.y-j.x)/14.0,0.047/max(0.000001,length(d)));
    for (var i: i32 = 0; i<72; i++) {
        var start: f32 = t;
        t += stepD;
        if (t>=j.y) { break; }
        if (cut(o+d*t,key)<=0.0) {
            for (var bisection: i32 = 0; bisection<4; bisection++) {
                var mid: f32 = (t+start)*0.5;
                if (cut(o+d*mid,key)>0.0) { start = mid; } else { t = mid; }
            }
            return t;
        }
    }
    return span.y;
}

fn grid(p: vec2f, width: f32) -> f32 {
    var f: vec2f = abs(fract(p)-vec2f(0.5));
    return smoothstep(0.5-width,0.5,max(f.x,f.y));
}
fn plaster(p: vec3f, n: vec3f, c: vec3f, v: f32, t: f32) -> vec3f {
    var uv: vec2f = p.xz+vec2f(p.y*0.71,p.y*1.91);
    var grit: f32 = noise2(uv*117.0);
    var pit: f32 = fbm(uv*16.71);
    var dirt: f32 = pow(sat(1.07-pit),7.31);
    var cavity: f32 = smoothstep(0.57,0.731,v);
    return c*(1.119-0.83*dirt-0.39*cavity+0.31*(grit-0.5)-0.11*pit);
}

fn trunk(id: f32, u: f32) -> vec3f {
    var root: f32 = 3.531+4.111*id;
    var z: f32 = root+0.113*sin(17.0*u+id)+0.391*u*u;
    var x: f32 = 1.077-0.171*u-0.11*cos(11.47*u+id);
    return vec3f(x,3.191*u-0.391-0.47*id,z);
}

fn branch(layer: f32, u: f32) -> vec3f {
    var t: f32 = wave();
    var id: f32 = max(0.0,floor(layer/8.0)-2.0);
    var az: f32 = layer*2.399+0.371*cos(t+layer*7.3);
    var h: f32 = 0.69+0.271*hashCell(vec2f(layer,73.0));
    var a: vec3f = trunk(id,h);
    var b: vec3f = vec3f(1.09+0.17*sin(az),2.831+0.43*sin(1.71*layer)-0.471*id,3.491+1.511*cos(az)+4.111*id);
    var curve: vec3f = vec3f(0.071*sin(az*3.1+u*5.1),0.13*cos(az+u*2.1),0.061*sin(az));
    return mix(a,b,u)+u*(1.0-u)*3.71*curve;
}

// Project the same wind-bent sprigs and bracts as the camera sees.
// Keep the window reveals, shutters and woody stems in the light path.
fn vineShadow(receiver: vec3f) -> f32 {
    var ray: vec3f = sunshine();
    var slope: vec2f = receiver.yz-receiver.x*ray.yz/ray.x;
    var tile: vec2i = vec2i(floor((slope+vec2f(0.5,1.0))*vec2f(10.0,2.5)));
    if (tile.x<0 || tile.x>=64 || tile.y<0 || tile.y>=48) { return 1.0; }
    tile.y += 48;
    var z: f32 = 2.731;
    var visibility: f32 = 1.0;
    var inv: vec3f = (2.0*step(vec3f(0.0),ray)-vec3f(1.0))/max(abs(ray),vec3f(0.000001));
    var occupied: vec2f = textureLoad(sectorsTex,tile,0).xy;
    var lowMask: u32 = u32(occupied.x);
    var highMask: u32 = u32(occupied.y);
    for (var groupIndex: i32 = 0; groupIndex<33; groupIndex++) {
        if ((lowMask|highMask)==0u) { break; }
        var g: i32 = 0;
        if (lowMask!=0u) {
            g = i32(bitcast<u32>(f32(lowMask & (~lowMask+1u)))>>23u)-127;
            lowMask &= lowMask-1u;
        } else {
            g = 17+i32(bitcast<u32>(f32(highMask & (~highMask+1u)))>>23u)-127;
            highMask &= highMask-1u;
        }
        var words: vec4f = textureLoad(sprigBinsTex,tile+vec2i(g*64,0),0);
        for (var i: i32 = 0; i<4; i++) {
            var bits: u32 = u32(words[i]);
            for (var j: i32 = 0; j<20; j++) {
                if (bits==0u) { break; }
                var k: i32 = g*80+20*i+i32(bitcast<u32>(f32(bits & (~bits+1u)))>>23u)-127;
                bits = bits & (bits-1u);
                var o: vec4f = textureLoad(sprigsTex,vec2i(k,0),0);
                var e: vec4f = textureLoad(sprigsTex,vec2i(k,1),0);
                if (g==8 && k<704) { continue; }
                o = vec4f(o.xyz+camera()-receiver,o.w);
                var dist: f32 = 0.0;
                var contact: f32 = 1.0;
                if (g<7 || g>=11) {
                    var pos: vec3f = o.xyz;
                    var size: f32 = min(e.x,min(e.y,e.z));
                    var a: f32 = e.w*81.11+0.12*sin(wave()+f32(k));
                    var lift: f32 = 1.47*fract(17.71*e.w)-0.41;
                    var stalk: vec3f = normalize(vec3f(cos(a),lift,sin(a)));
                    var right: vec3f = vec3f(-sin(a),0.0,cos(a));
                    var up: vec3f = cross(stalk,right);
                    var bloom: bool = o.w>0.47-0.21*(uniforms.flowers-0.57);
                    var gap: f32 = dot(stalk,ray);
                    if (abs(gap)<0.0001) { continue; }
                    dist = dot(stalk,pos)/gap;
                    if (dist>=z || dist<0.01) { continue; }
                    var rel: vec3f = (dist*ray-pos)/size;
                    var xy: vec2f = vec2f(dot(rel,right),dot(rel,up));
                    if (dot(xy,xy)>1.0) { continue; }
                    var uv: vec2f = xy;
                    var shape: f32 = abs(xy.y)*2.36+sq(xy.x);
                    if (bloom) {
                        var b: f32 = 0.0;
                        if (dot(xy,xy)>0.000001) { b = atan2(xy.y,xy.x); }
                        var sector: f32 = floor(0.5+b*0.477464829);
                        uv = turn(xy,-sector*2.094395102);
                        shape = sq((uv.x-0.422)*1.8)+sq(uv.y*3.31);
                    }
                    if (shape>1.0) { continue; }
                    contact = (1.0-smoothstep(0.63,1.0,shape))*(0.39+0.41*abs(gap));
                } else if (g==7 || g>=9) {
                    var id: f32 = floor(f32(k-560)/20.0);
                    var u: f32 = f32(k%20)*0.05;
                    var a: vec3f = trunk(id,u)-receiver;
                    var b: vec3f = trunk(id,u+0.05)-receiver;
                    var radius: f32 = 0.061-0.031*u;
                    if (g>=9) {
                        var layer: f32 = floor(f32(k-720)/4.0);
                        var w: f32 = 0.25*f32(k%4);
                        a = branch(layer,w)-receiver;
                        b = branch(layer,w+0.25)-receiver;
                        radius=0.021-0.011*w;
                    }
                    var dir: vec3f = b-a;
                    var axis: vec3f = dir-ray*dot(dir,ray);
                    var along: f32 = sat(-dot(a,axis)/max(0.00001,dot(axis,axis)));
                    var p: vec3f = mix(a,b,along);
                    var q: vec3f = ray*dot(ray,p)-p;
                    var disc: f32 = radius*radius-dot(q,q);
                    if (disc<0.0) { continue; }
                    dist = dot(ray,p)-sqrt(disc);
                    contact = 0.87*smoothstep(0.0,0.61,disc/(radius*radius));
                } else {
                    var lo: vec3f = (o.xyz-e.xyz)*inv;
                    var hi: vec3f = (o.xyz+e.xyz)*inv;
                    var entry: vec3f = min(lo,hi);
                    var leave: vec3f = max(lo,hi);
                    dist = max(entry.x,max(entry.y,entry.z));
                    if (dist>min(leave.x,min(leave.y,leave.z))) { continue; }
                }
                if (dist>=z || dist<=0.011) { continue; }
                visibility *= 1.0-contact;
                if (visibility<0.02) { return 0.0; }
            }
        }
    }
    return visibility;
}

fn shadeAt(p: vec3f, selfId: i32) -> f32 {
    var sun: vec3f = sunshine();
    var tile: vec2f = (p.yz-p.x*sun.yz/sun.x+vec2f(14.0,7.0))*vec2f(4.0,2.0);
    if (min(tile.x,tile.y)<0.0 || max(tile.x,tile.y)>95.99) { return 1.0; }
    var inv: vec3f = vec3f(1.0)/sun;
    var q: vec3f = p-camera();
    var visibility: f32 = 1.0;
    for (var sector: i32 = 0; sector<4; sector++) {
        var words: vec4f = textureLoad(shadeTex,vec2i(tile)+vec2i(96*sector,0),0);
        for (var i: i32 = 0; i<4; i++) {
            var bits: u32 = u32(words[i]);
            for (var j: i32 = 0; j<20; j++) {
                if (bits==0u) { break; }
                var k: i32 = 80*sector+20*i+i32(bitcast<u32>(f32(bits & (~bits+1u)))>>23u)-127;
                bits = bits & (bits-1u);
                if (k==selfId || (selfId>=30 && selfId<35 && ((k>=116 && k<136) || k>=304))) { continue; }
                var base: vec4f = textureLoad(townTex,vec2i(k,0),0);
                var e: vec3f = textureLoad(townTex,vec2i(k,1),0).xyz;
                var rel: vec3f = base.xyz-q;
                var a: vec3f = (rel-e)*inv;
                var b: vec3f = (rel+e)*inv;
                var low: vec3f = min(a,b);
                var high: vec3f = max(a,b);
                var t: f32 = max(0.011,max(low.x,max(low.y,low.z)));
                var endT: f32 = min(high.x,min(high.y,high.z));
                if (t>endT) { continue; }
                var kind: i32 = i32(base.w);
                if (kind==3 || kind==4) {
                    t = section(-rel,sun,e,mix(0.167,0.977,step(3.5,base.w)),t);
                    if (t>endT) { continue; }
                    visibility=0.0;
                } else if (kind==6) {
                    if (crag(-rel/e,sun/e,textureLoad(townTex,vec2i(k,1),0).w,vec2f(t,endT))<endT) { return 0.0; }
                } else if (kind==9 || kind==7 || kind==10) {
                    var d: vec3f = sun/e;
                    var start: vec3f = rel/e;
                    var s: f32 = dot(start,d)/dot(d,d);
                    var foot: vec3f = start-d*s;
                    var size: f32 = dot(foot,foot);
                    if (size>1.0 || s<0.0) { continue; }
                    if (kind==9) {
                        var mottling: f32 = noise2((foot.yz+vec2f(foot.x))*9.71+vec2f(0.17*sin(wave())));
                        size += 0.97*(mottling-0.31);
                    }
                    visibility *= smoothstep(0.47,1.0,size);
                } else {
                    visibility *= 1.0-smoothstep(0.0,0.027+0.037*t,endT-t);
                }
                if (visibility<0.017) { return 0.0; }
            }
        }
    }
    return visibility;
}
fn townColor(ray: vec3f, hit: vec2f) -> vec3f {
    var k: i32 = i32(hit.y);
    var core: vec4f = textureLoad(townTex,vec2i(k,0),0);
    var kind: i32 = i32(core.w);
    var data: vec4f = textureLoad(townTex,vec2i(k,1),0);
    var e: vec3f = data.xyz;
    var p: vec3f = camera()+ray*hit.x;
    var loc: vec3f = ray*hit.x-core.xyz;
    var unit: vec3f = loc/e;
    var margin: vec3f = e-abs(loc);
    var n: vec3f = normalize((2.0*step(vec3f(0.0),loc)-vec3f(1.0))*max(vec3f(0.057)-margin,vec3f(0.0))+vec3f(0.0000001));
    var base: vec3f = vec3f(1.0,0.941,0.831);
    var ao: f32 = 1.0;
    var shadow: f32 = 1.0;
    var q: vec2f = vec2f(p.x+p.z,p.y);
    var v: f32 = fbm((q+vec2f(0.711*p.z))*2.19);
    if (kind==0) {
        var uv: vec2f = p.xz*vec2f(1.491,1.81488)+vec2f(0.37*hit.y,0.31);
        uv += vec2f(0.171*v);
        var split: f32 = fbm(p.xz*13.731);
        uv += vec2f(0.13*split);
        var edge: f32 = grid(uv,0.044);
        var key: f32 = hashCell(floor(uv));
        base = mix(vec3f(0.24,0.21,0.17),vec3f(0.719,0.671,0.571),key);
        base *= 0.49+0.47*v+0.411*split;
        n = normalize(n+vec3f(0.31*(split-0.49),0.0,0.171*(v-0.5)));
        var tileP: vec2f = p.xz*3.371+vec2f(0.19,0.17);
        var slot: f32 = hashCell(floor(tileP));
        var petal: vec2f = turn(fract(tileP)-vec2f(0.49),slot*21.17);
        var mark: f32 = 1.0-smoothstep(0.103,0.139,length(petal*vec2f(1.71,0.91)));
        base = mix(base,vec3f(0.97,0.011,0.091),mark*smoothstep(0.39,0.81,slot)*smoothstep(-0.39,1.1,p.x));
        base = mix(base,vec3f(0.641,0.591,0.531),edge);
        ao *= 0.53+0.47*smoothstep(0.071,0.371,min(p.x+1.0,1.49-p.x));

    } else if (kind==1) {
        var blocks: vec2f = vec2f(p.z+0.87*p.x,p.y+0.091*v);
        if (n.y>0.57) { blocks = p.xz; }
        var courses: vec2f = blocks*vec2f(1.71,3.41);
        courses.x += floor(courses.y)*0.57;
        var joint: f32 = grid(courses+vec2f(0.19*fbm(blocks*9.71)),0.046);
        var worn: f32 = fbm(blocks*4.31);
        var mortar: f32 = smoothstep(0.29,0.67,worn-0.23*joint);
        base = mix(vec3f(0.49,0.349,0.217),base,mortar);
        n = normalize(n+0.219*vec3f(worn-0.57,joint-0.071,v-0.67));
        base *= 1.0-0.19*joint-0.23*pow(sat(v+0.19),4.71);
        ao *= 0.61+0.39*smoothstep(-1.0,0.631,loc.y);
    } else if (kind==2 || kind==3) {
        if (kind==3) {
            n = normalize(vec3f(loc.x,0.113,loc.z));
            ao *= 1.0-0.41*smoothstep(0.831,1.0,unit.y);
        }
        if (n.y<0.5 || (k>=30 && k<35 && loc.x+e.x<0.25)) {
            var x: f32 = loc.x;
            if (abs(n.x)>0.57 || (k>=30 && k<35 && loc.x+e.x<0.25)) { x=loc.z; }
            var y: f32 = loc.y+1.89;
            if (kind==2) { y = loc.y-e.y+2.777; }
            if (k>=30 && k<35) { y=p.y+0.31+0.37*f32(k-30); }
            var wood: f32 = noise2(vec2f(x*61.0,y*3.917));
            var door: f32 = length(vec2f(x+0.117,max(0.0,y-1.371)))-0.591;
            var windowD: f32 = max(abs(x-1.349)-0.397,abs(y-1.317)-0.591);
            var inset: f32 = min(door,windowD);
            var depth: f32 = loc.x+e.x;
            var arch: bool = k>=30 && k<35;
            var recess: f32 = 0.241;
            if (x>0.87) { recess = 0.064; }
            var reveal: bool = arch && depth>0.0001 && depth<recess-0.0001;
            if (reveal) {
                var xy: vec2f = vec2f(x,y);
                var h: vec2f = vec2f(0.0041,0.0);
                n = normalize(vec3f(-0.017,portal(xy-h.yx)-portal(xy+h.yx),portal(xy-h)-portal(xy+h))*vec3f(0.019,1.0,1.0));
                ao *= 1.0-0.43*smoothstep(0.0,0.241,depth);
            } else if (inset<0.0 && y>0.0) {
                if (arch) { n=vec3f(-1.0,0.0,0.0); }
                if (arch && portal(vec2f(x,y)+sunshine().zy*(recess/abs(sunshine().x)))>0.0) { shadow=0.0; }
                base = vec3f(0.023,0.191,0.411)*(0.59+0.571*wood);
                var stripe: f32 = fract((x+0.117)*8.47);
                var groove: f32 = smoothstep(0.03,0.079,stripe);
                base *= 0.17+0.83*groove;
                base += vec3f(0.117,0.219,0.379)*(1.0-smoothstep(0.071,0.19,stripe))*groove;
                var scar: f32 = fbm(vec2f(x*36.0,y*11.0));
                base = mix(base,vec3f(0.43,0.331,0.211),smoothstep(0.68,0.79,scar)*wood);
                if (door<0.0) {
                    var fitting: f32 = length(vec2f(x+0.479,y-0.819));
                    if (abs(fitting-0.069)<0.013 || length(vec2f(x+0.479,y-0.891))<0.031) {
                        base=vec3f(0.111,0.063,0.023)*(0.59+2.71*step(0.069,fitting));
                    }
                }
                if (windowD<0.0) {
                    var pane: vec2f = vec2f(x-1.349,y-1.317);
                    var dist: vec2f = abs(pane);
                    var muntin: f32 = min(dist.x-0.028,abs(dist.y-0.193)-0.023);
                    var frame: f32 = min(-windowD-0.037,muntin);
                    var reflected: vec3f = reflect(ray,n);
                    var horizon: f32 = smoothstep(-0.12,0.13,reflected.y+0.159*reflected.z);
                    var glass: vec3f = mix(vec3f(0.009,0.021,0.031),vec3f(0.086,0.19,0.31),horizon);
                    glass *= (0.27+0.63*wood+0.43*sq(1.0-abs(dot(ray,n))));
                    glass += vec3f(0.037,0.039,0.041)*(1.0-smoothstep(0.01,0.11,abs(pane.x-0.18*pane.y+0.13)));
                    base = mix(vec3f(0.271,0.431,0.571)*(0.79+wood),glass,smoothstep(0.0,0.009,frame));
                    base *= 0.53+0.47*smoothstep(-0.019,0.033,abs(frame));
                }
                ao *= 0.39+0.611*smoothstep(0.019,0.111,-inset);
            }
            if (inset>=0.0 && inset<0.131) { base *= 1.11; }
            ao *= 0.411+0.589*smoothstep(-0.21,0.571,y);
        }
    } else if (kind==4) {
        n = normalize(vec3f(loc.x,max(0.01,length(loc.xz))*1.431,loc.z));
        var rad: vec2f = loc.xz/max(0.0001,length(loc.xz));
        var stubble: f32 = 0.61*noise2(rad*211.0)+0.39*noise2(rad*83.0+vec2f(0.42*p.y));
        n = normalize(n+vec3f(stubble-0.5,stubble-0.5,0.0)*0.391);
        var straw: f32 = sat(0.19+0.77*stubble+0.34*v);
        var line: f32 = fract(4.1*loc.y+0.13*v);
        base = vec3f(0.31,0.159,0.061)*straw*(0.31+0.69*smoothstep(0.0,0.19,line));
    } else if (kind==5) {
        var uv: vec2f = q*vec2f(1.917,3.419);
        uv.x += floor(uv.y)*0.431;
        var block: f32 = grid(uv+vec2f(v*0.21),0.11);
        base = vec3f(0.61,0.47,0.331)*(0.33+0.61*v+0.37*hashCell(floor(uv))+0.411*block);
    } else if (kind==6) {
        var d: vec3f = vec3f(0.0091,0.0,0.0);
        n = normalize(vec3f(cut(unit+d,data.w)-cut(unit-d,data.w),cut(unit+d.yxz,data.w)-cut(unit-d.yxz,data.w),cut(unit+d.zyx,data.w)-cut(unit-d.zyx,data.w))/e+vec3f(0.000001));
        var slope: vec2f = p.xz+p.y*vec2f(0.637,0.431);
        var ledge: vec2f = p.zy+vec2f(0.78,-0.21)*p.x;
        var block: f32 = fbm(ledge*vec2f(2.71,3.13));
        var grit: f32 = fbm(slope*vec2f(9.31,17.31)+vec2f(1.19*block));
        var chips: f32 = noise2(ledge*vec2f(91.7,83.1));
        var flake: f32 = noise2(slope*vec2f(103.1,71.7));
        var vein: f32 = abs(fract(ledge.y*2.71+1.91*block+0.37*grit)-0.5);
        var cleft: f32 = smoothstep(0.009,0.137,vein);
        var tone: f32 = sat(0.91*block-0.191+0.51*grit);
        var wetLine: f32 = smoothstep(-6.93,-5.83,p.y+block*0.73);
        base = mix(vec3f(0.054,0.048,0.059),vec3f(0.461,0.351,0.299),tone);
        base *= (0.49+0.51*cleft)*(0.18+0.79*grit+0.47*flake+0.31*chips);
        base *= 0.39+0.61*wetLine;
        var lichen: f32 = smoothstep(0.54,0.71,block*0.51+0.31*grit+0.171*chips);
        base = mix(base,vec3f(0.157,0.153,0.039)*(0.197+1.13*flake),lichen*wetLine*sat(n.y));
        var coreN: vec3f = n;
        n = normalize(n+1.17*vec3f(0.64*grit+0.36*chips-0.49,0.57*flake+0.43*block-0.47,0.6*chips+0.4*grit-0.51));
        var overhang: f32 = cut(unit+0.18*coreN/e,data.w);
        ao *= 0.43+0.57*smoothstep(0.0,0.11,overhang);
        for (var kSun: i32 = 1; kSun<=4; kSun++) {
            var z: f32 = f32(kSun);
            var clearance: f32 = cut(unit+(0.018*coreN+0.043*z*z*sunshine())/e,data.w);
            shadow = min(shadow,0.131+0.869*smoothstep(-0.011,0.021,clearance));
        }
    } else if (kind==10) {
        n = normalize(vec3f(0.0,unit.y/e.y,unit.z/e.z)+vec3f(0.000001));
        if (abs(unit.x)>0.999) { n = vec3f(2.0*step(0.0,unit.x)-1.0,0.0,0.0); }
        base = mix(vec3f(0.031,0.21,0.61),base,step(0.367,data.w));
        base *= 0.69+0.33*v;
    } else if (kind==7) {
        var h: vec3f = vec3f(0.0031,0.0,0.0);
        n = normalize(vec3f(pottery(loc+h)-pottery(loc-h),pottery(loc+h.yxz)-pottery(loc-h.yxz),pottery(loc+h.zyx)-pottery(loc-h.zyx))+vec3f(0.000001));
        ao *= smoothstep(-0.01,0.23,length(loc.xz)+0.19*(1.0-unit.y));
        var weather: f32 = fbm(vec2f(q.x*11.17,q.y*11.17));
        var wear: f32 = smoothstep(0.61,0.79,weather-0.311*unit.y);
        base = mix(vec3f(0.491,0.149,0.031)*(0.51+0.79*v),vec3f(0.71,0.53,0.39),wear*0.691);
        if (n.y< -0.71 && loc.y>0.19) { ao*=0.31; }
        base *= 0.939+0.061*sin(p.y*149.31);
    } else if (kind==8) {
        base = vec3f(0.189,0.097,0.047)*(0.57+0.631*fbm(vec2f(13.71*p.y,p.x-p.z)));
    } else if (kind==9) {
        var foliage: vec2f = vec2f(loc.z-loc.x*0.97,loc.y+0.31*loc.z);
        var leaf: f32 = noise2(foliage*31.71);
        var split: f32 = noise2(foliage*13.3);
        var vein: f32 = noise2(foliage*vec2f(67.0,49.0));
        var head: f32 = fbm(foliage*7.31)+0.39*split-0.191;
        var blossom: f32 = smoothstep(0.457,0.571,head+0.31*(uniforms.flowers-0.5));
        if (k>=304) { blossom = 0.0; }
        n = normalize(unit/e+vec3f(leaf-0.41,0.39*sin(leaf*21.0),leaf-0.57));
        base = mix(vec3f(0.091,0.127,0.017),vec3f(1.61,0.013,0.31),blossom);
        base *= sq(0.31+leaf)*sq(0.391+split)*1.431;
        base += vec3f(0.17,0.031,0.051)*vein*leaf;
        ao *= 0.39+0.61*sat(length(unit));
    }
    base = plaster(p,n,base,v,hit.x);
    if (kind==1 || kind==2 || kind==3 || kind==5) {
        var proj: vec2f = vec2f(p.x*0.971-p.z,p.y+0.57*p.z*abs(n.y));
        var patina: f32 = fbm(proj*11.917);
        var chipped: f32 = fbm(proj*3.791+vec2f(0.81*patina));
        var grime: f32 = 1.0-smoothstep(0.0,0.91,p.y+0.131*p.z);
        var pits: f32 = smoothstep(0.631,0.771,chipped+0.049*grime)*0.731;
        base = mix(base,vec3f(0.391,0.291,0.191)*sq(0.431+patina),pits);
        var rim: f32 = smoothstep(0.661,0.731,chipped+0.073*grime);
        base *= 1.0+0.27*(rim-pits)-0.071*grime;
        var grain: f32 = noise2(proj*137.71);
        n = normalize(n+vec3f(patina-0.5,grain-0.5,chipped-0.5)*(0.171+0.39*pits));
    }
    if (kind==3) {
        var seam: f32 = noise2(vec2f(2.73*(p.x+p.z),p.y*9.0));
        var wear: f32 = fbm(vec2f((p.x-p.z)*2.41,p.y*3.51))+0.31*(v-0.49);
        var flake: f32 = smoothstep(0.591,0.73,wear+0.19*(seam-0.53));
        base *= 1.0-0.57*flake;
        var gauge: f32 = abs(loc.y-1.421);
        var notch: f32 = max(gauge-0.241,abs(loc.x+0.43)-0.17);
        if (notch<0.061 && loc.z<0.0) {
            base = mix(vec3f(0.017,0.029,0.047),vec3f(0.391,0.231,0.121),smoothstep(-0.057,-0.031,notch));
        }
    }
    if (kind==3 || kind==4) { shadow *= millShade(p,(k-35)/2); }
    if (kind==5) { shadow *= millShade(p,k-41); }
    if (kind==0 && p.z>8.311 && p.z<11.73) {
        var slat: f32 = fract((p.z-0.781)*7.31);
        shadow *= 0.411+0.589*smoothstep(0.731,0.91,slat);
        ao *= 0.61+0.391*smoothstep(8.39,10.41,p.z);
    }
    var lambert: f32 = sat(dot(n,sunshine()));
    if (lambert>0.0) { shadow *= shadeAt(p,k); }
    if (k>=30 && k<35 && lambert>0.0) { shadow *= vineShadow(p); }
    if (kind==0) { shadow = 0.091+0.909*shadow; }
    var sun: vec3f = vec3f(2.47,1.711,1.117)*lambert*shadow*(0.571+0.71*uniforms.sunlight);
    var ambient: vec3f = vec3f(0.131,0.191,0.341)*(0.79+0.39*n.y);
    var bounce: vec3f = vec3f(0.157,0.101,0.061)*(1.0-sat(n.y));
    var c: vec3f = base*(sun+ambient+bounce)*ao;
    return mix(c,vec3f(0.677,0.591,0.531),1.0-exp(-0.0081*max(0.0,hit.x-4.0)));
}

// Sunlit lateen rigs rock with the swell. Hull, gunwale, mast, booms
// and canvas are intersected in the same rolling local frame.
fn rollBoat(p: vec3f, angle: f32) -> vec3f {
    var u: vec2f = turn(p.xz,-0.391);
    return vec3f(turn(vec2f(u.x,p.y),angle),u.y);
}
fn flotilla(eye: vec3f, ray: vec3f, seaColor: vec4f) -> vec4f {
    var c: vec4f = seaColor;
    var t: f32 = wave();
    for (var k: i32 = 0; k<3; k++) {
        var id: f32 = f32(k);
        var origin: vec3f = vec3f(-32.41,-7.013,30.317);
        if (k==1) { origin=vec3f(-59.91,-7.01,64.13); }
        if (k==2) { origin=vec3f(-91.77,-7.01,130.019); }
        var wobble: f32 = sin(t*4.0+id*13.7);
        origin += vec3f(2.47*cos(t+id),0.139*wobble,1.711*sin(t+id));
        var proj: f32 = dot(ray,origin-eye);
        if (proj>c.a+6.71 || length(origin-eye-ray*proj)>7.11) { continue; }
        var angle: f32 = 0.049*wobble+0.031*sin(t*3.0+id);
        var scale: f32 = 0.91+0.119*cos(3.81*id);
        var a: vec3f = rollBoat(eye-origin,angle)/scale;
        var b: vec3f = rollBoat(ray,angle)/scale;
        if (abs(b.z)<0.01) { continue; }
        var z: f32 = -a.z/b.z;
        for (var s: i32 = 0; s<3; s++) {
            var p: vec3f = a+b*z;
            var kx: f32 = sat((p.x+1.01)*0.337);
            var ky: f32 = sat((p.y-0.83)*0.221);
            var windage: f32 = kx*0.391+0.611*sin(3.14159*kx)*(1.0-ky);
            z = -(a.z+windage)/b.z;
        }
        var local: vec3f = a+b*z;
        var u: vec2f = local.xy;
        var halyard: f32 = 0.011+z*0.000141;
        var along: f32 = sat((u.y-0.871)*0.223);
        var corner: f32 = 2.719*(1.0-along);
        var foot: f32 = u.y-0.819-0.077*u.x;
        var margin: f32 = min(foot,min(u.x+0.911-0.391*along,corner-u.x-0.911));
        margin = max(margin,min(foot,min(-u.x-1.11,0.67*corner+u.x+1.11)));
        var tag: f32 = min(abs(u.x+1.0)-0.073,abs(foot)-0.051);
        var cable: f32 = min(abs(u.x+0.971-3.811*(1.0-along)),abs(u.x+0.971+2.311*(1.0-along)));
        if (u.y>0.031 && u.y<5.53 && abs(u.x)<3.11 && z<c.a) {
            if (margin>0.0) {
                var cloth: vec3f = vec3f(1.73,1.21,0.719)*(0.491+0.431*sat((u.x+1.0)*0.37)+0.071*cos(u.x*11.3+3.1*along));
                var seam: f32 = 1.0-smoothstep(0.019,0.119,margin);
                cloth *= 1.0-0.39*seam;
                c = vec4f(cloth,z);
            } else if (tag<0.0 || cable<halyard) {
                c = vec4f(0.131,0.049,0.017,z);
            }
        }
        var size: vec3f = vec3f(3.71,1.57,1.093);
        var lens: vec3f = (a-vec3f(0.0,0.917,0.0))/size;
        var axis: vec3f = b/size;
        var mid: f32 = -dot(lens,axis)/dot(axis,axis);
        var footHull: vec3f = lens+axis*mid;
        var disc: f32 = (1.0-dot(footHull,footHull))/dot(axis,axis);
        if (disc<0.0) { continue; }
        var hullZ: f32 = mid-sqrt(disc);
        var hull: vec3f = a+b*hullZ;
        var side: f32 = hull.x/3.71;
        var curveH: f32 = 0.511+0.317*sq(side);
        if (hull.y>curveH && b.y< -0.001) {
            var dz: f32 = (curveH-a.y)/b.y;
            if (dz<=mid+sqrt(disc) && dz<c.a) {
                var plank: vec3f = a+b*dz;
                var deck: vec3f = vec3f(0.31,0.171,0.091);
                if (abs(plank.z)<0.79 && abs(plank.x)<2.913) { deck*=0.37; }
                c=vec4f(deck,dz);
            }
        }
        if (hullZ<c.a && abs(side)<1.0 && hull.y<curveH && hull.y> -0.49) {
            var paint: vec3f = vec3f(0.97,0.791,0.59)*(0.57+0.31*side);
            if (hull.y<0.071 || hull.y>curveH-0.109) { paint=vec3f(0.217,0.049,0.017); }
            paint *= 0.59+0.41*smoothstep(-0.211,0.41,hull.y);
            if (abs(hull.y+0.39*side-0.31)<0.017) { paint*=0.27; }
            c=vec4f(paint,hullZ);
        }
        var wallZ: f32 = -(a.z+0.631)/b.z;
        var wall: vec3f = a+b*wallZ;
        if (abs(wall.x-1.311)<0.77 && wall.y>0.39 && wall.y<1.217 && wallZ<c.a) {
            var cabin: vec3f = vec3f(1.31,1.13,0.97);
            if (wall.y>0.67 && wall.y<1.031 && abs(wall.x-1.311)<0.611) { cabin=vec3f(0.031,0.051,0.091); }
            if (wall.y>1.11) { cabin=vec3f(0.231,0.117,0.039); }
            c=vec4f(cabin,wallZ);
        }
    }
    return c;
}

fn sky(ray: vec3f) -> vec3f {
    var t: f32 = wave();
    var h: f32 = max(0.0,ray.y);
    var sun: f32 = gauss((ray.x+0.87)*4.3)*gauss(h*6.7);
    var horizon: vec3f = vec3f(0.971,1.01,1.13);
    var skyC: vec3f = mix(vec3f(0.019,0.34,0.871),horizon,exp(-14.3*h));
    skyC = mix(skyC,vec3f(0.004,0.089,0.371),smoothstep(0.06,0.47,h));
    skyC += vec3f(1.71,0.71,0.17)*sun*uniforms.sunlight;
    var q: vec2f = ray.xz/(0.19+h);
    var flow: vec2f = vec2f(0.16*cos(t),0.11*sin(t));
    var curl: f32 = fbm(q*1.871+flow);
    var brush: vec2f = turn(q+vec2f(0.18*curl,0.413*curl),0.37+0.26*noise2(q+flow));
    var cirrus: f32 = fbm(brush*vec2f(3.41,17.13)+flow);
    var feather: f32 = fbm(brush*vec2f(7.31,29.71)+vec2f(cirrus*0.391)-flow);
    var density: f32 = smoothstep(0.453,0.857,0.31*feather+0.69*cirrus)*smoothstep(0.37,0.733,curl)*smoothstep(0.011,0.11,h);
    skyC = mix(skyC,vec3f(1.71,1.49,1.41),sat(1.17*density*uniforms.clouds));
    if (h<0.104) {
        for (var i: i32 = 0; i<4; i++) {
            var k: f32 = f32(i);
            var loc: vec2f = ray.xz*(7.11+3.17*k)+vec2f(13.71*k);
            var hills: f32 = fbm(loc);
            var level: f32 = hills*0.113-0.021-0.017*k;
            var valleys: f32 = fbm(vec2f(loc.x*3.7+h*8.31,loc.y*3.19+h*81.0));
            var rock: vec3f = mix(vec3f(0.61,0.641,0.88),vec3f(0.079,0.11,0.23),k*0.31);
            rock = rock*(0.63+0.66*valleys)+vec3f(1.17,0.57,0.31)*sun*(0.79-0.16*k);
            rock += vec3f(0.191,0.151,0.13)*exp(-71.0*h);
            skyC = mix(skyC,rock,smoothstep(-0.001,0.001,level-ray.y));
        }
    }
    return skyC;
}

// Solve for a displaced sea surface. The amplitude tapers at grazing angles
// so the ray height is strictly decreasing relative to the swell.
fn swell(q: vec2f, t: f32) -> vec3f {
    var u: vec2f = vec2f(0.951,-0.337);
    var v: vec2f = vec2f(0.237,1.261);
    var w: vec2f = vec2f(1.441,1.097);
    var a: f32 = dot(q,u)+t*3.0;
    var b: f32 = dot(q,v)-t*4.0;
    var c: f32 = dot(q,w)+t*5.0;
    var h: f32 = 0.59*sin(a)+0.29*cos(b)+0.12*sin(c);
    var grad: vec2f = 0.59*cos(a)*u-0.29*sin(b)*v+0.12*cos(c)*w;
    return vec3f(h,grad);
}
fn amplitude(ray: vec3f) -> f32 {
    return min(0.154,0.54*max(0.0,-ray.y))*(0.41+0.59*uniforms.chop);
}

fn sea(p: vec3f, ray: vec3f, d: f32) -> vec3f {
    var t: f32 = wave();
    var q: vec2f = p.xz;
    var h: vec3f = amplitude(ray)*swell(q,t);
    var shore: f32 = side(q.y)-q.x-5.47;
    var drift: vec2f = vec2f(sin(t),cos(t));
    var choppy: f32 = noise2(q*vec2f(2.81,2.19)+drift*0.91);
    var detail: f32 = fbm(q*vec2f(3.15,5.61)+vec2f(choppy*0.31)+drift);
    var micro: f32 = noise2(q*vec2f(13.1,9.73)+vec2f(detail));
    var surf: f32 = detail+2.11*h.x;
    var slope: vec2f = -h.yz+(vec2f(detail-0.5,choppy+0.59*micro-0.795))*uniforms.chop*0.57;
    var n: vec3f = normalize(vec3f(slope.x,1.0,slope.y));
    var r: vec3f = reflect(ray,n);
    var blaze: f32 = pow(sat(dot(r,normalize(vec3f(-1.63,0.117,1.0)))),411.0);
    var dist: f32 = exp(-0.131*abs(shore));
    var water: vec3f = mix(vec3f(0.007,0.059,0.143),vec3f(0.009,0.39,0.41),dist);
    water *= 0.39+0.87*surf;
    water += vec3f(0.111,0.231,0.391)*sq(sat(r.y))*0.79;
    water += vec3f(3.79,2.071,1.131)*blaze*sq(micro+0.29);
    var line: f32 = shore+0.71*sin(0.71*q.y+2.0*t)+1.57*(detail-0.419);
    var crest: f32 = gauss(0.69*line)+0.81*gauss(1.561*(line-2.37+0.359*sin(t*3.0)));
    var breaking: f32 = smoothstep(0.64,0.99,0.851*surf+0.51*micro);
    var foam: f32 = sat(crest*(0.12+0.31*micro+0.91*breaking)+0.41*breaking*dist);
    water += vec3f(0.861,1.13,1.241)*foam;
    for (var i: i32 = 0; i<3; i++) {
        var ship: vec2f = vec2f(-32.41,30.317);
        if (i==1) { ship=vec2f(-59.91,64.13); }
        if (i==2) { ship=vec2f(-91.77,130.019); }
        ship += vec2f(2.47*cos(t+f32(i)),1.711*sin(t+f32(i)));
        var wake: vec2f = turn(p.xz-ship,-0.391);
        var reflected: f32 = gauss(wake.x*0.37)*gauss((wake.y+1.371)*0.47);
        water *= 1.0-0.811*reflected;
        var ring: f32 = length(wake*vec2f(0.291,0.731));
        water += vec3f(0.671,0.831,0.911)*gauss((ring-1.117+0.13*surf)*9.71)*micro;
    }
    return mix(water,vec3f(0.391,0.46,0.61),smoothstep(19.0,211.0,d)*0.871);
}
fn harbor(uv: vec2f) -> vec4f {
    var ray: vec3f = viewRay(uv);
    var eye: vec3f = camera();
    var firstHit: vec4f = textureLoad(contactTex,vec2i(uv*vec2f(textureDimensions(contactTex,0))),0);
    var d: f32 = firstHit.z;
    var hit: vec2f = firstHit.xy;
    if (hit.y>=0.0) { return vec4f(townColor(ray,hit),hit.x); }
    if (d<499.0) { return flotilla(eye,ray,vec4f(sea(eye+d*ray,ray,d),d)); }
    return vec4f(sky(ray),500.0);
}
fn draw(uv: vec2f) -> vec4f {
    return harbor(uv);
}

@fragment
fn main(@location(0) uv: vec2f) -> @location(0) vec4f {
    return draw(vec2f(uv.x,1.0-uv.y));
}
