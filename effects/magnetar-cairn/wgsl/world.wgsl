// SPDX-FileCopyrightText: 2026 Noise Factor LLC
// SPDX-License-Identifier: MIT

struct Uniforms {
    resolution: vec2f,
    time: f32,
    travel: f32,
    approach: f32,
    altitude: f32,
    umbra: f32,
    storm: f32,
    corona: f32,
    current: f32,
    flux: f32,
    lift: f32,
    mercury: f32,
    roughness: f32,
    dustfall: f32,
    focus: f32,
}
@group(0) @binding(0) var<uniform> uniforms: Uniforms;
@group(0) @binding(1) var bedTex: texture_2d<f32>;
@group(0) @binding(2) var debrisTex: texture_2d<f32>;
@group(0) @binding(3) var fieldTex: texture_2d<f32>;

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

fn clockPhase() -> f32 { return 6.28318530718*fract(uniforms.time); }

fn camera() -> vec3f {
    var t: f32 = clockPhase();
    var x: f32 = 2.18*(uniforms.travel-0.5)+0.366*sin(2.0*t);
    var y: f32 = 1.465+1.76*(uniforms.altitude-0.5)+0.072*sin(t*3.0);
    var z: f32 = 2.99*(uniforms.approach-0.5);
    return vec3f(x,y,z);
}

fn viewRay(uv: vec2f) -> vec3f {
    var t: f32 = clockPhase();
    var up: f32 = 1.0-smoothstep(0.62,1.55,uniforms.resolution.x/uniforms.resolution.y);
    var p: vec2f = (uv-vec2f(0.5))*uniforms.resolution/min(uniforms.resolution.y,uniforms.resolution.x*1.188);
    p = turn(p,0.032*sin(2.0*t+0.451));
    var yz: vec2f = turn(vec2f(p.y,0.967-0.437*up-0.061*(uniforms.approach-0.5)),-0.003+0.064*(uniforms.altitude-0.5)+0.024*cos(t+0.17));
    var xz: vec2f = turn(vec2f(p.x,yz.y),0.127*(uniforms.travel-0.5)+0.079*up+0.056*sin(t));
    return normalize(vec3f(xz.x,yz.x,xz.y));
}
fn ridge(d: f32, w: f32) -> f32 { return exp(-sq(d/w)); }

fn eclipseAxis(t: f32) -> vec3f {
    return normalize(vec3f(0.342+0.026*cos(t),0.332+0.019*sin(t),1.0));
}

// The cooling shadow is framed by a turbulent ring of prominences.
// Noise follows the unit direction along the rim, including the azimuth wrap.
fn photosphere(ray: vec3f, t: f32) -> vec3f {
    var axis: vec3f = eclipseAxis(t);
    // Correct perspective stretch along the camera's off-axis tilt.
    var yaw: f32 = 0.127*(uniforms.travel-0.5)+0.079*(1.0-smoothstep(0.62,1.55,uniforms.resolution.x/uniforms.resolution.y))+0.056*sin(t);
    var pitch: f32 = -0.003+0.064*(uniforms.altitude-0.5)+0.024*cos(t+0.17);
    var u: vec2f = turn(axis.xz,-yaw);
    var v: vec2f = turn(ray.xz,-yaw);
    var a: vec2f = turn(vec2f(axis.y,u.y),-pitch);
    var b: vec2f = turn(vec2f(ray.y,v.y),-pitch);
    var q: vec2f = vec2f(v.x,b.x)/max(0.12,b.y)-vec2f(u.x,a.x)/max(0.12,a.y);
    var r: f32 = length(q);
    var extent: f32 = 0.052+0.054*uniforms.umbra;
    var d: f32 = r-extent;
    var polar: vec2f = q/max(0.0001,r);
    var spin: vec2f = turn(polar,t);
    var swell: vec2f = vec2f(cos(t),sin(t));
    var fire: f32 = fbm(spin*14.0+0.49*swell+vec2f(d*23.0));
    var shard: f32 = noise2(polar*63.0+0.7*swell);
    var rayBand: f32 = exp(-max(d,0.0)*(48.0+106.0*(1.0-fire)));
    var rim: vec3f = vec3f(2.92,1.03,0.841)*(0.095+1.62*sq(fire)+shard*0.346)*rayBand;
    rim += vec3f(8.7,5.5,3.91)*exp(-abs(d)*682.0);
    var inner: vec3f = vec3f(0.024,0.004,0.006)+vec3f(0.051,0.004,0.001)*exp(min(0.0,d)*64.0);
    if (d < -0.003) { return inner; }
    var p: vec2f = turn(q,-2.02*exp(-2.19*r)+0.061*sin(t));
    var swirl: vec2f = p*vec2f(3.42,6.76)+swell*0.277;
    var warp: vec2f = vec2f(fbm(swirl*0.82),fbm(swirl*0.91+vec2f(4.57)));
    var vortex: vec2f = swirl+2.22*warp;
    var curl: f32 = fbm(vortex);
    var halo: f32 = fbm(vortex+vec2f(0.055,0.095)+0.09*polar);
    var band: f32 = smoothstep(0.43,0.831,curl)*0.69+0.29*curl;
    var under: f32 = sat(0.269+5.696*(curl-halo));
    var flashes: f32 = sat(4.71*(halo-curl));
    var low: f32 = exp(-2.08*max(ray.y,0.0));
    var cloud: vec3f = mix(vec3f(0.071,0.003,0.005),vec3f(1.141,0.014,0.015),sat(0.17+1.12*under-1.46*band));
    cloud += vec3f(3.832,0.093,0.037)*sq(flashes);
    cloud += vec3f(0.309,0.09,0.087)*sq(low);
    cloud *= (0.27+1.21*uniforms.storm)*(0.415+low);
    return mix(inner,cloud+rim*(0.54+1.02*uniforms.corona),smoothstep(-0.00107,0.0008,d));
}

fn peaks(ro: vec3f, rd: vec3f, t: f32) -> vec3f {
    var p: vec2f = rd.xy/rd.z;
    var col: vec3f = vec3f(0.0);
    var transmission: f32 = 1.0;
    for (var j: i32 = 0; j < 4; j++) {
        if (p.y > 0.377) { break; }
        var f: f32 = f32(3-j);
        var z: f32 = 289.0/(1.0+0.204*f*f);
        var q: vec2f = p*(1.0-ro.z/z)+ro.xy/z;
        var x: f32 = q.x;
        var shoulder: f32 = abs(sin(x*3.96+0.931*f));
        var h: f32 = 0.081+0.067*shoulder-0.0315*f+0.059*x;
        h += 0.081*exp(-sq(4.46*(x+0.83)));
        h += 0.069*exp(-sq(15.7*(x-0.686-0.066*f)));
        h -= 0.044*exp(-sq(7.3*(x+0.196)));
        if (p.y > h+0.121) { continue; }
        var m: f32 = q.x*12.18+f*16.27;
        var ridged: f32 = abs(fbm(vec2f(m,2.7))-0.535);
        var tooth: f32 = 1.0-abs(2.0*noise2(vec2f(1.634*m,f))-1.0);
        var cap: f32 = h+0.239*(ridged-0.123)+0.026*(tooth-0.48);
        var dh: f32 = cap-q.y;
        if (dh < -0.0015) { continue; }
        var slope: vec2f = vec2f(m+4.6*dh,q.y*5.2);
        var stone: f32 = fbm(slope*6.3);
        var wall: f32 = fbm(vec2f(m-4.0*dh,q.y*8.44)*2.8+vec2f(stone));
        var talus: f32 = fbm(q*152.4+vec2f(stone*2.14));
        var veins: f32 = smoothstep(0.715,0.825,wall*0.63+stone*0.34+talus*0.4-0.846*dh-0.2*f);
        var light: f32 = smoothstep(0.27,0.74,stone*0.49+wall*0.56);
        var rock: vec3f = vec3f(0.009,0.006,0.012)+vec3f(0.064,0.024,0.028)*(0.39+talus)*light;
        rock += vec3f(0.226,0.141,0.124)*veins*sat(dh*36.7);
        var veil: f32 = fbm(vec2f(1.22*m,q.y*65.0)+vec2f(0.63*cos(t),0.128*sin(t)));
        var fog: f32 = (0.093+0.199*uniforms.dustfall)*(0.28*z*0.012+2.32*exp(-17.4*q.y)+0.872*sq(veil));
        var dust: vec3f = mix(vec3f(0.497,0.136,0.139),vec3f(0.182,0.057,0.052),f*0.177);
        var hanging: f32 = fbm(vec2f(m*0.52,72.0*q.y)+vec2f(sin(t),f*11.0));
        var billow: f32 = sat(2.0*hanging-0.79)*exp(-10.0*max(0.0,q.y));
        var ridge: vec3f = mix(rock,dust,sat(fog));
        ridge += vec3f(0.212,0.097,0.096)*billow;
        var coverage: f32 = smoothstep(-0.0014,0.0014,dh);
        col += transmission*coverage*ridge;
        transmission *= 1.0-coverage;
        if (transmission == 0.0) { return col; }
    }
    return col+transmission*photosphere(rd,t);
}

fn toBed(p: vec2f) -> vec2f {
    return vec2f(383.5+p.x/(0.016+0.0041*p.y),log((p.y+4.0)*0.4)/0.00561-0.5);
}

fn land(p: vec2f) -> vec4f {
    var u: vec2f = clamp(toBed(p),vec2f(0.0),vec2f(766.99,638.99));
    var f: vec2f = fract(u);
    var a: vec2i = vec2i(floor(u));
    var c0: vec4f = mix(textureLoad(bedTex,a,0),textureLoad(bedTex,a+vec2i(1,0),0),f.x);
    var c1: vec4f = mix(textureLoad(bedTex,a+vec2i(0,1),0),textureLoad(bedTex,a+vec2i(1),0),f.x);
    return mix(c0,c1,f.y);
}

fn groundHit(ro: vec3f, rd: vec3f) -> f32 {
    if (rd.y > 0.024) { return 202.0; }
    var d: f32 = 0.34;
    var last: f32 = d;
    for (var i: i32 = 0; i < 122; i++) {
        var p: vec3f = ro+rd*d;
        if (p.z > 81.0) { break; }
        var h: f32 = land(p.xz).x;
        if (p.y < h) {
            for (var j: i32 = 0; j < 6; j++) {
                var probe: f32 = 0.5*(last+d);
                var q: vec3f = ro+rd*probe;
                if (q.y < land(q.xz).x) { d = probe; } else { last = probe; }
            }
            return 0.5*(last+d);
        }
        last = d;
        d += max(0.019+0.035*d,0.42*(p.y-h));
    }
    return 202.0;
}

// The bright region in the chrome follows the coronal opening. The
// lower hemisphere sees ground iron and narrow strips of red horizon.
fn chrome(ray: vec3f, t: f32) -> vec3f {
    var y: f32 = ray.y;
    var axis: vec3f = eclipseAxis(t);
    var alignment: f32 = sat(dot(ray,axis));
    var horizon: f32 = exp(-sq((y-0.11)*9.4));
    var flare: f32 = exp(-sq((length(axis-ray)-0.09)*25.0));
    var whorl: f32 = fbm(ray.xy*4.65+vec2f(0.391*cos(t)+ray.z*2.04,sin(t)*0.24));
    var silver: f32 = smoothstep(0.14,0.76,y+0.44*(whorl-0.46));
    var iron: vec3f = mix(vec3f(0.013,0.009,0.014),vec3f(0.126,0.063,0.051),smoothstep(0.37,0.723,whorl));
    var sky: vec3f = mix(vec3f(0.721,0.021,0.023),vec3f(0.367,0.416,0.498),silver);
    sky *= 0.16+0.76*whorl;
    sky += vec3f(0.563,0.51,0.487)*(pow(alignment,6.0)+0.27*silver);
    var band: vec3f = mix(iron,sky,smoothstep(0.04,0.087,y+0.078*(whorl-0.65)));
    band += horizon*vec3f(1.09,0.121,0.043)*whorl;
    band += (6.55*flare+1.04*pow(alignment,46.0))*vec3f(1.15,1.05,0.926);
    return band;
}

fn mineral(q: vec3f, normal: vec3f, view: vec3f, t: f32, seed: f32) -> vec3f {
    var p: vec2f = vec2f(q.x+0.563*q.y+seed,q.z+1.072*q.y);
    var nick: f32 = fbm(p*6.89);
    var chip: f32 = noise2((p+q.yz*0.793)*86.37);
    var foil: f32 = fbm(vec2f(28.46*q.x+7.37*q.z,26.79*q.y-4.93*q.z)+vec2f(nick*3.59));
    var face: f32 = noise2(p*13.51+vec2f(nick*2.0));
    var flake: vec3f = vec3f(chip-0.5,nick-0.42,foil-0.467);
    var n: vec3f = normalize(normal+flake*(0.268+0.68*uniforms.roughness));
    var axis: vec3f = eclipseAxis(t);
    var r: vec3f = reflect(view,n);
    var day: f32 = sat(dot(axis,n));
    var fres: f32 = pow(1.0-sat(dot(-view,n)),3.8);
    var light: f32 = smoothstep(0.36,0.697,nick*0.52+foil*0.64);
    var gleam: f32 = pow(sat(dot(axis,r)),28.0);
    var paper: f32 = pow(sat(dot(normalize(vec3f(-0.37,0.71,-0.282)),r)),10.0);
    var base: vec3f = mix(vec3f(0.008,0.006,0.008),vec3f(0.071,0.049,0.044),light);
    var color: vec3f = base*(0.36+0.336*n.y+0.56*face);
    color += vec3f(0.714,0.044,0.014)*day*day*(0.24+0.86*chip)*(0.24+0.65*light);
    color += vec3f(0.242,0.089,0.074)*fres*(0.34+0.7*face);
    color += vec3f(0.601,0.557,0.64)*(0.28*paper+1.6*gleam)*(0.058+light*0.819)*sq(chip*1.23);
    color += vec3f(0.448,0.072,0.041)*ridge(nick-0.594,0.018)*ridge(foil-0.426,0.045)*chip;
    return color;
}

fn ash(color: vec3f, depth: f32, h: f32, plume: f32) -> vec3f {
    var optical: f32 = max(0.0,depth-4.4)*(0.011+0.009*uniforms.dustfall);
    optical *= (0.52+plume*0.87)*exp(-max(0.0,h)*0.33);
    return mix(color,vec3f(0.342,0.106,0.086)*(0.72+0.48*plume),sat(optical));
}

fn surface(p: vec3f, rd: vec3f, d: f32, t: f32) -> vec3f {
    var g: vec2f = p.xz;
    var cell: vec4f = land(g);
    var e: f32 = 0.012+d*0.0016;
    var b: vec2f = vec2f(e,0.0);
    var dx: f32 = land(g+b).x-land(g-b).x;
    var dy: f32 = land(g+b.yx).x-land(g-b.yx).x;
    var n: vec3f = normalize(vec3f(-dx,2.0*e,-dy));
    var height: f32 = cell.x;
    var color: vec3f = vec3f(0.0);
    if (cell.y < 0.018) {
        var z: f32 = g.y;
        var a: f32 = 1.99*z+0.94*cell.z-2.0*t;
        var b0: f32 = 5.83*z-3.3*cell.z+3.0*t;
        var wave: vec2f = (0.033+0.094*uniforms.flux)*(0.5+0.5*sin(a))*cos(a)*vec2f(0.94,1.99)+0.022*cos(b0)*vec2f(-3.3,5.83);
        var continuous: vec3f = normalize(vec3f(-wave.x,1.0,-wave.y));
        n = mix(continuous,n,0.29+0.54*smoothstep(-0.22,0.0,cell.y));
        var eddy: f32 = cell.z*4.26+3.48*sin(g.y*1.35-2.0*t);
        var flow: vec2f = vec2f(2.63*cell.z+0.83*sin(eddy),1.76*g.y+0.72*sin(t));
        var capillary: f32 = fbm(flow*1.91);
        var skin: f32 = fbm(flow*7.84+vec2f(capillary*1.125));
        var drag: f32 = 0.427*cos(2.26*g.y-2.0*t+capillary*4.19+0.453*cell.z);
        var shear: f32 = sin(2.39*cell.z+3.85*capillary+sin(t+g.y));
        n = normalize(mix(n,vec3f(0.29*shear,1.0,0.02),0.51));
        var film: vec3f = normalize(n+vec3f(capillary-0.5,0.0,skin-0.5)*0.369+vec3f(0.0,0.01,drag));
        var r: vec3f = reflect(rd,film);
        color = chrome(r,t)*(0.136+0.735*uniforms.mercury);
        color += vec3f(0.425,0.323,0.316)*pow(sat(0.407+skin),7.1)*0.089;
        color += vec3f(0.698,0.354,0.231)*ridge(cell.y+0.021,0.019);
        color *= 0.887+0.113*cos(17.0*cell.z+1.16*g.y+1.043*sin(eddy)+3.0*t);
    } else {
        var rock: vec3f = mineral(p*1.76,n,rd,t,0.0);
        var cavity: f32 = 1.0-smoothstep(0.177,0.442,height);
        var sheen: f32 = exp(-3.27*abs(cell.y));
        var grain: f32 = noise2(g*111.9);
        color = rock*(0.96-0.52*cavity);
        color += vec3f(0.251,0.147,0.119)*sq(grain)*sq(grain)*(0.161+0.26*sheen);
        color += vec3f(0.147,0.057,0.031)*sheen*sat(n.y);
    }
    var shadow: f32 = exp(-sq((p.x+5.74)*0.294)-sq((p.z-12.11)*0.237));
    var contrast: vec3f = color*(1.0-0.62*shadow);
    return ash(contrast,d,0.0,cell.w);
}

// Oblique joint planes intersect a narrowed base. Several sizes of
// fracture break their silhouette before the finer ore is shaded.
fn block(p: vec3f, id: f32, i: i32) -> f32 {
    var q: vec3f = p;
    var turnB: f32 = 0.41*id-0.177;
    q = vec3f(turn(p.xy,turnB),p.z);
    q = vec3f(q.x,turn(q.yz,0.44*id-0.295));
    if (i < 15) {
        var taper: f32 = 0.652;
        if (i%3 == 0) { taper = 0.868; }
        var side: f32 = max(abs(q.x)-0.957,abs(q.z+0.211*q.x)-0.684);
        var end: f32 = max(abs(0.798*q.x+0.621*q.z)-0.793,abs(0.65*q.x-0.76*q.z)-0.78);
        var y: f32 = q.y+0.037*q.x+0.141*q.z;
        y -= 0.081*(0.5-abs(q.x))*sin(7.0*q.z+3.7*q.y);
        var heel: f32 = max(0.0,abs(q.x)-0.476);
        y += 0.17*heel;
        side = max(side,0.531*q.x-0.947*q.z-0.723);
        side = max(side,-0.361*q.x-0.892*q.z-0.631);
        var cap: f32 = max(y-0.244,-y-0.273);
        if (i%3 == 0) { cap = max(y-0.361,-y-0.673); }
        var d: f32 = max(max(side,end)-taper*y,cap);
        if (d > 0.216) { return d-0.105; }
        var u: vec2f = vec2f(q.x-0.317*q.y,q.z+q.y*0.511)+vec2f(22.0*id);
        var fissure: f32 = abs(noise2(vec2f(q.x+0.911*q.z,q.y-0.31*q.z)*3.34)-0.427);
        var splinter: f32 = 1.0-smoothstep(0.003,0.113,fissure);
        var joint: f32 = abs(noise2(u*3.7)-0.56);
        d += 0.246*joint+0.037*noise2(u*9.43)+0.043*splinter-0.071;
        d = max(d,abs(0.524*q.x+0.664*q.y+0.536*q.z)-0.794);
        return d;
    }
    var d: f32 = max(abs(q.y+(0.62*id-0.269)*q.x-0.142*q.z)-0.543,max(abs(q.x)-0.856,abs(q.z)-0.685));
    d = max(d,abs(0.601*q.x-0.797*q.z+0.294*q.y)-0.783);
    d = max(d,abs(0.627*q.z+0.537*q.x+0.537*q.y)-0.692);
    d = max(d,abs(-0.426*q.y+0.824*q.z+0.367*q.x)-0.648);
    if (i < 144) {
        var u: vec2f = vec2f(q.x-0.316*q.y,q.z+0.789*q.y);
        d += 0.199*noise2(u*3.49+vec2f(id*57.5))+0.068*noise2((q.xy+q.yz*0.58)*6.45)-0.093;
    }
    return d;
}

fn facet(q: vec3f, id: f32, i: i32) -> vec3f {
    var k: vec2f = vec2f(0.004,-0.004);
    return normalize(k.xyy*block(q+k.xyy,id,i)+k.yyx*block(q+k.yyx,id,i)+k.yxy*block(q+k.yxy,id,i)+k.xxx*block(q+k.xxx,id,i));
}

fn obstacles(ro: vec3f, rd: vec3f, t: f32, farD: f32) -> vec4f {
    var tile: vec2i = clamp(vec2i(floor(32.0*rd.xy/rd.z))+vec2i(48,40),vec2i(0),vec2i(95,79));
    var depth: f32 = farD;
    var which: i32 = -1;
    var local: vec3f = vec3f(0.0);
    var angle: f32 = 0.0;
    var id: f32 = 0.0;
    for (var g: i32 = 0; g < 6; g++) {
        var bins: vec4f = textureLoad(fieldTex,tile+vec2i(96*g,0),0);
        for (var c: i32 = 0; c < 4; c++) {
            var bits: u32 = u32(bins[c]);
            for (var j: i32 = 0; j < 24; j++) {
                if (bits == 0u) { break; }
                // Extract only occupied slots. Powers of two are exact in a float.
                var first: u32 = bits & (~bits+1u);
                var slot: i32 = i32(bitcast<u32>(f32(first)) >> 23u)-127;
                bits = bits & (bits-1u);
                var i: i32 = g*96+c*24+slot;
                var entry: vec4f = textureLoad(debrisTex,vec2i(0,i),0);
                var offset: vec3f = entry.xyz-ro;
                var mid: f32 = dot(rd,offset);
                var r: f32 = entry.w;
                if (mid-1.56*r >= depth || mid < 0.0 || r < 0.001) { continue; }
                var rel: vec3f = (rd*mid-offset)/r;
                var rr: f32 = dot(rel,rel);
                if (rr > 2.4336 || (i >= 288 && rr > 1.0)) { continue; }
                var seed: f32 = hashCell(vec2f(f32(i),1.0));
                var x: f32 = -sqrt(max(0.0,2.4336-rr));
                var found: bool = false;
                var yaw: f32 = seed*5.1;
                if (i >= 384) {
                    if (rr < 1.0) {
                        x = -sqrt(1.0-rr);
                        found = true;
                    }
                } else if (i >= 288) {
                    // A Rosensweig spike, narrowed by the field at the tip.
                    for (var m: i32 = 0; m < 17; m++) {
                        var q: vec3f = rel+rd*x;
                        var h: f32 = sat(0.647-q.y);
                        var f: f32 = max(length(q.xz)-0.204*h*h-0.004,abs(q.y)-0.65);
                        if (f < 0.003) { found = true; break; }
                        x += f*0.733;
                        if (x > 1.56) { break; }
                    }
                } else {
                    if (i < 15) { yaw = f32(i)*1.911-0.52+0.392*sin(t+seed*4.6); }
                    if (i >= 144) { yaw += t; }
                    var base: vec3f = vec3f(turn(rel.xz,yaw),rel.y).xzy;
                    var ray: vec3f = vec3f(turn(rd.xz,yaw),rd.y).xzy;
                    for (var m: i32 = 0; m < 49; m++) {
                        var d: f32 = block(base+x*ray,seed,i);
                        if (d < 0.0025) { found = true; break; }
                        x += 0.521*d;
                        if (x > 1.56 || mid+r*x > depth) { break; }
                    }
                }
                if (found && mid+r*x < depth) {
                    depth = mid+r*x;
                    which = i;
                    angle = yaw;
                    local = rel+rd*x;
                    id = seed;
                }
            }
        }
    }
    if (which < 0) { return vec4f(0.0); }
    var p: vec3f = ro+rd*depth;
    var color: vec3f = vec3f(0.0);
    if (which >= 384) {
        var n: vec3f = normalize(local);
        var r: vec3f = reflect(rd,n);
        color = chrome(r,t)*vec3f(0.78,0.791,0.898);
        color += vec3f(4.1,3.45,2.93)*pow(sat(dot(r,normalize(vec3f(0.141,0.87,-0.45)))),17.0);
        color += vec3f(0.224,0.115,0.116)*pow(1.0-sat(dot(-rd,n)),3.0);
    } else if (which >= 288) {
        var n: vec3f = normalize(vec3f(local.x,length(local.xz)*(0.055+0.499*sat(0.647-local.y)),local.z));
        var r: vec3f = reflect(rd,n);
        color = vec3f(0.002,0.002,0.003)+chrome(r,t)*(0.058+0.46*pow(1.0-sat(dot(-rd,n)),2.5));
    } else {
        var q: vec3f = vec3f(turn(local.xz,angle),local.y).xzy;
        var face: vec3f = facet(q,id,which);
        var n: vec3f = vec3f(turn(face.xz,-angle),face.y).xzy;
        color = mineral(q*1.86,n,rd,t,id*31.4);
        var sheen: f32 = fbm(vec2f(4.17*q.y-2.84*q.z,2.63*q.x+1.68*q.y)+vec2f(id));
        color += vec3f(0.115,0.107,0.127)*sq(sheen)*sat(n.y+0.187);
        color += vec3f(0.276,0.031,0.019)*sq(sat(n.x))*sq(sheen)*smoothstep(0.21,0.28,id);
        if (which < 288) {
            var grain: vec2f = vec2f(q.x-0.44*q.z,q.y+0.478*q.z);
            var plate: f32 = fbm(grain*9.81);
            var glint: f32 = noise2(grain*109.77);
            var spec: f32 = smoothstep(0.49,0.95,dot(n,normalize(vec3f(0.554,0.613,-0.381))));
            var top: f32 = smoothstep(0.15,0.91,n.y);
            color += vec3f(0.378,0.246,0.252)*spec*(0.12+sq(plate))*(0.13+glint);
            color += vec3f(0.075,0.089,0.125)*top*plate;
            color += vec3f(0.851,0.096,0.034)*sq(sat(-0.92*n.x+0.272*n.y))*sq(plate);
            color += vec3f(0.304,0.245,0.221)*smoothstep(0.785,1.0,glint)*sq(sat(n.x+n.y));
        }
        if (which < 15) {
            var cleavage: f32 = noise2(vec2f(q.z+0.384*q.x,q.y)*18.21);
            var fleck: f32 = noise2(vec2f(q.x-0.324*q.y,q.z+q.y)*121.53);
            var silver: vec3f = vec3f(0.38,0.35,0.403)*sq(fleck)*sq(cleavage);
            color += silver*(0.31+1.93*sat(n.y+n.x*0.314));
            color += vec3f(0.377,0.074,0.026)*sat(-n.y)*(0.092+0.793*sq(cleavage))*sat(n.z+0.817);
            var broken: f32 = abs(noise2(vec2f(q.x+q.y,q.z-q.y)*3.34)-0.37);
            var crack: f32 = 1.0-smoothstep(0.001,0.028,broken);
            color *= 1.0-0.692*crack;
        }
    }
    return vec4f(ash(color,depth,p.y,0.42),depth);
}

fn draw(uv: vec2f) -> vec4f {
    var ro: vec3f = camera();
    var rd: vec3f = viewRay(uv);
    var t: f32 = clockPhase();
    var d: f32 = groundHit(ro,rd);
    var stone: vec4f = obstacles(ro,rd,t,d);
    if (stone.a > 0.0) { return stone; }
    if (d > 190.0) { return vec4f(peaks(ro,rd,t),d); }
    var p: vec3f = ro+rd*d;
    var ground: vec3f = surface(p,rd,d,t);
    if (d > 34.0) {
        ground = mix(ground,peaks(ro,rd,t),smoothstep(34.0,74.0,d));
    }
    return vec4f(ground,d);
}

@fragment
fn main(@location(0) uv: vec2f) -> @location(0) vec4f {
    return draw(vec2f(uv.x,1.0-uv.y));
}
