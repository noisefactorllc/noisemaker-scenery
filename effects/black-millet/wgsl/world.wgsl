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
    wind: f32,
    ember: f32,
}
@group(0) @binding(0) var<uniform> uniforms: Uniforms;
@group(0) @binding(1) var poseTex: texture_2d<f32>;
@group(0) @binding(2) var tilesTex: texture_2d<f32>;
@group(0) @binding(3) var grainsTex: texture_2d<f32>;
@group(0) @binding(4) var solarTex: texture_2d<f32>;
@group(0) @binding(5) var landTex: texture_2d<f32>;

fn solarLinear(uv: vec2f) -> vec4f {
    var extent: vec2f = vec2f(textureDimensions(solarTex,0));
    var p: vec2f = clamp(uv*extent-vec2f(0.5),vec2f(0.0),extent-vec2f(1.001));
    var a: vec2i = vec2i(floor(p));
    var f: vec2f = fract(p);
    var lo: vec4f = mix(textureLoad(solarTex,a,0),textureLoad(solarTex,a+vec2i(1,0),0),f.x);
    var hi: vec4f = mix(textureLoad(solarTex,a+vec2i(0,1),0),textureLoad(solarTex,a+vec2i(1),0),f.x);
    return mix(lo,hi,f.y);
}

fn landLinear(uv: vec2f) -> vec4f {
    var extent: vec2f = vec2f(textureDimensions(landTex,0));
    var p: vec2f = clamp(uv*extent-vec2f(0.5),vec2f(0.0),extent-vec2f(1.001));
    var a: vec2i = vec2i(floor(p));
    var f: vec2f = fract(p);
    var lo: vec4f = mix(textureLoad(landTex,a,0),textureLoad(landTex,a+vec2i(1,0),0),f.x);
    var hi: vec4f = mix(textureLoad(landTex,a+vec2i(0,1),0),textureLoad(landTex,a+vec2i(1),0),f.x);
    return mix(lo,hi,f.y);
}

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

fn camera() -> vec3f {
    var phase: f32 = 6.28318530718*fract(uniforms.time);
    return vec3f(0.823*(uniforms.travel-0.5)+0.127*sin(phase),0.933+0.274*uniforms.altitude+0.21*sq(uniforms.approach),1.071*(uniforms.approach-0.5));
}

fn viewRay(uv: vec2f) -> vec3f {
    var film: vec2f = (uv-vec2f(0.5))*uniforms.resolution/min(uniforms.resolution.y,uniforms.resolution.x*1.24);
    var phase: f32 = 6.28318530718*fract(uniforms.time);
    film = turn(film,0.029*uniforms.wind*sin(2.0*phase+0.64));
    var yz: vec2f = turn(vec2f(film.y,0.946),0.046+0.061*uniforms.approach);
    var xz: vec2f = turn(vec2f(film.x,yz.y),0.087*sin(phase+0.48));
    return normalize(vec3f(xz.x,yz.x,xz.y));
}

fn bell(x: f32) -> f32 { return exp(-x*x); }
fn tau() -> f32 { return 6.28318530718*fract(uniforms.time); }

fn arch(a: vec3f, b: vec3f, c: vec3f, u: f32) -> vec3f {
    return mix(mix(a,b,u),mix(b,c,u),u);
}
fn sundir() -> vec3f { return normalize(vec3f(-0.032,0.366,1.0)); }

// Solve the closest approach to the arch in the plane normal to the ray.
// Two subarcs keep both sides of the folded blades reachable.
fn stalks(eye: vec3f, ray: vec3f, depth: f32) -> vec4f {
    var tile: vec2i = clamp(vec2i(floor(ray.xy/ray.z*32.0))+vec2i(48,40),vec2i(0),vec2i(95,79));
    var pitch: f32 = 1.022/min(uniforms.resolution.y,1.24*uniforms.resolution.x);
    var hit: vec4f = vec4f(depth,-1.0,0.0,0.0);
    for (var g: i32 = 0; g<10; g++) {
        var row: f32 = floor(1.5*f32(g));
        if (eye.z+hit.x*ray.z<0.391+0.271*row+0.024*row*row) { break; }
        var mask: vec4f = textureLoad(tilesTex,tile+vec2i(96*g,0),0);
        if (dot(mask,vec4f(1.0))<0.5) { continue; }
        for (var k: i32 = 0; k<4; k++) {
            var bits: u32 = u32(mask[k]);
            for (var j: i32 = 0; j<24; j++) {
                if (bits==0u) { break; }
                var first: u32 = bits & (~bits+1u);
                var id: i32 = g*96+k*24+i32(bitcast<u32>(f32(first)) >> 23u)-127;
                bits = bits & (bits-1u);
                var organ: i32 = id%4;
                var root: vec4f = textureLoad(poseTex,vec2i(0,id),0);
                var a: vec3f = root.xyz-eye;
                if (a.z>hit.x*ray.z+0.83) { continue; }
                var elbow: vec4f = textureLoad(poseTex,vec2i(1,id),0);
                var tip: vec4f = textureLoad(poseTex,vec2i(2,id),0);
                var b: vec3f = elbow.xyz-eye;
                var c: vec3f = tip.xyz-eye;
                var q: vec3f = a-ray*dot(a,ray);
                var v: vec3f = 2.0*(b-a);
                var w: vec3f = a+c-2.0*b;
                var qv: vec3f = v-ray*dot(v,ray);
                var qw: vec3f = w-ray*dot(w,ray);
                for (var h: i32 = 0; h<2; h++) {
                    var lo: f32 = 0.5*f32(h);
                    var start: vec3f = q+lo*(qv+qw*lo);
                    var dir: vec3f = qv+qw*(0.5+2.0*lo);
                    var u: f32 = lo+clamp(-dot(start,dir)/max(0.000001,dot(dir,dir)),0.0,0.5);
                    for (var it: i32 = 0; it<2; it++) {
                        var local: vec3f = q+u*(qv+u*qw);
                        var tangent: vec3f = qv+2.0*u*qw;
                        u = clamp(u-dot(local,tangent)/max(0.000001,dot(tangent,tangent)),lo,lo+0.5);
                    }
                    if (u==0.5 && dot(q+0.5*(qv+0.5*qw),qv+qw)*(f32(h)-0.5)>0.0) { continue; }
                    var p: vec3f = a+u*(v+u*w);
                    var z: f32 = dot(p,ray);
                    if (z<0.12 || z>hit.x+3.37*root.w) { continue; }
                    var diff: vec3f = ray*z-p;
                    var width: f32 = root.w;
                    if (organ==0) { width *= 1.0-0.51*u; }
                    if (organ==1) { width *= (0.29+0.74*sqrt(sat(1.0-sq(2.0*u-1.0))))*(1.0-0.48*u*u); }
                    if (organ>=2) {
                        width *= (0.46+0.54*abs(cos(tip.w*8.0+u*4.287)))*(0.731+1.23*u)*(1.0-u*u);
                    }
                    var distance2: f32 = dot(diff,diff);
                    var bound: f32 = width*1.92;
                    if (organ==1 && id<273) { bound = max(bound,root.w*(1.13+0.76*u)); }
                    if (distance2>sq(bound+pitch*z)) { continue; }
                    if (organ==1 && id<273) {
                        var base: i32 = i32(floor(72.0*u));
                        for (var si: i32 = -11; si<=4; si++) {
                            var tooth: i32 = base+si;
                            if (tooth<0 || tooth>71) { continue; }
                            var baseSeed: vec4f = textureLoad(grainsTex,vec2i(tooth*2,id/4),0);
                            var seg: vec3f = textureLoad(grainsTex,vec2i(tooth*2+1,id/4),0).xyz-baseSeed.xyz;
                            var offset: vec3f = baseSeed.xyz-eye;
                            var proj: vec3f = seg-ray*dot(ray,seg);
                            var s: f32 = sat(-dot(offset,proj)/max(0.0000001,dot(proj,proj)));
                            var e: vec3f = offset+seg*s;
                            var drop: f32 = dot(e,ray);
                            var delta: vec3f = e-drop*ray;
                            var seedWidth: f32 = baseSeed.w*(0.074+0.931*sqrt(sat(1.0-sq(3.04*s-0.765))))*(1.0-0.731*s);
                            var radius: f32 = max(seedWidth,pitch*drop*(0.36+0.17*(1.0-s)));
                            var d2: f32 = dot(delta,delta);
                            if (d2>radius*radius) { continue; }
                            var nearZ: f32 = drop-sqrt(max(0.0,radius*radius-d2));
                            if (nearZ<hit.x) { hit = vec4f(nearZ,f32(id),s,f32(tooth)+2.0); }
                        }
                        width *= 0.51;
                    }
                    var bt: vec3f = normalize(cross(v+2.0*u*w,ray));
                    var across: f32 = dot(diff,bt)/max(width,pitch*z);
                    var form: f32 = 0.0;
                    if (organ==1 && id>=273) {
                        var roll: f32 = 0.36*across+tip.w;
                        var kernel: f32 = u*22.0+roll+0.41*sin(13.0*u+elbow.w*31.0);
                        var key: f32 = hashCell(vec2f(floor(kernel),f32(id)));
                        var d: f32 = abs(fract(kernel)-0.5);
                        var awn: f32 = sin(6.2831853*(kernel*2.0+roll*3.41+across*across));
                        var barbs: f32 = smoothstep(0.81-2.0*pitch*z,0.99,awn);
                        width *= 0.539+key*0.171+0.412*sqrt(sat(1.0-4.0*d*d))+0.216*barbs*key;
                        form = key+0.161*barbs;
                    }
                    width = max(width,0.46*pitch*z);
                    if (distance2>width*width) { continue; }
                    var front: f32 = z-sqrt(max(0.0,width*width-distance2));
                    if (front<hit.x) { hit = vec4f(front,f32(id),u,form); }
                }
            }
        }
    }
    return hit;
}

fn bedAt(p: vec2f) -> vec4f {
    return landLinear((p*58.0+vec2f(320.0,83.0))/vec2f(640.0,720.0));
}
fn terrain(eye: vec3f, ray: vec3f) -> f32 {
    if (ray.y> -0.038) { return 99.0; }
    var a: f32 = max(0.25,(eye.y-0.35)/(-ray.y));
    var d: f32 = a;
    for (var j: i32 = 0; j<61; j++) {
        var p: vec3f = eye+ray*d;
        if (p.z>10.73 || abs(p.x)>5.43) { break; }
        var y: f32 = p.y-bedAt(p.xz).x;
        if (y<=0.0) {
            for (var k: i32 = 0; k<4; k++) {
                var mid: f32 = (a+d)*0.5;
                var hit: vec3f = eye+ray*mid;
                if (hit.y>bedAt(hit.xz).x) { a = mid; } else { d = mid; }
            }
            return d;
        }
        a = d;
        // A shallow ray crosses more ground per vertical step. Restrict
        // the near steps to the width of the clinker height samples.
        var footprint: f32 = mix(0.058,0.016,smoothstep(0.12,0.38,-ray.y));
        d += footprint+max(y-0.041,0.0)*0.84;
    }
    return 99.0;
}
fn cinder(p: vec3f, ray: vec3f) -> vec3f {
    var at: vec4f = bedAt(p.xz);
    var e: vec2f = vec2f(0.018,0.0);
    var dx: f32 = bedAt(p.xz-e).x-bedAt(p.xz+e).x;
    var dz: f32 = bedAt(p.xz-e.yx).x-bedAt(p.xz+e.yx).x;
    var grit: f32 = noise2(p.xz*117.19);
    var n: vec3f = normalize(vec3f(dx+0.019*(grit-0.5),0.036,dz));
    var skylight: f32 = 0.046+0.331*sq(sat(dot(n,sundir())));
    var fleck: f32 = pow(sat(dot(reflect(ray,n),sundir())),13.0)*sq(grit);
    var ash: vec3f = vec3f(0.153,0.136,0.131)*(0.118+1.01*at.g*grit)*skylight;
    return ash+vec3f(0.4,0.313,0.26)*fleck+vec3f(0.791,0.054,0.014)*uniforms.ember*at.w;
}
fn frontier(eye: vec3f, ray: vec3f, uv: vec2f) -> vec3f {
    var sky: vec3f = solarLinear(uv).rgb;
    var t: f32 = tau();
    var slope: vec2f = ray.xy/ray.z;
    if (slope.y>0.29) { return sky; }
    for (var j: i32 = 2; j>=0; j--) {
        var rank: f32 = f32(j);
        var z: f32 = 16.0+rank*18.0;
        var x: f32 = (eye.x+(z-eye.z)*slope.x)/z;
        var a: f32 = 21.13*rank+4.13*x;
        var ridge: f32 = 0.065+0.024*rank+0.044*sin(3.1*x-0.91*rank)+0.021*cos(8.14*x+0.93*rank);
        ridge += 0.036*noise2(vec2f(a*1.8,rank))+0.009*noise2(vec2f(a*12.1,rank));
        var v: f32 = (eye.y+(z-eye.z)*slope.y)/z;
        var grit: f32 = noise2(vec2f(931.0*x,41.0*rank));
        ridge += 0.005*sq(grit);
        var below: f32 = ridge-v;
        if (below< -0.049) { continue; }
        var washed: f32 = noise2(vec2f(a,31.0*v)+vec2f(2.81*ridge));
        var furrows: f32 = sq(noise2(vec2f(98.0*x+53.0*v,84.0*v+10.71*washed)));
        var streak: f32 = noise2(vec2f(233.0*x,213.0*v));
        var slopeCol: vec3f = vec3f(0.074,0.069,0.065)*(0.143+0.691*washed+0.52*furrows+0.32*streak);
        slopeCol += vec3f(0.039,0.041,0.048)*(rank+0.46)*bell(9.0*below);
        sky = mix(sky,slopeCol,smoothstep(-0.0012,0.0012,below));
        if (j==1) {
            var front: f32 = noise2(vec2f(x*32.1,6.34))+0.3*noise2(vec2f(129.0*x,1.9));
            var flicker: f32 = noise2(vec2f(x*166.0+0.296*cos(4.0*t),57.0*v+sin(3.0*t)));
            var tongues: f32 = 0.016*sq(front)*smoothstep(0.51,0.73,front)*sq(flicker);
            var flame: f32 = bell((below+0.27*tongues-0.003)/(0.001+0.78*tongues));
            sky += vec3f(4.91,0.587,0.036)*flame*uniforms.ember*front*sq(grit+0.011);
            sky += vec3f(0.129,0.028,0.008)*uniforms.ember*sq(front)*bell(below*27.0);
        }
    }
    return sky;
}
fn husk(hit: vec4f, eye: vec3f, ray: vec3f) -> vec3f {
    var id: i32 = i32(hit.y);
    var organ: i32 = id%4;
    var a: vec4f = textureLoad(poseTex,vec2i(0,id),0);
    var b: vec4f = textureLoad(poseTex,vec2i(1,id),0);
    var c: vec4f = textureLoad(poseTex,vec2i(2,id),0);
    var u: f32 = hit.z;
    var center: vec3f = arch(a.xyz,b.xyz,c.xyz,u);
    var p: vec3f = eye+hit.x*ray;
    var axis: vec3f = normalize(mix(b.xyz-a.xyz,c.xyz-b.xyz,u));
    var kernel: f32 = hit.w;
    var bristle: f32 = 0.0;
    if (organ==1 && hit.w>1.5) {
        var tooth: i32 = i32(hit.w)-2;
        var baseSeed: vec4f = textureLoad(grainsTex,vec2i(tooth*2,id/4),0);
        var endSeed: vec4f = textureLoad(grainsTex,vec2i(tooth*2+1,id/4),0);
        center = mix(baseSeed.xyz,endSeed.xyz,u);
        axis = normalize(endSeed.xyz-baseSeed.xyz);
        kernel = endSeed.w;
        bristle = smoothstep(0.49,0.631,u);
    }
    var radial: vec3f = normalize(p-center);
    var n: vec3f = radial;
    var az: f32 = dot(radial,normalize(cross(axis,vec3f(0.17,0.13,1.0))));
    var st: vec2f = vec2f(az,u);
    var grain: f32 = noise2(st*vec2f(11.57,164.31)+vec2f(35.0*c.w));
    var fiber: f32 = noise2(st*vec2f(32.3,13.4)+vec2f(7.3*grain,0.0));
    var chop: f32 = noise2(st*vec2f(5.3,38.7));
    var curl: f32 = 0.079*grain+0.094*sin(az*16.1+u*4.7);
    n = normalize(radial+axis*curl+vec3f(0.19*(fiber-0.5)));
    var sheen: f32 = pow(sat(dot(reflect(ray,n),sundir())),13.0);
    var edge: f32 = pow(1.0-sat(-dot(n,ray)),3.0);
    var gloss: f32 = 0.737*sheen+0.241*edge+0.179*pow(sat(n.y),4.0)*chop;
    // Lengthwise fire-polished fibers split the lobe along the stalk.
    var halfLight: vec3f = normalize(sundir()-ray);
    var ribbon: f32 = bell(dot(halfLight,axis)*5.3)*pow(sat(dot(n,halfLight)),4.0);
    gloss += (0.71+0.85*chop)*ribbon*(0.04+0.52*sq(fiber));
    var diffuse: f32 = 0.543+1.01*sat(dot(n,sundir()));
    var col: vec3f = vec3f(0.079,0.068,0.061)*(0.35+0.81*chop)*diffuse*(0.54+0.81*fiber);
    col += vec3f(0.683,0.481,0.433)*gloss*(0.31+1.4*grain);
    var glow: f32 = 0.087*smoothstep(0.734,0.892,grain+0.171*chop)*fiber;
    if (organ==1) {
        col += vec3f(0.49,0.32,0.19)*grain*(0.19+0.74*kernel)*bristle;
        var seam: f32 = sin(149.0*u+az*4.21+1.83*chop);
        var hot: f32 = smoothstep(0.551,0.867,0.491*kernel+0.37*grain+0.22*chop+0.097*seam);
        var burn: f32 = 0.526+0.326*sin(3.0*tau()+f32(id)*4.71-6.41*u);
        col *= vec3f(0.93,0.803,0.747);
        var shell: f32 = smoothstep(0.11,0.71,dot(sundir(),n)+0.37)*kernel;
        col += vec3f(0.369,0.062,0.017)*shell*(0.16+0.738*grain);
        col += vec3f(0.327,0.019,0.007)*grain*(0.08+edge)*kernel;
        glow += smoothstep(0.03,0.91,hot)*(0.137+1.57*sq(grain)+0.68*edge+0.38*bristle)*burn;
    }
    col += uniforms.ember*vec3f(1.931,0.073,0.017)*glow;
    return col*(0.15+0.85*smoothstep(-0.03,0.68,p.y));
}
fn draw(uv: vec2f) -> vec4f {
    var eye: vec3f = camera();
    var ray: vec3f = viewRay(uv);
    var d: f32 = terrain(eye,ray);
    var hit: vec4f = stalks(eye,ray,d);
    var color: vec3f = vec3f(0.0);
    if (hit.y>=0.0) { color = husk(hit,eye,ray); }
    else if (d<50.0) { color = cinder(eye+ray*d,ray); }
    else { color = frontier(eye,ray,uv); }
    if (hit.x<40.0) {
        color = mix(color,vec3f(0.224,0.206,0.223),uniforms.veil*smoothstep(0.74,7.11,hit.x)*0.96);
    }
    return vec4f(color,hit.x);
}

@fragment
fn main(@location(0) uv: vec2f) -> @location(0) vec4f {
    return draw(vec2f(uv.x,1.0-uv.y));
}
