// SPDX-FileCopyrightText: 2026 Noise Factor LLC
// SPDX-License-Identifier: MIT

struct Uniforms {
    resolution: vec2f,
    time: f32,
    travel: f32,
    approach: f32,
    altitude: f32,
    veil: f32,
    motes: f32,
    focus: f32,
    suspension: f32,
    striation: f32,
}
@group(0) @binding(0) var<uniform> uniforms: Uniforms;
@group(0) @binding(1) var poseTex: texture_2d<f32>;
@group(0) @binding(2) var boundsTex: texture_2d<f32>;
@group(0) @binding(3) var solarTex: texture_2d<f32>;
@group(0) @binding(4) var landTex: texture_2d<f32>;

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
    return vec3f(0.92*sin(2.0*phase)+0.31*(uniforms.travel-0.5),1.41+0.71*uniforms.altitude+0.097*cos(3.0*phase),0.86*(uniforms.approach-0.5));

}

fn viewRay(uv: vec2f) -> vec3f {
    var film: vec2f = (uv-vec2f(0.5))*uniforms.resolution/min(uniforms.resolution.y,uniforms.resolution.x*1.24);
    var phase: f32 = 6.28318530718*fract(uniforms.time);
    film = turn(film,-0.076*sin(2.0*phase+0.58));
    var yz: vec2f = turn(vec2f(film.y,0.81),-(0.126+0.063*sin(3.0*phase)));
    var xz: vec2f = turn(vec2f(film.x,yz.y),-(0.33*cos(2.0*phase+0.78)));
    return normalize(vec3f(xz.x,yz.x,xz.y));
}


fn trace(eye: vec3f, ray: vec3f, limit: f32) -> vec3f {
    var best: vec3f = vec3f(limit,-1.0,0.0);
    var inv: vec3f = vec3f(1.0)/(ray+vec3f(1e-8));
    for (var g: i32 = 0; g < 7; g++) {
        var lo: vec4f = textureLoad(boundsTex,vec2i(0,g),0);
        var hi: vec4f = textureLoad(boundsTex,vec2i(1,g),0);
        var t0g: vec3f = (lo.xyz-eye)*inv;
        var t1g: vec3f = (hi.xyz-eye)*inv;
        var entry: vec3f = min(t0g,t1g);
        var exitT: vec3f = max(t0g,t1g);
        var start: f32 = max(0.0,max(entry.x,max(entry.y,entry.z)));
        if (start >= best.x || start > min(exitT.x,min(exitT.y,exitT.z))) { continue; }
        for (var i: i32 = i32(lo.w); i < i32(hi.w); i++) {
            var rel: vec3f = eye-textureLoad(poseTex,vec2i(0,i),0).xyz;
            var u: vec4f = textureLoad(poseTex,vec2i(1,i),0);
            var v: vec4f = textureLoad(poseTex,vec2i(2,i),0);
            var w: vec4f = textureLoad(poseTex,vec2i(3,i),0);
            var o: vec3f = vec3f(dot(u.xyz,rel),dot(v.xyz,rel),dot(w.xyz,rel));
            var d: vec3f = vec3f(dot(u.xyz,ray),dot(v.xyz,ray),dot(w.xyz,ray));
            var extent: vec3f = vec3f(u.w,v.w,w.w);
            var invLocal: vec3f = vec3f(1.0)/(d+vec3f(1e-8));
            var m: vec3f = -o*invLocal;
            var r: vec3f = abs(invLocal)*extent;
            var a: vec3f = m-r;
            var b: vec3f = m+r;
            var nearT: f32 = max(a.x,max(a.y,a.z));
            var farT: f32 = min(b.x,min(b.y,b.z));
            // Clip the two bevel families and the sloping termination.
            var face: vec3f = vec3f(0.74*o.x+o.z,0.74*o.x-o.z,o.y+o.x*0.042+o.z*0.028);
            var rate: vec3f = vec3f(0.74*d.x+d.z,0.74*d.x-d.z,d.y+d.x*0.042+d.z*0.028);
            var halfSize: vec3f = vec3f(vec2f(0.55*extent.x+0.74*extent.z),extent.y-0.12*extent.y);
            var t0: vec3f = (-halfSize-face)/(rate+vec3f(1e-8));
            var t1: vec3f = (halfSize-face)/(rate+vec3f(1e-8));
            var ins: vec3f = min(t0,t1);
            var outs: vec3f = max(t0,t1);
            nearT = max(nearT,max(ins.x,max(ins.y,ins.z)));
            farT = min(farT,min(outs.x,min(outs.y,outs.z)));
            if (nearT > 0.0 && nearT < min(farT,best.x)) {
                best = vec3f(nearT,f32(i),farT-nearT);
            }
        }
    }
    return best;
}
fn sun() -> vec3f { return normalize(vec3f(0.024,0.29,1.0)); }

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


fn floorAt(p: vec2f) -> f32 {
    var pixel: vec2f = clamp(p/0.084+vec2f(319.5,85.5),vec2f(0.0),vec2f(638.999,510.999));
    var i: vec2i = vec2i(floor(pixel));
    var f: vec2f = fract(pixel);
    return mix(mix(textureLoad(landTex,i,0).r,textureLoad(landTex,i+vec2i(1,0),0).r,f.x),
               mix(textureLoad(landTex,i+vec2i(0,1),0).r,textureLoad(landTex,i+vec2i(1,1),0).r,f.x),f.y);
}

fn terrain(eye: vec3f, ray: vec3f, limit: f32) -> f32 {
    var d: f32 = 0.35;
    var last: f32 = 0.0;
    for (var k: i32 = 0; k < 60; k++) {
        d = min(d,min(38.0,limit));
        var p: vec3f = eye+ray*d;
        var h: f32 = p.y-floorAt(p.xz);
        if (h < 0.0) {
            for (var i: i32 = 0; i < 7; i++) {
                var mid: f32 = (last+d)*0.5;
                var pos: vec3f = eye+ray*mid;
                if (pos.y > floorAt(pos.xz)) { last = mid; } else { d = mid; }
            }
            return d;
        }
        if (d >= limit || d >= 38.0) { break; }
        last = d;
        d += max(0.06+d*0.039,h*0.52);
    }
    return 180.0;
}


// Signed clearance to the walls. The bed moves in phase with the flakes.
fn canyon(p: vec3f) -> f32 {
    var y: f32 = p.y+0.17*uniforms.suspension;
    var z: f32 = p.z+25.13274123*fract(uniforms.time);
    var course: f32 = 1.33*sin(z*0.5)+0.71*sin(1.41*y+z*0.75);
    var aperture: f32 = 2.64+0.53*cos(z*1.25-y*0.59)+0.24*sin(3.2*y+1.75*z+sin(z));
    return max(aperture-abs(p.x-course),y-8.69-1.83*cos(z));
}

fn wallDepth(eye: vec3f, ray: vec3f, limit: f32) -> f32 {
    var previous: f32 = 0.0;
    var d: f32 = 0.035;
    for (var i: i32 = 0; i < 86; i++) {
        var h: f32 = canyon(eye+ray*d);
        if (h <= 0.0004) {
            var a: f32 = previous;
            var b: f32 = d;
            for (var j: i32 = 0; j < 9; j++) {
                var m: f32 = (a+b)*0.5;
                if (canyon(eye+ray*m) > 0.0) { a = m; } else { b = m; }
            }
            return b;
        }
        previous = d;
        d += max(0.066+0.003*d,0.47*h);
        if (d >= limit || d > 29.0) { break; }
    }
    return 180.0;
}

fn sandstone(p: vec3f, ray: vec3f) -> vec3f {
    var e: vec2f = vec2f(0.006,0.0);
    var h: f32 = canyon(p);
    var normal: vec3f = normalize(vec3f(canyon(p+e.xyy),canyon(p+e.yxy),canyon(p+e.yyx))-vec3f(h));
    var theta: f32 = p.z*0.25+6.28318531*fract(uniforms.time);
    var rock: vec2f = vec2f(4.0*sin(theta)+0.21*p.x,p.y+1.4*cos(theta));
    var fleck: f32 = fbm(rock*13.1);
    var v: f32 = rock.y+0.33*sin(6.0*theta+0.27*p.y)+0.23*sin(1.67*p.y+0.74*p.x)+0.18*fbm(rock*2.3);
    var band: f32 = noise2(vec2f(v*23.0,0.72*rock.x));
    var lamina: f32 = sin(121.0*v+5.0*fleck);
    var stone: vec3f = mix(vec3f(0.31,0.015,0.006),vec3f(1.62,0.31,0.094),0.52+0.39*cos(3.7*v)+0.18*fleck);
    var light: f32 = 0.116+0.61*sat(normal.y)+0.24*sat(-normal.z);
    var cavity: f32 = sat(canyon(p+normal*0.71)/0.71);
    var slot: f32 = exp(-2.1*abs(p.z-5.9+0.34*p.y));
    var shell: f32 = 0.83+uniforms.striation*(0.82*(band-0.4)+0.21*lamina);
    var color: vec3f = stone*light*shell*(0.18+0.82*cavity)*(0.29+1.26*fleck);
    color += vec3f(2.34,1.16,0.64)*(0.07+0.94*slot)*sat(normal.y)*band;
    color += vec3f(0.54,0.19,0.083)*sq(1.0-abs(dot(ray,normal)))*fleck;
    return color;
}
fn horizon(eye: vec3f, ray: vec3f, t: f32) -> vec3f {
    return vec3f(3.1,2.11,1.67);
}

fn ground(p: vec3f, ray: vec3f, t: f32, sunlit: f32) -> vec3f {

    var d: vec2f = vec2f(0.081,0.0);
    var norm: vec3f = normalize(vec3f(floorAt(p.xz-d)-floorAt(p.xz+d),0.162,floorAt(p.xz-d.yx)-floorAt(p.xz+d.yx)));
    var u: f32 = 0.25*p.z+t;
    var sand: vec2f = vec2f(p.x+1.71*cos(u),4.0*sin(u));
    var fine: f32 = fbm(sand*13.9);
    var field: f32 = fbm(sand*1.86);
    var light: f32 = max(0.0,dot(norm,sun()))*sunlit;
    var glare: f32 = pow(max(0.0,dot(reflect(ray,norm),sun())),14.0);
    var soil: vec3f = mix(vec3f(0.83,0.26,0.061),vec3f(1.71,0.88,0.34),smoothstep(0.29,0.76,field));
    return soil*(0.3+1.8*fine*fine)*(0.24+1.22*light)+vec3f(0.36)*glare*fine*sunlit;
}

fn objectLight(p: vec3f, ray: vec3f, hit: vec3f, t: f32, sunlit: f32) -> vec3f {

    var i: i32 = i32(hit.y);
    var origin: vec4f = textureLoad(poseTex,vec2i(0,i),0);
    var u: vec4f = textureLoad(poseTex,vec2i(1,i),0);
    var v: vec4f = textureLoad(poseTex,vec2i(2,i),0);
    var w: vec4f = textureLoad(poseTex,vec2i(3,i),0);
    var rel: vec3f = p-origin.xyz;
    var q: vec3f = vec3f(dot(u.xyz,rel),dot(v.xyz,rel),dot(w.xyz,rel));
    var size: vec3f = vec3f(u.w,v.w,w.w);
    var st: vec3f = q/size;
    var key: f32 = origin.w;

    var edge: vec3f = size-abs(q);
    var normal: vec3f = u.xyz*sign(q.x);
    if (edge.y < edge.x) { normal = v.xyz*sign(q.y); }
    if (edge.z < min(edge.x,edge.y)) { normal = w.xyz*sign(q.z); }

    var cut: f32 = 0.55*size.x+0.74*size.z-abs(q.x)*0.74-abs(q.z);
    if (cut < min(edge.x,min(edge.y,edge.z))) {
        normal = normalize(0.74*sign(q.x)*u.xyz+sign(q.z)*w.xyz);
    }
    var tip: f32 = q.y+q.x*0.042+q.z*0.028;
    if (size.y-0.12*size.y-abs(tip) < min(cut,min(edge.x,min(edge.y,edge.z)))) {
        normal = sign(tip)*normalize(v.xyz+0.042*u.xyz+0.028*w.xyz);
    }

    var facing: f32 = abs(dot(ray,normal));
    var diffuse: f32 = sat(dot(normal,sun()));
    var fresnel: f32 = sq(sq(1.0-facing));
    var spec: f32 = max(0.0,dot(reflect(ray,normal),sun()));
    var anchor: f32 = sat((p.y-floorAt(p.xz))*1.7);

    var face: vec2f = vec2f(q.x+0.69*q.z,q.y+0.42*q.z);
    var vein: f32 = fbm(face*vec2f(4.1,2.0)+vec2f(key*11.0));
    var grain: f32 = fbm(face*vec2f(23.0,16.0)+vec2f(vein*2.7));
    var light: f32 = (0.21+0.83*diffuse*sunlit)*(0.41+0.59*anchor);
    var rim: f32 = 0.13+0.87*fresnel;
    var rhythm: f32 = 0.5+0.5*cos(t*2.0+key*5.0-1.4*p.y);
    var base: vec3f = mix(vec3f(0.11576,0.02965,0.03106),vec3f(1.10816,0.40651,0.10024),smoothstep(0.27,0.71,vein));
    var color: vec3f = base*light*(0.29+1.12*grain);

    var beds: f32 = sin(58.0*p.y+vein*19.0+3.0*grain);
    var fractures: f32 = smoothstep(0.34,0.52,abs(vein+grain*0.43-0.62));
    var flake: f32 = smoothstep(0.1,0.86,grain+0.12*beds);
    color *= 0.51+0.87*flake+0.43*fractures;
    color += vec3f(2.2,1.96706,1.30275)*(0.18+0.72*sunlit)*rim*sq(grain)*0.59;
    color += vec3f(1.10816,0.40651,0.10024)*sat(normal.y)*flake*sunlit;

    var band: f32 = sin(4.1*p.y+0.61*grain+1.7*vein);
    color = mix(color,color*vec3f(2.2,1.14,0.68),0.5+0.5*band);
    color += vec3f(2.2,1.96706,1.30275)*(0.8+grain)*exp(-41.0*abs(band))*rim;

    return color*(0.23+0.77*anchor);

}

fn mist(eye: vec3f, ray: vec3f, col: vec3f, depth: f32, t: f32, offset: f32) -> vec3f {

    var slope: vec2f = ray.xy/max(0.14,ray.z);
    var windUV: vec2f = vec2f(cos(t),sin(t));
    var vapor: f32 = noise2(slope*vec2f(9.1,17.0)+windUV*0.32);
    var path: f32 = 1.0-exp(-min(depth,52.0)*0.034*(0.22+uniforms.veil)*(0.56+0.84*vapor));
    var color: vec3f = mix(col,vec3f(1.1,0.38,0.14)*(0.5+vapor),path);

    for (var j: i32 = 0; j < 9; j++) {
        var d: f32 = (f32(j)+offset)*min(depth,12.0)/9.0;
        var p: vec3f = eye+ray*d;
        var beam: f32 = exp(-3.7*sq(3.4*sin(p.z*0.5+2.0*t-2.95+0.17*p.y))-1.9*sq(p.x-0.82-0.26*p.y));
        color += vec3f(0.18,0.103,0.071)*beam*(0.61+vapor)*min(depth,12.0)*0.16;
    }
    return color;
}

fn draw(uv: vec2f) -> vec4f {
    var t: f32 = 6.28318530718*fract(uniforms.time);
    var eye: vec3f = camera();
    var ray: vec3f = viewRay(uv);
    var hit: vec3f = trace(eye,ray,180.0);
    var landT: f32 = terrain(eye,ray,hit.x);
    var wall: f32 = wallDepth(eye,ray,min(hit.x,landT));
    var depth: f32 = min(wall,min(hit.x,landT));
    var p: vec3f = eye+ray*depth;
    var color: vec3f = vec3f(0.0);
    if (wall < min(hit.x,landT)) {
        color = sandstone(p,ray);
    } else if (landT < hit.x) {
        color = ground(p,ray,t,transmission(p));
    } else if (hit.y >= 0.0) {
        color = objectLight(p,ray,hit,t,transmission(p));
    } else {
        color = horizon(eye,ray,t);
    }
    var dither: f32 = hashCell(floor(uv*uniforms.resolution));
    return vec4f(mist(eye,ray,color,depth,t,dither),depth);
}

@fragment
fn main(@location(0) uv: vec2f) -> @location(0) vec4f {
    return draw(vec2f(uv.x,1.0-uv.y));
}
