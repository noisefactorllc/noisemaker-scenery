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
    curl: f32,
    pulse: f32,
}
@group(0) @binding(0) var<uniform> uniforms: Uniforms;
@group(0) @binding(1) var landTex: texture_2d<f32>;
@group(0) @binding(2) var waveTex: texture_2d<f32>;
@group(0) @binding(3) var fluxTex: texture_2d<f32>;
@group(0) @binding(4) var poseTex: texture_2d<f32>;
@group(0) @binding(5) var boundsTex: texture_2d<f32>;
@group(0) @binding(6) var tilesTex: texture_2d<f32>;
@group(0) @binding(7) var solarTex: texture_2d<f32>;
@group(0) @binding(8) var cavityTex: texture_2d<f32>;
@group(0) @binding(9) var crestTex: texture_2d<f32>;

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

fn fluxLinear(uv: vec2f) -> vec4f {
    var extent: vec2f = vec2f(textureDimensions(fluxTex,0));
    var p: vec2f = clamp(uv*extent-vec2f(0.5),vec2f(0.0),extent-vec2f(1.001));
    var a: vec2i = vec2i(floor(p));
    var f: vec2f = fract(p);
    var lo: vec4f = mix(textureLoad(fluxTex,a,0),textureLoad(fluxTex,a+vec2i(1,0),0),f.x);
    var hi: vec4f = mix(textureLoad(fluxTex,a+vec2i(0,1),0),textureLoad(fluxTex,a+vec2i(1),0),f.x);
    return mix(lo,hi,f.y);
}

fn waveLinear(uv: vec2f) -> vec4f {
    var extent: vec2f = vec2f(textureDimensions(waveTex,0));
    var p: vec2f = clamp(uv*extent-vec2f(0.5),vec2f(0.0),extent-vec2f(1.001));
    var a: vec2i = vec2i(floor(p));
    var f: vec2f = fract(p);
    var lo: vec4f = mix(textureLoad(waveTex,a,0),textureLoad(waveTex,a+vec2i(1,0),0),f.x);
    var hi: vec4f = mix(textureLoad(waveTex,a+vec2i(0,1),0),textureLoad(waveTex,a+vec2i(1),0),f.x);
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
    var t: f32 = 6.28318530718*fract(uniforms.time);
    return vec3f(0.721*(uniforms.travel-0.5)+0.13*cos(t),0.609+0.661*uniforms.altitude+0.097*sin(2.0*t),1.71*(uniforms.approach-0.5));
}
fn viewRay(uv: vec2f) -> vec3f {
    var t: f32 = 6.28318530718*fract(uniforms.time);
    var film: vec2f = (uv-vec2f(0.5))*uniforms.resolution/max(0.643*uniforms.resolution.y,min(uniforms.resolution.y,uniforms.resolution.x*1.24));
    film = turn(film,0.021*cos(2.0*t+0.21));
    var yz: vec2f = turn(vec2f(film.y,0.939),-0.041+0.044*(uniforms.approach-0.5));
    var xz: vec2f = turn(vec2f(film.x,yz.y),0.103+0.104*sin(t+0.352));
    return normalize(vec3f(xz.x,yz.x,xz.y));
}

fn bell(x: f32) -> f32 { return exp(-x*x); }
fn tau() -> f32 { return 6.28318530718*fract(uniforms.time); }
fn driftX(z: f32) -> f32 {
    return 0.312*z-1.328*sin(z*0.267)-0.43+0.251*sin(0.743*z);
}
fn tunnel(p: vec3f) -> vec2f { return vec2f(p.x-driftX(p.z),1.367*(p.y-1.39)); }

// Pack the corner samples of every cell to interpolate with one lookup.
fn cavityHeight(uv: vec2f) -> f32 {
    var extent: vec2f = vec2f(textureDimensions(cavityTex,0));
    var p: vec2f = clamp(uv*extent-vec2f(0.5),vec2f(0.0),extent-vec2f(1.001));
    var f: vec2f = fract(p);
    var c: vec4f = textureLoad(cavityTex,vec2i(p),0);
    return mix(mix(c.x,c.y,f.x),mix(c.z,c.w,f.x),f.y);
}

// Polar angle without a transcendental per march step. Place the
// angular cut under the buried floor so carved pockets stay continuous.
fn bearing(p: vec2f) -> f32 {
    var a: vec2f = abs(p);
    var u: f32 = min(a.x,a.y)/max(0.0001,max(a.x,a.y));
    var w: f32 = u*u;
    var phi: f32 = u*(0.999866+w*(-0.330299+w*(0.180141+w*(-0.085133+w*0.020835))));
    if (a.y>a.x) { phi = 1.57079633-phi; }
    if (p.x<0.0) { phi = 3.14159265-phi; }
    return sign(p.y)*phi;
}
fn fieldUV(p: vec3f) -> vec2f {
    var m: vec2f = tunnel(p);
    var phi: f32 = 1.57079633+bearing(vec2f(m.y,-m.x));
    return (vec2f((phi+1.57079633)*81.48733086,166.0*sqrt(max(0.0,p.z+1.63)))+vec2f(1.0))/vec2f(514.0,1154.0);
}
fn stone(p: vec3f) -> vec4f {
    return landLinear(fieldUV(p));
}
fn hollow(p: vec3f) -> f32 {
    return cavityHeight(fieldUV(p))-length(tunnel(p));
}
fn rockHit(eye: vec3f, ray: vec3f, endDist: f32) -> f32 {
    var a: f32 = 0.18;
    if (eye.y<0.0) { a = max(a,-eye.y/max(ray.y,0.01)); }
    var d: f32 = a;
    for (var j: i32 = 0; j<46; j++) {
        if (j>=26 && eye.y<0.0) { break; }
        var p: vec3f = eye+ray*d;
        if (d>endDist || p.z>32.3) { break; }
        var v: vec2f = tunnel(p);
        var r: f32 = length(v);
        var h: f32 = 3.506-r;
        if (r>1.731) { h = cavityHeight(fieldUV(p))-r; }
        if (h<0.0) {
            for (var k: i32 = 0; k<4; k++) {
                var mid: f32 = 0.5*(a+d);
                if (hollow(eye+ray*mid)>0.0) { a = mid; } else { d = mid; }
            }
            return d;
        }
        if (d>=endDist) { break; }
        a = d;
        d = min(endDist,d+min(2.41,max(0.052+0.0202*d,h*0.652)));
    }
    return min(d,endDist);
}

fn lights(eye: vec3f, ray: vec3f, depth: f32, side: i32) -> vec4f {
    var q: vec2f = ray.xy/ray.z;
    var row: i32 = i32(floor((q.y+0.5)*128.0));
    var tile: i32 = i32(floor(q.x*14.0+20.0));
    if (tile<0 || tile>=40 || row<0 || row>=256) { return vec4f(0.0,0.0,0.0,depth); }
    var offset: f32 = q.y-((f32(row)+0.5)/128.0-0.5);
    row += side*256;
    var footprint: f32 = 1.528/min(uniforms.resolution.y,1.24*uniforms.resolution.x);
    if (side==1) { footprint = 0.00791; }
    var lit: vec3f = vec3f(0.0);
    var t: f32 = tau();
    var closest: f32 = depth;
    for (var g: i32 = 0; g<5; g++) {
        if (g>=2 && 5.312+(f32(g)*2.0-2.0)*3.42>eye.z+depth*ray.z+1.01) { break; }
        var mask: vec4f = textureLoad(tilesTex,vec2i(tile+40*g,row),0);
        if (dot(mask,vec4f(1.0))<0.5) { continue; }
        for (var k: i32 = 0; k<4; k++) {
            var bits: u32 = u32(mask[k]);
            for (var j: i32 = 0; j<24; j++) {
                if (bits==0u) { break; }
                var first: u32 = bits & (~bits+1u);
                var id: i32 = g*96+k*24+i32(bitcast<u32>(f32(first)) >> 23u)-127;
                bits = bits & (bits-1u);
                var p: vec4f = textureLoad(boundsTex,vec2i(id,row),0);
                var d: f32 = p.z/ray.z;
                if (d>depth+0.045) { continue; }
                var dy: f32 = p.w+offset;
                var dx: f32 = q.x-p.x-offset*p.y;
                var seed: f32 = hashCell(vec2f(f32(id),31.0));
                var thick: f32 = (0.0031+0.0061*seed)/p.z;
                var pitch: f32 = max(thick,footprint*0.584);
                var across: f32 = abs(dx)*inverseSqrt(1.0+sq(p.y));
                var line: f32 = bell(across/pitch)*sat(thick/pitch);
                var gate: f32 = smoothstep(-pitch,pitch,dy);
                var bulb: vec4f = textureLoad(poseTex,vec2i(16,id),0);
                var gap: vec2f = q-(bulb.xy-eye.xy)/(bulb.z-eye.z);
                var size: f32 = (0.011+0.028*sq(bulb.w))/p.z;
                var aa: f32 = max(footprint*0.791,size);
                var r2: f32 = dot(gap,gap)/sq(aa);
                var flash: f32 = 0.421+0.839*uniforms.pulse+0.297*cos(2.0*t+17.01*seed);
                var flame: f32 = (0.5+0.84*seed)*flash;
                var shine: f32 = (1.0-smoothstep(0.281,1.0,r2))*sat(size/aa);
                var halo: f32 = exp(-0.139*r2)+0.151*exp(-0.031*r2);
                var along: f32 = 0.36+0.53*sq(sin(2.0*t-1.763*p.z*dy+3.8*seed));
                var tipLight: vec3f = vec3f(4.81,2.73,0.37)*shine+vec3f(0.263,0.129,0.006)*halo*sat(size/aa);
                var sap: vec3f = mix(vec3f(1.0,0.565,0.006),vec3f(0.714,0.945,0.003),smoothstep(0.0,0.892,dy*p.z));
                var fade: f32 = exp(-0.07*d)*(1.0-0.991*smoothstep(10.3,21.3,d))*smoothstep(-0.021,0.12,depth-d);
                lit += fade*flame*(tipLight+sap*line*gate*along);
                if (shine+line*gate>0.65) { closest = min(d,closest); }
            }
        }
    }
    return vec4f(lit,closest);
}

fn stoneLight(p: vec3f, ray: vec3f, d: f32) -> vec3f {
    var s: vec4f = stone(p);
    var eps: f32 = 0.012+0.0029*d;
    var e: vec3f = vec3f(eps,0.0,0.0);
    var h: f32 = hollow(p);
    var n: vec3f = normalize(vec3f(hollow(p+e),hollow(p+e.yxy),hollow(p+e.yyx))-vec3f(h)+vec3f(0.00001));
    var coord: vec2f = fieldUV(p);
    var uv: vec2f = vec2f(22.91*coord.x+0.41*p.y,p.z+0.36*p.x-0.21*p.y);
    var pit: f32 = noise2(uv*16.31+vec2f(4.31*s.y));
    var grains: f32 = fbm(uv*23.31+vec2f(1.73*pit,2.12*s.y));
    var ore: f32 = smoothstep(0.33,0.639,s.y+0.31*(grains-0.41));
    var gap: f32 = smoothstep(0.49,0.792,0.537*pit+0.41*grains);
    var clay: vec3f = mix(vec3f(0.167,0.122,0.082),vec3f(0.295,0.329,0.287),ore);
    clay = mix(clay,vec3f(0.042,0.11,0.089),0.82*s.w);
    clay *= 0.453+0.77*grains+0.416*s.z;
    var occ: f32 = 0.18+0.82*sat(hollow(p+n*0.287)*3.11);
    occ *= 1.0-0.571*gap;
    n = normalize(n+vec3f(0.24*(grains-0.49),0.19*(gap-0.3),0.13*(pit-0.51)));
    var wet: vec3f = reflect(ray,n);
    var fres: f32 = 0.118+0.603*pow(1.0-sat(dot(n,-ray)),3.0);
    var blue: vec3f = normalize(vec3f(0.41,0.46,1.0));
    var shine: f32 = pow(sat(dot(wet,blue)),17.0);
    var col: vec3f = vec3f(0.077,0.152,0.141)*clay+vec3f(0.283,0.842,0.879)*(clay*sat(dot(n,blue))+vec3f(fres*shine));
    var zone: f32 = max(0.0,(p.z-5.312)/3.42);
    var lampZ: f32 = 5.312+3.42*(floor(zone)+smoothstep(0.33,0.67,fract(zone)));
    var bulb: vec3f = vec3f(driftX(lampZ),2.63,lampZ);
    bulb.x = mix(-2.617,bulb.x,smoothstep(5.312,8.732,lampZ));
    var sun: vec3f = normalize(bulb-p);
    var warm: f32 = sat(dot(sun,n));
    var hot: f32 = pow(sat(dot(wet,sun)),9.0+19.0*grains);
    var damp: f32 = 0.41+0.83*(1.0-smoothstep(0.15,0.86,p.y));
    var flux: f32 = (0.64+0.64*uniforms.pulse)*9.23/(1.0+dot(bulb-p,bulb-p));
    col += vec3f(1.081,0.81,0.309)*(clay*(0.13+0.75*warm)+vec3f(0.89*hot*damp*fres))*flux;
    col += vec3f(0.51,0.343,0.137)*sq(grains)*damp*(0.16+1.03*fres)*warm;
    var sidelight: f32 = bell((p.z-4.31)*0.471)*bell((p.x+3.21)*0.612);
    var luster: f32 = 0.11+1.47*sat(dot(n,normalize(vec3f(0.827,0.631,0.391))));
    col += vec3f(1.049,0.811,0.487)*sidelight*clay*luster*(0.47+1.11*fres);
    var seep: vec3f = vec3f(0.117,0.691,0.761)*smoothstep(6.1,19.33,p.z);
    col += seep*(0.084+0.872*grains)*sat(dot(n,blue)+0.27)*damp;
    col *= 1.0-0.561*smoothstep(0.72,0.873,pit);
    return col*occ*(0.38+0.73*smoothstep(-0.03,0.21,p.y));
}
// Past the detailed lip, project onto receding fluted arches. Each
// opening is evaluated in its own plane for the direct and reflected eye.
fn outlet(eye: vec3f, ray: vec3f, water: vec3f) -> vec3f {
    var sky: vec3f = water*1.686;
    for (var i: i32 = 0; i<4; i++) {
        var j: f32 = f32(i);
        var z: f32 = 57.0-8.5*j;
        var v: vec2f = eye.xy+ray.xy*((z-eye.z)/ray.z);
        var local: vec2f = v-vec2f(0.295*z+0.65*sin(j*2.11),1.13-0.19*j);
        local.y *= 1.473;
        var r: f32 = length(local);
        var tangent: vec2f = local/max(0.001,r);
        var a: f32 = noise2(7.18*tangent+vec2f(j*31.75));
        var b: f32 = noise2(33.415*tangent+vec2f(53.47*j));
        var gap: f32 = r-(2.71+0.292*j+0.793*a+0.211*b);
        var rim: f32 = bell(4.301*(gap-0.31));
        var wall: vec3f = vec3f(0.031,0.312,0.332)*(0.817-0.181*j)*(0.441+0.769*a);
        wall += vec3f(0.141,0.357,0.353)*rim*b;
        sky = mix(sky,wall,smoothstep(-0.063,0.131,gap));
    }
    return sky;
}
fn chamber(eye: vec3f, ray: vec3f, depth: f32) -> vec3f {
    var p: vec3f = eye+depth*ray;
    var glow: vec3f = normalize(vec3f(0.316,0.015,1.0));
    var dist: f32 = length(ray-glow);
    var skyColor: vec3f = vec3f(0.021,0.178,0.193)+vec3f(0.13,0.396,0.433)*bell(9.31*dist);
    var color: vec3f = skyColor;
    if (p.z>19.1) { color = outlet(eye,ray,skyColor); }
    if (p.z<32.3) { color = mix(stoneLight(p,ray,depth),color,smoothstep(19.1,32.3,p.z)); }
    var haze: f32 = (0.011+0.036*uniforms.veil)*min(20.0,max(depth-3.1,0.0));
    var fog: vec3f = vec3f(0.023,0.119,0.127)*(0.19+0.37*bell(2.1*dist))+skyColor*0.271*bell(11.1*dist);
    color = mix(color,fog,1.0-exp(-haze));
    color += 0.133*skyColor*smoothstep(18.0,31.0,p.z);
    return color;
}

// Direction from the pool toward the glowing skylight.
fn airSun() -> vec3f { return normalize(vec3f(0.241,0.693,1.0)); }
fn sunlight() -> vec3f { return -refract(-airSun(),vec3f(0.0,1.0,0.0),0.75); }
fn slopeSun() -> vec2f { return sunlight().xz/sunlight().y; }
fn seaUV(p: vec2f) -> vec2f {
    return (fract(p/vec2f(6.0,9.0))*vec2f(384.0,576.0)+vec2f(1.0))/vec2f(386.0,578.0);
}

fn waveAt(p: vec2f) -> vec4f { return waveLinear(seaUV(p)); }

fn causticAt(p: vec2f, depth: f32) -> f32 {
    var uv: vec2f = (fract(p/vec2f(6.0,9.0))*vec2f(144.0,216.0)+vec2f(1.0))/vec2f(146.0,218.0);
    var flux: vec2f = fluxLinear(uv).xy;
    return mix(flux.x,flux.y,smoothstep(3.14,7.31,depth));
}

// Pack the corner samples of every cell to interpolate with one lookup.
fn crestHeight(uv: vec2f) -> f32 {
    var extent: vec2f = vec2f(textureDimensions(crestTex,0));
    var p: vec2f = clamp(uv*extent-vec2f(0.5),vec2f(0.0),extent-vec2f(1.001));
    var f: vec2f = fract(p);
    var c: vec4f = textureLoad(crestTex,vec2i(p),0);
    return mix(mix(c.x,c.y,f.x),mix(c.z,c.w,f.x),f.y);
}

fn waterDist(eye: vec3f, ray: vec3f) -> f32 {
    if (ray.y>=-0.011) { return 53.0; }
    var a: f32 = (eye.y-0.006)/(-ray.y);
    var b: f32 = (eye.y+0.006)/(-ray.y);
    if (a>47.0) { return 53.0; }
    for (var i: i32 = 0; i<7; i++) {
        var mid: f32 = 0.5*(a+b);
        var p: vec3f = eye+mid*ray;
        if (p.y>crestHeight(seaUV(7.0*p.xz))/7.0) { a = mid; } else { b = mid; }
    }
    return 0.5*(a+b);
}
fn bedHeight(q: vec2f) -> f32 {
    var h: f32 = noise2(q*3.51);
    var w: f32 = noise2(q*8.37+vec2f(h*0.931));
    return -1.03+0.44*h+0.19*w+0.191*noise2(q*1.9);
}
fn shallows(p: vec3f, ray: vec3f, n: vec3f) -> vec3f {
    var bent: vec3f = refract(ray,n,0.75);
    var a: f32 = 0.0;
    var b: f32 = 1.83;
    for (var i: i32 = 0; i<8; i++) {
        var u: f32 = (a+b)*0.5;
        var at: vec3f = p+u*bent;
        if (at.y>bedHeight(at.xz)) { a = u; } else { b = u; }
    }
    var stoneP: vec3f = p+b*bent;
    var q: vec2f = stoneP.xz;
    var e: vec2f = vec2f(0.0091,0.0);
    var normal: vec3f = normalize(vec3f(bedHeight(q-e)-bedHeight(q+e),0.0182,bedHeight(q-e.yx)-bedHeight(q+e.yx)));
    var light: f32 = causticAt(7.0*(q-stoneP.y*slopeSun()),-7.0*stoneP.y);
    var m: f32 = noise2(q*33.7);
    var lum: f32 = (0.33+1.27*sat(dot(normal,sunlight())))*sq(light)*(0.61+m*0.51)*exp(-1.17*b);
    return vec3f(0.018,0.253,0.214)*lum;
}
fn surfaceColor(eye: vec3f, ray: vec3f, d: f32) -> vec3f {
    var p: vec3f = eye+d*ray;
    var w: vec3f = waveAt(7.0*p.xz).xyz;
    var fine: vec3f = waveAt(17.0*p.xz).xyz;
    var slope: vec2f = w.yz+0.319*fine.yz;
    var n: vec3f = normalize(vec3f(-slope.x,1.0,-slope.y));
    var back: vec3f = reflect(ray,n);
    var q: vec2f = back.xy/max(0.151,back.z);
    q = mix(vec2f(ray.x,-ray.y)/ray.z,q,0.277);
    var coord: vec2f = vec2f(0.5+q.x/2.6,max(0.0,q.y)/1.387);
    var glint: vec3f = solarLinear(coord).rgb;
    var fresnel: f32 = 0.026+0.952*pow(1.0-sat(dot(-ray,n)),4.11);
    var bed: vec3f = vec3f(0.002,0.021,0.014);
    if (d<9.15) { bed += shallows(p,ray,n)*(1.0-smoothstep(3.0,9.15,d)); }
    var gold: f32 = smoothstep(0.053,0.389,glint.r-glint.b);
    var skirt: f32 = smoothstep(-0.061,0.027,n.z);
    var col: vec3f = mix(bed,glint*(1.0+2.41*gold*skirt),0.299+0.701*fresnel);
    col += vec3f(0.014,0.016,0.017)*smoothstep(8.0,36.0,d);
    var gate: vec3f = vec3f(0.069,0.323,0.329);
    col = mix(col,gate,smoothstep(17.31,45.41,d)*0.78);
    return col;
}
fn draw(uv: vec2f) -> vec4f {
    var eye: vec3f = camera();
    var ray: vec3f = viewRay(uv);
    var water: f32 = waterDist(eye,ray);
    var depth: f32 = rockHit(eye,ray,water);
    var color: vec3f = vec3f(0.0);
    if (water<52.0 && depth>=water) { color = surfaceColor(eye,ray,water); }
    else { color = chamber(eye,ray,depth); }
    // A pendant can cross the waterline in projection. Test it against
    // the nearest opaque hit and keep its own depth for drifting motes.
    var sparks: vec4f = lights(eye,ray,depth,0);
    return vec4f(color+sparks.rgb,sparks.w);
}

@fragment
fn main(@location(0) uv: vec2f) -> @location(0) vec4f {
    return draw(vec2f(uv.x,1.0-uv.y));
}
