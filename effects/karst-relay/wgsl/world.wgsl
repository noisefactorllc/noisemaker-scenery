// SPDX-FileCopyrightText: 2026 Noise Factor LLC
// SPDX-License-Identifier: MIT

struct Uniforms {
    resolution: vec2f,
    time: f32,
    travel: f32,
    approach: f32,
    altitude: f32,
    sag: f32,
    sunrise: f32,
    overgrowth: f32,
    haze: f32,
    enamel: f32,
    swing: f32,
}
@group(0) @binding(0) var<uniform> uniforms: Uniforms;
@group(0) @binding(1) var karstTex: texture_2d<f32>;
@group(0) @binding(2) var groveTex: texture_2d<f32>;
@group(0) @binding(3) var maskTex: texture_2d<f32>;
@group(0) @binding(4) var ridgeTex: texture_2d<f32>;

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
    for (var i: i32 = 0; i < 5; i++) {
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

fn cycle() -> f32 { return 6.28318530718*fract(uniforms.time); }
fn wrap(v: f32, per: f32) -> f32 { return per*fract(v/per+0.5)-0.5*per; }
fn bell(v: f32) -> f32 { return exp(-v*v); }
fn lineHeight(z: f32) -> f32 {
    var x: f32 = wrap(z-10.0,48.0)/24.0;
    return (x*x-1.0)*(1.171+0.511*uniforms.sag);
}
fn camera() -> vec3f {
    var z: f32 = 48.0*fract(uniforms.travel);
    var t: f32 = cycle();
    return vec3f(-2.031+0.17*sin(3.0*t)+0.191*(uniforms.approach-0.5),lineHeight(z)-3.041+(uniforms.altitude-0.5)*1.1,z);
}
fn viewRay(uv: vec2f) -> vec3f {
    var t: f32 = cycle();
    var tall: f32 = 1.0-smoothstep(0.69,1.59,uniforms.resolution.x/uniforms.resolution.y);
    var p: vec2f = (uv-vec2f(0.5))*uniforms.resolution/min(uniforms.resolution.y,1.157*uniforms.resolution.x);
    p = turn(p,0.023*sin(3.0*t+0.431)+0.009*cos(t));
    var yz: vec2f = turn(vec2f(p.y,1.11-0.32*tall),0.117+0.037*sin(2.0*t+0.171)+0.031*tall);
    var xz: vec2f = turn(vec2f(p.x,yz.y),-0.067-0.17*(uniforms.approach-0.5)-0.071*tall);
    return normalize(vec3f(xz.x,yz.x,xz.y));
}
fn sun() -> vec3f { return normalize(vec3f(-0.277,0.042+0.073*uniforms.sunrise,1.0)); }

fn field(p: vec2f) -> vec4f {
    var q: vec2f = vec2f(clamp(p.x*10.66666667+511.5,0.0,1022.99),p.y*10.66666667-0.5);
    var f: vec2f = fract(q);
    var k: i32 = i32(q.x);
    var m: i32 = (i32(floor(q.y))+512)%512;
    var n: i32 = (m+1)%512;
    var a: vec4f = mix(textureLoad(karstTex,vec2i(k,m),0),textureLoad(karstTex,vec2i(k+1,m),0),f.x);
    var b: vec4f = mix(textureLoad(karstTex,vec2i(k,n),0),textureLoad(karstTex,vec2i(k+1,n),0),f.x);
    return mix(a,b,f.y);
}
fn rock(p: vec3f) -> f32 {
    var m: vec4f = field(p.xz);
    var ledge: f32 = 0.131*sin(1.647*p.y+11.11*m.z)+0.0691*sin(4.17*p.y+13.1*m.w);
    var a: f32 = m.x+ledge+min(0.0,0.0571*(p.y+14.0));
    var b: f32 = p.y-m.y;
    return max(a,b)+0.31*max(0.0,0.791-abs(a-b));
}
fn trace(eye: vec3f, ray: vec3f) -> f32 {
    var t: f32 = 0.49;
    var low: f32 = t;
    for (var i: i32 = 0; i < 101; i++) {
        var p: vec3f = eye+t*ray;
        if (p.y > 7.71 || abs(p.x)>47.91 || p.y < -39.0 || t>88.0) { break; }
        var d: f32 = rock(p);
        if (d <= 0.007) {
            for (var j: i32 = 0; j < 6; j++) {
                var m: f32 = (t+low)*0.5;
                if (rock(eye+ray*m) > 0.007) { low = m; } else { t = m; }
            }
            return t;
        }
        low = t;
        t += clamp(d*0.447,0.037+0.0017*t,3.71);
    }
    return 117.0;
}
fn limestone(p: vec3f, ray: vec3f, depth: f32) -> vec3f {
    var e: f32 = 0.027+0.00137*depth;
    var v: vec3f = vec3f(e,0.0,0.0);
    var a: vec3f = vec3f(rock(p+v),rock(p+v.yxy),rock(p+v.yyx));
    var b: vec3f = vec3f(rock(p-v),rock(p-v.yxy),rock(p-v.yyx));
    var n: vec3f = normalize(a-b+vec3f(0.00001));
    var m: vec4f = field(p.xz);
    var q: vec2f = vec2f(p.x+abs(wrap(p.z,48.0))*0.771,p.y);
    var band: f32 = fbm(q*vec2f(4.71,0.591));
    var grain: f32 = fbm(q*8.31);
    var leaf: f32 = smoothstep(0.531,0.761,m.w*0.431+0.48*grain+0.17*n.y+0.213*band+0.219*uniforms.overgrowth-0.121);
    var fissure: f32 = smoothstep(0.29,0.551,m.z*0.31+band*0.43+grain*0.21);
    var base: vec3f = mix(vec3f(0.041,0.031,0.023),vec3f(0.71,0.557,0.431),fissure);
    var green: vec3f = mix(vec3f(0.009,0.027,0.021),vec3f(0.117,0.311,0.023),smoothstep(0.29,0.711,grain));
    base = mix(base,green,leaf);
    var lit: f32 = sat(dot(n,sun()));
    var occl: f32 = sat(1.171*rock(p+sun()*0.911));
    var rim: f32 = sq(1.0-sat(dot(-ray,n)));
    var ambient: vec3f = vec3f(0.171,0.349,0.441)*(0.271+0.41*n.y+0.511*grain);
    var direct: vec3f = vec3f(3.717,1.611,0.477)*(lit+0.11*leaf+0.11*rim)*occl;
    var col: vec3f = (direct+ambient)*base*(0.21+1.31*grain);
    var moss: f32 = smoothstep(0.311,0.711,grain+0.29*band-0.137);
    var breakup: f32 = noise2(q*27.71);
    var stain: vec3f = vec3f(0.161,0.231,0.023)*sq(moss)*sq(breakup)*leaf;
    var glint: f32 = pow(sat(dot(reflect(ray,n),sun())),33.0);
    col += (stain+glint*vec3f(0.917,0.611,0.213))*(1.0-smoothstep(17.0,39.0,depth));
    return col;
}
fn vista(ray: vec3f) -> vec3f {
    var t: f32 = cycle();
    var q: vec2f = ray.xy/max(ray.z,0.29);
    var d: f32 = length(ray-sun());
    var disk: vec3f = vec3f(21.71,13.31,4.73)*(1.0-smoothstep(0.008,0.011,d));
    var fire: vec3f = vec3f(2.711,0.731,0.17);
    var st: vec2f = vec2f(q.x,1.41*q.y)+0.0371*vec2f(sin(t),cos(t));
    var f: f32 = fbm(st*4.271);
    var g: f32 = fbm(st*17.31+vec2f(7.0));
    var clouds: f32 = f*0.69+g*0.31;
    var c: vec3f = mix(vec3f(1.217,0.39,0.127),vec3f(0.171,0.279,0.347),smoothstep(0.013,0.617,d));
    c += fire*bell(8.711*d)+fire*0.41*bell(q.y*6.11);
    var cloud: vec3f = mix(vec3f(0.117,0.101,0.131),vec3f(0.811,0.591,0.451),sat(1.871-2.47*clouds));
    var opacity: f32 = smoothstep(0.281,0.517,clouds)*smoothstep(0.017,0.151,q.y);
    c = mix(c,cloud,opacity)+fire*bell((clouds-0.397)*21.3)*opacity*bell(d*3.371);
    c += disk;
    for (var i: i32 = 0; i < 6; i++) {
        var id: f32 = f32(i);
        var u: f32 = clamp(q.x*291.0+1023.5,0.0,2046.99);
        var height: f32 = mix(textureLoad(ridgeTex,vec2i(i32(u),i),0).x,textureLoad(ridgeTex,vec2i(i32(u)+1,i),0).x,fract(u));
        var coast: f32 = height-q.y;
        var tint: vec3f = vec3f(0.291,0.331,0.361)+fire*0.31*bell(2.7*d);
        var rockTint: vec3f = mix(tint,vec3f(0.019,0.091,0.093),0.31+0.101*id);
        c = mix(c,mix(rockTint,tint,sat(0.81*coast*11.7)),smoothstep(0.0,0.003,coast));
    }
    return c;
}
fn air(eye: vec3f, ray: vec3f, c: vec3f, depth: f32) -> vec3f {
    var d: f32 = length(ray-sun());
    var t: f32 = cycle();
    var sky: vec3f = mix(vec3f(0.141,0.267,0.319),vec3f(0.971,0.491,0.273),bell(2.71*d));
    var col: vec3f = mix(c,sky,1.0-exp(-0.0051*max(0.0,depth-6.0)*uniforms.haze));
    var shafts: f32 = noise2(vec2f(43.0*(ray.x+0.411*ray.y)+0.14*sin(t),17.0));
    var through: f32 = bell(3.211*d)*(0.71+0.67*shafts);
    for (var i: i32 = 0; i < 5; i++) {
        var k: f32 = 5.0-f32(i);
        var u: f32 = k*14.31;
        if (depth < u-7.0 || (eye.y+ray.y*u)>17.0) { continue; }
        var p: vec3f = eye+ray*u;
        var drape: f32 = bell((p.y+13.711+4.71*sin(k))*0.117);
        var coord: vec2f = vec2f(p.x*0.0731+4.91*k,0.171*p.y)+0.21*vec2f(sin(t+k),cos(t));
        var f: f32 = 0.49*noise2(coord)+0.271*noise2(coord*2.21)+0.139*noise2(coord*4.71)+0.071*noise2(coord*9.81);
        var density: f32 = smoothstep(0.341,0.611,f)*drape*smoothstep(u-7.0,u+7.0,depth);
        var mist: vec3f = mix(vec3f(0.137,0.291,0.319),vec3f(0.681,0.717,0.691),sat(1.511*f-0.271));
        mist += vec3f(1.611,0.671,0.311)*through;
        col = mix(col,mist,uniforms.haze*density*0.71);
    }
    var len: f32 = 1.0-exp(-0.016*depth);
    col += vec3f(1.717,0.681,0.171)*len*(0.11+0.72*uniforms.sunrise)*(through*0.29+1.117*bell(9.71*d));
    return col;
}

fn limb(p: vec3f, ray: vec3f, axis: vec3f) -> f32 {
    var b: vec3f = axis-ray*dot(axis,ray);
    return sat(dot(b,p)/max(0.000001,dot(b,b)));
}
fn groveShade(eye: vec3f, ray: vec3f, bg: vec4f) -> vec4f {
    if (ray.z <= 0.0) { return bg; }
    var qdir: vec2f = ray.xy/(abs(ray.xy)+vec2f(ray.z));
    var tile: vec2i = clamp(vec2i(floor((qdir+vec2f(1.0))*vec2f(32.0,24.0))),vec2i(0),vec2i(63,47));
    var result: vec4f = bg;
    var layerDepth: f32 = bg.a;
    for (var k: i32 = 0; k < 4; k++) {
        var bits: vec4f = textureLoad(maskTex,tile+vec2i(k*64,0),0);
        for (var ch: i32 = 0; ch < 3; ch++) {
            var data: u32 = u32(bits[ch]);
            if (data==0u) { continue; }
            for (var j: i32 = 0; j < 15; j++) {
                if (data == 0u) { break; }
                var tree: i32 = i32(bitcast<u32>(f32(data & (~data + 1u))) >> 23u)-127;
                data = data & (data-1u);
                var index: i32 = k*45+ch*15+tree;
                var a: vec4f = textureLoad(groveTex,vec2i(index%90,index/90),0);
                var p: vec3f = (vec3f(eye.xy,0.0)-a.xyz)/a.w;
                var center: vec3f = vec3f(0.0,0.57,0.0)-p;
                var d: f32 = dot(center,ray);
                if (d<0.0 || length(center-ray*d)>0.917 || (d-1.0)*a.w > result.a) { continue; }
                var id: f32 = f32(index%90);
                var lean: f32 = 0.133*sin(id*53.11);
                if (id < 7.0) { lean = 0.631; }
                var axis: vec3f = vec3f(lean,0.997,0.0);
                var s: f32 = limb(p,ray,axis);
                var nearest: f32 = result.a/a.w;
                var col: vec3f = vec3f(0.011,0.013,0.007);
                var v: vec3f = p-axis*s;
                var t: f32 = -dot(v,ray);
                if (length(v+t*ray)<0.031-0.023*s) { nearest = min(nearest,t); }
                for (var i: i32 = 0; i < 6; i++) {
                    var b: f32 = f32(i);
                    var z: f32 = id*17.71+b*2.39;
                    var h: f32 = 0.39+0.107*b;
                    var delta: vec3f = vec3f(sin(z),0.27+0.171*cos(17.0*z),cos(z))*(0.341-0.041*b);
                    var off: vec3f = p-axis*h;
                    var u: f32 = limb(off,ray,delta);
                    var stem: vec3f = off-u*delta;
                    var along: f32 = -dot(ray,stem);
                    if (along < nearest && length(stem+ray*along) < 0.017-0.01*u) {
                        nearest = along;
                        col = vec3f(0.019,0.017,0.013);
                    }
                    var scale: vec3f = vec3f(1.0,2.371,1.0);
                    var oc: vec3f = (off-delta)*scale;
                    var dir: vec3f = ray*scale;
                    var mid: f32 = -dot(oc,dir)/dot(dir,dir);
                    var span: f32 = 0.297-0.021*b;
                    var hit: vec3f = oc+dir*mid;
                    var r: f32 = length(hit)/span;
                    if (r > 1.21 || mid > nearest+span) { continue; }
                    var q: vec2f = vec2f(hit.x+hit.z*0.31,hit.y)/span+vec2f(z,b);
                    var leaf: f32 = noise2(q*7.3);
                    var twig: f32 = noise2(q*21.17);
                    var wd: f32 = 0.59+0.57*leaf+0.071*twig;
                    if (r > wd) { continue; }
                    var depth: f32 = mid-span*sqrt(max(0.0,wd*wd-r*r))/length(dir);
                    if (depth >= nearest) { continue; }
                    nearest = depth;
                    var light: f32 = sat(0.21+(hit.y-hit.x)*1.71+0.39*(twig-0.5)+0.27*(leaf-0.5));
                    var bark: vec3f = vec3f(0.004,0.021,0.019)+vec3f(0.071,0.11,0.021)*light;
                    col = bark+vec3f(0.531,0.391,0.041)*sq(light)*twig;
                }
                var depth: f32 = nearest*a.w;
                if (depth <= 0.0 || depth >= result.a-0.0001) { continue; }
                var amount: f32 = 1.0-smoothstep(49.0,71.0,depth);
                var tint: vec3f = vec3f(0.091,0.217,0.221)+vec3f(0.811,0.411,0.171)*bell(3.17*length(ray-sun()));
                col = mix(col,tint,1.0-exp(-0.013*max(depth-7.0,0.0)));
                result = vec4f(mix(result.rgb,col,amount),depth);
                layerDepth = mix(bg.a,depth,amount);
            }
        }
    }
    return vec4f(result.rgb,layerDepth);
}
fn draw(uv: vec2f) -> vec4f {
    var eye: vec3f = camera();
    var ray: vec3f = viewRay(uv);
    var dist: f32 = trace(eye,ray);
    var fog: vec3f = vec3f(0.0);
    if (dist > 50.99 || abs(eye.x+dist*ray.x)>38.99) { fog = vista(ray); }
    var col: vec3f = fog;
    if (dist < 90.0) {
        var p: vec3f = eye+ray*dist;
        var fade: f32 = max(smoothstep(51.0,88.0,dist),smoothstep(39.0,47.0,abs(p.x)));
        col = mix(limestone(p,ray,dist),fog,fade);
        dist = mix(dist,117.0,fade);
    }
    var result: vec4f = groveShade(eye,ray,vec4f(col,dist));
    return vec4f(air(eye,ray,result.rgb,result.a),result.a);
}

@fragment
fn main(@location(0) uv: vec2f) -> @location(0) vec4f {
    return draw(vec2f(uv.x,1.0-uv.y));
}
