// SPDX-FileCopyrightText: 2026 Noise Factor LLC
// SPDX-License-Identifier: MIT

struct Uniforms {
    resolution: vec2f,
    time: f32,
    travel: f32,
    approach: f32,
    altitude: f32,
    foliage: f32,
    daylight: f32,
    steam: f32,
    ripple: f32,
    focus: f32,
    motes: f32,
}
@group(0) @binding(0) var<uniform> uniforms: Uniforms;
@group(0) @binding(1) var gardenTex: texture_2d<f32>;
@group(0) @binding(2) var frondsTex: texture_2d<f32>;
@group(0) @binding(3) var binsTex: texture_2d<f32>;
@group(0) @binding(4) var arcadeTex: texture_2d<f32>;
@group(0) @binding(5) var lightTex: texture_2d<f32>;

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

fn sat(a: f32) -> f32 { return clamp(a,0.0,1.0); }
fn sq(a: f32) -> f32 { return a*a; }
fn turn(p: vec2f, a: f32) -> vec2f {
    return p*cos(a)+vec2f(-p.y,p.x)*sin(a);
}

fn season() -> f32 { return 6.28318530718*fract(uniforms.time); }
fn bell(a: f32) -> f32 { return exp(-a*a); }
fn camera() -> vec3f {
    var w: f32 = season();
    return vec3f(-1.417+0.846*(uniforms.travel-0.5)+0.137*sin(w*2.0),0.119+uniforms.altitude*0.199,-0.411+1.071*(uniforms.approach-0.5));
}
fn viewRay(uv: vec2f) -> vec3f {
    var mobile: f32 = 1.0-smoothstep(0.68,1.49,uniforms.resolution.x/uniforms.resolution.y);
    var film: vec2f = (uv-vec2f(0.5))*uniforms.resolution/min(uniforms.resolution.y,uniforms.resolution.x*1.29);
    var yz: vec2f = turn(vec2f(film.y,0.987-0.081*mobile),-0.212-0.047*(uniforms.altitude-0.5)-0.091*mobile);
    var xz: vec2f = turn(vec2f(film.x,yz.y),0.233-0.151*mobile-0.171*(uniforms.travel-0.5));
    return normalize(vec3f(xz.x,yz.x,max(0.013,xz.y)));
}
fn sunDir() -> vec3f { return normalize(vec3f(-0.047+0.143*(uniforms.daylight-0.5),0.547,1.0)); }
fn bark(q: vec2f) -> vec4f {
    var pos: vec2f = fract(q/3.0)*512.0-vec2f(0.5);
    var i: vec2i = (vec2i(floor(pos))+vec2i(512))%vec2i(512);
    var j: vec2i = (i+vec2i(1))%vec2i(512);
    var a: vec4f = mix(textureLoad(gardenTex,i,0),textureLoad(gardenTex,vec2i(j.x,i.y),0),fract(pos.x));
    var b: vec4f = mix(textureLoad(gardenTex,vec2i(i.x,j.y),0),textureLoad(gardenTex,j,0),fract(pos.x));
    return mix(a,b,fract(pos.y));
}
fn grid(x: f32, w: f32, aa: f32) -> f32 {
    return 1.0-smoothstep(max(0.0,w-aa),w+aa,abs(fract(x+0.5)-0.5));
}

fn sunAt(q: vec2f) -> vec2f {
    var pos: vec2f = clamp((q+vec2f(6.0,14.0))*vec2f(32.0,22.0)-vec2f(0.5),vec2f(0.0),vec2f(382.999,900.999));
    var i: vec2i = vec2i(pos);
    var a: vec2f = mix(textureLoad(lightTex,i,0).xy,textureLoad(lightTex,i+vec2i(1,0),0).xy,fract(pos.x));
    var b: vec2f = mix(textureLoad(lightTex,i+vec2i(0,1),0).xy,textureLoad(lightTex,i+vec2i(1),0).xy,fract(pos.x));
    return mix(a,b,fract(pos.y));
}
fn shadow(p: vec3f) -> f32 {
    var dir: vec3f = sunDir();
    return sunAt(p.xz-dir.xz*(p.y/dir.y)).x;
}
fn ancient(hit: vec4f, eye: vec3f, ray: vec3f) -> vec4f {
    var q: vec2f = ray.xy/(abs(ray.xy)+vec2f(ray.z));
    var cell: vec2i = clamp(vec2i(floor((q+vec2f(1.0))*vec2f(24.0,18.0))),vec2i(0),vec2i(47,35));
    if (eye.y<0.0) { cell.y += 36; }
    var nearest: f32 = hit.a;
    var normal: vec3f = vec3f(0.0);
    var tangent: vec3f = vec3f(0.0);
    var leaves: f32 = 0.0;
    for (var i: i32 = 12; i < 16; i++) {
        var words: vec4f = textureLoad(binsTex,cell+vec2i(48*i,0),0);
        if (dot(vec4f(1.0),words)<0.5) { continue; }
        for (var lane: i32 = 0; lane < 4; lane++) {
            var bits: u32 = u32(words[lane]);
            for (var j: i32 = 0; j < 20; j++) {
                if (bits==0u) { break; }
                var k: i32 = 20*lane+i32(bitcast<u32>(f32(bits & (~bits+1u)))>>23u)-127;
                bits = bits & (bits-1u);
                var a: vec4f = textureLoad(frondsTex,vec2i(k,2*i),0);
                var b: vec4f = textureLoad(frondsTex,vec2i(k,2*i+1),0);
                var axis: vec3f = b.xyz-a.xyz;
                var v: vec3f = a.xyz-eye;
                var proj: vec3f = axis-ray*dot(ray,axis);
                var u: f32 = sat(-dot(proj,v)/max(0.000001,dot(proj,proj)));
                var c: vec3f = v+u*axis;
                var d: f32 = dot(ray,c);
                var r: f32 = mix(a.w,b.w,u);
                var delta: vec3f = ray*d-c;
                var h: f32 = r*r-dot(delta,delta);
                if (h<=0.0 || d<0.0 || d-r>=nearest) { continue; }
                var t: f32 = d-sqrt(h);
                if (t<=0.0 || t>=nearest || eye.y+t*ray.y<0.0) { continue; }
                if (i>=14) {
                    var pt: vec3f = eye+t*ray;
                    if (h<r*r*0.961 && bark(pt.xy*4.27+pt.zx).z< -0.079) { continue; }
                }
                nearest = t;
                normal = normalize(ray*t-c);
                tangent = normalize(axis);
                leaves = step(13.5,f32(i));
            }
        }
    }
    if (nearest==hit.a) { return hit; }
    var p: vec3f = eye+nearest*ray;
    var st: vec2f = vec2f(dot(cross(tangent,vec3f(0.12,0.51,0.711)),p),dot(tangent,p));
    var m: vec4f = bark(st*vec2f(7.31,0.871));
    var s: vec4f = bark(p.xy+p.zx*vec2f(1.071,0.51));
    var moss: f32 = max(leaves,smoothstep(-0.051,0.171,s.z+0.121*normal.y));
    var rim: f32 = pow(sat(1.0+dot(ray,normal)),2.91);
    var l: f32 = shadow(p);
    var c: vec3f = mix(vec3f(0.153,0.079,0.033),vec3f(0.151,0.241,0.011),moss);
    c *= 0.179+2.67*m.x*m.y+0.173*s.w;
    c *= 0.317+(2.47*sat(dot(normal,sunDir())+0.491*leaves)+0.51*rim)*l;
    c += vec3f(0.31,0.211,0.071)*rim*l;
    var lichen: vec4f = bark(st*vec2f(3.091,1.23)+vec2f(s.x,s.w)*0.151);
    var groove: f32 = sin(271.0*st.x+3.71*m.z+1.613*lichen.z);
    var green: f32 = smoothstep(-0.281,0.349,normal.y+1.31*lichen.z+0.517*m.z+0.281*s.z);
    var crest: f32 = sat(dot(normal,vec3f(-0.741,0.269,0.47))+0.49);
    c *= 0.879+0.411*lichen.y+0.211*groove;
    c += vec3f(0.369,0.353,0.039)*green*(0.113+0.919*crest)*sq(lichen.x+0.319*lichen.w);
    c += vec3f(0.37,0.543,0.013)*leaves*sat(0.71+1.79*lichen.z)*(0.53+0.47*l);
    c += vec3f(0.771,0.537,0.133)*rim*(0.233+0.77*l)*crest*lichen.y;
    return vec4f(c*(0.51+0.49*smoothstep(0.0,0.061,p.y)),nearest);
}

// Intersect each bent leaf surface with the ray, then cut individual pinnae and veins.
fn fern(hit: vec4f, eye: vec3f, ray: vec3f) -> vec4f {
    var q: vec2f = ray.xy/(abs(ray.xy)+vec2f(ray.z));
    var cell: vec2i = clamp(vec2i(floor((q+vec2f(1.0))*vec2f(24.0,18.0))),vec2i(0),vec2i(47,35));
    if (eye.y<0.0) { cell.y += 36; }
    var nearest: f32 = hit.a;
    var normal: vec3f = vec3f(0.0);
    var albedo: vec3f = vec3f(0.0);
    var sprout: f32 = 0.0;
    for (var i: i32 = 0; i < 12; i++) {
        if (i<9 && f32(i)*1.836-1.33-eye.z>nearest*ray.z) { continue; }
        if (i>9 && 6.09-eye.z>nearest*ray.z) { continue; }
        var words: vec4f = textureLoad(binsTex,cell+vec2i(48*i,0),0);
        if (dot(vec4f(1.0),words)<0.5) { continue; }
        for (var lane: i32 = 0; lane < 4; lane++) {
            var bits: u32 = u32(words[lane]);
            for (var j: i32 = 0; j < 20; j++) {
                if (bits == 0u) { break; }
                var k: i32 = 20*lane+i32(bitcast<u32>(f32(bits & (~bits+1u)))>>23u)-127;
                bits = bits & (bits-1u);
                var a: vec4f = textureLoad(frondsTex,vec2i(k,2*i),0);
                if (a.z-eye.z-a.w*1.2>nearest*ray.z) { continue; }
                var b: vec4f = textureLoad(frondsTex,vec2i(k,2*i+1),0);
                var origin: vec3f = eye-a.xyz;
                var perp: vec2f = vec2f(-b.y,b.x);
                var slope: f32 = dot(ray.xz,b.xy);
                var root: f32 = dot(origin.xz,b.xy);
                var roll: f32 = 0.411*b.y;
                var m: f32 = b.w/a.w;
                var A: f32 = m*slope*slope;
                var B: f32 = ray.y-b.z*slope+2.0*m*slope*root-roll*dot(ray.xz,perp);
                var C: f32 = origin.y-b.z*root+m*root*root-roll*dot(origin.xz,perp);
                var disc: f32 = B*B-4.0*A*C;
                if (disc<0.0) { continue; }
                var D: f32 = -0.5*(B+(2.0*step(0.0,B)-1.0)*sqrt(disc));
                var roots: vec2f = vec2f(D/max(A,0.0000001),C/(D+0.0000001));
                for (var idx: i32 = 0; idx<2; idx++) {
                    var t: f32 = roots.x;
                    if (idx==1) { t = roots.y; }
                    if (t<=0.011 || t>=nearest || eye.y+t*ray.y<0.0) { continue; }
                    var u: f32 = (root+slope*t)/a.w;
                    if (u<=0.0 || u>=1.0) { continue; }
                    var v: f32 = dot(origin.xz+t*ray.xz,perp)/a.w;
                    var width: f32 = 0.143*sqrt(max(0.0,4.0*u*(1.0-u)))*(1.0-0.47*u);
                    var r: f32 = abs(v)/max(width,0.00001);
                    if (r>1.0) { continue; }
                    var phase: f32 = u*27.0-abs(v)*(11.0+3.9*u)+0.13*(2.0*step(0.0,v)-1.0);
                    var tooth: f32 = abs(fract(phase+0.5)-0.5);
                    var midrib: f32 = 1.0-smoothstep(0.001,0.007,abs(v)+0.0037*u);
                    if (tooth>0.47-0.29*r && midrib<0.1) { continue; }
                    nearest = t;
                    sprout = u;
                    var tilt: vec2f = (2.0*b.w*u-b.z)*b.xy-roll*perp;
                    tilt += perp*(0.39*(2.0*step(0.0,v)-1.0)+0.41*cos(6.283185*phase));
                    normal = normalize(vec3f(tilt.x,1.0,tilt.y));
                    albedo = mix(vec3f(0.023,0.053,0.003),vec3f(0.37,0.481,0.017),0.211+0.71*u);
                    albedo *= 0.53+0.47*r+0.19*b.x+0.81*bell(17.0*tooth)+0.719*midrib;
                }
            }
        }
    }
    if (nearest==hit.w) { return hit; }
    var p: vec3f = eye+nearest*ray;
    var l: f32 = shadow(p);
    var sun: vec3f = sunDir();
    var key: f32 = abs(dot(normal,sun));
    var emerald: vec3f = mix(vec3f(0.041,0.109,0.011),vec3f(0.287,0.389,0.017),sat(0.25+0.75*sprout));
    var c: vec3f = mix(albedo,emerald,0.39)*(vec3f(0.211,0.237,0.119)+vec3f(3.09,2.71,1.051)*key*l);
    var back: f32 = pow(sat(dot(ray,sun)),2.2)*(0.45+0.55*sprout);
    c += vec3f(0.491,0.651,0.069)*back*(0.091+0.479*l);
    c += vec3f(1.171,1.071,0.371)*l*pow(sat(dot(reflect(ray,normal),sun)),27.0);
    return vec4f(c*(0.51+0.49*smoothstep(0.0,0.061,p.y)),nearest);
}

fn lilyCenter(k: i32) -> vec3f {
    var p: vec3f = vec3f(-2.439,0.027,0.881);
    if (k==1) { p = vec3f(-2.091,0.011,3.171); }
    if (k==2) { p = vec3f(1.31,0.011,10.71); }
    if (k==3) { p = vec3f(-1.61,0.011,6.19); }
    if (k==4) { p = vec3f(-2.711,0.021,6.19); }
    return p+vec3f(0.011*cos(season()+p.z),0.007*sin(season()*3.0+p.x),0.021*cos(season()*2.0+p.z));
}
fn lotus(hit: vec4f, eye: vec3f, ray: vec3f) -> vec4f {
    var depth: f32 = hit.w;
    var color: vec3f = hit.rgb;
    for (var i: i32 = 0; i<5; i++) {
        var center: vec3f = lilyCenter(i);
        var o: vec3f = eye-center;
        var t: f32 = -dot(o,ray);
        var mid: vec3f = o+t*ray;
        if (t<0.0 || t-0.137>depth || dot(mid,mid)>0.019) { continue; }
        var h: vec3f = (o+t*ray-vec3f(0.0,0.019,0.0))/vec3f(0.024,0.019,0.024);
        var d: vec3f = ray/vec3f(0.024,0.019,0.024);
        var id: f32 = f32(i);
        var k: f32 = -dot(h,d)/dot(d,d);
        var core: vec3f = h+k*d;
        var disc: f32 = 1.0-dot(core,core);
        if (disc>0.0 && t+k<depth) {
            depth = t+k-sqrt(disc/dot(d,d));
            color = vec3f(0.719,0.371,0.051)*(0.91+0.49*hashCell(floor(core.xy*31.0)));
        }
        for (var j: i32 = 0; j<17; j++) {
            var az: f32 = 2.399963*f32(j)+id+0.091*sin(season()+id);
            var a: f32 = 0.271+0.057*f32(j)+0.113*sin(1.37*f32(j)+id+season()*2.0);
            var axis: vec3f = vec3f(cos(az)*cos(a),sin(a),sin(az)*cos(a));
            var side: vec3f = vec3f(-sin(az),0.0,cos(az));
            var n: vec3f = cross(side,axis);
            var r: f32 = dot(n,ray);
            if (abs(r)<0.00001) { continue; }
            var dist: f32 = (0.003-dot(o,n))/r;
            if (dist>=depth || dist<=0.01) { continue; }
            var p: vec3f = o+dist*ray;
            var u: f32 = dot(p,axis)/0.113;
            var v: f32 = dot(p,side)/0.029;
            var b: f32 = v*v+sq(2.0*u-1.0);
            if (b>1.0 || u<0.091) { continue; }
            depth = dist;
            var normal: vec3f = normalize(n+side*v*0.69-axis*(u-0.71));
            var l: f32 = abs(dot(normal,sunDir()));
            var c: vec3f = mix(vec3f(0.791,0.311,0.061),vec3f(1.39,1.31,1.093),smoothstep(0.13,0.59,u));
            color = c*(0.121+0.171*l+u*(0.411+0.671*l)+0.071*sin(41.1*v));
        }
    }
    return vec4f(color,depth);
}
// A cupped floating leaf with a radial slit. The rim is raised in
// world units, so it can hide the next pad at grazing incidence.
fn nymphaea(eye: vec3f, ray: vec3f, center: vec3f, radius: vec2f, phi: f32, under: vec4f) -> vec4f {
    var v: vec2f = (eye.xz-center.xz)/radius;
    var w: vec2f = ray.xz/radius;
    var a: f32 = 0.017*dot(w,w);
    var b: f32 = 0.017*dot(v,w)-0.5*ray.y;
    var c: f32 = 0.017*dot(v,v)+center.y-eye.y;
    var disc: f32 = b*b-a*c;
    if (disc<=0.0) { return under; }
    var t: f32 = -c/(sqrt(disc)+b+0.0000001);
    if (t<=0.0 || t>under.a) { return under; }
    var uv: vec2f = v+t*w;
    var r: f32 = length(uv);
    if (r>1.017) { return under; }
    var theta: f32 = atan2(uv.y,uv.x+0.00001)+phi;
    var edge: f32 = 0.981+0.019*sin(11.0*theta)+0.013*cos(19.0*theta);
    if (r>edge || abs(sin(theta*0.5))<0.083*r) { return under; }
    var p: vec3f = eye+ray*t;
    var vein: f32 = grid(theta*2.546479+0.163*r,0.017,0.041);
    var fine: f32 = grid(theta*7.639437+1.21*r,0.037,0.073);
    var tissue: vec4f = bark(0.63*uv+vec2f(phi));
    var rim: f32 = smoothstep(edge-0.063,edge,r);
    var n: vec3f = normalize(vec3f(-0.034*uv.x/radius.x,1.0,-0.034*uv.y/radius.y));
    var vNormal: vec3f = n+vec3f(uv.y,0.0,-uv.x)*(0.047*sin(16.0*theta)+0.149*vein);
    var normal: vec3f = normalize(vNormal+vec3f(tissue.z,0.0,tissue.x-0.51)*0.211);
    var sun: vec3f = sunDir();
    var l: f32 = shadow(p);
    var gleam: f32 = pow(sat(dot(reflect(ray,normal),sun)),37.0);
    var sky: f32 = pow(sat(1.0+dot(normal,ray)),3.51);
    var cells: vec2f = uv*11.0;
    var at: vec2f = floor(cells);
    var drop: f32 = hashCell(at+vec2f(phi));
    var delta: vec2f = fract(cells)-vec2f(0.5)+0.37*(vec2f(fract(drop*23.0),fract(drop*13.0))-vec2f(0.5));
    var bead: f32 = step(0.63,drop)*(1.0-smoothstep(0.091,0.171,length(delta)));
    var green: vec3f = mix(vec3f(0.033,0.071,0.009),vec3f(0.379,0.553,0.017),sat(tissue.z+0.347+0.457*vein));
    var leaf: vec3f = green*(0.49+1.331*l)*(0.67+0.59*tissue.x+0.171*fine)*(0.47+0.51*r);
    leaf += vec3f(0.271,0.297,0.067)*rim*(0.239+l);
    leaf += vec3f(0.811,0.891,0.371)*(0.37*gleam+0.037*sky+bead*bell(19.0*length(delta+vec2f(0.063,0.047))))*(0.63+0.39*l);
    return vec4f(leaf,t);
}

fn closePads(eye: vec3f, ray: vec3f, hit: vec4f) -> vec4f {
    if (ray.y>=0.0 || eye.z>=2.31) { return hit; }
    var t: f32 = season();
    var v: vec2f = vec2f(0.023*sin(t),0.013*cos(2.0*t));
    var a: vec3f = lilyCenter(0);
    var h: vec4f = nymphaea(eye,ray,vec3f(a.x,0.005,a.z),vec2f(0.29,0.219),1.59,hit);
    h = nymphaea(eye,ray,vec3f(-1.911+v.x,0.003,0.673+v.y),vec2f(0.279,0.327),2.17,h);
    h = nymphaea(eye,ray,vec3f(-1.531-v.x,0.007,1.131-v.y),vec2f(0.263,0.223),3.71,h);
    h = nymphaea(eye,ray,vec3f(-1.949+v.x,0.003,1.467-v.y),vec2f(0.209,0.237),0.91,h);
    h = nymphaea(eye,ray,vec3f(-1.471+v.x,0.003,0.479+v.y),vec2f(0.199,0.151),4.47,h);
    h = nymphaea(eye,ray,vec3f(-2.43-v.x,0.007,0.353-v.y),vec2f(0.181,0.231),3.11,h);
    return h;
}
fn pondLeaf(water: vec3f, q: vec2f, ray: vec3f) -> vec3f {
    for (var k: i32 = 1; k < 5; k++) {
        var d: vec2f = (q-lilyCenter(k).xz)/vec2f(0.249,0.231);
        var r: f32 = length(d);
        if (r<1.0) {
            var a: f32 = atan2(d.y,d.x);
            var veins: f32 = grid(a*2.546479,0.041,0.029);
            var wet: f32 = bark(q*3.71).y;
            return vec3f(0.061,0.11,0.007)*(wet+veins*0.31+0.49)*r+water*wet*0.11+vec3f(0.23,0.31,0.041)*smoothstep(0.93,1.0,r);
        }
    }
    var st: vec2f = q*1.791;
    var tile: vec2f = floor(st);
    if (tile.y<3.0 && tile.x< -2.0) { return water; }
    var a: f32 = hashCell(tile);
    var b: f32 = hashCell(tile+vec2f(3.0,29.0));
    if (abs(tile.x+0.5)/1.791<1.37+0.49*b && a<0.939) { return water; }
    var size: f32 = 0.329+0.089*a;
    var t: f32 = season();
    var uv: vec2f = (fract(st)-vec2f(0.5)+0.071*vec2f(sin(t+17.0*a),cos(t+31.0*b)))/size;
    var r: f32 = length(uv);
    var phi: f32 = atan2(uv.y,uv.x)+b*6.283185;
    var edge: f32 = 0.959+0.019*sin(11.0*phi)+0.019*cos(19.0*phi);
    if (r>edge || abs(sin(0.5*phi))<0.089*r) { return water; }
    var vein: f32 = grid(phi*2.864789,0.023,0.017);
    var info: vec4f = bark(q*3.91);
    var bead: f32 = smoothstep(0.651,0.731,info.y+0.091*info.w);
    var c: vec3f = mix(vec3f(0.037,0.059,0.011),vec3f(0.191,0.271,0.017),0.51*a+0.71*info.x);
    var l: f32 = 0.431+1.19*shadow(vec3f(q.x,0.0,q.y));
    c *= (l+vein*0.241)*(0.47+1.11*info.y);
    c += mix(vec3f(0.129,0.19,0.051),water,0.761)*(0.131+0.37*bead);
    c += vec3f(1.21,0.971,0.731)*sq(info.w)*bead*l;
    var cup: vec3f = normalize(vec3f(-uv.x*r,2.61,-uv.y*r));
    var dew: f32 = pow(sat(dot(reflect(ray,cup),sunDir())),63.0);
    return c+vec3f(0.317,0.417,0.081)*smoothstep(0.863,1.0,r/edge)+vec3f(0.173,0.231,0.067)*dew*l;
}

// Each ripple moves through a whole number of wavelengths per loop.
// Use the analytic wave slopes so that the reflection stays attached.
fn swell(q: vec2f) -> vec2f {
    var t: f32 = season();
    var a: f32 = dot(q,vec2f(7.13,33.1))+t*4.0;
    var b: f32 = dot(q,vec2f(-16.41,41.47))-t*7.0;
    var c: f32 = dot(q,vec2f(3.41,13.191))+t*2.0;
    var e: f32 = dot(q,vec2f(-4.91,77.21))-t*11.0;
    var h: f32 = dot(q,vec2f(27.71,58.031))+t*9.0;
    var x: f32 = -0.27*cos(a)+0.359*cos(b)-0.231*cos(c)+0.067*cos(e)-0.191*cos(h);
    var z: f32 = -1.251*cos(a)-0.911*cos(b)-0.891*cos(c)-1.031*cos(e)-0.401*cos(h);
    return vec2f(x,z);
}
fn mirrorRay(p: vec3f, ray: vec3f, d: f32) -> vec3f {
    var wave: vec2f = swell(p.xz);
    var n: vec3f = normalize(vec3f(wave.x*uniforms.ripple,24.11+1.27*d,wave.y*uniforms.ripple));
    var r: vec3f = reflect(ray,n);
    r.y = max(0.0001,r.y);
    r.z = max(0.013,r.z);
    r = normalize(r);
    var flatRay: vec3f = vec3f(ray.x,-ray.y,ray.z);
    var shift: f32 = length(r-flatRay)*d;
    return normalize(mix(flatRay,r,min(1.0,0.045/max(0.00001,shift))));
}
fn lightPath(eye: vec3f, ray: vec3f, hit: vec4f) -> vec3f {
    var sun: vec3f = sunDir();
    var beam: f32 = sat(dot(ray,sun));
    var start: f32 = 0.0;
    if (eye.y<0.0) { start = min(hit.w,-eye.y/max(ray.y,0.00001)); }
    var len: f32 = max(0.0,min(hit.w,25.3)-start);
    var l: f32 = 0.0;
    var slope: vec2f = sun.xz/sun.y;
    var v: vec2f = ray.xz-slope*ray.y;
    var base: vec2f = eye.xz-slope*eye.y+v*start;
    for (var j: i32 = 0; j<18; j++) {
        var u: f32 = len*(f32(j)+0.5)/18.0;
        l += sunAt(base+v*u).y;
    }
    var mist: f32 = 1.0-exp(-len*(0.019+0.037*uniforms.steam));
    var haze: vec3f = vec3f(1.01,0.919,0.417)*(0.233+0.913*pow(beam,9.0+9.0*uniforms.focus));
    var glow: f32 = 0.293*pow(beam,161.0+471.0*uniforms.focus)+1.79*pow(beam,4791.0);
    var delta: vec2f = ray.xy-sun.xy;
    var star: f32 = pow(max(0.0,cos(4.0*atan2(delta.y,delta.x+0.00001))),23.0);
    var edge: f32 = glow+9.11*star*pow(beam,413.0);
    var halo: vec3f = vec3f(2.77,2.01,0.811)*edge*mist;
    return mix(hit.rgb,haze*(0.061+1.273*l/18.0),mist*0.981)+halo;
}
fn draw(uv: vec2f) -> vec4f {
    var eye: vec3f = camera();
    var ray: vec3f = viewRay(uv);
    var d: f32 = eye.y/max(0.000001,-ray.y);
    var raw: vec4f = textureLoad(arcadeTex,vec2i(uv*vec2f(textureDimensions(arcadeTex,0))),0);
    var direct: vec4f = raw;
    if (raw.w<0.0) { direct.w = d; }
    var hit: vec4f = fern(ancient(direct,eye,ray),eye,ray);
    hit = closePads(eye,ray,hit);
    hit = lotus(hit,eye,ray);
    if (raw.w>=0.0 || d>hit.w) { return vec4f(lightPath(eye,ray,hit),hit.w); }
    var p: vec3f = eye+d*ray;
    var r: vec3f = mirrorRay(p,ray,d);
    var virtualEye: vec3f = p-d*r;
    var reflected: vec4f = fern(ancient(vec4f(raw.rgb,-raw.w),virtualEye,r),virtualEye,r);
    reflected = lotus(reflected,virtualEye,r);
    var f: f32 = 0.197+0.771*pow(sat(1.0+ray.y),3.091);
    var color: vec3f = mix(vec3f(0.017,0.041,0.009),lightPath(virtualEye,r,reflected),f);
    var line: f32 = pow(sat(dot(r,sunDir())),9.0);
    var band: vec3f = vec3f(1.73,1.31,0.329)*line*shadow(p);
    var slope: vec2f = swell(p.xz);
    var curl: f32 = noise2(p.xz*vec2f(10.11,4.719)+0.157*slope);
    var crest: f32 = sat(0.453*slope.y+0.691*curl-0.577+0.211*sin(17.89*p.x+0.217*slope.y));
    color *= vec3f(0.739,0.783,0.617);
    color += band*(0.019+4.733*sq(crest)*(0.23+uniforms.ripple));
    color += vec3f(0.017,0.031,0.006)*sq(crest);
    return vec4f(pondLeaf(color,p.xz,ray),d);
}

@fragment
fn main(@location(0) uv: vec2f) -> @location(0) vec4f {
    return draw(vec2f(uv.x,1.0-uv.y));
}
