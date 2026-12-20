// SPDX-FileCopyrightText: 2026 Noise Factor LLC
// SPDX-License-Identifier: MIT

struct Uniforms {
    resolution: vec2f,
    time: f32,
    travel: f32,
    approach: f32,
    altitude: f32,
    flowers: f32,
    breeze: f32,
    sunlight: f32,
    petals: f32,
    wetness: f32,
    lamps: f32,
}
@group(0) @binding(0) var<uniform> uniforms: Uniforms;
@group(0) @binding(1) var woodTex: texture_2d<f32>;
@group(0) @binding(2) var binsTex: texture_2d<f32>;
@group(0) @binding(3) var mirrorTex: texture_2d<f32>;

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

fn season() -> f32 { return 6.28318530718*fract(uniforms.time); }
fn bell(x: f32) -> f32 { return exp(-x*x); }
fn center(z: f32, size: f32) -> f32 { return size*(fract(z/size+0.5)-0.5); }
fn street(z: f32) -> f32 {
    var a: f32 = 6.28318530718*fract(z/40.0);
    return 0.91*sin(a-0.17)+0.481*cos(a*2.0+1.271);
}
fn camera() -> vec3f {
    var z: f32 = 40.0*fract(uniforms.travel);
    return vec3f(street(z)+1.351*(uniforms.approach-0.5),1.091+1.071*uniforms.altitude+0.039*sin(4.0*season()),z);
}
fn viewRay(uv: vec2f) -> vec3f {
    var t: f32 = season();
    var tall: f32 = 1.0-smoothstep(0.67,1.51,uniforms.resolution.x/uniforms.resolution.y);
    var p: vec2f = (uv-vec2f(0.5))*uniforms.resolution/min(uniforms.resolution.y,1.137*uniforms.resolution.x);
    p = turn(p,0.017*sin(2.0*t+0.411));
    var angle: f32 = 0.051*cos(2.0*t)+(street(40.0*fract(uniforms.travel)+15.0)-camera().x)/15.0;
    var yz: vec2f = turn(vec2f(p.y,1.061-0.291*tall),-0.077-0.041*cos(t)-0.071*tall);
    var xz: vec2f = turn(vec2f(p.x,yz.y),-angle);
    return normalize(vec3f(xz.x,yz.x,xz.y));
}
fn sun() -> vec3f { return normalize(vec3f(-0.34,0.391,1.0)); }

fn shadeTrunk(p: vec3f, n: vec3f, axis: vec3f, ray: vec3f) -> vec3f {
    var t: vec3f = normalize(cross(axis,vec3f(0.271,0.211,0.837)));
    var b: vec3f = cross(t,axis);
    var s: f32 = dot(p,axis);
    var a: f32 = dot(t,p)+0.39*dot(b,p)+0.073*dot(b,n);
    a += 0.087*noise2(vec2f(a*7.0,s*3.0));
    var st: vec2f = vec2f(a,s);
    var groove: f32 = fbm(st*vec2f(41.11,6.93));
    var hair: f32 = noise2(st*vec2f(211.17,21.71));
    var ridges: f32 = sat(0.61*groove+0.41*hair+0.11*noise2(p.xz*127.1));
    var l: f32 = sat(dot(n,sun())+0.79*(hair-0.461)+0.141);
    var rim: f32 = pow(1.0-sat(dot(-ray,n)),3.0);
    var bark: vec3f = mix(vec3f(0.017,0.011,0.019),vec3f(0.33,0.189,0.091),smoothstep(0.29,0.747,ridges));
    var shade: vec3f = vec3f(0.491,0.521,0.811)*(0.757+0.37*n.y);
    var highlight: vec3f = vec3f(4.13,2.711,1.31)*l*(0.19+0.81*smoothstep(0.27,0.61,groove));
    return bark*(shade+highlight)+vec3f(0.371,0.171,0.071)*rim*l;
}
fn clusters(p: vec3f, n: vec3f, ray: vec3f, id: f32) -> vec3f {
    var uv: vec2f = p.xy+p.z*vec2f(-0.311,-0.71);
    var layer: vec2f = p.zy+p.x*vec2f(0.391,0.781);
    var spray: f32 = 0.57*fbm(uv*7.171)+0.43*fbm(layer*5.911);
    var petal: f32 = 0.46*noise2(uv*77.71)+0.54*noise2(layer*51.77);
    var moss: f32 = noise2(uv*2.71);
    var key: f32 = sat(dot(sun(),n)+0.27+0.711*(petal-0.47));
    var hot: f32 = bell(3.491*length(ray-sun()));
    var cool: vec3f = vec3f(0.049,0.009,0.141);
    var warm: vec3f = vec3f(0.711,0.237,1.191);
    var k: f32 = smoothstep(0.377,0.777,0.511*spray+0.311*petal+0.31*moss);
    var c: vec3f = mix(cool,warm,k);
    var green: f32 = smoothstep(0.641,0.74,0.731*hashCell(vec2f(id,11.0))+0.47*moss);
    c = mix(c,mix(vec3f(0.019,0.051,0.009),vec3f(1.371,1.311,0.09),k),green);
    var hole: f32 = smoothstep(0.37,0.591,spray);
    var f: f32 = 0.331+0.131*n.y+0.291*petal;
    var sunlit: vec3f = vec3f(2.911,1.671,1.31)*key*(0.14+0.71*hole);
    var haze: vec3f = vec3f(0.319,0.19,0.711)*hole*petal*(1.0-0.77*green);
    var glint: vec3f = vec3f(2.271,0.671,0.31)*hot*sq(petal)*hole;
    return c*(vec3f(0.571,0.791,1.31)*f+sunlit)+haze+glint;
}
fn canopy(ray: vec3f, bg: vec4f, mirrorEye: i32) -> vec4f {
    if (ray.z <= 0.0) { return bg; }
    var q: vec2f = ray.xy/(abs(ray.xy)+vec2f(ray.z));
    var cell: vec2i = clamp(vec2i(floor((q+vec2f(1.0))*vec2f(28.0,23.0))),vec2i(0),vec2i(55,45));
    cell.y += 46*mirrorEye;
    var dy: f32 = 2.0*camera().y*f32(mirrorEye);
    var nearest: f32 = bg.a;
    var normal: vec3f = vec3f(0.0,1.0,0.0);
    var point: vec3f = vec3f(0.0);
    var tangent: vec3f = vec3f(0.0);
    var leaf: f32 = -1.0;
    for (var i: i32 = 0; i < 16; i++) {
        var words: vec4f = textureLoad(binsTex,cell+vec2i(56*i,0),0);
        if (dot(vec4f(1.0),words)<0.5) { continue; }
        for (var lane: i32 = 0; lane < 4; lane++) {
            var bits: u32 = u32(words[lane]);
            for (var j: i32 = 0; j < 20; j++) {
                if (bits == 0u) { break; }
                var k: i32 = 20*lane+i32(bitcast<u32>(f32(bits & (~bits+1u)))>>23u)-127;
                bits = bits & (bits-1u);
                var a: vec4f = textureLoad(woodTex,vec2i(k,2*i),0);
                var b: vec4f = textureLoad(woodTex,vec2i(k,2*i+1),0);
                a.y += dy;
                b.y += dy;
                var tip: f32 = b.w;
                if (k >= 24) { tip = 0.019; }
                var axis: vec3f = b.xyz-a.xyz;
                var proj: vec3f = axis-ray*dot(ray,axis);
                var s: f32 = sat(-dot(proj,a.xyz)/max(0.000001,dot(proj,proj)));
                var c: vec3f = a.xyz+s*axis;
                var d: f32 = dot(ray,c);
                var w: f32 = mix(a.w,tip,s);
                var delta: vec3f = ray*d-c;
                var h: f32 = w*w-dot(delta,delta);
                if (h>0.0 && d-w < nearest && d > 0.1) {
                    var hit: f32 = d-sqrt(h);
                    if (hit < nearest) {
                        nearest = hit;
                        normal = normalize(ray*hit-c);
                        point = ray*hit-a.xyz;
                        tangent = normalize(axis);
                        leaf = -1.0;
                    }
                }
                if (k < 24 || b.z-b.w*1.13 > nearest*ray.z) { continue; }
                var radius: f32 = b.w*(0.73+0.391*uniforms.flowers);
                var scale: vec3f = vec3f(1.0,1.411,1.0);
                var v: vec3f = b.xyz*scale;
                var dir: vec3f = ray*scale;
                var u: f32 = dot(v,dir)/dot(dir,dir);
                if (u < 0.0 || u-radius > nearest) { continue; }
                var off: vec3f = (u*dir-v)/radius;
                var r2: f32 = dot(off,off);
                if (r2>1.0) { continue; }
                var uv: vec2f = off.xy+vec2f(-0.311,-0.791)*off.z+vec2f(f32(k),f32(i%8));
                var cut: vec2f = off.zy+vec2f(0.391,0.781)*off.x+vec2f(f32(k)*0.39,0.0);
                var leafage: f32 = noise2(uv*6.917);
                var pod: f32 = noise2(cut*19.31);
                var high: f32 = 0.017+0.337*leafage+0.437*pod+0.197*noise2(uv*39.73);
                if (r2 >= high || pod+leafage<0.391) { continue; }
                var entry: f32 = u-radius*sqrt((high-r2)/dot(dir,dir));
                if (entry>=nearest) { continue; }
                nearest = entry;
                point = ray*entry-b.xyz;
                normal = normalize(point*scale*scale);
                leaf = f32(k+80*(i%8));
            }
        }
    }
    if (nearest >= bg.a) { return bg; }
    var c: vec3f = vec3f(0.0);
    if (leaf < 0.0) {
        c = shadeTrunk(point,normal,tangent,ray);
        var h: f32 = camera().y*(1.0-2.0*f32(mirrorEye))+nearest*ray.y;
        c *= 0.33+0.67*smoothstep(0.091,0.719,h);
    }
    else { c = clusters(point,normal,ray,leaf); }
    var amount: f32 = 1.0-smoothstep(39.0,54.0,nearest);
    return vec4f(mix(bg.rgb,c,amount),mix(bg.a,nearest,amount));
}

fn sky(ray: vec3f) -> vec3f {
    var d: f32 = length(ray-sun());
    var light: vec3f = vec3f(19.71,8.11,2.471)*bell(d*31.31)+vec3f(3.17,1.17,0.31)*bell(d*6.9);
    var cloud: f32 = fbm(ray.xy*6.137);
    var c: vec3f = mix(vec3f(0.171,0.331,0.791),vec3f(1.711,1.351,1.511),cloud);
    c += light*uniforms.sunlight;
    return c;
}

// Blend the two ends of the avenue before the origin is recycled.
fn grainAt(p: vec2f, f: f32) -> f32 {
    var q: vec2f = vec2f(p.x,40.0*fract(p.y/40.0));
    var a: f32 = noise2(q*f);
    if (q.y < 35.0) { return a; }
    return mix(a,noise2((q-vec2f(0.0,40.0))*f),smoothstep(35.0,40.0,q.y));
}
fn dapples(p: vec3f) -> f32 {
    var s: vec2f = p.xz+sun().xz*((5.57-p.y)/sun().y);
    s += uniforms.breeze*vec2f(0.171*cos(season()*3.0+0.12*s.x),0.089*sin(season()*4.0));
    var m: f32 = grainAt(s,0.657);
    var n: f32 = grainAt(s,1.71);
    var k: f32 = grainAt(s,7.73);
    return smoothstep(0.453,0.606,0.491*m+0.337*n+0.172*k);
}
fn bands(d: f32, r: f32, aa: f32) -> f32 {
    return 1.0-smoothstep(max(0.0,r-aa),r+aa,abs(d));
}
// Shadows lock to the foot of each trunk and lamp, including at the loop join.
fn rootShadow(p: vec3f) -> f32 {
    var side: f32 = sign(p.x);
    var n: f32 = floor((p.z-6.811-0.431*side)/10.0+0.5);
    var id: f32 = 8.0*fract(n*0.25)+step(0.0,side);
    var z: f32 = 6.811+10.0*n+side*0.431+1.317*(hashCell(vec2f(id,11.0))-0.5);
    var x: f32 = street(z)+side*(4.811+0.31*hashCell(vec2f(id,3.0)));
    var s: vec2f = p.xz-vec2f(x,z);
    var a: f32 = bell(1.231*length(s));
    var shadow: vec2f = s+sun().xz*clamp(-dot(s,sun().xz),0.0,4.0);
    var b: f32 = bell(length(shadow)*1.211);
    var lz: f32 = 1.83+0.39*side;
    var dz: f32 = center(p.z-lz,10.0);
    var dx: f32 = p.x-street(p.z-dz)-side*4.27;
    var c: f32 = bell(3.31*length(vec2f(dx,dz)));
    return 1.0-sat(0.91*a+0.57*b+0.97*c);
}
fn pave(p: vec3f, ray: vec3f, d: f32, reflected: vec3f) -> vec3f {
    var x: f32 = abs(p.x-street(p.z));
    var pw: f32 = max(0.001,d/uniforms.resolution.y);
    var footprint: f32 = pw/max(0.19,-ray.y);
    var wet: f32 = grainAt(p.xz,1.391)*0.48+grainAt(p.xz,5.91)*0.141+grainAt(p.xz,0.59)*0.381;
    var b: f32 = mix(grainAt(p.xz,61.3),0.5,smoothstep(0.013,0.051,footprint));
    var aggregate: f32 = grainAt(p.xz,21.71);
    var grain: f32 = mix(aggregate,0.5,smoothstep(0.021,0.09,footprint));
    var a: f32 = mix(grainAt(p.xz,153.0),grain,smoothstep(0.005,0.019,footprint));
    var mottling: f32 = smoothstep(0.371,0.691,0.29*wet+0.41*b+0.31*a);
    var edge: f32 = smoothstep(2.49,3.817,x);
    var puddle: f32 = smoothstep(0.677,0.714,wet+0.193*edge)*uniforms.wetness;
    var soot: f32 = sat(0.11+0.62*mottling+0.251*wet);
    var base: vec3f = mix(vec3f(0.032,0.021,0.021),vec3f(0.171,0.153,0.191),soot);
    var grit: f32 = 0.73+0.59*a;
    if (p.y > 0.05) {
        var blocks: f32 = min(abs(center(p.z,1.0)),abs(center(x,0.71)));
        var seam: f32 = bands(blocks,0.011,pw)*min(1.0,0.027/pw);
        base = mix(vec3f(0.291,0.211,0.181),vec3f(0.131,0.117,0.111),mottling)*grit*(1.0-0.59*seam);
        puddle *= 0.11;
    }
    var cover: f32 = smoothstep(2.13,4.29,x);
    var violet: f32 = smoothstep(0.801-0.279*cover,0.85-0.279*cover,mottling*0.281+a*0.241+b*0.271+wet*0.311);
    var flakes: f32 = violet*uniforms.flowers;
    var direct: f32 = dapples(p)*uniforms.sunlight*(1.0-smoothstep(29.0,51.0,d));
    var fresnel: f32 = pow(1.0-sat(-ray.y),3.0);
    var color: vec3f = mix(base,vec3f(0.481,0.191,0.791)*(0.311+1.13*sq(a)),flakes);
    var diffuse: vec3f = vec3f(0.341,0.371,0.611)+vec3f(4.791,2.77,1.611)*direct;
    var shine: f32 = bell((ray.x+0.233)*7.61)*bell((ray.y+0.291)*3.71);
    var chroma: f32 = 0.31+0.971*fresnel;
    var gloss: f32 = (0.61+1.19*b)*mottling*(0.331+0.631*uniforms.wetness);
    var spec: vec3f = vec3f(1.93,1.17,0.49)*direct*gloss*(shine+0.17);
    color = color*diffuse+spec+vec3f(0.039,0.043,0.131)*uniforms.wetness*fresnel;
    color = mix(color,reflected*chroma,puddle*(1.0-flakes));
    color *= 1.0-0.711*bell((x-3.81)*9.1);
    var s: f32 = abs(x-0.83);
    var groove: f32 = bands(s,0.103,pw);
    var track: f32 = bands(s,0.047,pw);
    var line: f32 = bands(s-0.033,0.009,pw)*min(1.0,0.011/pw);
    var bright: f32 = smoothstep(0.21,0.77,grainAt(vec2f(x*11.0,p.z),0.71));
    var gold: f32 = 0.271+0.93*direct+bright*0.91;
    var glint: vec3f = vec3f(1.1,0.537,0.231)*gold*(0.137+0.97*shine)+vec3f(0.151,0.141,0.211)*grit;
    color = mix(color,color*0.21,groove);
    color = mix(color,glint,track)+line*vec3f(2.3,1.41,0.611)*gold;
    return color*rootShadow(p);
}
fn ground(eye: vec3f, ray: vec3f, bg: vec4f, reflected: vec3f) -> vec4f {
    if (ray.y>=-0.006) { return bg; }
    var d: f32 = -eye.y/ray.y;
    var p: vec3f = eye+ray*d;
    var h: f32 = (0.159-eye.y)/ray.y;
    var q: vec3f = eye+ray*h;
    if (abs(q.x-street(q.z)) > 3.81) {
        d = h;
        p = q;
    } else if (abs(p.x-street(p.z)) > 3.81) {
        for (var i: i32 = 0; i < 7; i++) {
            var mid: f32 = (d+h)*0.5;
            var t: vec3f = eye+ray*mid;
            if (abs(t.x-street(t.z)) > 3.81) { d = mid; } else { h = mid; }
        }
        p = eye+ray*d;
        var join: f32 = bands(center(p.z,0.8),0.013,d/uniforms.resolution.y);
        var level: f32 = smoothstep(0.0,0.161,p.y);
        var stone: vec3f = vec3f(0.241,0.187,0.171)*(0.39+0.931*level)*(0.39+mix(grainAt(vec2f(p.y,p.z),57.11),0.5,smoothstep(6.0,20.0,d)));
        return vec4f(stone*(0.39+1.51*dapples(p))*(1.0-0.73*join),d);
    }
    if (d > bg.a) { return bg; }
    return vec4f(pave(p,ray,d,reflected),d);
}

fn masonry(p: vec2f, side: f32, pw: f32) -> vec3f {
    var tile: vec2f = vec2f(0.371,0.141);
    var q: vec2f = p/tile;
    q.x += 0.5*floor(q.y);
    var bond: vec2f = abs(fract(q)-vec2f(0.5))*tile;
    var seam: f32 = min(0.5*tile.x-bond.x,0.5*tile.y-bond.y)+0.007*noise2(p*39.11);
    var value: f32 = hashCell(floor(q));
    var tileCol: vec3f = mix(vec3f(0.471,0.237,0.121),vec3f(0.371,0.117,0.037),sat(side));
    tileCol *= (0.53+0.61*value)*(0.491+0.917*noise2(p*17.61));
    var stucco: vec3f = vec3f(0.237,0.179,0.131);
    return mix(tileCol,stucco,bands(seam,0.007,pw)*min(1.0,0.013/pw));
}
fn house(zy: vec2f, side: f32, aa: f32) -> vec3f {
    var u: f32 = abs(center(zy.x,2.5));
    var v: f32 = center(zy.y-2.31,3.917);
    if (zy.y<1.017) { return masonry(zy*0.411,side,aa); }
    var bay: f32 = 16.0*fract(floor(zy.x/2.5+0.5)/16.0);
    var hue: f32 = hashCell(vec2f(bay,side));
    var c: vec3f = masonry(zy,side,aa);
    var arch: f32 = length(vec2f(u,max(0.0,v-0.53)));
    var bottom: f32 = -0.89;
    var door: bool = (zy.y<3.71 && fract(bay/4.0)<0.211);
    if (door) { bottom = -1.243; }
    var radius: f32 = max(arch,-v+bottom+0.69);
    if (radius < 0.89) {
        var trim: f32 = 0.57+0.29*cos(54.0*radius)+0.11*noise2(41.0*zy);
        c = vec3f(0.891,0.691,0.451)*trim;
        if (radius < 0.671) {
            var mullion: f32 = max(bands(center(v-0.43,0.63),0.027,aa),bands(u,0.031,aa));
            c = mix(vec3f(0.017,0.023,0.041),vec3f(0.181,0.231,0.271),sq(noise2(zy*3.17)));
            c += vec3f(0.971,0.371,0.113)*uniforms.lamps*pow(hue,7.0);
            c = mix(c,vec3f(0.41,0.29,0.173),mullion);
            if (door && v<0.61) {
                var panel: vec2f = abs(vec2f(u-0.297,center(v-0.07,0.91)));
                var frame: f32 = max(panel.x*2.0,panel.y);
                c = mix(vec3f(0.011,0.071,0.057),vec3f(0.231,0.019,0.011),step(0.51,hue));
                c *= 0.81+0.47*cos(frame*37.0);
            }
            c *= 0.171+0.711*smoothstep(0.0,0.37,0.671-radius);
        }
    }
    c *= 0.31+0.79*smoothstep(0.0,0.711,1.67-v);
    return c;
}

// Intersect the tread, riser and cheek of each sandstone step independently.
// Along a flight this short a ray can meet at most one entrance per tread.
fn stoops(eye: vec3f, ray: vec3f, houseHit: vec4f) -> vec4f {
    if (abs(ray.x)<0.117 || ray.y>0.051 || ray.z<0.011) { return houseHit; }
    var side: f32 = sign(ray.x);
    var bg: vec4f = houseHit;
    var run: f32 = 0.319;
    var rise: f32 = 0.133;
    var start: f32 = (6.839-eye.x*side)/abs(ray.x);
    var dw: f32 = run/abs(ray.x);
    var zEye: f32 = eye.z+side*0.87;
    for (var j: i32 = 0; j<9; j++) {
        var low: f32 = start+f32(j)*dw;
        if (low>=bg.a || low>37.0) { break; }
        var high: f32 = low+dw;
        var z: f32 = center(zEye+(low+high)*0.5*ray.z,10.0);
        var front: f32 = (low+high)*0.5+(-0.957-z)/ray.z;
        var back: f32 = front+1.914/ray.z;
        var y: f32 = 0.159+rise*(1.0+f32(j));
        var tread: f32 = (y-eye.y)/min(ray.y,-0.0001);
        var nearD: f32 = max(max(low,front),tread);
        if (nearD>=min(min(back,high),bg.a) || eye.y+nearD*ray.y>y+0.00003) { continue; }
        var p: vec3f = eye+ray*nearD;
        var q: vec2f = vec2f(p.x+p.y,center(p.z+side*0.87,10.0));
        var grain: f32 = 0.48+0.29*noise2(q*5.711)+0.47*noise2(q*51.117);
        var seam: f32 = bands(y-p.y,0.017,nearD/uniforms.resolution.y);
        var stone: vec3f = vec3f(0.311,0.171,0.107);
        if (nearD==tread) { stone = vec3f(0.631,0.441,0.311); }
        else if (nearD==front) { stone = vec3f(0.179,0.093,0.059); }
        else { stone *= 0.51+seam; }
        stone *= vec3f(0.41,0.471,0.71)+vec3f(2.17,1.47,0.71)*uniforms.sunlight*dapples(p);
        var fade: f32 = 1.0-smoothstep(27.0,37.0,nearD);
        bg = mix(bg,vec4f(stone*grain,nearD),fade);
        break;
    }
    return bg;
}
fn terrace(eye: vec3f, ray: vec3f, bg: vec4f) -> vec4f {
    if (abs(ray.x)<0.07) { return bg; }
    var side: f32 = sign(ray.x);
    var seen: vec4f = bg;
    for (var layer: i32 = 0; layer<4; layer++) {
        var x: f32 = 9.71;
        if (layer == 1) { x = 8.45; }
        if (layer == 2) { x = 7.97; }
        if (layer == 3) { x = 7.03; }
        var d: f32 = (x*side-eye.x)/ray.x;
        if (d>=seen.a || d>71.0) { continue; }
        var p: vec3f = eye+ray*d;
        // Meet at the dividing pier, away from the cut glass and panel paint.
        var z: f32 = 40.0*fract((p.z+side*0.87+1.25)/40.0)-1.25;
        var aa: f32 = max(0.002,d/uniforms.resolution.y);
        var zy: vec2f = vec2f(z,p.y);
        var col: f32 = abs(center(z-1.25,2.5));
        var gate: f32 = abs(center(z,10.0));
        var v: f32 = center(p.y-4.311,3.917);
        if (p.y<2.311) { v = p.y-4.311; }
        var cv: f32 = abs(v);
        var c: vec3f = vec3f(0.0);
        var opacity: f32 = 1.0;
        if (layer==0) {
            if (p.y>8.23) { continue; }
            c = house(zy,side,aa);
        } else if (layer==1) {
            if (p.y>8.37) { continue; }
            var post: f32 = bands(col,0.059+0.093*bell((cv-0.39)*7.7),aa);
            var cornice: f32 = bands(v,0.143,aa);
            var rail: f32 = max(bands(v-0.913,0.039,aa),bands(v-0.211,0.027,aa));
            var rod: f32 = bands(center(z,0.25),0.019,aa);
            var ring: f32 = length(vec2f(center(z+0.125,0.25),center(v,0.297)));
            var scroll: f32 = bands(ring-0.097,0.019,aa);
            var lace: f32 = max(rod,scroll)*bands(v-0.49,0.41,aa);
            var hem: f32 = 0.247+0.071*cos(31.416*z)+0.291*bell(col*4.13);
            var frieze: f32 = max(scroll,rod)*bands(v+0.149,hem,aa);
            opacity = max(max(post,cornice),max(rail,max(lace,frieze)));
            c = vec3f(0.93,0.811,0.711)*(0.79+0.171*cos(col*53.1)+0.151*sin(v*37.7));
            c *= 1.0-0.67*bands(v+0.073,0.031,aa);
            c *= 1.0-0.61*bands(v+0.191,0.017,aa);
            if (cv < 0.17) { c *= vec3f(0.61,0.49,0.33); }
        } else if (layer==2) {
            var n: f32 = fbm(zy*vec2f(1.21,1.73));
            if (p.y>1.49+n*1.691 || gate<0.91) { continue; }
            var speck: f32 = noise2(zy*43.11);
            var leaf: f32 = noise2(zy*vec2f(18.11,27.17));
            var hot: f32 = smoothstep(0.49,0.731,0.311*n+0.39*leaf+0.39*speck);
            c = mix(vec3f(0.011,0.031,0.017),vec3f(0.417,0.441,0.017),sq(hot)*n*1.19);
            c += vec3f(0.571,0.091,0.231)*smoothstep(0.71,0.817,0.717*speck+0.271*leaf)*hot;
        } else {
            if (gate<0.91 || p.y>2.131) { continue; }
            var column: f32 = bands(col,0.17,aa);
            if (p.y < 0.917+0.51*column) {
                c = masonry(zy*0.47,side,aa)*vec3f(1.19,1.571,1.93);
                var moss: f32 = noise2(zy*vec2f(3.71,0.931));
                c *= (0.39+0.817*noise2(zy*51.31))*(0.57+0.911*moss);
                c *= 1.0-0.41*bell((col-0.179)*37.0)*column;
                c *= 0.59+0.831*bands(p.y-0.861,0.041,aa);
            } else {
                var tip: f32 = 0.019+0.041*bell((p.y-1.87)*13.0);
                opacity = max(bands(center(z,0.25),tip,aa),max(bands(p.y-1.73,0.039,aa),bands(p.y-1.19,0.027,aa)));
                opacity *= 1.0-smoothstep(1.811,2.131,p.y);
                c = vec3f(0.013,0.013,0.017)+vec3f(0.079,0.049,0.021)*bands(p.y-1.761,0.017,aa);
            }
        }
        if (opacity<0.01) { continue; }
        var light: f32 = 0.357+0.73*dapples(p);
        c *= vec3f(0.251,0.261,0.419)+vec3f(2.11,1.371,0.681)*light*uniforms.sunlight*(0.67+0.17*side);
        opacity *= 1.0-smoothstep(51.0,71.0,d);
        seen = mix(seen,vec4f(c,d),opacity);
    }
    return seen;
}


fn lanternProfile(y: f32) -> f32 {
    var body: f32 = 0.067+0.039*bell((y-0.39)*0.97);
    body += 0.111*(1.0-smoothstep(0.83,0.971,y))+0.071*bell(13.1*(y-0.21));
    body += 0.067*bell((y-1.03)*19.0)+0.079*bell((y-3.131)*17.0);
    if (y>3.191) {
        body = 0.171+0.121*sat((y-3.191)/0.57)+0.049*bell((y-3.79)*41.0);
        body *= 1.0-smoothstep(3.791,4.041,y);
        body += 0.043*bell((y-4.039)*19.1);
    }
    return body;
}
fn lanterns(eye: vec3f, ray: vec3f, bg: vec4f) -> vec4f {
    var front: vec4f = bg;
    var cosY: f32 = length(ray.xz);
    var rd: vec2f = ray.xz/max(0.001,cosY);
    for (var j: i32 = 0; j<8; j++) {
        var side: f32 = 2.0*f32(j%2)-1.0;
        var z: f32 = 1.83+10.0*f32(j/2)+0.39*side;
        var pos: vec2f = vec2f(street(z)+4.27*side-eye.x,40.0*fract((z-eye.z+1.0)/40.0)-1.0);
        var along: f32 = dot(rd,pos);
        var crossX: f32 = pos.x*rd.y-pos.y*rd.x;
        if (abs(crossX)>1.11 || along<0.537) { continue; }
        var d: f32 = along/cosY;
        if (d-0.53 > front.a) { continue; }
        var h: f32 = eye.y+ray.y*d;
        if (h<0.0 || h>4.77) { continue; }
        var beam: f32 = uniforms.lamps*bell(3.0*length(vec2f(crossX,h-3.51)));
        var fire: vec3f = vec3f(3.17,1.319,0.271);
        front = vec4f(front.rgb+fire*0.19*beam,front.a);
        var w: f32 = lanternProfile(h);
        var r: f32 = crossX/max(0.001,w);
        var aa: f32 = 0.79*d/uniforms.resolution.y;
        var occ: f32 = bands(crossX,w,aa);
        if (occ<0.01 || h>4.11) { continue; }
        var facing: f32 = sqrt(max(0.0,1.0-r*r));
        var gloss: f32 = bell((r+0.471)*19.0)+0.47*bell((r-0.73)*31.0);
        var ribs: f32 = 0.31+0.271*pow(abs(sin(r*14.17)),7.0);
        var c: vec3f = vec3f(0.071,0.071,0.091)*(ribs+0.311*abs(r))+vec3f(0.581,0.309,0.119)*gloss;
        if (h>3.247 && h<3.739) {
            var glass: f32 = smoothstep(0.041,0.147,abs(abs(r)-0.481))*smoothstep(0.017,0.159,1.0-abs(r));
            var core: f32 = bell(11.1*(h-3.471))*bell(2.67*r);
            c += glass*(vec3f(0.271,0.161,0.091)*facing+fire*uniforms.lamps*(0.29+core*3.111));
        }
        var a: f32 = occ*(1.0-smoothstep(31.0,37.71,d));
        front = mix(front,vec4f(c,d-w*facing/cosY),a);
    }
    return front;
}

fn glimmer(uv: vec2f, eye: vec3f, ray: vec3f) -> vec3f {
    var offset: vec2f = vec2f(0.0);
    if (ray.y < -0.017) {
        var p: vec2f = eye.xz-ray.xz*(eye.y/ray.y);
        offset = vec2f(grainAt(p,57.0),grainAt(p,21.0))-vec2f(0.5);
    }
    var size: vec2i = vec2i(textureDimensions(mirrorTex,0));
    var p: vec2f = clamp(uv*vec2f(size)-vec2f(0.5)+offset*vec2f(1.1,3.1),vec2f(0.0),vec2f(size)-vec2f(1.01));
    var v: vec2i = vec2i(floor(p));
    var f: vec2f = fract(p);
    return mix(mix(textureLoad(mirrorTex,v,0).rgb,textureLoad(mirrorTex,v+vec2i(1,0),0).rgb,f.x),
               mix(textureLoad(mirrorTex,v+vec2i(0,1),0).rgb,textureLoad(mirrorTex,v+vec2i(1),0).rgb,f.x),f.y);
}
fn draw(uv: vec2f) -> vec4f {
    var eye: vec3f = camera();
    var ray: vec3f = viewRay(uv);
    var bg: vec4f = vec4f(sky(ray),111.0);
    bg = stoops(eye,ray,terrace(eye,ray,bg));
    var reflected: vec3f = glimmer(uv,eye,ray);
    bg = ground(eye,ray,bg,reflected);
    var src: vec4f = lanterns(eye,ray,canopy(ray,bg,0));
    var d: f32 = length(ray-sun());
    var mist: f32 = 1.0-exp(-0.0147*max(0.0,src.a-4.71));
    var haze: vec3f = vec3f(0.911,0.661,0.553);
    var c: vec3f = mix(src.rgb,haze,mist*0.49);
    var y: f32 = ray.y/max(0.01,ray.z);
    if (src.a>39.0 && y<0.291) {
        var hill: f32 = 0.121+0.071*sin(11.31*ray.x)+0.077*fbm(vec2f(ray.x*17.0,4.71));
        var cloud: f32 = fbm(vec2f(ray.x*113.1,y*87.1));
        var ridge: vec3f = mix(vec3f(0.171,0.091,0.231),vec3f(1.191,0.771,0.371),cloud*cloud);
        ridge += vec3f(0.771,0.391,0.131)*smoothstep(0.69,0.741,cloud);
        var hillCol: vec3f = mix(haze,ridge,smoothstep(-0.047,0.141,y));
        c = mix(c,hillCol,smoothstep(39.0,63.0,src.a)*(1.0-smoothstep(hill,hill+0.011,y)));
    }
    c += vec3f(0.59,0.217,0.081)*bell(d*6.11)*uniforms.sunlight;
    return vec4f(c,src.a);
}

@fragment
fn main(@location(0) uv: vec2f) -> @location(0) vec4f {
    return draw(vec2f(uv.x,1.0-uv.y));
}
