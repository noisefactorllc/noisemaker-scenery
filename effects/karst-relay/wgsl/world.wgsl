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
@group(0) @binding(1) var cloudSampler: sampler;
@group(0) @binding(2) var karstTex: texture_2d<f32>;
@group(0) @binding(3) var groveTex: texture_2d<f32>;
@group(0) @binding(4) var maskTex: texture_2d<f32>;
@group(0) @binding(5) var ridgeTex: texture_2d<f32>;
@group(0) @binding(6) var contactTex: texture_2d<f32>;
@group(0) @binding(7) var cloudTex: texture_2d<f32>;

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
fn wrap(v: f32, per: f32) -> f32 { return per*fract(v/per+0.5)-0.5*per; }
fn bell(v: f32) -> f32 { return exp(-v*v); }
fn taper(y: f32) -> f32 { return 0.0171*(y+13.0); }
fn bedJoint(layer: f32) -> f32 {
    return max(0.0,0.107-0.671*abs(fract(layer)-0.5));
}
fn bedding(p: vec3f) -> f32 { return 0.431*p.y+0.079*p.x; }
fn cycle() -> f32 { return 6.28318530718*fract(uniforms.time); }
fn lineHeight(z: f32) -> f32 {
    var x: f32 = wrap(z-10.0,48.0)/24.0;
    return (x*x-1.0)*(1.171+0.511*uniforms.sag);
}
fn camera() -> vec3f {
    var z: f32 = 48.0*fract(uniforms.travel);
    var t: f32 = cycle();
    return vec3f(-2.137+0.111*sin(3.0*t)+0.191*(uniforms.approach-0.5),lineHeight(z)-3.041+(uniforms.altitude-0.5)*1.1,z);
}
fn viewRay(uv: vec2f) -> vec3f {
    var t: f32 = cycle();
    var tall: f32 = 1.0-smoothstep(0.69,1.59,uniforms.resolution.x/uniforms.resolution.y);
    var p: vec2f = (uv-vec2f(0.5))*uniforms.resolution/min(uniforms.resolution.y,1.157*uniforms.resolution.x);
    p = turn(p,0.023*sin(3.0*t+0.431)+0.009*cos(t));
    var yz: vec2f = turn(vec2f(p.y,1.073-0.307*tall),0.103+0.031*sin(2.0*t+0.171)+0.031*tall);
    var xz: vec2f = turn(vec2f(p.x,yz.y),-0.057-0.121*(uniforms.approach-0.5)-0.071*tall);
    return normalize(vec3f(xz.x,yz.x,xz.y));
}
fn sun() -> vec3f { return normalize(vec3f(-0.311,0.049+0.043*uniforms.sunrise,1.0)); }
fn field(p: vec2f) -> vec4f {
    var q: vec2f = vec2f(clamp(p.x*10.66666667+511.5,0.0,1022.99),p.y*10.66666667-0.5);
    var f: vec2f = fract(q);
    var k: i32 = i32(q.x);
    var m: i32 = i32(floor(q.y)) & 511;
    var n: i32 = (m+1) & 511;
    var a: vec4f = mix(textureLoad(karstTex,vec2i(k,m),0),textureLoad(karstTex,vec2i(k+1,m),0),f.x);
    var b: vec4f = mix(textureLoad(karstTex,vec2i(k,n),0),textureLoad(karstTex,vec2i(k+1,n),0),f.x);
    return mix(a,b,f.y);
}
fn rock(p: vec3f) -> f32 {
    var h: vec2f = field(p.xz).xy;
    return max(h.x+taper(p.y)+bedJoint(bedding(p)),p.y-h.y);
}
fn limestone(p: vec3f, ray: vec3f, depth: f32, n: vec3f) -> vec3f {
    var m: vec4f = field(p.xz);
    var q: vec2f = vec2f(p.x + abs(wrap(p.z, 48.0)) * 0.771, p.y);
    // Crisp vertical Zhangjiajie sandstone fluting & strata fractures.
    var flute: f32 = fbm(q * vec2f(7.8, 0.42));
    var strata: f32 = 0.5 + 0.5 * sin(p.y * 2.8 + 4.2 * flute);
    var grain: f32 = fbm(q * 9.5);
    var foliage: f32 = smoothstep(0.39, 0.67, m.w * 0.31 + 0.31 * grain + 0.41 * n.y + 0.17 * flute + 0.27 * uniforms.overgrowth - 0.13);
    var shelf: f32 = smoothstep(0.117,0.57,n.y);
    var drape: f32 = smoothstep(0.41,0.73,m.w+0.31*(grain-0.51)+0.43*(flute-0.57));
    var velour: f32 = smoothstep(0.53,0.81,grain+0.19*(strata-0.5));
    var cap: f32 = smoothstep(-1.13,0.0,p.y-m.y);
    foliage *= sat(0.051+0.73*shelf+0.791*drape*velour+0.817*cap);
    var fissure: f32 = smoothstep(0.24, 0.58, m.z * 0.28 + flute * 0.48 + grain * 0.24);
    var rockDark: vec3f = vec3f(0.036, 0.028, 0.022);
    var rockOchre: vec3f = vec3f(0.84, 0.62, 0.42) * (0.76 + 0.24 * strata);
    var base: vec3f = mix(rockDark, rockOchre, fissure);
    var lushPine: vec3f = mix(vec3f(0.012, 0.044, 0.024), vec3f(0.145, 0.365, 0.042), smoothstep(0.24, 0.72, grain));
    base = mix(base, lushPine, foliage);
    var lit: f32 = sat(dot(n, sun()));
    var occl: f32 = sat(1.791 * rock(p + sun() * 0.911));
    var rim: f32 = sq(1.0 - sat(dot(-ray, n)));
    var ambient: vec3f = vec3f(0.131, 0.219, 0.239) * (0.107 + 0.33 * n.y + 0.59 * grain);
    var direct: vec3f = vec3f(4.25, 1.85, 0.52) * (lit + 0.14 * foliage + 0.15 * rim) * occl;
    var col: vec3f = (direct + ambient) * base * (0.109 + 1.31 * grain);
    var moss: f32 = smoothstep(0.28, 0.68, grain + 0.28 * flute - 0.12);
    var breakup: f32 = noise2(q * 29.0);
    var leafRim: vec3f = vec3f(0.22, 0.34, 0.035) * sq(moss) * sq(breakup) * foliage;
    var glint: f32 = pow(sat(dot(reflect(ray, n), sun())), 36.0);
    col += (leafRim + glint * vec3f(1.15, 0.74, 0.24)) * (1.0 - smoothstep(18.0, 42.0, depth));
    var seam: f32 = abs(flute-0.39+0.037*(grain-0.5));
    var charBand: f32 = 1.0-0.73*bell(seam*41.0);
    var mark: vec2f = vec2f(abs(wrap(p.z,48.0)),p.y);
    var quarry: f32 = noise2(mark*vec2f(17.3,1.31));
    var sunStreaks: f32 = smoothstep(0.391,0.77,quarry+0.43*m.z);
    var warmth: vec3f = vec3f(1.31,0.79,0.37)*(0.21+0.41*grain);
    col *= 0.57+0.81*quarry;
    col += warmth*(1.0-foliage)*sq(sat(-n.x+0.31*n.y))*sunStreaks*occl*uniforms.sunrise;
    col *= 1.0-0.41*smoothstep(0.031,0.107,bedJoint(bedding(p)));
    var east: f32 = smoothstep(0.07,0.83,-n.x+0.61*n.z+0.39*n.y);
    var scar: f32 = bell((p.y+16.1)*0.131)*(0.37+0.931*bell(p.x*0.179));
    col += vec3f(2.39,1.337,0.631)*scar*sat(east+0.137)*sq(fissure)*sunStreaks*(1.0-foliage)*uniforms.sunrise;
    var face: f32 = sat(0.23-0.67*n.x+0.37*n.z+0.29*n.y);
    var chalk: f32 = sq(sat(0.31*grain+0.63*flute+0.39*quarry));
    var light: vec3f = vec3f(0.83,0.471,0.219)*face*chalk;
    var gouge: f32 = smoothstep(0.311,0.581,0.47*grain+0.53*flute);
    col += light*(0.17+0.79*sq(gouge))*(1.0-foliage);
    col *= 0.531+0.61*gouge;
    var dew: f32 = sat(-n.z+0.31*n.y)*gouge*bell((p.x+9.17)*0.311)*bell((p.y+5.0)*0.211);
    col += vec3f(0.391,0.233,0.117)*dew*sq(chalk)*(1.0-foliage);
    return col*mix(charBand,1.0,0.677*foliage);
}
fn vista(ray: vec3f) -> vec3f {
    var t: f32 = cycle();
    var q: vec2f = ray.xy / max(ray.z, 0.29);
    var d: f32 = length(ray - sun());
    var disk: vec3f = vec3f(28.0, 17.5, 6.2) * (1.0 - smoothstep(0.007, 0.011, d));
    var fire: vec3f = vec3f(1.691, 0.481, 0.211);
    var st: vec2f = vec2f(q.x, 2.937*q.y+0.11*q.x) + 0.032 * vec2f(sin(t), cos(t));
    st += 0.041*vec2f(fbm(st*6.31),fbm(st*13.31+vec2f(19.71)));
    var f: f32 = fbm(st * 4.4);
    var g: f32 = fbm(st * 16.8 + vec2f(7.0));
    var clouds: f32 = f * 0.68 + g * 0.32;
    // Deep slate-cerulean twilight sky grading into molten gold-apricot sunrise.
    var c: vec3f = mix(vec3f(1.07, 0.311, 0.101), vec3f(0.14, 0.23, 0.32), smoothstep(0.015, 0.65, d));
    c += fire * bell(7.8 * d) + fire * 0.48 * bell(q.y * 5.6);
    // Dramatic golden-underside cumulus clouds over slate cloud bellies.
    var cloudDark: vec3f = vec3f(0.11, 0.12, 0.16);
    var cloudAmber: vec3f = vec3f(1.48, 0.78, 0.42);
    var cloudCol: vec3f = mix(cloudDark, cloudAmber, sat(1.65 - 2.15 * clouds) * (0.117 + 0.67 * bell(d * 2.1)));
    var opacity: f32 = smoothstep(0.26, 0.54, clouds) * smoothstep(0.031, 0.201, q.y);
    c = mix(c, cloudCol, opacity) + fire * 1.25 * bell((clouds - 0.39) * 10.0) * opacity * bell(d * 2.8);
    var solar: f32 = smoothstep(0.017,0.197,q.y);
    var relief: f32 = fbm(st*44.1+vec2f(11.0,7.0));
    var curl: f32 = 0.53*clouds+0.29*g+0.18*relief;
    var pit: f32 = smoothstep(0.39,0.71,curl);
    var rim: f32 = bell((curl-0.431)*23.73);
    var forwardGlow: f32 = 0.091+0.91*bell(d*2.73);
    var wisps: vec3f = vec3f(1.611,0.491,0.117)*rim*forwardGlow*(0.27+0.961*relief);
    c = mix(c,c*vec3f(0.43,0.47,0.57),pit*solar)+wisps*solar;
    c *= 0.51+0.49*bell(d*4.13);
    c = mix(c,c*vec3f(0.43,0.691,0.91)+vec3f(0.041,0.077,0.107),smoothstep(0.019,0.57,q.x));
    c += disk+vec3f(0.031,0.041,0.057);
    c *= vec3f(1.0,0.93,0.87);
    // Field channels carry ridge height, sun-facing ridges, gullies and mist.
    for (var i: i32 = 0; i < 6; i++) {
        var id: f32 = f32(i);
        var u: f32 = clamp(q.x*291.0+1023.5,0.0,2046.99);
        var a: vec4f = textureLoad(ridgeTex,vec2i(i32(u),i),0);
        var b: vec4f = textureLoad(ridgeTex,vec2i(i32(u)+1,i),0);
        var m: vec4f = mix(a,b,fract(u));
        var coast: f32 = m.x-q.y;
        var dusk: f32 = smoothstep(-0.31,0.411,q.x);
        var taperOff: f32 = smoothstep(-0.0017,0.0047,coast);
        var tops: f32 = sq(sat(1.0-8.3*coast));
        var pitLight: f32 = sat(0.53+53.0*(b.x-a.x));
        var base: vec3f = mix(vec3f(0.123,0.117,0.139),vec3f(0.021,0.061,0.061),id*0.2);
        var shore: f32 = 0.097+0.891*bell(d*3.41);
        var glow: vec3f = vec3f(0.897,0.349,0.11)*shore;
        var slope: f32 = noise2(vec2f((q.x-0.3*q.y)*79.31,id+q.y*21.71));
        var patina: vec3f = base*(0.39+0.49*m.z+0.53*slope);
        patina += glow*tops*(0.13+0.19*pitLight)*m.y;
        var mist: f32 = sat((1.0-tops)*(0.51+0.471*m.w)+0.139*relief+0.021*(5.0-id));
        var valley: vec3f = vec3f(0.131,0.207,0.23)+glow*0.31;
        patina += vec3f(0.019,0.067,0.087)*dusk;
        c = mix(c,mix(patina,valley,mist)+glow*(0.43-0.069*id),taperOff);
    }
    return c;
}
fn columnAt(st: vec2f) -> vec4f {
    let p = vec2f(384.0+clamp(st.x,-47.99,47.99)*8.0,384.0*fract(st.y/48.0));
    return textureSampleLevel(cloudTex,cloudSampler,(p+vec2f(0.5))/vec2f(769.0,385.0),0.0);
}
// Integrate along the part of the view ray between the cloud deck's
// upper and lower limits. Stop at the first pine or stone in front of it.
fn air(eye: vec3f, ray: vec3f, c: vec3f, depth: f32) -> vec3f {
    var lim: f32 = min(depth,87.0);
    var d: f32 = length(ray-sun());
    var tint: vec3f = vec3f(1.93,0.791,0.219)*(0.37+uniforms.sunrise);
    var phase: f32 = bell(d*3.41);
    var slope: f32 = (ray.x+0.311*ray.z)/max(0.031,sun().y-ray.y);
    var u: f32 = slope*8.21+0.113*sin(cycle());
    var shafts: f32 = noise2(vec2f(u,17.0))*0.61+noise2(vec2f(2.73*u,11.0))*0.39;
    var fan: f32 = smoothstep(0.017,0.23,sun().y-ray.y)*(1.0-smoothstep(0.431,1.41,abs(slope)));
    var flares: f32 = smoothstep(0.371,0.731,shafts)*fan;
    var entry: f32 = (eye.y+7.0)/max(-ray.y,0.0001);
    var last: f32 = min(lim,(eye.y+28.31)/max(-ray.y,0.0001));
    var sum: vec3f = vec3f(0.0);
    var through: f32 = 1.0;
    if (entry<last) {
        var stepD: f32 = (last-entry)/20.0;
        for (var j: i32 = 0; j<20; j++) {
            var dist: f32 = entry+(f32(j)+0.51)*stepD;
            var p: vec3f = eye+dist*ray;
            var curl: vec2f = vec2f(sin(1.37*p.y+0.52359878*p.z),cos(1.631*p.y-0.57*p.x));
            var cloud: vec4f = columnAt(p.xz+0.711*curl);
            var h: f32 = p.y-cloud.x;
            var low: f32 = 1.0-smoothstep(-7.0,-1.1,h);
            var plume: f32 = bell(h*0.731);
            var mist: f32 = bell((h-3.61)*1.13)*sq(cloud.y);
            var density: f32 = (0.293*plume*cloud.y+0.067*mist+0.0171*low)*smoothstep(-28.31,-26.7,p.y);
            var absorbed: f32 = 1.0-exp(-density*stepD*uniforms.haze);
            var layers: f32 = smoothstep(-1.91,3.37,p.y-cloud.w);
            var daylight: f32 = sat(cloud.z*(0.69+0.231*h));
            var silver: vec3f = mix(vec3f(0.034,0.089,0.108),vec3f(0.637,0.719,0.691),daylight);
            var inscatter: vec3f = silver+tint*(0.21*layers+0.29*cloud.z)*phase;
            sum += through*absorbed*inscatter;
            through *= 1.0-absorbed;
        }
    }
    var summitHaze: f32 = smoothstep(21.0,71.0,depth)*(1.0-smoothstep(64.0,87.0,depth));
    var high: vec3f = mix(vec3f(0.111,0.19,0.231),vec3f(0.551,0.271,0.153),phase);
    var shaded: vec3f = mix(c,high,0.67*summitHaze*uniforms.haze);
    var hazeLight: f32 = 1.0-exp(-lim*0.033);
    var streak: vec3f = tint*(0.037*phase+0.127*flares*smoothstep(12.0,53.0,lim)+0.273*bell(17.31*d))*hazeLight*uniforms.haze;
    return shaded*through+sum+streak*(0.51+0.49*through);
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
        for (var ch: i32 = 0; ch < 4; ch++) {
            var data: u32 = u32(bits[ch]);
            if (data==0u) { continue; }
            for (var j: i32 = 0; j < 24; j++) {
                if (data == 0u) { break; }
                var tree: i32 = i32(bitcast<u32>(f32(data & (~data + 1u))) >> 23u)-127;
                data = data & (data-1u);
                var index: i32 = k*96+ch*24+tree;
                var a: vec4f = textureLoad(groveTex,vec2i(index%192,index/192),0);
                var p: vec3f = (vec3f(eye.xy,0.0)-a.xyz)/a.w;
                var center: vec3f = vec3f(0.0,0.57,0.0)-p;
                var d: f32 = dot(center,ray);
                if (d<0.0 || length(center-ray*d)>1.23 || (d-1.23)*a.w > result.a) { continue; }
                var id: f32 = f32(index%192);
                var lean: f32 = 0.213*sin(id*53.11);
                if (id >= 180.0) { lean = 0.521+0.131*sin(3.11*id); }
                var axis: vec3f = vec3f(lean,0.997,0.0);
                var rimPine: bool = id>=162.0 && id<180.0;
                if (rimPine) {
                    var bearing: f32 = 0.34906585*(id-162.0)+0.071;
                    axis = vec3f(0.361*sin(bearing),0.86,0.361*cos(bearing));
                }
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
                    if (rimPine && i<3) {
                        h = 0.117*b;
                        delta = vec3f(axis.x*0.87,-0.207+0.107*b,axis.z*0.87)+0.127*delta;
                    }
                    var off: vec3f = p-axis*h;
                    var u: f32 = limb(off,ray,delta);
                    var stem: vec3f = off-u*delta;
                    var along: f32 = -dot(ray,stem);
                    if (along < nearest && length(stem+ray*along) < 0.017-0.01*u) {
                        nearest = along;
                        col = vec3f(0.019,0.017,0.013);
                    }
                    var scale: vec3f = vec3f(1.0,1.911+0.361*sin(7.13*z),1.0);
                    if (rimPine && i<3) { scale = vec3f(1.0,1.31,1.0); }
                    var oc: vec3f = (off-delta)*scale;
                    var dir: vec3f = ray*scale;
                    var mid: f32 = -dot(oc,dir)/dot(dir,dir);
                    var span: f32 = 0.297-0.021*b;
                    var hit: vec3f = oc+dir*mid;
                    var r: f32 = length(hit)/span;
                    if (r > 1.24 || mid > nearest+1.26*span) { continue; }
                    var q: vec2f = vec2f(hit.x+hit.z*0.31,hit.y)/span+vec2f(z,b);
                    var leaf: f32 = noise2(q*7.3);
                    var twig: f32 = noise2(q*21.17);
                    var pine: f32 = noise2(q*51.31);
                    var wd: f32 = 0.427+0.523*leaf+0.189*twig+0.097*pine;
                    if (r > wd) { continue; }
                    var depth: f32 = mid-span*sqrt(max(0.0,wd*wd-r*r))/length(dir);
                    if (depth >= nearest) { continue; }
                    nearest = depth;
                    var light: f32 = sat(0.171+(hit.y-hit.x)*1.71+0.51*(twig-0.5)+0.43*(leaf-0.5)+0.57*(pine-0.5));
                    var bark: vec3f = vec3f(0.004,0.021,0.019)+vec3f(0.071,0.11,0.021)*light;
                    col = bark+vec3f(0.631,0.541,0.091)*sq(light)*twig;
                }
                var depth: f32 = nearest*a.w;
                if (depth <= 0.0 || depth >= result.a-0.0001) { continue; }
                var amount: f32 = 1.0-smoothstep(61.0,71.0,depth);
                if (amount<=0.0) { continue; }
                result = vec4f(mix(result.rgb,col,amount),depth);
                layerDepth = mix(layerDepth,depth,amount);
            }
        }
    }
    return vec4f(result.rgb,layerDepth);
}
fn draw(uv: vec2f) -> vec4f {
    var eye: vec3f = camera();
    var ray: vec3f = viewRay(uv);
    var size: vec2i = vec2i(textureDimensions(contactTex,0));
    var hit: vec4f = textureLoad(contactTex,min(vec2i(uv*vec2f(size)),size-vec2i(1)),0);
    var dist: f32 = hit.w;
    var fog: vec3f = vec3f(0.0);
    var fade: f32 = 1.0;
    var col: vec3f = vec3f(0.0);
    if (dist < 90.0) {
        var p: vec3f = eye+ray*dist;
        fade = max(smoothstep(63.0,88.0,dist),smoothstep(41.0,47.0,abs(p.x)));
        col = limestone(p,ray,dist,hit.xyz);
    }
    if (fade>0.0) { fog = vista(ray); }
    col = mix(col,fog,fade);
    var result: vec4f = groveShade(eye,ray,vec4f(col,dist));
    return vec4f(air(eye,ray,result.rgb,result.a),result.a);
}

@fragment
fn main(@location(0) uv: vec2f) -> @location(0) vec4f {
    return draw(vec2f(uv.x,1.0-uv.y));
}
