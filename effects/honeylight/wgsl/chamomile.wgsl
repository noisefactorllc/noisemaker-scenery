// SPDX-FileCopyrightText: 2026 Noise Factor LLC
// SPDX-License-Identifier: MIT

struct Uniforms {
    resolution: vec2f,
    time: f32,
    travel: f32,
    approach: f32,
    altitude: f32,
    breeze: f32,
    opening: f32,
    sunlight: f32,
    hover: f32,
    flutter: f32,
    pollen: f32,
    focus: f32,
}
@group(0) @binding(0) var<uniform> uniforms: Uniforms;
@group(0) @binding(1) var sceneTex: texture_2d<f32>;

fn hashCell(p: vec2f) -> f32 {
    var h: u32 = (u32(i32(p.x))*1597334677u) ^ (u32(i32(p.y))*3812015801u);
    h = (h ^ (h >> 16u))*2246822519u;
    h = (h ^ (h >> 13u))*3266489917u;
    return f32(h ^ (h >> 16u))*2.32830643654e-10;
}

fn noise2(p: vec2f) -> f32 {
    var i: vec2f = floor(p);
    var f: vec2f = fract(p);
    f = f*f*(vec2f(3.0)-2.0*f);
    return mix(mix(hashCell(i),hashCell(i+vec2f(1.0,0.0)),f.x),
               mix(hashCell(i+vec2f(0.0,1.0)),hashCell(i+vec2f(1.0)),f.x),f.y);
}

fn rnd(j: f32) -> f32 {
    return hashCell(vec2f(j,87.0));
}

fn sat(a: f32) -> f32 {
    return clamp(a,0.0,1.0);
}

fn sq(x: f32) -> f32 {
    return x*x;
}

fn unit(a: f32) -> vec2f {
    return vec2f(cos(a),sin(a));
}

fn spin(p: vec2f, a: f32) -> vec2f {
    var cs: vec2f = unit(a);
    return vec2f(dot(vec2f(cs.x,-cs.y),p),dot(cs.yx,p));
}

fn sector(a: f32, n: f32) -> f32 {
    return (fract(a*n*0.159154943+0.5)-0.5)*(6.2831853/n);
}

fn oval(p: vec2f, r: vec2f) -> f32 {
    return (length(p/r)-1.0)*min(r.x,r.y);
}

fn lineDist(p: vec2f, a: vec2f, b: vec2f) -> f32 {
    var v: vec2f = b-a;
    return length(p-a-v*sat(dot(p-a,v)/max(1e-9,dot(v,v))));
}

fn ink(d: f32, aa: f32) -> f32 {
    return 1.0-smoothstep(-aa,aa,d);
}

fn glow(r: f32, s: f32) -> f32 {
    return 1.0/(1.0+sq(r/s));
}

fn angleOf(p: vec2f) -> f32 {
    return atan2(p.y,p.x+1e-8);
}

fn scaleView() -> f32 {
    return max(1.0/uniforms.resolution.y,1.12/uniforms.resolution.x);
}

fn view(pixel: vec2f) -> vec2f {
    return (pixel-0.5*uniforms.resolution)*scaleView();
}

fn sampleScene(pixel: vec2f) -> vec3f {
    var size: vec2i = vec2i(textureDimensions(sceneTex,0));
    var q: vec2f = pixel*vec2f(size)/uniforms.resolution-vec2f(0.5);
    var f: vec2f = fract(q);
    var i: vec2i = clamp(vec2i(floor(q)),vec2i(0),size-vec2i(1));
    var j: vec2i = clamp(vec2i(floor(q))+vec2i(1),vec2i(0),size-vec2i(1));
    return mix(mix(textureLoad(sceneTex,i,0).rgb,textureLoad(sceneTex,vec2i(j.x,i.y),0).rgb,f.x),
               mix(textureLoad(sceneTex,vec2i(i.x,j.y),0).rgb,textureLoad(sceneTex,j,0).rgb,f.x),f.y);
}

fn meadow(pix: vec2f) -> vec2f {
    var width: f32 = smoothstep(0.76,1.68,uniforms.resolution.x/uniforms.resolution.y);
    var lens: f32 = (0.84+0.16*width)*(0.86+0.28*uniforms.approach);
    // Leave space for the full wing stroke during the climb.
    var clearance: f32 = smoothstep(0.035,0.51,uniforms.hover);
    var magnify: f32 = 1.05+(0.127-0.091*clearance)*uniforms.approach;
    var track: vec2f = vec2f((0.13+0.23*width)*(uniforms.travel-0.5),0.106*(uniforms.altitude-0.5));
    var aim: vec2f = vec2f(0.066+0.081*(1.0-width),0.042+0.009*uniforms.hover);
    return (view(pix)/lens+track)/magnify+aim;
}
fn flower() -> vec2f {
    return vec2f(0.213+0.092*(uniforms.breeze-0.5),-0.125+0.022*sin(12.566371*fract(uniforms.time)));
}

// Tangent-space dust. Shade each grain as a translucent husk with a
// raised rim and a small contact shadow. Coordinates follow the carrier.
fn dusting(base: vec3f, p: vec2f, pitch: f32, density: f32, light: f32, aa: f32) -> vec3f {
    if (density<0.001) { return base; }
    var st: vec2f = p/pitch;
    var corner: vec2f = floor(st-vec2f(0.5));
    var c: vec3f = base;
    for (var j: i32 = 0; j<4; j++) {
        var row: f32 = floor(f32(j)*0.5);
        var cell: vec2f = corner+vec2f(f32(j)-2.0*row,row);
        var h: f32 = hashCell(cell);
        var keep: f32 = smoothstep(h,h+0.09,density);
        if (keep>0.0) {
            var seed: f32 = hashCell(cell+vec2f(153.0,27.0));
            var f: f32 = fract(seed*121.77);
            var shift: vec2f = vec2f(fract(seed*27.2),fract(seed*47.31));
            var w: vec2f = st-cell-vec2f(0.123)-0.754*shift;
            var size: f32 = 0.106+0.122*f;
            var a: f32 = min(0.14,0.68*aa/pitch);
            var g: vec2f = spin(w,6.2831853*seed);
            var d: f32 = length(g*vec2f(0.89,1.19))-size;
            var shadow: f32 = length(w+vec2f(0.066,0.097))-size;
            c *= 1.0-0.52*keep*ink(shadow,0.122);
            var sun: f32 = sat(0.49+dot(w,vec2f(0.46,0.74))/size);
            var shell: vec3f = mix(vec3f(0.33,0.044,0.002),vec3f(1.84,0.74,0.018),sun);
            shell += vec3f(2.75,2.11,0.59)*glow(length(w-size*vec2f(0.29,0.44)),0.44*size);
            shell += vec3f(0.57,0.221,0.036)*glow(d,0.026);
            c = mix(c,shell*light*(0.6+0.69*seed),keep*ink(d,a));
        }
    }
    return c;
}

// A bead magnifies the ribs behind it. The dark meniscus and displaced
// caustic sit on opposite sides of the sun's reflection.
fn dewPoint(v: vec2f, key: f32, radius: f32) -> vec2f {
    var center: vec2f = vec2f(0.44+0.36*rnd(key+116.0),0.045*sin(key*17.1));
    return (v-center)/radius;
}
fn nectar(base: vec3f, drop: vec2f, sun: vec2f, a: f32) -> vec3f {
    var r: f32 = length(drop);
    if (r>2.46) { return base; }
    var lens: vec2f = vec2f(dot(drop,vec2f(sun.y,-sun.x)),dot(drop,sun));
    var shadow: f32 = length(lens+vec2f(0.0,0.46));
    var fire: f32 = length(lens+vec2f(0.1,0.76));
    var c: vec3f = base*(1.0-0.66*ink(shadow-1.12,0.39));
    c += vec3f(1.84,0.96,0.24)*glow(fire,0.28)*ink(r-1.0,0.64);
    var refracted: vec3f = base*(0.57+0.33*sat(0.5-lens.y));
    refracted += vec3f(0.097,0.26,0.305)*sq(sat(lens.y+0.33));
    refracted += vec3f(1.81,1.08,0.51)*glow(fire,0.34);
    refracted *= 1.0-0.76*glow(r-0.89,0.108);
    refracted += vec3f(3.99,3.21,2.66)*glow(length(lens-vec2f(0.14,0.51)),0.155);
    refracted += vec3f(0.6,0.74,0.85)*glow(r-0.98,0.036);
    return mix(c,refracted,ink(r-1.0,a));
}

// Unfold each petal about its own midrib. Adjacent sectors overlap,
// so evaluate the neighbouring blades at the seams as well.
fn corolla(base: vec3f, p: vec2f, a: f32, k: f32) -> vec3f {
    var t: f32 = 6.2831853*fract(uniforms.time);
    var count: f32 = 17.0-4.0*k;
    var offset: f32 = 0.113+0.246*k+0.039*sin(t*2.0);
    var q: vec2f = vec2f(p.x,(p.y+(0.226-0.098*k)*p.x*p.x-0.042*k)*2.15);
    var radial: f32 = length(q);
    if (radial>1.51 || radial<0.183) { return base; }
    var nearPetal: f32 = floor((angleOf(q)-offset)*count*0.15915494+0.5);
    var c: vec3f = base;
    for (var j: i32 = 0; j<3; j++) {
        var idx: f32 = nearPetal+f32(j)-1.0;
        var key: f32 = floor(fract((idx+0.25)/count)*count)+87.0*k;
        var seed: f32 = rnd(key+27.0);
        var sway: f32 = sin(3.0*t+seed*21.0);
        var axis: vec2f = unit(6.2831853*idx/count+offset+0.047*(seed-0.5));
        var reach: f32 = 0.943+0.212*seed+0.184*uniforms.opening-0.229*k+0.044*uniforms.breeze*sway;
        var x: f32 = dot(q,axis);
        var u: f32 = (x-0.189)/(reach-0.189);
        if (u<0.0 || u>1.12) { continue; }
        var bend: f32 = sq(u)*(0.122*(seed-0.5)+0.023*sway)+0.036*sin(5.0*u+seed*12.0);
        var y: f32 = dot(q,vec2f(-axis.y,axis.x))-bend;
        var tip: f32 = smoothstep(0.61,1.0,u);
        var width: f32 = (0.141+0.053*k+0.025*seed)*(0.51+0.69*u);
        var split: f32 = 0.057*glow(y-0.007,0.014)+0.028*glow(abs(y)-0.083,0.011);
        var petalEnd: f32 = 1.0-tip*(split+0.006*sin(87.0*y+key)+0.002*cos(159.0*y));
        var arc: f32 = 2.0*u/petalEnd-1.0;
        var d: f32 = (length(vec2f(arc,y/width))-1.0)*width*(1.0+0.84*tip);
        if (d>0.091) { continue; }
        var dropRadius: f32 = 0.014+0.027*sq(rnd(key+314.0));
        var drop: vec2f = dewPoint(vec2f(u,y),key,dropRadius);
        var tiny: vec2f = (drop-vec2f(1.36,0.67))*2.73;
        var condensation: f32 = k*step(0.39,rnd(key+77.0));
        var side: f32 = y/width;
        side -= 0.31*drop.y*sat(1.0-dot(drop,drop))*condensation;
        var creases: f32 = side+0.032*sin(9.0*u+9.0*side+key)+0.017*sin(17.0*u+17.0*side);
        var ribs: f32 = 16.1*creases+0.6*sin(6.0*u+key);
        var veil: f32 = noise2(vec2f(13.1*creases+seed*31.0,7.7*u));
        var gills: f32 = 0.42*sin(ribs)+0.27*sin(2.37*ribs+seed)+0.17*sin(4.73*ribs+11.0*u);
        var fold: f32 = cos(4.0*side)-0.34*cos(8.0*side);
        var tilt: f32 = 0.51*axis.y+0.36*axis.x+0.14*sway;
        var bounce: f32 = 0.27+0.23*tilt+0.14*k+0.07*seed+0.19*tip;
        var scatter: f32 = sat(bounce+0.091*gills+0.092*fold-0.14*side*axis.x);
        var porcelain: vec3f = mix(vec3f(0.047,0.043,0.115),vec3f(0.781,0.699,0.593),sq(scatter));
        porcelain += vec3f(0.167,0.149,0.144)*scatter+vec3f(0.102,0.073,0.039)*veil;
        var tipLight: f32 = sat(0.44+0.66*tilt+0.3*uniforms.sunlight);
        porcelain += vec3f(0.267,0.24,0.169)*sq(tipLight)*smoothstep(0.31,1.0,u);
        // The nectar guides branch at the throat and lose pigment at the tips.
        var guide: f32 = abs(creases)-0.43*smoothstep(0.05,0.73,u);
        var branch: f32 = abs(fract(guide*3.18+0.5)-0.5);
        var vein: f32 = glow(branch,0.081)+0.71*glow(creases,0.062);
        var throat: f32 = sat(1.0-1.27*u+0.32*veil+0.15*sin(ribs)+0.09*seed);
        var violet: vec3f = mix(vec3f(0.071,0.004,0.029),vec3f(0.263,0.047,0.225),sat(2.9*u+0.19*gills));
        violet += vec3f(0.56,0.201,0.166)*sq(veil)*vein;
        var blade: vec3f = mix(porcelain,violet,throat);
        blade *= 1.0-0.51*vein*throat;
        var interference: f32 = 0.5+0.5*sin(13.0*u+1.72*side+3.0*seed-0.63*sway);
        var prism: vec3f = mix(vec3f(0.011,0.193,0.29),vec3f(0.29,0.031,0.122),interference);
        blade += prism*glow(guide,0.116)*sq(sat(1.42-u));
        blade += vec3f(0.021,0.163,0.21)*glow(d+0.012,0.018)*throat;
        blade += vec3f(0.121,0.031,0.191)*sq(gills)*tip;
        blade += vec3f(0.36,0.239,0.291)*(0.22+0.7*tipLight)*glow(creases,0.033);
        var filament: f32 = 0.5+0.5*cos(81.0*creases+0.4*sin(ribs*4.0));
        var skin: f32 = noise2(vec2f(63.0*creases+3.0*sin(14.0*u),73.0*u+key));
        blade *= 0.741+0.18*filament+0.099*veil+0.174*skin;
        var rim: f32 = glow(d,0.006);
        blade += vec3f(1.44,0.789,0.34)*rim*(0.12+0.58*tipLight)*sat(1.74*u);
        var coc: f32 = a+0.033*uniforms.focus*sat(1.61*q.y)+0.012*tip+(1.0-k)*0.012;
        blade *= 0.54+0.46*k;
        if (k>0.5 && d<0.0) {
            var local: vec2f = vec2f(u*0.93,y)+vec2f(1.79,3.83)*seed;
            var amount: f32 = uniforms.pollen*sq(sat(1.125-u))*(0.24+1.04*veil);
            blade = dusting(blade,local,0.057,amount,0.4+0.55*tipLight,a);
        }
        if (condensation>0.0 && d<0.0) {
            var sun: vec2f = vec2f(0.471*axis.x+0.882*axis.y,0.882*axis.x-0.471*axis.y);
            blade = nectar(blade,drop,sun,a/dropRadius);
            blade = nectar(blade,tiny,sun,2.73*a/dropRadius);
        }
        var shadow: f32 = glow(d,0.026)*ink(d-0.038,0.032)*ink(u-1.036,0.079);
        c *= 1.0-0.49*shadow;
        c = mix(c,blade,ink(d,coc));
    }
    return c;
}

// Each point in the spiral roots a separate tubular floret. Project the
// stalk and its crown before testing which one hides the others.
// Fine stamens unfurl around the disk. The near arc crosses the front
// of the crown while the opposite arc is occluded by the florets.
fn filaments(base: vec3f, p: vec2f, a: f32, side: f32) -> vec3f {
    if (abs(p.x)>0.671 || abs(p.y)>0.536) { return base; }
    var t: f32 = 6.2831853*fract(uniforms.time);
    var c: vec3f = base;
    for (var j: i32 = 0; j<23; j++) {
        var id: f32 = f32(j)+31.0*side;
        var h: f32 = rnd(id+117.0);
        var dir: vec2f = unit(3.14159265*(f32(j)+0.12+0.67*h)/23.0);
        dir.y *= side;
        var root: vec2f = dir*vec2f(0.337,0.174)+vec2f(0.0,0.053);
        var d: vec2f = p-root;
        if (abs(d.x)>0.318 || abs(d.y)>0.316) { continue; }
        var pulse: f32 = sin(t*3.0+5.0*dir.x-4.0*dir.y+1.69*h);
        var span: vec2f = vec2f(0.19*dir.x+0.031*pulse,0.108+0.104*dir.y);
        span *= (0.31+0.52*h)*(0.78+0.37*uniforms.opening);
        var bend: vec2f = vec2f(0.042*dir.x+0.013*pulse,-0.069)*(0.6+0.45*h);
        var arc: f32 = 1.0;
        var last: vec2f = vec2f(0.0);
        for (var i: i32 = 1; i<=6; i++) {
            var u: f32 = f32(i)/6.0;
            var knot: vec2f = u*span+2.0*u*(1.0-u)*bend;
            arc = min(arc,lineDist(d,last,knot));
            last = knot;
        }
        var fade: f32 = sat(dot(d,span)/dot(span,span));
        var stalk: vec3f = mix(vec3f(0.193,0.018,0.008),vec3f(1.44,0.623,0.089),fade);
        c = mix(c,stalk,ink(arc-0.0038+0.0016*fade,a));
        var width: f32 = 0.007+0.008*h;
        var cup: vec2f = spin(d-span,0.61*dir.x);
        var bud: f32 = length(cup*vec2f(0.87,1.07));
        var pearl: vec3f = mix(vec3f(0.713,0.133,0.008),vec3f(0.056,0.62,0.69),smoothstep(0.59,0.94,h));
        pearl *= 0.38+1.4*sat(cup.y/width+0.38);
        pearl += vec3f(4.0,2.31,0.789)*glow(length(cup-vec2f(0.23,0.46)*width),0.37*width);
        c = mix(c,pearl,ink(bud-width,a));
        c += vec3f(0.155,0.083,0.021)*glow(bud,width*1.7)*ink(bud-0.061,0.027)*uniforms.pollen*(1.0+0.77*pulse);
    }
    return c;
}

fn capitulum(base: vec3f, p: vec2f, a: f32) -> vec3f {
    var v: vec2f = p-vec2f(0.0,0.024);
    // Let the soft shadow extend past the bounds of the florets.
    var dome: f32 = oval(v,vec2f(0.339,0.197));
    var occlusion: f32 = glow(dome+0.01,0.057)*ink(dome-0.161,0.086);
    var c: vec3f = base*(1.0-0.76*occlusion);
    if (abs(v.x)>0.483 || abs(v.y)>0.418) { return c; }
    var t: f32 = 6.2831853*fract(uniforms.time);
    c = mix(c,vec3f(0.065,0.008,0.002),ink(dome,0.022));
    var ray: vec2f = vec2f(1.0,0.0);
    var best: f32 = -1.0;
    var dist: f32 = 1.0;
    var param: f32 = 0.0;
    var head: vec2f = vec2f(0.0);
    var xy: vec2f = vec2f(0.0);
    var key: f32 = 0.0;
    var width: f32 = 0.0;
    var edge: f32 = 0.0;
    var aspect: f32 = 1.0;
    for (var m: i32 = 0; m<111; m++) {
        var seed: f32 = f32(m);
        var r2: f32 = (seed+0.5)/111.0;
        var uv: vec2f = ray*sqrt(r2);
        ray = vec2f(-0.73736888*ray.x-0.67549029*ray.y,0.67549029*ray.x-0.73736888*ray.y);
        var root: vec2f = vec2f(0.302*uv.x,0.162*uv.y+0.041*(1.0-r2));
        var d: vec2f = v-root;
        if (abs(d.x)>0.119 || abs(d.y)>0.205) { continue; }
        var h: f32 = rnd(seed+359.0);
        var axis: vec2f = vec2f(0.072*uv.x,0.064+0.059*uv.y-0.051*r2);
        var open: f32 = 0.845+0.34*uniforms.opening+0.26*h;
        var stem: vec2f = axis*open;
        stem.x += 0.007*sin(3.0*t+12.0*h+uv.x*4.0);
        var s: f32 = sat(dot(d,stem)/dot(stem,stem));
        var size: f32 = 0.025+0.012*h;
        var cup: vec2f = (d-stem)/size;
        var rim: f32 = 0.84-0.29*uv.y-0.173*r2;
        cup.y /= rim;
        var outside: f32 = length(d-stem*s)-size*(0.51+0.39*s);
        var top: f32 = length(cup);
        var border: f32 = (top-1.0)*size*rim;
        if (min(outside,border)>a) { continue; }
        var scallop: f32 = cos(5.0*angleOf(cup)+21.0*h);
        var silhouette: f32 = min(outside,border-0.003*scallop);
        var z: f32 = 0.48-0.26*uv.y-0.194*r2+0.081*s+0.034*h-0.36*smoothstep(-a,a,silhouette);
        if (z>best) {
            best = z;
            dist = silhouette;
            param = s;
            edge = dot(d-stem*s,vec2f(stem.y,-stem.x))/(size*length(stem));
            head = cup;
            xy = uv;
            key = h;
            width = size;
            aspect = rim;
        }
    }
    if (best<0.0) { return c; }
    var lift: f32 = 0.27+0.72*sat(0.57+xy.y*0.45+0.27*xy.x-0.36*dot(xy,xy));
    var sunlightGate: f32 = (0.38+0.56*uniforms.sunlight)*(0.59+0.77*key)*lift;
    var lobe: f32 = cos(5.0*angleOf(head)+21.0*key);
    var rad: f32 = length(head)-0.108*lobe;
    var inner: f32 = glow(rad-0.646,0.185);
    var cap: f32 = ink(rad-0.992,0.75*a/(width*aspect));
    var rib: f32 = 0.57+0.39*glow(edge-0.37,0.23)+0.23*sq(cos(8.0*edge));
    var stemShade: vec3f = mix(vec3f(0.089,0.009,0.005),vec3f(1.13,0.241,0.006),sq(param)*rib);
    stemShade += vec3f(1.36,0.482,0.052)*glow(dist,0.004)*param;
    var textureLight: f32 = 0.69+0.53*noise2(4.2*head+vec2f(key*11.0));
    var flare: f32 = sat(0.48+0.49*lobe+0.46*head.y+0.29*head.x);
    var crown: vec3f = vec3f(0.071,0.006,0.003)+vec3f(2.06,0.682,0.027)*inner*(0.41+0.79*flare);
    crown += vec3f(1.31,0.543,0.128)*glow(rad-0.89,0.101)*flare;
    var glint: f32 = length(head-vec2f(0.181,0.16));
    crown += vec3f(2.82,1.81,0.27)*glow(glint,0.183)*smoothstep(0.27,0.89,key);
    var gold: vec3f = mix(stemShade,crown,cap)*sunlightGate*textureLight;
    gold = dusting(gold,head*width+vec2f(key),0.039,uniforms.pollen*0.53,0.43+0.96*lift,a);
    return mix(c,gold,ink(dist,a));
}

fn daisy(under: vec3f, p: vec2f, a: f32) -> vec3f {
    var c: vec3f = under;
    var stem: f32 = abs(p.x-0.17*p.y-0.08*sin(2.0*p.y))-0.046;
    var green: vec3f = mix(vec3f(0.008,0.026,0.012),vec3f(0.118,0.15,0.029),smoothstep(-0.031,0.055,stem));
    c = mix(c,green,ink(max(p.y,stem),a+0.042*abs(p.y)));
    if (abs(p.x)>1.58 || abs(p.y)>1.08) { return c; }
    c = corolla(c,p,a,0.0);
    c = corolla(c,p,a,1.0);
    c = filaments(c,p,a,1.0);
    c = capitulum(c,p,a);
    return filaments(c,p,a,-1.0);
}

fn draw(pixel: vec2f) -> vec4f {
    var p: vec2f = meadow(pixel);
    var t: f32 = 6.2831853*fract(uniforms.time);
    var c: vec3f = sampleScene(pixel);
    for (var j: i32 = 0; j<5; j++) {
        if (j>=3 && p.y> -0.47) { break; }
        var l: f32 = f32(j);
        var q: vec2f = p*vec2f(4.4-0.85*min(2.7,l),1.0)+vec2f(0.71*l-0.32*uniforms.travel,0.08*l);
        var id: f32 = floor(q.x);
        var h: f32 = hashCell(vec2f(id,l));
        var s: f32 = 0.058+0.03*h+0.028*l;
        var v: vec2f = vec2f((fract(q.x)-0.5)/(4.4-0.85*min(2.7,l)),q.y+0.088+0.21*l-0.31*h+0.17*step(2.5,l));
        v.x += 0.018*sin(2.0*t+15.0*h+v.y*3.0)+0.012*uniforms.breeze;
        var haze: f32 = (0.21+0.16*l)*ink(p.y+0.66*step(2.5,l)-0.49*(1.0-step(2.5,l)),0.138);
        var head: vec2f = spin(v/s,0.46-h*0.87);
        var rim: f32 = oval(head,vec2f(0.86,0.375));
        var soft: f32 = 0.29+0.54*uniforms.focus;
        var bud: vec3f = mix(c,vec3f(0.026,0.066,0.018),ink(max(head.y,abs(head.x)-0.052),0.32));
        bud = mix(bud,vec3f(0.351,0.241,0.133),ink(rim,soft));
        bud = mix(bud,vec3f(0.29,0.109,0.014),ink(length(head)-0.31,soft));
        c = mix(c,bud,haze*(1.0-smoothstep(0.39,0.5,abs(fract(q.x)-0.5))));
    }
    var v: vec2f = spin(p-flower(),-0.21+0.17*uniforms.breeze);
    c = daisy(c,v/0.304,0.89*scaleView()/0.304+0.002*uniforms.focus);
    var shade: vec2f = (v+vec2f(0.124+0.21*uniforms.hover,0.026))*vec2f(4.6,10.5);
    c *= 1.0-0.53*exp(-dot(shade,shade))*(1.0-uniforms.hover);
    return vec4f(c,1.0);
}

@fragment
fn main(@builtin(position) pos: vec4f) -> @location(0) vec4f { return draw(pos.xy); }
