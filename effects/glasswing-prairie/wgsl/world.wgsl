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
    gust: f32,
    furl: f32,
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
    return vec3f(0.82*(uniforms.travel-0.5),0.58+0.56*uniforms.altitude+0.97*sq(0.5+0.5*sin(phase)),0.94*(uniforms.approach-0.5));

}

fn viewRay(uv: vec2f) -> vec3f {
    var film: vec2f = (uv-vec2f(0.5))*uniforms.resolution/min(uniforms.resolution.y,uniforms.resolution.x*1.24);
    var phase: f32 = 6.28318530718*fract(uniforms.time);
    film = turn(film,0.063*uniforms.gust*cos(phase));
    var yz: vec2f = turn(vec2f(film.y,0.84),-(0.29+0.039*cos(phase)-0.27*sq(0.5+0.5*sin(phase))));
    var xz: vec2f = turn(vec2f(film.x,yz.y),-(0.16*(0.5-uniforms.travel)));
    return normalize(vec3f(xz.x,yz.x,xz.y));
}


fn trace(eye: vec3f, ray: vec3f, limit: f32) -> vec3f {
    var best: vec3f = vec3f(limit,-1.0,0.0);
    var inv: vec3f = vec3f(1.0)/(ray+vec3f(1e-8));
    for (var g: i32 = 0; g < 23; g++) {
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
            var a: vec3f = o/extent;
            var b: vec3f = d/extent;
            var scale: f32 = 1.0/dot(b,b);
            var mid: f32 = -dot(a,b)*scale;
            var foot: vec3f = a+b*mid;
            var r2: f32 = 1.0-dot(foot,foot);
            if (r2 <= 0.0) { continue; }
            var halfT: f32 = sqrt(r2*scale);
            var nearT: f32 = mid-halfT;
            var farT: f32 = mid+halfT;
            if (nearT > 0.0 && nearT < min(farT,best.x)) {
                best = vec3f(nearT,f32(i),farT-nearT);
            }
        }
    }
    return best;
}
fn sun() -> vec3f { return normalize(vec3f(0.31,0.24,1.0)); }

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


fn horizon(eye: vec3f, ray: vec3f, t: f32) -> vec3f {

    var dir: vec2f = ray.xy/max(0.12,ray.z);
    var cloudUV: vec2f = dir*vec2f(3.2,9.0)+0.29*vec2f(sin(t),cos(t));
    var vapor: f32 = fbm(cloudUV);
    var high: vec3f = vec3f(0.036,0.097,0.18);
    var low: vec3f = vec3f(1.84,0.87,0.27);
    var sky: vec3f = mix(high,low,exp(-4.7*max(0.0,dir.y-0.13*vapor)))*(0.23+1.2*vapor*vapor);
    var glare: f32 = length(ray-sun());
    sky += low*(0.66*exp(-4.0*glare)+3.51*exp(-38.0*glare));
    for (var k: i32 = 0; k < 4; k++) {
        var f: f32 = f32(k);
        var farZ: f32 = 141.0-27.0*f;
        var a: vec2f = (eye.xy+dir*(farZ-eye.z))/farZ;
        var x: f32 = a.x*(4.1-f*0.44)+61.71*f;
        var peak: f32 = fbm(vec2f(x,8.23+f));
        var h: f32 = (0.054+0.99*sq(peak))*(1.0-0.205*f)*(0.72);
        var below: f32 = h-a.y;
        if (below > 0.0) {
            var crag: f32 = fbm(vec2f(18.0*x,9.0*below+32.0*peak));
            var stone: f32 = (0.23+1.01*crag)*exp(-below*4.13);
            sky = mix(vec3f(0.051,0.097,0.131)*stone,low,0.016+(3.0-f)*0.098);

        }
    }
    return sky;
}

fn ground(p: vec3f, ray: vec3f, t: f32, sunlit: f32) -> vec3f {

    var d: vec2f = vec2f(0.081,0.0);
    var norm: vec3f = normalize(vec3f(floorAt(p.xz-d)-floorAt(p.xz+d),0.162,floorAt(p.xz-d.yx)-floorAt(p.xz+d.yx)));
    var fine: f32 = fbm(p.xz*13.9);
    var field: f32 = fbm(p.xz*1.86);
    var light: f32 = max(0.0,dot(norm,sun()))*sunlit;
    var glare: f32 = pow(max(0.0,dot(reflect(ray,norm),sun())),14.0);
    var soil: vec3f = mix(vec3f(0.21,0.051,0.009),vec3f(1.46,0.61,0.081),smoothstep(0.29,0.76,field));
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

    var grad: vec3f = st/size;
    var normal: vec3f = normalize(grad.x*u.xyz+grad.y*v.xyz+grad.z*w.xyz);


    var light: f32 = pow(sat(1.0-abs(dot(ray,normal))),2.0);
    if (key > 1.0) { return vec3f(0.53,0.23,0.048)*(0.26+light+0.26*sunlit); }
    var path: f32 = st.y-0.59*abs(st.x)+0.16*noise2(st.xy*4.1);
    var rib: f32 = abs(fract(path*6.1)-0.5);
    var vein: f32 = min(abs(st.x),rib);
    var edge: f32 = 1.0-smoothstep(0.85,1.0,length(st.xy));
    var sheen: f32 = 0.5+0.5*sin(19.0*dot(normal,ray)+key*16.0+3.16*path);
    var iridescent: vec3f = mix(vec3f(1.41,0.53,0.081),vec3f(0.29,1.01,0.84),sq(sheen));
    var amber: f32 = 0.31+0.71*noise2(st.xy*51.0);
    var tint: vec3f = mix(vec3f(0.26,0.096,0.016),iridescent,smoothstep(0.013,0.064,vein)*edge);
    return tint*(0.41+sunlit*amber)+vec3f(2.91,1.61,0.31)*(0.21*light+0.11*amber)*exp(-1.78*length(ray-sun()));

}

fn mist(eye: vec3f, ray: vec3f, col: vec3f, depth: f32, t: f32, offset: f32) -> vec3f {

    var slope: vec2f = ray.xy/max(0.14,ray.z);
    var windUV: vec2f = vec2f(cos(t),sin(t));
    var vapor: f32 = noise2(slope*vec2f(9.1,17.0)+windUV*0.32);
    var path: f32 = 1.0-exp(-min(depth,52.0)*0.018*(0.22+uniforms.veil)*(0.56+0.84*vapor));
    var color: vec3f = mix(col,vec3f(0.57,0.31,0.11)*(0.5+vapor),path);
    color += vec3f(1.54,0.81,0.14)*exp(-6.11*length(ray-sun()))*smoothstep(2.1,21.0,depth);
    return color;
}


// Intersect individual tapered blades before the scene surface, far to near.
fn meadow(eye: vec3f, ray: vec3f, depth: f32, base: vec3f, t: f32) -> vec3f {
    var col: vec3f = base;

    for (var i: i32 = 0; i < 22; i++) {
        var k: f32 = f32(i);
        var z: f32 = 17.03-0.81*k;
        var d: f32 = (z-eye.z)/max(0.11,ray.z);
        if (d < 0.39 || depth < d) { continue; }
        var p: vec2f = eye.xy+ray.xy*d;
        if (p.y > 1.32) { continue; }
        var cur: f32 = uniforms.gust*sin(2.0*t+0.71*z+p.x*0.51);
        var u: f32 = p.x*13.6+21.71*k-sq(p.y)*3.14*cur;
        var cell: vec2f = vec2f(floor(u),k);
        var id: f32 = hashCell(cell);
        var y: f32 = p.y/((1.14)*(0.32+0.81*id));
        var x: f32 = fract(u)-0.5+(hashCell(cell+vec2f(1.73))-0.5)*0.41*y;
        var foot: f32 = min(0.29,d*13.6/uniforms.resolution.y);
        var blade: f32 = (1.0-y)*0.28;
        var mask: f32 = (1.0-smoothstep(blade-foot,blade+foot,abs(x)))*(1.0-smoothstep(0.93,1.0,y));
        var spec: f32 = sq(sat(0.61+0.31*cur+0.14*sin(16.1*x)));
        var dye: vec3f = mix(vec3f(0.046,0.019,0.004),vec3f(1.29,0.51,0.041),sat(y*spec*(0.37+id)));
        col = mix(col,dye,mask*(sat(1.0-0.041*d)));
    }
    return col;
}

fn draw(uv: vec2f) -> vec4f {
    var t: f32 = 6.28318530718*fract(uniforms.time);
    var eye: vec3f = camera();
    var ray: vec3f = viewRay(uv);
    var hit: vec3f = trace(eye,ray,180.0);
    var landT: f32 = terrain(eye,ray,hit.x);
    var depth: f32 = min(hit.x,landT);
    var p: vec3f = eye+ray*depth;
    var color: vec3f = vec3f(0.0);
    if (landT < hit.x) {
        color = ground(p,ray,t,transmission(p));
    } else if (hit.y >= 0.0) {
        color = objectLight(p,ray,hit,t,transmission(p));
    } else {
        color = horizon(eye,ray,t);
    }
    var dither: f32 = hashCell(floor(uv*uniforms.resolution));
    color = meadow(eye,ray,depth,color,t);
    return vec4f(mist(eye,ray,color,depth,t,dither),depth);
}

@fragment
fn main(@location(0) uv: vec2f) -> @location(0) vec4f {
    return draw(vec2f(uv.x,1.0-uv.y));
}
