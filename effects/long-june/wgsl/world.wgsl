// SPDX-FileCopyrightText: 2026 Noise Factor LLC
// SPDX-License-Identifier: MIT

struct Uniforms {
    resolution: vec2f,
    time: f32,
    travel: f32,
    approach: f32,
    altitude: f32,
    wind: f32,
    bloom: f32,
    sunset: f32,
    motes: f32,
    focus: f32,
}
@group(0) @binding(0) var<uniform> uniforms: Uniforms;
@group(0) @binding(1) var plantsTex: texture_2d<f32>;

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
    var t: f32 = fract(uniforms.time)*6.28318531;
    return vec3f(0.21*(uniforms.travel-0.5)+0.057*sin(t*2.0),0.87+0.33*(uniforms.altitude-0.5)+0.039*sin(t*3.0),0.47*(uniforms.approach-0.5));
}

fn viewRay(uv: vec2f) -> vec3f {
    var t: f32 = fract(uniforms.time)*6.28318531;
    var film: vec2f = (uv-vec2f(0.5))*uniforms.resolution/min(uniforms.resolution.y,uniforms.resolution.x*1.32);
    film = turn(film,0.017*cos(2.0*t+0.5));
    var yz: vec2f = turn(vec2f(film.y,0.96),0.077+0.033*sin(t+0.86));
    var xz: vec2f = turn(vec2f(film.x,yz.y),0.083*(uniforms.travel-0.5)+0.047*cos(2.0*t));
    return normalize(vec3f(xz.x,yz.x,xz.y));
}

fn sun() -> vec3f { return normalize(vec3f(-0.58,0.123+0.071*uniforms.sunset,1.0)); }

// Curves are evaluated at their own depths. The farm sits on the last meadow ridge.
fn groundLine(x: f32) -> f32 {
    return 0.111+0.091*sin(2.74*x-0.22)+0.009*sin(5.1*x+0.3);
}

fn valley(eye: vec3f, ray: vec3f, t: f32) -> vec3f {
    var s: vec2f = ray.xy/ray.z;
    var uv: vec2f = s+eye.xy/78.0;
    var solar: f32 = length(ray-sun());
    var gold: vec3f = vec3f(2.41,1.02,0.29);
    var sky: vec3f = vec3f(0.0);
    var below: f32 = groundLine(uv.x)-uv.y;
    if (below <= 0.0) {
        var skyUV: vec2f = s*vec2f(2.81,7.4)+0.18*vec2f(sin(t),cos(t));
        var vapor: f32 = fbm(skyUV+vec2f(1.86*fbm(skyUV*0.67)));
        var cloud: f32 = smoothstep(0.49,0.63,vapor);
        var lining: f32 = exp(-49.0*abs(vapor-0.54));
        sky = mix(vec3f(0.089,0.39,0.78),vec3f(1.71,0.84,0.42),exp(-6.1*max(s.y-0.11,0.0)));
        sky = mix(sky,vec3f(0.091,0.057,0.084)+gold*(0.51+lining)*exp(-2.71*solar),cloud);
        sky += gold*(0.51+uniforms.sunset)*(0.27+0.39*(1.0-cloud))*exp(-4.1*solar);
        sky += vec3f(4.1,2.91,1.6)*(1.0-smoothstep(0.017,0.019,solar)+0.17*exp(-24.0*solar));
        for (var j: i32 = 0; j < 4; j++) {
            var k: f32 = 3.0-f32(j);
            var x: f32 = 3.1*(s.x+eye.x/(337.0-68.0*k))+11.71*k;
            var top: f32 = 0.089+0.131*fbm(vec2f(x,1.71))-0.042*k;
            var drop: f32 = top-s.y;
            if (drop > 0.0) {
                var field: vec2f = vec2f(7.14*x,drop*88.0+3.2*x);
                var crop: f32 = fbm(field+vec2f(noise2(field*0.41)));
                var ridge: vec3f = mix(vec3f(0.16,0.21,0.29),vec3f(0.21,0.26,0.041)*crop,0.28*k);
                sky = ridge+vec3f(0.59,0.31,0.16)*(0.41+drop*3.1)*exp(-0.49*k)+gold*exp(-4.3*solar)*0.29;
                break;
            }
        }
    } else {
        var cropUV: vec2f = vec2f(uv.x*9.1,below*39.1);
        var furrow: f32 = fbm(cropUV+vec2f(0.37*sin(3.14*uv.x)));
        var meadow: f32 = noise2(uv*vec2f(189.0,317.0));
        var bank: f32 = smoothstep(0.019,0.13,below);
        var red: f32 = smoothstep(0.32,0.76,furrow+0.77*meadow-0.39)*bank;
        sky = mix(vec3f(0.39,0.29,0.041),vec3f(0.12,0.14,0.013),furrow);
        sky *= 0.41+1.31*meadow;
        sky += vec3f(2.91,0.011,0.002)*red*red;
        var lane: f32 = abs(below-0.049-0.008*sin(uv.x*7.1));
        var hedge: f32 = exp(-206.0*abs(lane-0.009-0.006*furrow));
        sky *= 1.0-0.47*hedge;
        sky += gold*exp(-4.61*solar)*0.19;
    }
    // A farmhouse with two wings, hipped tiled roofs and a chimney.
    var p: vec2f = uv-vec2f(0.561,groundLine(0.561)-0.006);
    if (abs(p.x) < 0.156 && p.y > -0.027 && p.y < 0.128) {
        for (var j: i32 = 0; j < 2; j++) {
            var k: f32 = f32(j);
            var q: vec2f = (p-vec2f(0.071*k,-0.012*k))/(1.0-0.28*k);
            var roof: f32 = 0.061-0.166*abs(q.x);
            var side: f32 = smoothstep(-0.031,-0.029,q.x);
            var y: f32 = q.y+0.211*abs(q.x+0.031);
            var stone: f32 = noise2(q*vec2f(641.0,811.0));
            if (abs(q.x) < 0.082 && y > 0.0 && y < 0.061) {
                var windows: f32 = length((fract(vec2f(q.x*46.0,y*34.0))-vec2f(0.5))*vec2f(1.46,0.87));
                sky = vec3f(1.97,0.79,0.24)*(0.46+stone)*(1.0-0.81*side);
                sky *= 0.136+0.864*smoothstep(0.16,0.22,windows);
            }
            if (abs(q.x) < 0.087 && y > 0.057 && q.y < roof+0.013) {
                sky = vec3f(0.31,0.051,0.013)*(0.43+0.51*stone+0.36*cos(1840.0*q.x));
            }
            if (abs(q.x+0.024) < 0.0039 && q.y > 0.062 && q.y < 0.085) { sky = vec3f(0.39,0.12,0.023); }
        }
    }
    for (var i: i32 = 0; i < 12; i++) {
        var k: f32 = f32(i);
        var a: f32 = hashCell(vec2f(k,61.0));
        var x: f32 = 0.106+0.024*k+0.00191*k*k+0.034*a;
        if (i > 8) { x += 0.199; }
        var h: f32 = 0.047+0.102*x+0.061*a;
        var tree: vec2f = (uv-vec2f(x,groundLine(x)-0.007))/h;
        if (abs(tree.x) > 0.17 || tree.y < -0.051 || tree.y > 1.16) { continue; }
        var leaf: f32 = fbm(tree*vec2f(39.0,31.0));
        var r: f32 = length(vec2f(8.7*tree.x+0.18*(tree.y-0.61),2.21*(tree.y-0.58)));
        if (abs(tree.x) < 0.017 && tree.y < 0.32) { sky = vec3f(0.037,0.019,0.004); }
        if (r+0.31*tree.y < 0.91+0.61*leaf) {
            sky = vec3f(0.029,0.031,0.003)*(0.31+leaf)+vec3f(0.33,0.21,0.011)*sq(leaf)*sat(-9.0*tree.x);
        }
    }
    // Olive crowns break up the exposed break in slope.
    if (below > -0.071 && below < 0.14) {
        var grove: f32 = uv.x*13.71;
        var a: f32 = hashCell(vec2f(floor(grove),6.1));
        var h: f32 = 0.016+0.014*a;
        var x: f32 = (floor(grove)+0.5)/13.71;
        var q: vec2f = vec2f(uv.x-x,uv.y-groundLine(x)+0.041*(1.0-a))/h;
        var foliage: f32 = fbm(q*5.1);
        var d: f32 = length(q*vec2f(0.93,1.26));
        if (a > 0.17 && abs(q.x) < 0.071 && q.y < -0.29 && q.y > -1.17) { sky *= 0.47; }
        if (d < 0.66+0.69*foliage && a > 0.17) {
            sky = vec3f(0.12,0.15,0.041)*(0.21+foliage)*sat(0.46+q.y-q.x);
            sky += vec3f(0.31,0.21,0.091)*sq(foliage)*sat(-q.x+0.63);
        }
    }
    return sky;
}

// Perspective into the wheel ruts. Advect the near plants by a full field length.
fn track(eye: vec3f, ray: vec3f, t: f32) -> vec4f {
    var d: f32 = min(87.0,eye.y/max(-ray.y,0.001));
    var pos: vec3f = eye+ray*d;
    var color: vec3f = vec3f(0.0);
    if (d > 3.9) { color = valley(eye,ray,t); }
    var depth: f32 = 149.0;
    if (ray.y < -0.003) {
        var theta: f32 = pos.z*0.62831853+t;
        var cut: f32 = pos.x-0.18*sin(theta)-0.013*pos.z;
        var soil: vec2f = vec2f(8.0*pos.x+2.7*sin(theta),6.1*cos(theta)+1.7*pos.x);
        var pebble: f32 = fbm(soil*7.6+vec2f(1.7*noise2(soil*14.0)));
        var gravel: f32 = noise2(vec2f(57.1*pos.x,28.11*sin(theta*3.0)));
        var moss: f32 = fbm(soil*0.77);
        var path: vec3f = vec3f(0.143,0.067,0.017)*(0.19+1.61*sq(pebble)+0.61*sq(gravel));
        var clover: f32 = smoothstep(0.191,0.46,abs(cut)+0.24*pebble+0.19*moss);
        path = mix(path,vec3f(0.071,0.081,0.009)*(0.22+pebble),clover);
        color = mix(path,color,smoothstep(3.9,10.1,d));
        depth = d;
    }
    return vec4f(color,depth);
}

// Solve the ray against a cupped corolla in its own moving frame.
// Evaluate both roots so a near notch can reveal the opposite petal.
fn poppy(eye: vec3f, ray: vec3f, tip: vec4f, pose: vec4f, back: vec4f, t: f32) -> vec4f {
    var axis: vec3f = pose.xyz;
    var right: vec3f = normalize(cross(axis,vec3f(0.0,0.0,1.0)));
    var up: vec3f = cross(axis,right);
    var v: vec3f = eye-tip.xyz;
    var o: vec3f = vec3f(dot(v,right),dot(v,up),dot(v,axis))/tip.w;
    var d: vec3f = vec3f(dot(ray,right),dot(ray,up),dot(ray,axis));
    var cup: f32 = 0.72-0.41*uniforms.bloom+0.11*sin(3.0*t+pose.w*7.1);
    var aa: f32 = max(0.000001,cup*dot(d.xy,d.xy));
    var ab: f32 = cup*dot(o.xy,d.xy)-0.5*d.z;
    var ac: f32 = cup*dot(o.xy,o.xy)-o.z;
    var det: f32 = ab*ab-aa*ac;
    var hit: vec4f = back;
    if (det > 0.0) {
        for (var j: i32 = 0; j < 2; j++) {
            var root: f32 = (-ab+(1.0-2.0*f32(j))*sqrt(det))/aa;
            if (root <= 0.01 || tip.w*root > hit.a) { continue; }
            var p: vec3f = o+d*root;
            // Tilt neighbouring petals and slide along the ray to the folded surface.
            var len: f32 = length(p.xy);
            if (len > 1.18) { continue; }
            var uv: vec2f = p.xy/max(0.001,len);
            var fluteZ: f32 = 0.057*sin(7.1*uv.x+5.71*uv.y+t)+0.041*cos(11.0*uv.y+pose.w*14.1);
            var jacobian: f32 = d.z-2.0*cup*dot(d.xy,p.xy);
            if (abs(jacobian) > 0.081) {
                root += clamp(fluteZ*len*len/jacobian,-0.083,0.083);
                if (root <= 0.01 || root*tip.w >= hit.a) { continue; }
                p = o+d*root;
            }
            var r: f32 = length(p.xy);
            if (r > 1.13) { continue; }
            var radial: vec2f = turn(p.xy/max(0.0001,r),pose.w*5.9+uniforms.wind*0.11*sin(3.0*t+11.0*pose.w));
            var lobe: f32 = sq(2.0*radial.x*radial.y);
            var flute: f32 = noise2(radial*17.0+vec2f(2.81*r));
            var flutter: f32 = 0.049*sin(11.1*radial.x+6.4*radial.y+2.0*t);
            var lip: f32 = 0.876+0.09*sqrt(sat(lobe))+0.061*flute+flutter-0.113*pow(sat(1.0-lobe),16.0);
            if (r > lip) { continue; }
            var crease: f32 = fbm(p.xy*5.9+radial*4.2);
            var silkUV: vec2f = radial+vec2f(0.064*crease,0.036*flute);
            var tissue: f32 = fbm(silkUV*29.0+p.xy*2.71);
            var wrinkle: f32 = noise2(silkUV*84.1+vec2f(4.21*crease));
            var strand: f32 = noise2(silkUV*131.1+vec2f(3.81*tissue+r*7.0));
            var groove: f32 = 1.0-smoothstep(0.003,0.036,lobe);
            var tangent: vec3f = right*radial.y-up*radial.x;
            var normal: vec3f = normalize(axis-2.0*cup*(right*p.x+up*p.y)+tangent*(0.91*(flute-0.5)+1.87*(crease-0.5)+0.61*(tissue-0.5)));
            var trans: f32 = sat(-dot(normal,sun()));
            var fold: f32 = (0.14+0.91*sq(trans)+0.43*sat(normal.y))*(0.41+1.27*crease);
            fold *= 0.54+0.64*lobe;
            var speck: f32 = sq(sat(1.0-abs(dot(ray,normal))));
            var edge: f32 = exp(-61.0*(lip-r));
            var silk: vec3f = mix(vec3f(0.17,0.001,0.004),vec3f(4.91,0.137,0.015),sq(r)*0.83+0.28*tissue);
            silk *= (0.06+1.69*sq(tissue)+0.81*sq(strand)+0.34*wrinkle)*fold*(1.0-0.63*groove);
            silk += vec3f(1.27,0.13,0.037)*(0.26*speck+edge*0.91+0.13*pow(wrinkle,4.0))*trans;
            silk *= 0.22+0.78*smoothstep(0.11,0.31,r+0.057*flute);
            hit = vec4f(silk,root*tip.w);
        }
    }
    // Fluted capsule with a crown of anthers.
    var seed: vec3f = o-vec3f(0.0,0.0,0.139);
    var mid: f32 = -dot(seed,d);
    var projected: vec3f = seed+mid*d;
    var r2: f32 = dot(projected,projected);
    if (mid > 0.0 && mid*tip.w < hit.a && r2 < 0.081) {
        var rho: f32 = sqrt(r2);
        var dir: vec2f = projected.xy/max(length(projected.xy),0.0001);
        var pods: f32 = noise2(dir*31.0);
        var spikes: f32 = noise2(dir*79.0+vec2f(rho*6.1));
        var rim: f32 = 0.161+0.087*pods;
        if (rho < 0.127) {
            var cap: f32 = sqrt(0.016129-r2);
            var normal: vec3f = (projected-d*cap)/0.127;
            var flutes: f32 = 2.0*dir.x*dir.y;
            var ribs: f32 = sq(1.0-2.0*sq(flutes));
            var velvet: vec3f = vec3f(0.54,0.29,0.069)*(0.21+0.51*pods+0.36*ribs)*(0.31+0.81*sat(normal.y-normal.x));
            velvet += vec3f(1.1,0.54,0.21)*pow(sat(-normal.x),6.0)*ribs;
            hit = vec4f(velvet,(mid-cap)*tip.w);
        } else if (rho < rim && spikes > 0.29) {
            var dust: f32 = smoothstep(rim-0.041,rim,rho)*sq(spikes);
            hit = vec4f(vec3f(0.019,0.006,0.004)+vec3f(2.61,1.24,0.16)*dust,mid*tip.w);
        }
    }
    return hit;
}

fn stalk(eye: vec3f, ray: vec3f, a: vec3f, b: vec3f, behind: vec4f, width: f32, headZ: f32) -> vec4f {
    var seg: vec3f = b-a;
    var perp: vec3f = seg-ray*dot(seg,ray);
    var p: vec3f = a-eye;
    var u: f32 = sat(-dot(perp,p)/max(0.000001,dot(perp,perp)));
    var pos: vec3f = p+seg*u;
    var dist: f32 = dot(pos,ray);
    var separation: vec3f = ray*dist-pos;
    var r: f32 = length(separation);
    var pixel: f32 = max(0.0001,dist/uniforms.resolution.y);
    if (r > width+pixel || dist >= behind.a || dist < 0.12) { return behind; }
    var light: f32 = dot(separation,sun())/width;
    var hue: vec3f = mix(vec3f(0.011,0.024,0.001),vec3f(0.53,0.46,0.046),sq(sat(0.61+light)));
    var cover: f32 = 1.0-smoothstep(width-pixel,width+pixel,r);
    cover *= smoothstep(0.12,0.33,dist)*(1.0-smoothstep(7.4,9.41,headZ));
    return vec4f(mix(behind.rgb,hue,cover),mix(behind.a,dist,step(0.5,cover)));
}

fn grasses(eye: vec3f, ray: vec3f, back: vec4f, t: f32) -> vec4f {
    var sf: vec4f = back;
    var start: f32 = 10.0*fract(uniforms.time);
    var invZ: f32 = 1.0/ray.z;
    var shift: f32 = floor(start*3.0);
    for (var i: i32 = 0; i < 30; i++) {
        var k: f32 = 28.0-f32(i);
        var z: f32 = (k+shift)/3.0-start;
        var dist: f32 = (z-eye.z)*invZ;
        if (dist < 0.13 || dist > sf.a) { continue; }
        var p: vec2f = eye.xy+ray.xy*dist;
        if (p.y < -0.081 || p.y > 1.27+0.041*p.x) { continue; }
        var id: f32 = floor(30.0*fract((k+shift)/30.0)+0.17);
        var x: f32 = p.x-0.18*sin((k+shift)*0.20943951)-0.013*z;
        if (abs(x) < 0.16) { continue; }
        var verge: f32 = smoothstep(0.17,0.64,abs(x));
        var h: f32 = p.y-0.047*max(p.x,0.0);
        var gust: f32 = uniforms.wind*sin(2.0*t+0.56*id+x*1.14);
        var tend: f32 = sin(id*6.13+2.66*x);
        var w: f32 = 0.26*gust+0.19*tend+0.09*sin(id*4.1);
        // This slice passes through an integral row of the noise lattice.
        var u0: f32 = 9.1*x;
        var fracX: f32 = fract(u0);
        var strawNoise: f32 = mix(hashCell(vec2f(floor(u0),id)),hashCell(vec2f(floor(u0)+1.0,id)),fracX*fracX*(3.0-2.0*fracX));
        h += 0.23*strawNoise-0.079;
        var bend: f32 = x-h*h*w-0.24*h*sin(id*1.47);
        var u: f32 = bend*33.0+id*7.11;
        var herb: f32 = h-0.11*sin(1.41*x+id);
        var shoots: f32 = abs(fract(8.71*bend+id*9.11+herb*herb*tend*2.49)-0.5);
        var frond: f32 = (1.0-smoothstep(0.006,0.021,shoots))*(1.0-smoothstep(0.13,0.63,herb));
        var cover: f32 = frond*(1.0-smoothstep(7.0,9.09,z))*smoothstep(0.16,0.41,abs(x))*smoothstep(0.23,0.74,dist);
        if (cover > 0.5) { sf.a = min(sf.a,dist); }
        sf = vec4f(mix(sf.rgb,vec3f(0.081,0.13,0.014)*(0.36+strawNoise+herb+0.46*tend),cover),sf.a);
        var cell: vec2f = vec2f(floor(u),id);
        var a: f32 = hashCell(cell);
        var b: f32 = hashCell(cell+vec2f(11.0,61.0));
        var height: f32 = (0.16+0.46*a+0.54*b)*verge;
        if (h > height || height < 0.01) { continue; }
        var y: f32 = h/height;
        var dx: f32 = (fract(u)-0.5)+(0.5-b)*0.47*y;
        var grain: f32 = fract(y*11.31+a);
        var radius: f32 = (0.071+0.181*b)*(1.0-y*0.96);
        var wheat: f32 = smoothstep(0.79,0.89,y)*step(0.71,a);
        radius += wheat*((0.119+0.055*sin(26.41*grain))*sqrt(sat(5.9*(1.0-y))));
        var foot: f32 = min(0.41,19.1*dist/uniforms.resolution.y);
        var coverage: f32 = 1.0-smoothstep(radius-foot,radius+foot,abs(dx));
        var lit: f32 = sat(0.41+0.47*gust+0.27*a-0.84*dx);
        var straw: vec3f = mix(vec3f(0.029,0.046,0.004),vec3f(1.21,0.54,0.046),sat(0.66*lit+0.26*b));
        straw *= (0.16+1.01*sat(y))*(0.091+0.69*sq(a)+0.39*strawNoise);
        straw += vec3f(1.61,0.83,0.24)*wheat*grain*lit;
        var fade: f32 = smoothstep(-0.057,0.16,h)*smoothstep(0.14,0.46,dist)*(1.0-smoothstep(7.0,9.09,z));
        sf = vec4f(mix(sf.rgb,straw,fade*coverage),sf.a);
        if (fade*coverage > 0.5) { sf.a = min(sf.a,dist); }
    }
    return sf;
}
fn draw(uv: vec2f) -> vec4f {
    var t: f32 = fract(uniforms.time)*6.28318531;
    var eye: vec3f = camera();
    var ray: vec3f = viewRay(uv);
    var pixel: vec4f = track(eye,ray,t);
    if (ray.y < 0.61) {
        for (var i: i32 = 0; i < 36; i++) {
            var head: vec4f = textureLoad(plantsTex,vec2i(0,i),0);
            var d: f32 = (head.z-eye.z)/ray.z;
            if (d < -0.34 || d-0.84 > pixel.a) { continue; }
            var x: f32 = eye.x+ray.x*d;
            var y: f32 = eye.y+ray.y*d;
            var reach: f32 = 1.61*head.w;
            if (y > head.y+max(0.04+0.15*abs(ray.y/ray.z),reach*length(vec2f(1.0,ray.y/ray.z)))) { continue; }
            if (abs(x-head.x) > 0.36+head.w*1.66) { continue; }

            if (abs(x-head.x) < 0.291+0.15*abs(ray.x/ray.z) && y < head.y+0.041+0.15*abs(ray.y/ray.z)) {
                var joint: vec3f = textureLoad(plantsTex,vec2i(2,i),0).xyz;
                var base: vec3f = textureLoad(plantsTex,vec2i(3,i),0).xyz;
                pixel = stalk(eye,ray,base,joint,pixel,0.0091,head.z);
                pixel = stalk(eye,ray,joint,head.xyz,pixel,0.0071,head.z);
            }
            var prev: vec4f = pixel;
            var offset: vec3f = head.xyz-eye;
            var closest: f32 = length(offset-ray*dot(offset,ray));
            if (closest < 1.61*head.w) {
                pixel = poppy(eye,ray,head,textureLoad(plantsTex,vec2i(1,i),0),pixel,t);
            }
            if (pixel.a < prev.a) {
                var fade: f32 = smoothstep(0.08,0.33,pixel.a)*(1.0-smoothstep(7.4,9.41,head.z));
                // A barely visible petal must not occlude the next plant.
                pixel = vec4f(mix(prev.rgb,pixel.rgb,fade),mix(prev.a,pixel.a,step(0.5,fade)));
            }
        }
        pixel = grasses(eye,ray,pixel,t);
    }
    var flare: f32 = length(ray-sun());
    var rays: f32 = fbm(vec2f(ray.x*6.81,ray.y*5.1)+vec2f(0.26*sin(t),0.17*cos(t)));
    var haze: f32 = (0.051+0.43*smoothstep(0.3,3.41,pixel.a))*exp(-4.82*flare);
    var light: vec3f = vec3f(2.81,1.21,0.21)*(0.081+1.01*rays*rays)*haze;
    return vec4f(pixel.rgb+light,pixel.a);
}

@fragment
fn main(@location(0) uv: vec2f) -> @location(0) vec4f {
    return draw(vec2f(uv.x,1.0-uv.y));
}
