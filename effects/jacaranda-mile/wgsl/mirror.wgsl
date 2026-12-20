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
fn bands(d: f32, r: f32, aa: f32) -> f32 { return 1.0-smoothstep(max(0.0,r-aa),r+aa,abs(d)); }

fn sky(ray: vec3f) -> vec3f {
    var d: f32 = length(ray-sun());
    var light: vec3f = vec3f(19.71,8.11,2.471)*bell(d*31.31)+vec3f(3.17,1.17,0.31)*bell(d*6.9);
    var cloud: f32 = fbm(ray.xy*6.137);
    var c: vec3f = mix(vec3f(0.171,0.331,0.791),vec3f(1.711,1.351,1.511),cloud);
    c += light*uniforms.sunlight;
    return c;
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
fn draw(uv: vec2f) -> vec4f {
    var ray: vec3f = viewRay(uv)*vec3f(1.0,-1.0,1.0);
    if (ray.y < 0.0) { return vec4f(0.0); }
    var bg: vec4f = vec4f(sky(ray),111.0);
    return lanterns(camera()*vec3f(1.0,-1.0,1.0),ray,canopy(ray,bg,1));
}

@fragment
fn main(@location(0) uv: vec2f) -> @location(0) vec4f {
    return draw(vec2f(uv.x,1.0-uv.y));
}
