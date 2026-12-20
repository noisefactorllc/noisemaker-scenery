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
@group(0) @binding(2) var binsTex: texture_2d<f32>;
@group(0) @binding(3) var shadeTex: texture_2d<f32>;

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
    return vec3f(0.63*(uniforms.travel-0.5)+0.077*sin(2.0*t),1.671+0.471*(uniforms.altitude-0.5)-0.17*(uniforms.approach-0.5),1.811*(uniforms.approach-0.5));
}
fn viewRay(uv: vec2f) -> vec3f {
    var film: vec2f = (uv-vec2f(0.5))*uniforms.resolution/min(uniforms.resolution.y,1.31*uniforms.resolution.x);
    var narrow: f32 = 1.0-smoothstep(0.7,1.47,uniforms.resolution.x/uniforms.resolution.y);
    var t: f32 = wave();
    var p: vec2f = turn(film,0.009*cos(2.0*t));
    var yz: vec2f = turn(vec2f(p.y,1.021-0.111*narrow),0.021+0.037*sin(t-0.9)-0.063*narrow);
    var xz: vec2f = turn(vec2f(p.x,yz.y),0.217+0.019*cos(t)+0.051*sin(2.0*t)-0.101*narrow);
    return normalize(vec3f(xz.x,yz.x,xz.y));
}
fn windmill(k: i32) -> vec3f {
    if (k==0) { return vec3f(-0.971,0.119,16.1); }
    if (k==1) { return vec3f(-9.131,-0.93,27.1); }
    return vec3f(-19.1,-2.47,40.1);
}
fn sunshine() -> vec3f { return normalize(vec3f(-0.831,0.479,-0.331)); }
fn side(z: f32) -> f32 { return -2.91-0.591*z+0.971*sin(0.391*z); }

fn millShade(p: vec3f, j: i32) -> f32 {
    var id: f32 = f32(j);
    var yaw: f32 = 0.673+0.119*sin(id*3.71);
    var axis: vec3f = vec3f(-sin(yaw),0.0,-cos(yaw));
    var across: vec3f = vec3f(cos(yaw),0.0,-sin(yaw));
    var hub: vec3f = windmill(j)+vec3f(0.0,3.691,0.0)+2.41*axis;
    var sun: vec3f = sunshine();
    var depth: f32 = dot(hub-p,axis)/dot(sun,axis);
    if (depth<=0.0) { return 1.0; }
    var r: vec3f = p+depth*sun-hub;
    var t: f32 = wave();
    var angle: f32 = (1.0+step(0.5,id))*t+0.47*id+0.891*uniforms.wind+0.113*sin(t*3.0+id);
    var u: vec2f = turn(vec2f(dot(r,across),r.y)/3.337,-angle);
    if (length(u)>1.037) { return 1.0; }
    if (length(u)<0.057) { return 0.11; }
    var sector: f32 = floor(atan2(u.y,u.x)/0.523598776);
    var v: vec2f = turn(u,-sector*0.523598776);
    var spar: f32 = min(v.y,0.5*v.x-0.8660254*v.y);
    var panel: f32 = min(v.y-0.011,0.419*(v.x-0.117)-v.y-0.031);
    var edge: f32 = min(panel,0.891-v.x-0.26794919*v.y);
    return 1.0-0.73*max(smoothstep(-0.011,0.011,edge),1.0-smoothstep(0.0,0.019,spar));
}

fn portal(xy: vec2f) -> f32 {
    var door: f32 = length(vec2f(xy.x+0.117,max(0.0,xy.y-1.37)))-0.59;
    var glass: f32 = max(abs(xy.x-1.349)-0.311,abs(xy.y-1.317)-0.591);
    return max(min(door,glass),-xy.y);
}
fn entry(origin: vec3f, ray: vec3f, front: f32, extent: vec3f) -> f32 {
    var p: vec3f = origin+ray*front;
    if (abs(p.x+extent.x)>0.002 || portal(p.zy)>=0.0) { return front; }
    var endT: f32 = front+0.241/max(0.00001,ray.x);
    if (portal((origin+ray*endT).zy)<=0.0) { return endT; }
    var lo: f32 = front;
    for (var j: i32 = 0; j < 9; j++) {
        var m: f32 = (lo+endT)*0.5;
        if (portal((origin+ray*m).zy)<0.0) { lo=m; } else { endT=m; }
    }
    return endT;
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
fn cluster(p: vec3f) -> f32 {
    var q: vec2f = p.yz*3.71+vec2f(1.97*p.x);
    var leaf: f32 = noise2(q*2.11);
    var tuft: f32 = noise2(q);
    return length(p)-0.53-0.37*(tuft-0.33)-0.159*leaf;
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
fn pickTown(ray: vec3f, bound: f32) -> vec2f {
    var q: vec2f = ray.xy/(abs(ray.xy)+vec2f(max(0.00001,ray.z)));
    var tile: vec2i = clamp(vec2i(floor((q+vec2f(1.0))*vec2f(56.0,36.0))),vec2i(0),vec2i(111,71));
    var hit: vec2f = vec2f(bound,-1.0);
    var inv: vec3f = vec3f(1.0)/(ray+vec3f(0.00000001));
    for (var sector: i32 = 0; sector<2; sector++) {
        var words: vec4f = textureLoad(binsTex,tile+vec2i(112*sector,0),0);
        for (var i: i32 = 0; i<4; i++) {
            var bits: u32 = u32(words[i]);
            for (var j: i32 = 0; j<20; j++) {
                if (bits==0u) { break; }
                var k: i32 = 80*sector+20*i+i32(bitcast<u32>(f32(bits & (~bits+1u)))>>23u)-127;
                bits = bits & (bits-1u);
                var base: vec4f = textureLoad(townTex,vec2i(k,0),0);
                var e: vec3f = textureLoad(townTex,vec2i(k,1),0).xyz;
                var a: vec3f = (base.xyz-e)*inv;
                var b: vec3f = (base.xyz+e)*inv;
                var low: vec3f = min(a,b);
                var high: vec3f = max(a,b);
                var t: f32 = max(low.x,max(low.y,low.z));
                var limit: f32 = min(hit.x,min(high.x,min(high.y,high.z)));
                if (t>=limit || t<0.001) { continue; }
                var kind: i32 = i32(base.w);
                if (k>=30 && k<35) {
                    var portalO: vec3f = vec3f(-base.x,camera().y+0.31+0.37*f32(k-30),-base.z);
                    t = entry(portalO,ray,t,e);
                } else if (kind==3 || kind==4) {
                    t = section(-base.xyz,ray,e,mix(0.167,0.977,step(3.5,base.w)),t);
                } else if (kind==9) {
                    var d: vec3f = ray/e;
                    var start: vec3f = base.xyz/e;
                    var r: f32 = 1.0/dot(d,d);
                    var middle: f32 = dot(start,d)*r;
                    var foot: vec3f = start-d*middle;
                    var h: f32 = 1.0-dot(foot,foot);
                    if (h<=0.0) { continue; }
                    t = middle-sqrt(h*r);
                    var hop: f32 = sqrt(h*r)*0.131;
                    for (var s: i32 = 0; s<10; s++) {
                        var sampleP: vec3f = d*t-start;
                        var f: f32 = cluster(sampleP);
                        if (f<0.0) { break; }
                        t += hop;
                        if (s==9 || t>=limit) { t=limit; break; }
                    }
                } else if (kind==7) {
                    for (var l: i32 = 0; l<27; l++) {
                        var pos: vec3f = t*ray-base.xyz;
                        var gap: f32 = pottery(pos);
                        if (gap<0.0017) { break; }
                        t += max(0.00121,gap*0.619);
                        if (t>=limit) { break; }
                        if (l==26) { t=limit; }
                    }
                } else if (kind==6) {
                    var dir: vec3f = ray/e;
                    var pos: vec3f = base.xyz/e;
                    var v: f32 = 1.0/dot(dir,dir);
                    var mid: f32 = dot(pos,dir)*v;
                    var foot: vec3f = pos-dir*mid;
                    var h: f32 = 1.0-dot(foot,foot);
                    if (h<=0.0) { continue; }
                    t = mid-sqrt(h*v);
                    {
                        var point: vec3f = (t*ray-base.xyz)/e;
                        var leaf: f32 = fbm(point.xy*7.71+vec2f(5.71*point.z));

                        t += (1.0-leaf)*sqrt(h*v)*0.31;
                    }
                }
                if (t<limit) { hit = vec2f(t,f32(k)); }
            }
        }
    }
    return hit;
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

fn shadeAt(p: vec3f, selfId: i32) -> f32 {
    var sun: vec3f = sunshine();
    var tile: vec2f = (p.yz-p.x*sun.yz/sun.x+vec2f(14.0,7.0))*vec2f(4.0,2.0);
    if (min(tile.x,tile.y)<0.0 || max(tile.x,tile.y)>95.99) { return 1.0; }
    var inv: vec3f = vec3f(1.0)/sun;
    var q: vec3f = p-camera();
    var visibility: f32 = 1.0;
    for (var sector: i32 = 0; sector<2; sector++) {
        var words: vec4f = textureLoad(shadeTex,vec2i(tile)+vec2i(96*sector,0),0);
        for (var i: i32 = 0; i<4; i++) {
            var bits: u32 = u32(words[i]);
            for (var j: i32 = 0; j<20; j++) {
                if (bits==0u) { break; }
                var k: i32 = 80*sector+20*i+i32(bitcast<u32>(f32(bits & (~bits+1u)))>>23u)-127;
                bits = bits & (bits-1u);
                if (k==selfId) { continue; }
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
                } else if (kind==9 || kind==7 || kind==6) {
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
    var n: vec3f = normalize(sign(loc)*max(vec3f(0.057)-margin,vec3f(0.0))+vec3f(1e-7));
    var base: vec3f = vec3f(1.0,0.941,0.831);
    var ao: f32 = 1.0;
    var shadow: f32 = 1.0;
    var q: vec2f = vec2f(p.x+p.z,p.y);
    var v: f32 = fbm((q+vec2f(0.711*p.z))*2.19);
    if (kind==0) {
        var uv: vec2f = p.xz*vec2f(1.731,1.81488)+vec2f(0.37*hit.y,0.31);
        uv += vec2f(0.101*v);
        var split: f32 = fbm(p.xz*13.731);
        uv += vec2f(0.071*split);
        var edge: f32 = grid(uv,0.091);
        var key: f32 = hashCell(floor(uv));
        base = mix(vec3f(0.143,0.117,0.101),vec3f(0.49,0.411,0.331),key);
        base *= 0.49+0.47*v+0.411*split;
        n = normalize(n+vec3f(0.31*(split-0.49),0.0,0.171*(v-0.5)));
        var tileP: vec2f = p.xz*3.371+vec2f(0.19,0.17);
        var slot: f32 = hashCell(floor(tileP));
        var petal: vec2f = turn(fract(tileP)-vec2f(0.49),slot*21.17);
        var mark: f32 = 1.0-smoothstep(0.091,0.111,length(petal*vec2f(1.71,0.91)));
        base = mix(base,vec3f(0.97,0.011,0.091),mark*smoothstep(0.49,0.911,slot)*smoothstep(-0.39,1.1,p.x));
        base = mix(base,vec3f(0.971,0.811,0.631),edge);
        ao *= 0.53+0.47*smoothstep(0.071,0.371,min(p.x+1.0,1.49-p.x));

    } else if (kind==1) {
        var joint: f32 = smoothstep(0.47,0.5,abs(fract(1.711*p.z+0.17*v)-0.5));
        base *= 1.0-0.31*joint-0.37*pow(sat(v+0.19),4.71);
        ao *= 0.61+0.39*smoothstep(-1.0,0.631,loc.y);
    } else if (kind==2 || kind==3) {
        if (kind==3) {
            n = normalize(vec3f(loc.x,0.113,loc.z));
            ao *= 1.0-0.41*smoothstep(0.831,1.0,unit.y);
        }
        if (n.y<0.5 || (k>=30 && k<35 && loc.x+e.x<0.25)) {
            var x: f32 = loc.x;
            if (abs(n.x)>0.57) { x=loc.z; }
            var y: f32 = loc.y+1.89;
            if (kind==2) { y = loc.y-e.y+2.777; }
            if (k>=30 && k<35) { y=p.y+0.31+0.37*f32(k-30); }
            var wood: f32 = noise2(vec2f(x*61.0,y*3.917));
            var door: f32 = length(vec2f(x+0.117,max(0.0,y-1.371)))-0.591;
            var windowD: f32 = max(abs(x-1.349)-0.311,abs(y-1.317)-0.591);
            var inset: f32 = min(door,windowD);
            var depth: f32 = loc.x+e.x;
            var arch: bool = k>=30 && k<35;
            var reveal: bool = arch && depth>0.0001 && depth<0.24;
            if (reveal) {
                var xy: vec2f = vec2f(x,y);
                var h: vec2f = vec2f(0.0041,0.0);
                n = normalize(vec3f(-0.017,portal(xy-h.yx)-portal(xy+h.yx),portal(xy-h)-portal(xy+h))*vec3f(0.019,1.0,1.0));
                ao *= 1.0-0.43*smoothstep(0.0,0.241,depth);
            } else if (inset<0.0 && y>0.0) {
                if (arch) { n=vec3f(-1.0,0.0,0.0); }
                if (windowD<0.0) { base *= 0.71; }
                if (arch && portal(vec2f(x,y)+sunshine().zy*(0.241/abs(sunshine().x)))>0.0) { shadow=0.0; }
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
                if (windowD<0.0) { base *= 0.49+0.51*step(0.83,fract(y*9.31)); }
                ao *= 0.39+0.611*smoothstep(0.019,0.111,-inset);
            }
            if (inset>=0.0 && inset<0.131) { base *= 1.11; }
            ao *= 0.411+0.589*smoothstep(-0.21,0.571,y);
        }
    } else if (kind==4) {
        n = normalize(vec3f(loc.x,max(0.01,length(loc.xz))*1.431,loc.z));
        var rad: vec2f = loc.xz/max(0.0001,length(loc.xz));
        var stubble: f32 = noise2(rad*211.0);
        n = normalize(n+vec3f(stubble-0.5,stubble-0.5,0.0)*0.391);
        var straw: f32 = sat(0.491+0.411*stubble+0.19*v);
        var line: f32 = fract(4.1*loc.y+0.13*v);
        base = vec3f(0.371,0.179,0.057)*straw*(0.31+0.69*smoothstep(0.0,0.19,line));
    } else if (kind==5) {
        var uv: vec2f = q*vec2f(1.917,3.419);
        uv.x += floor(uv.y)*0.431;
        var block: f32 = grid(uv+vec2f(v*0.21),0.11);
        base = vec3f(0.61,0.47,0.331)*(0.33+0.61*v+0.37*hashCell(floor(uv))+0.411*block);
    } else if (kind==6) {
        n = normalize(unit/e+vec3f(v-0.5,v-0.731,0.11));
        base = vec3f(0.31,0.241,0.217)*sq(v+0.39);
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
        base = vec3f(0.217,0.103,0.041);
    } else if (kind==9) {
        var foliage: vec2f = vec2f(loc.z-loc.x*0.97,loc.y+0.31*loc.z);
        var leaf: f32 = noise2(foliage*31.71);
        var split: f32 = noise2(foliage*13.3);
        var vein: f32 = noise2(foliage*vec2f(67.0,49.0));
        var head: f32 = fbm(foliage*7.31)+0.39*split-0.191;
        var blossom: f32 = smoothstep(0.457,0.571,head+0.31*(uniforms.flowers-0.5));
        n = normalize(unit/e+vec3f(leaf-0.41,0.39*sin(leaf*21.0),leaf-0.57));
        base = mix(vec3f(0.091,0.127,0.017),vec3f(1.013,0.011,0.147),blossom);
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
        var pits: f32 = smoothstep(0.689,0.791,chipped+0.049*grime)*0.731;
        base = mix(base,vec3f(0.419,0.291,0.179)*sq(0.391+patina),pits);
        var rim: f32 = smoothstep(0.661,0.731,chipped+0.073*grime);
        base *= 1.0+0.27*(rim-pits)-0.071*grime;
        var grain: f32 = noise2(proj*137.71);
        n = normalize(n+vec3f(patina-0.5,grain-0.5,chipped-0.5)*(0.171+0.39*pits));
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
    var sun: vec3f = vec3f(2.47,1.711,1.117)*lambert*shadow*(0.571+0.71*uniforms.sunlight);
    var ambient: vec3f = vec3f(0.137,0.199,0.349)*(0.79+0.39*n.y);
    var bounce: vec3f = vec3f(0.117,0.071,0.039)*(1.0-sat(n.y));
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
        var origin: vec3f = vec3f(-31.71,-7.013,29.317);
        if (k==1) { origin=vec3f(-59.91,-7.01,64.13); }
        if (k==2) { origin=vec3f(-91.77,-7.01,130.019); }
        var wobble: f32 = sin(t*4.0+id*13.7);
        origin += vec3f(2.47*cos(t+id),0.139*wobble,1.711*sin(t+id));
        var proj: f32 = dot(ray,origin-eye);
        if (proj>c.a+6.71 || length(origin-eye-ray*proj)>7.11) { continue; }
        var angle: f32 = 0.049*wobble+0.031*sin(t*3.0+id);
        var scale: f32 = 0.79+0.11*cos(3.81*id);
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
        if (k>0) { margin = max(margin,min(foot,min(-u.x-1.11,0.61*corner+u.x+1.11))); }
        var tag: f32 = min(abs(u.x+1.0)-0.073,abs(foot)-0.051);
        var cable: f32 = min(abs(u.x+0.971-3.811*(1.0-along)),abs(u.x+0.971+2.311*(1.0-along)));
        if (u.y>0.031 && u.y<5.73 && abs(u.x)<3.11 && z<c.a) {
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
    var y: f32 = sat(ray.y*2.41);
    var horizon: vec3f = vec3f(0.91,0.991,1.17);
    var sun: f32 = gauss((ray.x+0.871)*3.911)*gauss(ray.y*4.73);
    var skyC: vec3f = mix(horizon,vec3f(0.003,0.053,0.171),1.0-exp(-3.31*y));
    skyC += vec3f(1.291,0.611,0.171)*sun*uniforms.sunlight;
    var q: vec2f = ray.xz/(0.271+max(0.0,ray.y));
    var flow: vec2f = vec2f(0.31*cos(t),0.13*sin(t));
    var puff: f32 = fbm(q*2.17+flow);
    var uv: vec2f = q*vec2f(2.711,7.71)+vec2f(0.71*puff,3.97*puff);
    var cirrus: f32 = fbm(uv+flow);
    var density: f32 = smoothstep(0.39,0.73,cirrus)*smoothstep(0.39,0.69,puff);
    skyC = mix(skyC,vec3f(1.71,1.51,1.41),density*uniforms.clouds);
    for (var i: i32 = 0; i<3; i++) {
        var k: f32 = f32(i);
        var hills: f32 = fbm(ray.xz*(6.91+3.17*k)+vec2f(13.71*k));
        var h: f32 = hills*0.089-0.011-0.021*k;
        var rock: vec3f = mix(vec3f(0.511,0.49,0.61),vec3f(0.21,0.231,0.311),k*0.39)+vec3f(1.49,0.611,0.31)*sun;
        skyC = mix(skyC,rock,smoothstep(0.0,0.0031,h-ray.y));
    }
    return skyC;
}
fn tide(p: vec2f, t: f32) -> f32 {
    var u: f32 = sin(dot(p,vec2f(1.47,-2.31))+4.0*t);
    var v: f32 = cos(dot(p,vec2f(-1.03,-4.11))-3.0*t+0.491*u);
    var r: f32 = noise2(p*vec2f(1.91,3.71)+turn(vec2f(0.91,0.0),t));
    return 0.53*u+0.39*v+0.67*r;
}
fn sea(p: vec3f, ray: vec3f, d: f32) -> vec3f {
    var t: f32 = wave();
    var q: vec2f = p.xz;
    var shore: f32 = abs(q.x-side(q.y));
    var e: vec2f = vec2f(0.073+0.00071*d,0.0);
    var surf: f32 = tide(q,t);
    var micro: f32 = noise2(q*7.31+vec2f(surf));
    var dx: f32 = surf-tide(q+e,t);
    var dz: f32 = surf-tide(q+e.yx,t);
    var n: vec3f = normalize(vec3f(dx+micro*0.031,1.371-0.71*uniforms.chop,dz));
    var r: vec3f = reflect(ray,n);
    var blaze: f32 = pow(sat(dot(r,normalize(vec3f(-1.31,0.19,1.0)))),217.0);
    var dist: f32 = exp(-0.091*shore);
    var water: vec3f = mix(vec3f(0.011,0.079,0.159),vec3f(0.011,0.39,0.41),dist);
    water *= 0.81+0.37*surf;
    water += vec3f(0.231,0.391,0.491)*sq(sat(r.y))*0.57;
    water += vec3f(6.19,3.71,1.911)*blaze;
    var foam: f32 = smoothstep(0.751,1.031,0.57*surf+0.33*micro+0.31*dist);
    water += vec3f(0.711,0.731,0.713)*foam*sq(dist+0.17);
    for (var i: i32 = 0; i<3; i++) {
        var ship: vec2f = vec2f(-31.71,29.317);
        if (i==1) { ship=vec2f(-59.91,64.13); }
        if (i==2) { ship=vec2f(-91.77,130.019); }
        ship += vec2f(2.47*cos(t+f32(i)),1.711*sin(t+f32(i)));
        var wake: vec2f = turn(p.xz-ship,-0.391);
        var reflected: f32 = gauss(wake.x*0.37)*gauss((wake.y+1.371)*0.47);
        water *= 1.0-0.811*reflected;
        var ring: f32 = length(wake*vec2f(0.291,0.731));
        water += vec3f(0.671,0.831,0.911)*gauss((ring-1.117+0.13*surf)*9.71)*micro;
    }
    return mix(water,vec3f(0.319,0.37,0.517),smoothstep(19.0,211.0,d)*0.871);
}
fn harbor(uv: vec2f) -> vec4f {
    var ray: vec3f = viewRay(uv);
    var eye: vec3f = camera();
    var d: f32 = 500.0;
    if (ray.y< -0.00001) { d=min(d,(-7.0-eye.y)/ray.y); }
    var hit: vec2f = pickTown(ray,d);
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
