// SPDX-FileCopyrightText: 2026 Noise Factor LLC
// SPDX-License-Identifier: MIT

struct Uniforms {
    resolution: vec2f,
    time: f32,
    travel: f32,
    approach: f32,
    altitude: f32,
    fill: f32,
    pressure: f32,
    lamps: f32,
    weather: f32,
    focus: f32,
    motes: f32,
}
@group(0) @binding(0) var<uniform> uniforms: Uniforms;
@group(0) @binding(1) var worldTex: texture_2d<f32>;
@group(0) @binding(2) var stoneTex: texture_2d<f32>;
@group(0) @binding(3) var woodTex: texture_2d<f32>;
@group(0) @binding(4) var binsTex: texture_2d<f32>;

fn hashCell(p: vec2f) -> f32 {
    var h: u32 = (u32(i32(p.x))*1597334677u) ^ (u32(i32(p.y))*3812015801u);
    h = (h ^ (h >> 16u))*2246822519u;
    h = (h ^ (h >> 13u))*3266489917u;
    return f32(h ^ (h >> 16u)) * 2.32830643654e-10;
}



fn sat(a: f32) -> f32 { return clamp(a,0.0,1.0); }
fn sq(a: f32) -> f32 { return a*a; }
fn turn(p: vec2f, a: f32) -> vec2f {
    return p*cos(a)+vec2f(-p.y,p.x)*sin(a);
}

fn expose(c: vec3f) -> vec3f {
    var light: vec3f = max(c,vec3f(0.0));
    var peak: f32 = max(light.r,max(light.g,light.b));
    var y: f32 = dot(light,vec3f(0.24,0.68,0.08));
    var hot: f32 = smoothstep(1.2,6.0,y);
    var x: vec3f = mix(light,vec3f(y),0.26*hot);
    var film: vec3f = x*(x+vec3f(0.046))/(x*(x+vec3f(0.25))+vec3f(0.32));
    var colorGain: vec3f = light*((peak+0.065)/(peak*(peak+0.29)+0.28));
    return sqrt(mix(film,colorGain,0.22-0.17*hot));
}

fn tide() -> f32 { return 6.28318530718*fract(uniforms.time); }
fn bell(x: f32) -> f32 { return exp(-x*x); }
fn camera() -> vec3f {
    var t: f32 = tide();
    return vec3f(-2.041+0.981*(uniforms.travel-0.5)+0.171*cos(t),2.061+0.571*(uniforms.altitude-0.5),0.19+1.919*(uniforms.approach-0.5));
}
fn viewRay(uv: vec2f) -> vec3f {
    var narrow: f32 = 1.0-smoothstep(0.69,1.31,uniforms.resolution.x/uniforms.resolution.y);
    var screen: vec2f = (uv-vec2f(0.5))*uniforms.resolution/min(uniforms.resolution.y,uniforms.resolution.x*1.271);
    var yz: vec2f = turn(vec2f(screen.y,1.081-0.047*narrow),-0.013+0.027*sin(tide()));
    var xz: vec2f = turn(vec2f(screen.x,yz.y),-0.149-0.061*narrow+0.091*(uniforms.travel-0.5));
    return normalize(vec3f(xz.x,yz.x,max(0.01,xz.y)));
}
fn lantern(k: f32) -> vec3f {
    return vec3f(-3.913,3.921-0.337*k,4.421+2.69*k);
}
fn swing(k: f32) -> f32 { return 0.071*sin(tide()*3.0+k*2.73)+0.039*sin(5.0*tide()+k); }
fn flame(k: f32) -> f32 { return (0.961+0.041*sin(tide()*7.0+2.19*k)+0.037*sin(tide()*11.0+1.31*k))*(0.17+1.611*uniforms.lamps); }

// World-aligned sheets, each with its own wind phase and focus distance.
fn scatter(eye: vec3f, ray: vec3f, depth: f32, t: f32) -> vec3f {
    var light: vec3f = vec3f(0.0);
    for (var k: i32 = 0; k < 7; k++) {
        var z: f32 = f32(k)*2.45+1.5;
        var dist: f32 = (z-eye.z)/max(0.05,ray.z);
        if (dist <= 0.25 || dist >= depth) { continue; }
        var p: vec2f = eye.xy+ray.xy*dist;
        var span: f32 = 0.56+0.04*z;
        var flow: vec2f = (p-(vec2f(1.3*sin(t+z),0.56*cos(t*2.0+z))))/span+vec2f(z*17.0);
        var cell: vec2f = floor(flow);
        var id: f32 = hashCell(cell);
        var shift: vec2f = vec2f(id,hashCell(cell+vec2f(3.0,27.0)));
        var delta: vec2f = fract(flow)-vec2f(0.5)-(shift-vec2f(0.5))*0.65;
        delta += vec2f(sin(t*2.0+id*42.0),cos(t+id*75.0))*0.078;
        var blur: f32 = 0.0024*abs(dist-6.0*uniforms.focus-1.2);
        var rad: f32 = (0.0027+0.004*id+blur+dist*0.00074)/span;
        var r: f32 = dot(delta,delta)/sq(rad);
        var shine: f32 = sq(sq(0.5+0.5*sin(3.0*t+id*73.0)));
        var fade: f32 = smoothstep(0.25,1.35,dist)*smoothstep(0.0,0.44,depth-dist);
        light += vec3f(0.47,0.531,0.671)*(exp(-r)+0.058*exp(-0.14*r))*fade*shine/(1.0+blur*82.0);
    }
    return light*uniforms.motes;
}

fn mineral(q: vec2f) -> vec4f {
    var st: vec2f = abs(fract(q*0.179)*2.0-vec2f(1.0));
    return textureLoad(stoneTex,vec2i(767.99*st),0);
}
fn lampAt(j: f32) -> vec3f {
    var a: f32 = swing(j);
    return lantern(j)-vec3f(sin(a),cos(a),0.0)*0.379;
}
fn hue() -> vec3f { return vec3f(1.0,0.331,0.061); }
fn lit(p: vec3f, n: vec3f, ray: vec3f, albedo: vec3f, wet: f32, metal: f32) -> vec3f {
    var r: vec3f = reflect(ray,n);
    var rim: f32 = pow(sat(1.0+dot(n,ray)),3.0);
    var sky: vec3f = vec3f(0.271,0.411,0.711)*(0.591+0.311*n.y);
    var spec: vec3f = vec3f(0.011,0.023,0.041)*rim;
    var top: f32 = sat(dot(r,normalize(vec3f(-0.19,0.31,0.91))));
    var edge: f32 = smoothstep(0.031,0.531,r.y);
    spec += vec3f(0.071,0.147,0.271)*(0.19+0.59*metal+1.31*wet)*edge;
    spec += vec3f(0.219,0.371,0.731)*pow(top,51.0)*wet;
    var c: vec3f = albedo*sky+spec*(0.071+0.79*rim+0.37*wet);
    for (var k: i32 = 0; k<3; k++) {
        var j: f32 = f32(k);
        var l: vec3f = lampAt(j)-p;
        var s: f32 = max(dot(l,l),0.001);
        var key: vec3f = l*inverseSqrt(s);
        var shine: f32 = pow(sat(dot(r,key)),29.0+117.0*metal);
        var gold: vec3f = hue()*(2.31*flame(j)/(0.17+s));
        c += gold*(albedo*sat(dot(key,n))+vec3f(shine*(0.391+1.31*wet+0.19*metal)));
    }
    var slit: vec3f = vec3f(1.041,2.841,11.69)-p;
    c += hue()*(0.317*wet+0.41*metal)*pow(sat(dot(r,normalize(slit))),23.0)*bell(slit.x*0.77);
    return c;
}

fn mooring() -> vec3f { return vec3f(-3.079,0.819,3.243); }

fn davit(p: vec3f) -> f32 {
    var r: f32 = length(p.xz);
    var shaft: f32 = max(r-0.217,abs(p.y-0.331)-0.337);
    var collar: f32 = length(vec2f(r-0.211,p.y-0.639))-0.091;
    var cap: f32 = max(r-0.237,abs(p.y-0.619)-0.107);
    var foot: f32 = max(r-0.291,abs(p.y-0.071)-0.051);
    var plinth: f32 = max(max(abs(p.x),abs(p.z))-0.319,abs(p.y-0.024)-0.051);
    return min(min(shaft,collar),min(cap,min(foot,plinth)))-0.009;
}
fn moorAt(ray: vec3f, hit: vec4f) -> vec4f {
    var post: vec3f = mooring();
    var origin: vec3f = camera()-post;
    var rel: vec3f = origin-vec3f(0.0,0.361,0.0);
    var mid: f32 = -dot(rel,ray);
    var m: vec3f = rel+ray*mid;
    if (dot(m,m)>0.431 || mid-0.66>hit.w) { return hit; }
    var d: f32 = mid-0.66;
    for (var j: i32 = 0; j<19; j++) {
        if (d>=hit.w || d>mid+0.66) { break; }
        var pos: vec3f = origin+ray*d;
        var h: f32 = davit(pos);
        if (h<0.0011) {
            var e: vec3f = vec3f(0.003,0.0,0.0);
            var n: vec3f = normalize(vec3f(davit(pos+e)-davit(pos-e),davit(pos+e.yxz)-davit(pos-e.yxz),davit(pos+e.zyx)-davit(pos-e.zyx))+vec3f(0.000001));
            var s: vec4f = mineral(pos.xy*2.43+pos.zy);
            var corrosion: f32 = smoothstep(0.47,0.71,0.671*s.x+0.331*s.w+0.131*s.y);
            var albedo: vec3f = mix(vec3f(0.029,0.031,0.027),vec3f(0.511,0.211,0.043),corrosion);
            n = normalize(n+0.23*(s.xyz-vec3f(0.5)));
            var c: vec3f = lit(pos+post,n,ray,albedo,1.0,1.0);
            c *= 0.47+0.53*smoothstep(0.0,0.37,abs(pos.y-0.291));
            return vec4f(c,d);
        }
        d += h;
    }
    return hit;
}
fn canopy(ray: vec3f, bg: vec4f) -> vec4f {
    if (ray.z <= 0.0) { return bg; }
    var q: vec2f = ray.xy/(abs(ray.xy)+vec2f(ray.z));
    var cell: vec2i = clamp(vec2i(floor((q+vec2f(1.0))*vec2f(28.0,23.0))),vec2i(0),vec2i(55,45));
    var nearest: f32 = bg.a;
    var normal: vec3f = vec3f(0.0,1.0,0.0);
    var point: vec3f = vec3f(0.0);
    var tangent: vec3f = vec3f(0.0);
    var kind: i32 = -1;
    for (var i: i32 = 0; i < 18; i++) {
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
                var tip: f32 = b.w;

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

                        var p: vec3f = camera()+ray*hit;
                        if ((i>=13 && (k%4)!=0) || (i>=5 && i<13 && k%3==0)) {
                            var detail: vec4f = mineral((p.xy+p.z*vec2f(0.531,-0.271))*4.91);
                            if (h<0.961*w*w && detail.y+0.37*detail.w<0.571) { continue; }
                        }
                        nearest = hit;
                        normal = normalize(ray*hit-c);
                        point = p;
                        tangent = normalize(axis);
                        kind = 0;
                        if (i>=3) { kind = 1; }
                        if (i>=5) { kind = 2; }
                        if (i>=5 && k%3==0) { kind = 3; }
                        if (i>=13) { kind = 4; }
                    }
                }
            }
        }
    }
    if (kind<0) { return bg; }
    var s: vec4f = mineral(point.xy*7.31+point.zx);
    var baseColor: vec3f = vec3f(0.671,0.351,0.191);
    var iron: f32 = 0.0;
    if (kind==1) { baseColor = vec3f(0.047,0.031,0.027); iron = 1.0; }
    if (kind==2) { baseColor = vec3f(0.37,0.261,0.039); }
    if (kind==3) { baseColor = vec3f(0.491,0.111,0.119); }
    if (kind==4) { return vec4f(vec3f(0.007,0.011,0.023)*(s.x+0.471*normal.y+0.391),nearest); }
    var light: vec3f = lit(point,normal,ray,baseColor,0.27+0.41*iron,iron);
    var twine: f32 = 0.71+0.31*sin(516.71*dot(point,tangent));
    if (kind!=0) { twine = 0.871; }
    return vec4f(light*twine*(0.49+0.91*s.w),nearest);
}

fn sprayAt(ray: vec3f, depth: f32) -> vec3f {
    var q: vec2f = ray.xy/(abs(ray.xy)+vec2f(ray.z));
    var cell: vec2i = clamp(vec2i(floor((q+vec2f(1.0))*vec2f(28.0,23.0))),vec2i(0),vec2i(55,45));
    var sum: f32 = 0.0;
    if (depth*ray.z+camera().z<7.811 || ray.y>0.0) { return vec3f(0.0); }
    for (var i: i32 = 18; i<27; i++) {
        var words: vec4f = textureLoad(binsTex,cell+vec2i(56*i,0),0);
        if (dot(vec4f(1.0),words)<0.5) { continue; }
        for (var lane: i32 = 0; lane < 4; lane++) {
            var bits: u32 = u32(words[lane]);
            for (var j: i32 = 0; j < 20; j++) {
                if (bits==0u) { break; }
                var k: i32 = 20*lane+i32(bitcast<u32>(f32(bits & (~bits+1u)))>>23u)-127;
                bits = bits & (bits-1u);
                var a: vec4f = textureLoad(woodTex,vec2i(k,2*i),0);
                var d: f32 = dot(a.xyz,ray);
                if (d>=depth || a.w<=0.0001) { continue; }
                var delta: vec3f = ray*d-a.xyz;
                var f: f32 = dot(delta,delta)/sq(a.w);
                if (f<1.0) { sum += sq(1.0-f); }
            }
        }
    }
    return vec3f(0.41,0.681,1.11)*(1.0-exp(-sum*0.831));
}
fn kernel(f: f32) -> vec4f {
    var g: f32 = 1.0-f;
    return vec4f(-0.5*f*g*g, g*(1.0+f*(1.0-1.5*f)), f*(1.0+g*(1.0-1.5*g)), -0.5*g*f*f);
}
fn reconstruct(uv: vec2f) -> vec4f {
    var size: vec2i = vec2i(textureDimensions(worldTex,0));
    var p: vec2f = uv*vec2f(size)-vec2f(0.5);
    var base: vec2i = vec2i(floor(p));
    var wx: vec4f = kernel(fract(p.x));
    var wy: vec4f = kernel(fract(p.y));
    var v: vec3f = vec3f(0.0);
    var hi: vec3f = vec3f(0.0);
    var lo: vec3f = vec3f(100.0);
    for (var j: i32 = 0; j < 4; j++) {
        for (var i: i32 = 0; i < 4; i++) {
            var pos: vec2i = clamp(base+vec2i(i-1,j-1),vec2i(0),size-vec2i(1));
            var c: vec3f = textureLoad(worldTex,pos,0).rgb;
            if (i > 0 && i < 3 && j > 0 && j < 3) {
                lo = min(lo,c);
                hi = max(hi,c);
            }
            v += c*wx[i]*wy[j];
        }
    }
    var z: f32 = textureLoad(worldTex,clamp(vec2i(p+vec2f(0.5)),vec2i(0),size-vec2i(1)),0).a;
    return vec4f(clamp(v,lo,hi),z);
}
fn draw(uv: vec2f) -> vec4f {
    var pixel: vec2i = vec2i(uv*vec2f(textureDimensions(worldTex,0)));
    var sampleColor: vec4f = reconstruct(uv);
    var ray: vec3f = viewRay(uv);
    sampleColor = canopy(ray,moorAt(ray,sampleColor));
    var radiance: vec3f = sampleColor.rgb+sprayAt(ray,sampleColor.a)+scatter(camera(),viewRay(uv),sampleColor.a,6.28318530718*fract(uniforms.time));
    var grain: f32 = (hashCell(vec2f(pixel))-0.5)*0.007;
    return vec4f(clamp(expose(radiance)+vec3f(grain),vec3f(0.0),vec3f(1.0)),1.0);
}

@fragment
fn main(@location(0) uv: vec2f) -> @location(0) vec4f {
    return draw(vec2f(uv.x,1.0-uv.y));
}
