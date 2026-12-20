// SPDX-FileCopyrightText: 2026 Noise Factor LLC
// SPDX-License-Identifier: MIT

struct Uniforms {
    resolution: vec2f,
    time: f32,
    travel: f32,
    approach: f32,
    altitude: f32,
    spread: f32,
    wind: f32,
    veil: f32,
    resin: f32,
    sunset: f32,
    focus: f32,
    motes: f32,
}
@group(0) @binding(0) var<uniform> uniforms: Uniforms;
@group(0) @binding(1) var landTex: texture_2d<f32>;
@group(0) @binding(2) var forksTex: texture_2d<f32>;
@group(0) @binding(3) var tilesTex: texture_2d<f32>;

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
    var t: f32 = 6.28318531*fract(uniforms.time);
    return vec3f(0.11+1.91*(uniforms.travel-0.5),1.53+0.71*(uniforms.altitude-0.5)+0.057*sin(3.0*t),2.26*(uniforms.approach-0.5)+0.27*sin(2.0*t));
}

fn viewRay(uv: vec2f) -> vec3f {
    var film: vec2f = (uv-vec2f(0.5))*uniforms.resolution/min(uniforms.resolution.y,uniforms.resolution.x*1.32);
    var yz: vec2f = turn(vec2f(film.y,0.923),-0.039+0.03*(uniforms.altitude-0.5));
    var xz: vec2f = turn(vec2f(film.x,yz.y),0.213*(uniforms.travel-0.5)+0.02);
    return normalize(vec3f(xz.x,yz.x,xz.y));
}

fn heightAt(p: vec2f) -> f32 {
    var warped: vec2f = p;
    warped.x -= (1.37/2.37)*min(p.x+10.0,0.0);
    warped.y -= (2.41/3.41)*max(p.y-18.0,0.0);
    var texel: vec2f = clamp(warped/0.028+vec2f(698.5,123.5),vec2f(0.0),vec2f(1022.99,1022.99));
    var f: vec2f = fract(texel);
    var a: vec2i = vec2i(texel);
    return mix(mix(textureLoad(landTex,a,0).x,textureLoad(landTex,a+vec2i(1,0),0).x,f.x),mix(textureLoad(landTex,a+vec2i(0,1),0).x,textureLoad(landTex,a+vec2i(1,1),0).x,f.x),f.y);
}
fn ridge(eye: vec3f, rd: vec3f) -> f32 {
    if (rd.y > 0.32) { return 133.0; }
    // A common horizontal sample sequence keeps grazing rays from
    // losing the far ridge when they pass close to a nearer rock.
    var invXZ: f32 = 1.0/max(0.16,length(rd.xz));
    var d: f32 = 0.31*invXZ;
    var prev: f32 = 0.0;
    for (var i: i32 = 0; i < 112; i++) {
        var p: vec3f = eye+rd*d;
        if (p.z > 39.0 || p.x > 8.81 || p.x < -28.0) { break; }
        var dy: f32 = p.y-heightAt(p.xz);
        if (dy <= 0.0) {
            for (var j: i32 = 0; j < 6; j++) {
                var s: f32 = 0.5*(prev+d);
                var v: vec3f = eye+rd*s;
                if (v.y > heightAt(v.xz)) { prev = s; } else { d = s; }
            }
            return d;
        }
        prev = d;
        d += 0.071*invXZ+0.028*d;
    }
    return 133.0;
}

// Tapered limb with a spherical join at either end. Negative start radius
// selects the tuft of leaves at a terminal node.
fn woody(eye: vec3f, ray: vec3f, farT: f32, index: i32, t: f32) -> vec4f {
    var aa: vec4f = textureLoad(forksTex,vec2i(0,index),0);
    var bb: vec4f = textureLoad(forksTex,vec2i(1,index),0);
    var v: vec3f = eye-aa.xyz;
    var a: f32 = dot(v,ray);
    var d: f32 = farT;
    if (aa.w < 0.0) {
        var o: vec3f = v*vec3f(1.0,1.32,1.0);
        var rd: vec3f = ray*vec3f(1.0,1.32,1.0);
        var h: f32 = dot(rd,rd);
        var k: f32 = -dot(rd,o)/h;
        var q: vec3f = (o+k*rd)/bb.w;
        var r: f32 = dot(q,q);
        if (r > 1.0 || k-bb.w > d) { return vec4f(farT,-1.0,0.0,0.0); }
        var pp: vec3f = normalize(q+vec3f(0.0001));
        var id: f32 = f32(index);
        var tips: f32 = noise2(pp.xy*23.61+pp.z*vec2f(36.0,15.0)+vec2f(id+0.31*sin(t*3.0)*uniforms.wind));
        var code: f32 = hashCell(vec2f(id,71.0));
        var warp: f32 = 0.12*cos(4.11*pp.y+7.41*pp.x+23.61*code);
        var rr: f32 = 0.47+0.37*tips+warp;
        if (r < rr) { d = min(d,k-bb.w*sqrt((rr-r)/h)); }
        return vec4f(d,f32(index),tips,-1.0);
    }
    var line: vec3f = bb.xyz-aa.xyz;
    var l: f32 = length(line);
    var axis: vec3f = line/max(0.00001,l);
    var vx: f32 = dot(v,axis);
    var dx: f32 = dot(ray,axis);
    var slope: f32 = (bb.w-aa.w)/max(l,0.00001);
    var r: f32 = aa.w+slope*vx;
    var c0: f32 = dot(v,v)-vx*vx-r*r;
    var c1: f32 = a-vx*dx-r*slope*dx;
    var c2: f32 = 1.0-(1.0+slope*slope)*dx*dx;
    var det: f32 = c1*c1-c2*c0;
    if (det > 0.0 && abs(c2) > 0.00001) {
        var root: f32 = (-c1-sqrt(det))/c2;
        var s: f32 = vx+dx*root;
        if (s > 0.0 && s < l && root > 0.0) { d = min(d,root); }
    }
    for (var j: i32 = 0; j < 2; j++) {
        var u: f32 = f32(j);
        var sep: vec3f = v-line*u;
        var w: f32 = -dot(sep,ray);
        var disc: f32 = sq(mix(aa.w,bb.w,u))-dot(sep+ray*w,sep+ray*w);
        if (disc > 0.0) { d = min(d,w-sqrt(disc)); }
    }
    return vec4f(d,f32(index),clamp((vx+dx*d)/l,0.0,1.0),1.0);
}

fn discover(eye: vec3f, rd: vec3f, limit: f32, t: f32) -> vec4f {
    var best: vec4f = vec4f(limit,-1.0,0.0,0.0);
    var tile: vec2i = vec2i(floor(32.0*rd.xy/rd.z+vec2f(64.0,40.0)));
    if (tile.x < 0 || tile.x >= 128 || tile.y < 0 || tile.y >= 80) { return best; }
    for (var k: i32 = 0; k < 19; k++) {
        var words: vec4f = textureLoad(tilesTex,tile+vec2i(k*128,0),0);
        if (dot(words,vec4f(1.0)) < 0.5) { continue; }
        for (var c: i32 = 0; c < 4; c++) {
            var bits: u32 = u32(words[c]);
            for (var j: i32 = 0; j < 24; j++) {
                if (bits == 0u) { break; }
                var bit: i32 = i32(log2(f32(bits & (0u-bits)))+0.1);
                bits = bits & (bits-1u);
                var h: vec4f = woody(eye,rd,best.x,k*96+24*c+bit,t);
                if (h.x < best.x && h.x > 0.0) { best = h; }
            }
        }
    }
    return best;
}

fn sun() -> vec3f { return normalize(vec3f(0.817,0.131+0.071*uniforms.sunset,1.0)); }

fn cliffs(eye: vec3f, rd: vec3f, t: f32) -> vec3f {
    var q: vec2f = rd.xy/rd.z;
    var gap: f32 = length(rd-sun());
    var p: vec2f = q*vec2f(4.09,9.54)+vec2f(0.14*sin(t),0.14*cos(t));
    var billow: f32 = fbm(p+vec2f(0.62*fbm(p*2.71)));
    var r: f32 = smoothstep(0.32,0.53,q.y+0.47*billow);
    var warm: vec3f = vec3f(2.74,0.57,0.16);
    var sky: vec3f = mix(vec3f(0.91,0.37,0.41),vec3f(0.193,0.154,0.33),r);
    sky *= 0.23+1.71*sq(billow);
    sky += warm*exp(-6.01*gap)*(1.21-0.86*r);
    var silver: f32 = exp(-32.0*abs(q.y+billow*0.54-0.42));
    sky += warm*silver*exp(-3.6*gap);
    sky += vec3f(5.91,3.17,1.79)*(1.0-smoothstep(0.018,0.022,gap)+0.37*exp(-18.61*gap));
    if (q.y < 0.211) {
        for (var i: i32 = 0; i < 5; i++) {
            var k: f32 = f32(i);
            var x: f32 = q.x+eye.x/(370.0-81.0*k);
            var ridge: f32 = fbm(vec2f(5.87*x,k*9.13));
            var cliffs: f32 = 0.091*smoothstep(0.37,0.429,ridge);
            var top: f32 = 0.021+0.103*ridge-0.101*k;
            if (i == 2 || i == 3) { top += cliffs; }
            var skirt: f32 = top-q.y;
            if (skirt > 0.0) {
                var crag: f32 = fbm(vec2f(79.11*x-9.1*q.y,35.11*q.y)+vec2f(k*4.61));
                var stone: vec3f = mix(vec3f(0.51,0.267,0.391),vec3f(0.071,0.044,0.131),0.25*k);
                var lit: vec3f = vec3f(0.27,0.109,0.141)*sq(crag)*sq(crag);
                var shade: f32 = 0.47+0.59*crag+0.39*ridge;
                sky = stone*shade+lit+warm*exp(-5.61*gap)*0.21;
            }
            if (q.y < top+0.091) {
                var drift: vec2f = vec2f(sin(t+0.95*k),cos(t+k))*vec2f(0.47,0.22);
                var cloudUV: vec2f = vec2f(4.41*x+7.61*k,q.y*9.61)+drift;
                var cloud: f32 = fbm(cloudUV+vec2f(0.61*fbm(2.37*cloudUV)));
                var mist: f32 = smoothstep(0.46,0.77,cloud+0.81*skirt)*smoothstep(-0.066,0.039,skirt);
                sky = mix(sky,vec3f(0.597,0.439,0.797)*(0.26+1.78*sq(cloud)),mist);
            }
        }
    }
    var direction: vec2f = q-vec2f(0.817,0.131+0.071*uniforms.sunset);
    var radius: f32 = length(direction);
    var beam: vec2f = direction/max(0.001,radius);
    var shaft: f32 = beam.x;
    var rays: f32 = noise2(vec2f(shaft*8.1+0.31*sin(t),beam.y*3.71));
    sky += warm*exp(-3.36*gap)*rays*rays*1.19*smoothstep(0.016,0.121,-direction.y);
    return sky;
}

fn bark(p: vec3f, rd: vec3f, hit: vec4f, t: f32) -> vec3f {
    var i: i32 = i32(hit.y);
    var aa: vec4f = textureLoad(forksTex,vec2i(0,i),0);
    var bb: vec4f = textureLoad(forksTex,vec2i(1,i),0);
    var seed: f32 = hashCell(vec2f(hit.y,0.0));
    if (hit.w < 0.0) {
        var n: vec3f = normalize((p-aa.xyz)*vec3f(1.0,1.74,1.0));
        var uv: vec2f = vec2f(n.x+0.36*n.z,n.y+0.31*n.z+0.73);
        uv = turn(uv,0.91*(seed-0.46));
        uv += vec2f(0.094*cos(2.0*t+seed*4.61)*uniforms.wind,0.17*seed);
        var width: f32 = 1.0/max(0.23,length(uv));
        var spike: f32 = noise2(uv*width*(26.0+22.1*seed)+vec2f(seed*81.0,uniforms.wind*0.44*sin(t*3.0)));
        var dark: f32 = smoothstep(0.309,0.74,spike);
        var up: f32 = sat(0.18+0.89*n.y+0.33*hit.z);
        var hot: f32 = sat(dot(n,sun())+0.24);
        var leaf: vec3f = mix(vec3f(0.017,0.031,0.019),vec3f(0.22,0.28,0.116),0.16*seed+0.76*up);
        leaf *= 0.13+0.59*dark+0.21*seed+0.11*hit.z;
        var rim: f32 = pow(1.0-sat(-dot(rd,n)),3.2);
        leaf += vec3f(3.81,1.74,0.46)*(rim+0.49*up)*hot*sq(spike);
        var tips: f32 = smoothstep(0.69,0.89,spike)*(0.43+0.57*hit.z);
        leaf += vec3f(1.26,0.83,0.15)*tips*sq(hot+0.26)*rim;
        return leaf;
    }
    var core: vec3f = mix(aa.xyz,bb.xyz,hit.z);
    var n: vec3f = normalize(p-core);
    // Rotate the section into the resting limb using the shortest arc.
    var restA: vec3f = textureLoad(forksTex,vec2i(3,i),0).xyz;
    var restB: vec3f = textureLoad(forksTex,vec2i(4,i),0).xyz;
    var axis: vec3f = normalize(bb.xyz-aa.xyz);
    var refAxis: vec3f = normalize(restB-restA);
    var v: vec3f = cross(axis,refAxis);
    var radial: vec3f = p-core;
    var offset: vec3f = cross(v,radial);
    var surface: vec3f = mix(restA,restB,hit.z)+radial+offset+cross(v,offset)/max(0.0001,1.0+dot(axis,refAxis));
    var q: vec2f = vec2f(dot(surface.xz,vec2f(0.71,0.67))*4.21,1.81*surface.y);
    var fold: f32 = fbm(q*3.01+vec2f(0.51*fbm(q)));
    var flint: f32 = noise2(surface.xy*48.0+surface.zy*38.0);
    var barkGrain: f32 = fbm(vec2f(surface.x*71.1+surface.z*56.0,surface.y*9.64)+vec2f(fold*4.61));
    var skin: vec3f = mix(vec3f(0.141,0.091,0.074),vec3f(0.62,0.55,0.49),smoothstep(0.21,0.717,fold));
    skin *= (0.41+0.76*barkGrain+0.44*flint);
    var lichen: f32 = smoothstep(0.62,0.79,fbm(surface.xy*14.0+surface.zy*6.71));
    skin = mix(skin,vec3f(0.73,0.71,0.53)*flint,0.91*lichen);
    var gash: f32 = surface.x*1.67+0.087*surface.z+fold*0.19+0.109*sin(4.51*surface.y);
    var cut: f32 = abs(fract(gash)-0.5);
    var scar: f32 = (1.0-smoothstep(0.007,0.033+0.023*uniforms.resin,cut))*smoothstep(0.43,0.69,fbm(surface.xy*1.6+vec2f(2.9)));
    skin = mix(skin,vec3f(0.54,0.002,0.003),scar*sat(2.0*uniforms.resin));
    var normal: vec3f = normalize(n+vec3f(0.46*fold-0.23,0.44*flint-0.21,0.38*barkGrain-0.2));
    var rim: f32 = pow(1.0-sat(-dot(rd,normal)),2.2);
    var sunward: f32 = sat(dot(normal,sun())+0.081);
    var occlusion: f32 = mix(0.91,0.18,smoothstep(1.13,3.21,p.y));
    var shade: f32 = smoothstep(1.71,2.93,length(p.xz-vec2f(-2.86,7.53)+vec2f(0.84,0.59)));
    sunward *= 0.34+0.66*shade;
    var light: vec3f = vec3f(0.59,0.593,0.71)*occlusion+vec3f(3.61,1.81,0.67)*sunward;
    var glimmer: f32 = pow(1.0-sat(-dot(rd,n)),3.1)*sat(0.61+n.x*0.83);
    var flake: f32 = noise2(94.0*surface.xy+surface.zy*86.0);
    var ring: f32 = sin(62.0*dot(surface,refAxis)+4.11*barkGrain);
    var woody: vec3f = skin*(0.71+0.37*flake+0.107*ring);
    var hot: vec3f = vec3f(3.71,1.53,0.37)*(rim*sunward*sq(flint)+0.53*glimmer*flake);
    var groove: f32 = exp(-53.0*cut)*smoothstep(0.31,0.73,barkGrain);
    return light*woody+hot+vec3f(0.21,0.009,0.005)*groove*uniforms.resin;
}

fn stone(p: vec3f, rd: vec3f, t: f32) -> vec3f {
    var stepX: f32 = 0.017;
    var dx: vec2f = vec2f(stepX,0.0);
    var n: vec3f = normalize(vec3f(heightAt(p.xz-dx)-heightAt(p.xz+dx),2.0*stepX,heightAt(p.xz-dx.yx)-heightAt(p.xz+dx.yx)));
    var grain: f32 = noise2(p.xz*81.0+p.yy*27.0);
    var cut: f32 = fbm(p.xy*4.61+p.zy*5.11);
    var fleck: f32 = noise2(163.0*p.xy+71.0*p.zy);
    n = normalize(n+vec3f(0.31*(cut-0.61),0.39*(grain-0.49),0.34*(fleck-0.53)));
    var crag: f32 = fbm(p.xz*12.41+vec2f(5.6*p.y));
    var path: f32 = abs(p.x-0.19-0.071*p.z-0.41*sin(p.z*0.69+0.73));
    var clay: f32 = 1.0-smoothstep(0.16,0.89,path+0.24*grain);
    var plant: f32 = smoothstep(0.62,0.81,noise2(p.xz*1.61)+0.096*crag)*step(0.5,n.y)*(1.0-clay);
    var rock: vec3f = mix(vec3f(0.27,0.23,0.24),vec3f(0.63,0.31,0.19),clay);
    rock = mix(rock,vec3f(0.14,0.17,0.041),plant);
    rock *= (0.041+0.747*crag+0.41*grain+0.38*fleck)*smoothstep(0.11,0.48,crag);
    var hot: f32 = sat(dot(n,sun())+0.11);
    var ao: f32 = sat(0.94+(p.y-heightAt(p.xz+vec2f(0.12,0.34)))*1.3);
    var selfShadow: f32 = 0.0;
    for (var i: i32 = 1; i < 11; i++) {
        var x: f32 = f32(i);
        var s: f32 = 0.034*x+0.021*x*x;
        var q: vec3f = p+sun()*s;
        selfShadow = max(selfShadow,(heightAt(q.xz)-q.y-0.018)/s);
    }
    hot *= 1.0-smoothstep(0.0,0.29,selfShadow);
    var glint: f32 = pow(sat(dot(reflect(rd,n),sun())),17.0);
    var light: vec3f = vec3f(0.32,0.31,0.51)*ao+vec3f(2.61,1.31,0.49)*hot+vec3f(0.05,0.03,0.031);
    return rock*light+vec3f(1.91,0.86,0.37)*glint*grain;
}


// A loose rosette of succulent leaves. Each blade is a tapered ellipsoid.
fn aloe(ro: vec3f, rd: vec3f, xz: vec2f, size: f32, id: f32, previous: vec4f, t: f32) -> vec4f {
    var root: vec3f = vec3f(xz.x,heightAt(xz)-0.087,xz.y);
    var o: vec3f = ro-root;
    if (dot(root-ro,rd) > previous.w+0.71*size || length(o-rd*dot(rd,o)) > 0.77*size) { return previous; }
    var result: vec4f = previous;
    for (var i: i32 = 0; i < 19; i++) {
        var k: f32 = f32(i);
        var a: f32 = k*2.39996+id;
        var r: f32 = hashCell(vec2f(k,id));
        var dir: vec3f = vec3f(sin(a),0.0,cos(a));
        var axis: vec3f = normalize(dir*(0.35+1.61*k/19.0)+vec3f(0.031*sin(t+k)*uniforms.wind,1.0,0.0));
        var h: f32 = size*(0.156+0.119*r);
        var v: vec3f = o-axis*h;
        var s: f32 = 0.11+0.136*r;
        var ray: vec3f = rd-(1.0-s)*axis*dot(rd,axis);
        var p: vec3f = v-(1.0-s)*axis*dot(v,axis);
        var c: f32 = dot(ray,ray);
        var d: f32 = -dot(p,ray)/c;
        var point: vec3f = p+d*ray;
        var tip: f32 = sat(0.45+0.54*dot(v+d*rd,axis)/h);
        var taper: f32 = 1.0-0.91*smoothstep(0.42,1.0,tip);
        var disc: f32 = sq(h*s*taper)-dot(point,point);
        if (disc <= 0.0) { continue; }
        var g: f32 = d-sqrt(disc/c);
        if (g > result.w || g < 0.031) { continue; }
        var w: vec3f = p+ray*g;
        var n: vec3f = normalize(w-(1.0-s)*axis*dot(w,axis));
        var offset: f32 = dot(v+g*rd,axis)/h;
        var light: f32 = sat(0.26+dot(sun(),n));
        var edge: f32 = sq(1.0-sat(-dot(rd,n)));
        var color: vec3f = vec3f(0.053,0.153,0.131)*(0.51+0.36*offset)*(0.46+0.41*r+light);
        var line: f32 = sat(1.0-abs(dot(n,dir)));
        var scratches: f32 = noise2((ro.xy+rd.xy*g)*314.0);
        color *= 0.39+0.56*line+0.47*scratches;
        color += vec3f(0.013,0.043,0.056)*sat(1.0+offset)*sq(line);
        color += vec3f(1.81,0.81,0.139)*edge*(0.073+light);
        color += vec3f(0.49,0.076,0.019)*smoothstep(0.89,1.0,offset);
        result = vec4f(color,g);
    }
    return result;
}

fn verge(eye: vec3f, rd: vec3f, back: vec4f, t: f32) -> vec4f {
    var pixel: vec4f = back;
    if (rd.y > 0.06) { return pixel; }
    pixel = aloe(eye,rd,vec2f(-1.71,3.43),1.24,1.0,pixel,t);
    pixel = aloe(eye,rd,vec2f(1.93,3.89),0.81,2.0,pixel,t);
    for (var i: i32 = 0; i < 12; i++) {
        var k: f32 = f32(i);
        var r: f32 = hashCell(vec2f(k,8.0));
        var z: f32 = 4.62+0.91*k;
        var x: f32 = (1.0-4.0*fract(k*0.5))*(1.04+r*2.21)+0.074*z;
        pixel = aloe(eye,rd,vec2f(x,z),0.61+0.39*r,13.0+k,pixel,t);
    }
    for (var i: i32 = 0; i < 24; i++) {
        var k: f32 = f32(i);
        var d: f32 = (11.3-k*0.407-eye.z)/rd.z;
        if (d < 0.11 || d > pixel.w) { continue; }
        var p: vec3f = eye+rd*d;
        var trail: f32 = p.x-0.19-0.071*p.z-0.41*sin(p.z*0.69+0.73);
        if (abs(trail) < 0.59 || abs(trail) > 3.76) { continue; }
        var tuft: f32 = floor(p.x*1.67+k*3.41);
        var rootX: f32 = (tuft+0.5-k*3.41)/1.67;
        var h: f32 = p.y-heightAt(vec2f(rootX,p.z))+0.043;
        if (h < 0.0 || h > 0.43) { continue; }
        var u: f32 = p.x*1.67+k*3.41;
        var cell: f32 = floor(u);
        var a: f32 = hashCell(vec2f(cell,k));
        if (a < 0.54) { continue; }
        var wave: f32 = uniforms.wind*sin(2.0*t+k*1.71+cell);
        var blade: f32 = (u-cell-0.5)*(1.77-h*2.36)-h*h*wave*0.69-h*0.33*sin(a*72.0+1.7*cell);
        blade += 0.057*h*sin(6.0*blade+7.13*h+cell);
        var id: f32 = floor(blade*41.0);
        var r: f32 = hashCell(vec2f(id,cell+k*17.0));
        var lengthY: f32 = (0.094+0.187*r)*sat(1.0-abs(blade)*2.1);
        if (h > lengthY) { continue; }
        var thickness: f32 = 0.21*(1.0-h/max(0.003,lengthY))+0.069;
        var x: f32 = abs(fract(blade*41.0)-0.5);
        var opacity: f32 = (1.0-smoothstep(thickness,thickness+0.14,x))*smoothstep(0.0,0.081,h);
        var wheat: vec3f = vec3f(1.37,0.66,0.26)*(0.147+sq(r))*sat(3.76*h)*(0.41+0.74*noise2(p.xz*13.0));
        pixel = vec4f(mix(pixel.rgb,wheat,opacity),mix(pixel.w,d,step(0.5,opacity)));
    }
    return pixel;
}
fn draw(uv: vec2f) -> vec4f {
    var eye: vec3f = camera();
    var rd: vec3f = viewRay(uv);
    var t: f32 = fract(uniforms.time)*6.28318531;
    var ground: f32 = ridge(eye,rd);
    var hit: vec4f = discover(eye,rd,ground,t);
    var color: vec3f = vec3f(0.0);
    if (hit.y > -0.5) { color = bark(eye+rd*hit.x,rd,hit,t); }
    else if (ground < 132.0) { color = stone(eye+rd*ground,rd,t); }
    else { color = cliffs(eye,rd,t); }
    var plants: vec4f = verge(eye,rd,vec4f(color,hit.x),t);
    color = plants.rgb;
    hit.x = plants.a;
    if (hit.x < 132.0) {
        var air: vec3f = vec3f(0.361,0.21,0.39)+vec3f(0.29,0.074,0.037)*exp(-6.0*length(rd-sun()));
        color = mix(color,air,1.0-exp(-max(0.0,hit.x-6.0)*0.063*uniforms.veil));
    }
    return vec4f(color,hit.x);
}

@fragment
fn main(@location(0) uv: vec2f) -> @location(0) vec4f {
    return draw(vec2f(uv.x,1.0-uv.y));
}
