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

fn film(c: vec3f) -> vec3f {
    var x: vec3f = max(c,vec3f(0.0));
    var mapped: vec3f = x*(x*2.51+vec3f(0.03))/(x*(2.43*x+vec3f(0.59))+vec3f(0.14));
    return sqrt(clamp(mapped,vec3f(0.0),vec3f(1.0)));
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

// Project a curved comb of hairs onto a band of the coat. The band
// wraps at the nape. Keep the follicles and their highlights in body space.
fn brush(base: vec3f, phi: f32, depth: f32, count: f32, span: f32, key: f32, sun: f32, pigment: vec3f, aa: f32) -> vec3f {
    if (depth< -0.32 || depth>1.44) { return base; }
    var meridian: f32 = phi*0.159154943*count;
    var root: f32 = floor(meridian);
    var c: vec3f = base;
    for (var j: i32 = -2; j<=2; j++) {
        var slot: f32 = root+f32(j);
        var seed: f32 = hashCell(vec2f(floor(fract((slot+0.25)/count)*count),key));
        var bend: f32 = fract(37.129*seed)-0.5;
        var t: f32 = (depth+0.32*fract(seed*211.8))/(0.49+0.94*seed*seed);
        if (t>0.0 && t<1.0) {
            var across: f32 = (meridian-slot-0.15-0.7*fract(seed*57.03));
            across -= bend*t*(3.18-0.52*t)+0.34*t*t*(fract(seed*13.17)-0.5);
            var thickness: f32 = (0.00181+0.00287*fract(seed*97.7))*(1.0-0.89*t*t);
            var lateral: f32 = abs(across)*span;
            var filterWidth: f32 = 0.68*aa;
            var cover: f32 = ink(lateral-thickness,filterWidth)*sat(1.96*thickness/aa+0.15);
            var sheen: f32 = glow(t-0.62+0.44*bend,0.14);
            var strand: vec3f = pigment*(0.19+1.92*sq(fract(seed*8.16)))*(0.31+t);
            strand += vec3f(1.55,0.761,0.208)*sun*(0.246+0.8*t+0.57*sheen)*(0.13+1.41*seed);
            c = mix(c,strand,cover*smoothstep(0.0,0.19,t));
        }
    }
    return c;
}

// Combed surface fibres sweep across the crown, crossing the finer pile.
fn floss(base: vec3f, p: vec2f, stepSize: f32, light: f32, pigment: vec3f, a: f32) -> vec3f {
    var station: f32 = p.x/stepSize;
    var start: f32 = floor(station);
    var c: vec3f = base;
    for (var i: i32 = 0; i<3; i++) {
        var row: f32 = start+f32(i)-1.0;
        var seed: f32 = hashCell(vec2f(row,87.0));
        var across: f32 = p.y+0.019*sin(p.x*14.0+19.0*seed+6.0*p.y);
        var phase: f32 = 6.2831853*(0.5+across/2.37)+seed;
        var k: f32 = 114.0+row;
        c = brush(c,phase,0.84*(station-row),273.0,0.00868,k,light,pigment,a);
    }
    return c;
}

fn mantle(base: vec3f, b: vec2f, t: f32, a: f32) -> vec3f {
    var q: vec2f = b*vec2f(0.795,1.0);
    var r: f32 = length(q);
    if (r>0.489) { return base; }
    var n: vec2f = q/max(r,0.001);
    var incidence: f32 = dot(n,vec2f(0.46,0.888));
    var arc: f32 = angleOf(q);
    var cowlick: f32 = 0.035*sin(arc*7.0+0.39*sin(t*6.0))+0.016*sin(arc*19.0-13.0*r);
    var wave: f32 = 0.04*sin(3.0*t+5.0*arc)+0.016*sin(47.0*t);
    var phi: f32 = arc-r*(1.05+1.17*n.y)+cowlick+wave*smoothstep(0.22,0.415,r);
    var sun: f32 = sat(0.08+1.25*incidence)*(0.45+0.8*uniforms.sunlight);
    var nap: f32 = noise2(q*42.0+vec2f(12.5*r,-8.0*r));
    var vane: f32 = noise2(139.0*unit(phi)+vec2f(8.0*r,0.0));
    var rim: f32 = smoothstep(0.185,0.316,r);
    var gold: f32 = sat(0.38+0.35*incidence+0.69*nap-0.19*sq(sin(3.0*arc+1.26)));
    var pile: vec3f = mix(vec3f(0.014,0.004,0.001),vec3f(0.455,0.178,0.023),sq(gold));
    var wool: vec3f = pile*(0.073+0.37*nap+0.59*sq(vane));
    wool += vec3f(0.81,0.423,0.087)*rim*sun*sq(vane);
    var c: vec3f = mix(base,wool,ink(r-0.24-0.034*nap-0.026*vane,a));
    // Short overlapping underfur, then longer, sparser backlit guard hairs.
    for (var j: i32 = 0; j<3; j++) {
        var k: f32 = f32(j);
        var radius: f32 = 0.239-0.049*k;
        var count: f32 = 188.0-27.0*k;
        var u: f32 = (r-radius)/(0.069+0.023*nap);
        var angle: f32 = phi+0.17*k+0.021*k*sin(arc*4.0+7.0*r+2.1*k);
        c = brush(c,angle,u,count,6.2831853*max(r,0.085)/count,11.0+k,sun*(0.026+rim*0.76),pile,a);
    }
    var reach: f32 = 0.079+0.048*nap+0.019*n.y;
    c = brush(c,phi+0.55+0.091*sin(6.0*arc-6.5*r),(r-0.251)/reach,139.0,0.014,72.0,sun*rim,pile,a);
    c = brush(c,phi-0.72+0.23*r,(r-0.238)/(0.056+0.036*nap),217.0,0.0096,46.0,sun*rim*0.67,pile,a);
    var jacket: f32 = ink(r-0.229-0.048*nap,0.047);
    if (jacket>0.0) {
        var lay: vec2f = vec2f(-b.x,b.y+0.27*b.x+0.102*sin(6.0*b.x-2.1*b.y)+0.042*sin(10.0*b.y+3.1*b.x));
        var skylight: f32 = sat(0.57+2.0*b.y+0.35*b.x);
        var down: vec3f = mix(vec3f(0.019,0.004,0.001),vec3f(0.415,0.165,0.027),skylight*nap);
        var glint: f32 = glow(lay.y-0.087,0.079);
        var curl: f32 = noise2(lay*vec2f(21.0,141.0));
        var shade: vec3f = down*(0.23+0.68*curl)+vec3f(0.038,0.035,0.041)*glint*curl;
        c = mix(c,shade,jacket*ink(r-0.189,0.066));
        var overcoat: vec3f = floss(c,lay,0.078,(0.088+0.49*rim)*skylight*nap,down+glint*vec3f(0.057,0.041,0.037),a);
        lay.y += 0.019*sin(lay.x*15.0+8.0*lay.y)+0.31*lay.x+0.057;
        var tufts: vec3f = floss(overcoat,lay,0.097,0.19*sq(skylight),0.73*down,a);
        c = mix(c,mix(overcoat,tufts,0.7),jacket);
    }
    var clumps: f32 = smoothstep(0.26,0.85,noise2(b*vec2f(14.0,18.0)));
    return dusting(c,b,0.057,uniforms.pollen*clumps*0.88*ink(r-0.29,0.019),0.34+sun,a);
}

fn gauze(c: vec3f, v: vec2f, angle: f32, span: f32, a: f32) -> vec3f {
    var p: vec2f = spin(v,-angle);
    var x: f32 = p.x;
    if (x< -0.015 || x>1.353) { return c; }
    p.y = (p.y-0.206*x*(1.28-x))/span;
    var width: f32 = 0.049+0.152*x;
    var d: f32 = oval(p-vec2f(0.653,0.0),vec2f(0.646,width));
    if (d>0.05) { return c; }
    var y: f32 = p.y;
    // The branching veins cast a fine shadow into the iridescent membrane.
    var costa: f32 = abs(y-0.039*x+0.041*sin(5.38*x));
    var radial: f32 = abs(y+0.091*x-0.018*sin(9.4*x));
    var vein: f32 = min(min(costa,radial),abs(d+0.014)*1.42);
    var branch: f32 = lineDist(p,vec2f(0.357,-0.044),vec2f(0.659,0.117));
    branch = min(branch,lineDist(p,vec2f(0.659,0.117),vec2f(1.047,0.127)));
    branch = min(branch,lineDist(p,vec2f(0.728,-0.059),vec2f(0.843,0.121)));
    branch = min(branch,lineDist(p,vec2f(1.012,-0.091),vec2f(1.106,0.171)));
    branch = min(branch,lineDist(p,vec2f(0.912,-0.157),vec2f(0.806,-0.06)));
    branch = min(branch,lineDist(p,vec2f(0.938,0.123),vec2f(0.879,0.188)));
    branch = min(branch,lineDist(p,vec2f(1.047,0.127),vec2f(1.233,0.055)));
    var mesh: f32 = noise2(vec2f(41.0*x,71.0*y));
    var filmAngle: f32 = 0.78*span+0.38*cos(5.0*x)+1.14*y+0.067*sin(8.0*x+17.0*y);
    var rib: f32 = 0.5+0.5*sin(179.0*x+56.0*y+cos(44.0*y));
    var opal: vec3f = 0.47*cos(vec3f(0.23,2.34,4.38)+vec3f(filmAngle*9.21+0.3*rib))+vec3f(0.54);
    var light: f32 = 0.12+0.67*glow(filmAngle-0.49,0.168)+0.23*glow(filmAngle-0.81,0.075);
    var w: vec3f = 0.69*c+(vec3f(0.059,0.057,0.052)+opal*0.185)*light*(0.73+0.29*mesh+0.23*rib);
    w += vec3f(0.051,0.122,0.154)*glow(d+0.036,0.025)*x;
    vein = min(vein,branch*1.36);
    w *= 1.0-0.47*glow(vein,0.009);
    w = mix(w,vec3f(0.037,0.016,0.007),ink(vein-0.0035,1.26*a)*0.78);
    w += vec3f(0.127,0.111,0.073)*glow(vein-0.0041,0.0017)*mesh;
    w += vec3f(1.77,1.21,0.531)*glow(d,0.0038)*sat(0.31+3.2*abs(y));
    return mix(c,w,ink(d,1.26*a));
}

fn hive(under: vec3f, p: vec2f, t: f32, a: f32) -> vec3f {
    var c: vec3f = under;
    var beat: f32 = sin(47.0*t+1.37*sin(3.0*t));
    var rootWing: vec2f = vec2f(-0.035,0.16);
    var dark: vec3f = vec3f(0.009,0.004,0.001);
    var dust: f32 = noise2(96.0*p);
    var sting: f32 = lineDist(p,vec2f(-1.142,0.052),vec2f(-1.268,0.029));
    c = mix(c,dark,ink(sting-0.008,a));
    // Fore, middle and pollen-bearing hind legs on both sides.
    for (var j: i32 = 0; j<6; j++) {
        var n: f32 = f32(j)-3.0*floor(f32(j)/3.0);
        var side: f32 = floor(f32(j)/3.0);
        var gait: f32 = sin(t*5.0+n*1.87+2.0*side);
        var hip: vec2f = vec2f(-0.147+0.17*n,-0.098);
        var elbow: vec2f = hip+vec2f(-0.239+0.18*n+0.109*side,-0.173-0.043*gait);
        var knee: vec2f = elbow+vec2f(-0.131+0.144*n+0.077*side,-0.166+0.041*gait);
        var foot: vec2f = knee+vec2f(-0.16+0.096*n,-0.098-0.042*sin(7.0*t+side+n));
        var axis: vec2f = normalize(knee-elbow);
        var v: vec2f = p-elbow;
        var taper: f32 = sat(dot(v,axis)/length(knee-elbow));
        var pad: f32 = lineDist(p,elbow,knee)-0.014-0.012*taper;
        var upper: f32 = lineDist(p,hip,elbow)-0.023;
        var joint: f32 = min(length(p-knee)-0.022,length(p-elbow)-0.023);
        var instep: vec2f = mix(knee,foot,0.52)+vec2f(-0.008,0.003);
        var claw: f32 = min(lineDist(p,knee,instep)-0.014,lineDist(p,instep,foot)-0.009);
        claw = min(claw,lineDist(p,foot,foot+vec2f(0.043,-0.027))-0.006);
        var arm: f32 = min(min(upper,joint),min(pad,claw));
        if (arm<0.053) {
            var hairs: f32 = dot(v,axis)*69.0+pad*39.0;
            var seed: f32 = hashCell(vec2f(floor(hairs),n));
            var bristles: f32 = abs(fract(hairs)-0.16-0.68*fract(seed*51.13));
            var lengthwise: f32 = sat(1.0-abs(taper-0.5)*2.0);
            var bristle: f32 = ink(bristles-0.138,0.216)*ink(pad-0.046*sq(seed),a)*lengthwise;
            c = mix(c,vec3f(0.097,0.041,0.009),bristle);
            var shin: f32 = dot(v,vec2f(-axis.y,axis.x));
            var chitin: vec3f = dark+vec3f(0.138,0.061,0.012)*glow(arm,0.0035)*(0.27+0.63*dust);
            chitin += vec3f(0.164,0.106,0.057)*glow(shin-0.011,0.003)*lengthwise*ink(pad,a);
            chitin += vec3f(0.087,0.031,0.011)*glow(joint-0.004,0.0031)*sq(dust);
            c = mix(c,chitin,ink(arm-0.004*dust,a));
        }

        if (j==0) {
            var sack: vec2f = spin(p-mix(knee,elbow,0.34),0.72);
            var d: f32 = oval(sack,vec2f(0.108,0.073));
            var pollenBall: vec3f = vec3f(0.659,0.189,0.004)*(0.31+0.81*dust+4.3*sack.y);
            pollenBall = dusting(pollenBall*0.51,sack,0.031,1.11,0.43+sat(sack.y*6.1+0.26),a);
            pollenBall = dusting(pollenBall,sack+vec2f(1.0),0.052,0.58,0.57+sat(sack.y*9.0),a);
            c = mix(c,pollenBall,ink(d+0.022*dust-0.013,a));
        }
    }
    c = gauze(c,p-rootWing,2.15+0.319*beat*uniforms.flutter,0.77+0.16*beat,a);
    var q: vec2f = spin(p+vec2f(0.688,-0.043),0.016+0.074*sin(4.0*t));
    var u: f32 = q.x/0.56;
    var shell: vec2f = vec2f(u,q.y/max(0.183,0.283*(1.0+0.17*u)));
    var radius: f32 = length(shell);
    if (radius<1.39) {
        var arc: f32 = angleOf(shell);
        var v: f32 = shell.y;
        var sweep: f32 = 0.132*sin(arc)*(radius-0.46);
        var phi: f32 = arc-sweep+0.037*sq(radius)*sin(arc*6.0+1.31);
        var bristle: f32 = noise2(vec2f(v*93.0-u*17.0,13.0*u));
        var small: f32 = noise2(vec2f(48.0*v,7.0*u));
        var comb: f32 = u*3.39-0.49*v*v+0.52+0.073*sin(u*9.0+0.62*v);
        comb -= 0.086*bristle+0.037*small;
        var joint: f32 = fract(comb);
        var strand: f32 = noise2(vec2f(26.0*q.x+4.0*v,v*66.0));
        var d: f32 = (radius-1.0)*0.316+0.011*sq(1.0-joint);
        var sheen: f32 = glow(v-0.454+0.058*u,0.178);
        var stripe: f32 = smoothstep(0.26,0.77,joint+strand*0.14)*ink(joint-0.96,0.048);
        var cuticle: vec3f = mix(vec3f(0.009,0.003,0.001),vec3f(0.45,0.117,0.007),stripe);
        cuticle *= (0.29+0.71*sat(v+0.51))*(0.52+0.79*strand);
        cuticle += vec3f(0.071,0.091,0.081)*sheen*(0.45+strand);
        cuticle += vec3f(0.96,0.482,0.109)*(glow(joint-0.94,0.061)+glow(d,0.014))*sat(v)*sq(strand);
        c = mix(c,cuticle,ink(d-0.011*strand,a));
        var sun: f32 = sq(sat(v+0.21))*smoothstep(0.75,1.1,radius);
        var fuzz: vec3f = 0.83*cuticle+vec3f(0.015,0.004,0.001);
        c = brush(c,phi-0.049*radius,(radius-0.893)/0.177,293.0,0.009,31.0,sun,fuzz,a);
        c = brush(c,phi+0.036*sin(16.0*arc-6.0*radius),(radius-0.959)/0.162,208.0,0.0127,37.0,0.57*sun,fuzz,a);
        if (d<0.042) {
            var lay: vec2f = vec2f(-q.x,q.y*(1.0+0.51*sq(q.x))+0.007*sin(q.x*13.0+v*3.0));
            var stripeFur: f32 = smoothstep(0.21,0.69,joint+0.22*strand)*ink(joint-0.95,0.068);
            var down: vec3f = mix(vec3f(0.014,0.006,0.002),vec3f(0.57,0.179,0.013),stripeFur);
            down = down*(0.43+0.7*sat(v+0.284))+vec3f(0.082,0.105,0.095)*sheen;
            var nap: vec3f = floss(c,lay,0.065,0.19*sun+0.033*sat(v+0.3),down,a);
            var fringe: f32 = fract(0.54-comb-0.086*bristle-0.037*small)-0.54;
            var combY: f32 = q.y-0.002*sin(q.x*33.0+11.0*v)+0.038*q.x*v;
            var ebony: vec3f = vec3f(0.018,0.008,0.003)+vec3f(0.08,0.091,0.103)*sheen;
            var tips: vec3f = brush(nap,combY*2.84-0.083,fringe*4.29+0.326,233.0,0.00948,212.0,0.096*sun,ebony,a);
            tips = brush(tips,combY*2.84+0.22,fringe*4.7+0.368,249.0,0.0089,217.0,0.054*sun,0.71*ebony,a);
            var honey: vec3f = vec3f(0.58,0.162,0.021)*(0.17+0.73*sat(v+0.54));
            tips = brush(tips,combY*2.84-0.21,(fringe+0.34)*3.1,209.0,0.0109,223.0,0.071*sun,honey,a);
            c = mix(c,mix(nap,tips,0.83),ink(d-0.014*strand,0.014));
        }
        var cluster: f32 = smoothstep(0.51,0.84,noise2(q*21.0))*ink(d,0.022);
        c = dusting(c,q,0.045,uniforms.pollen*0.38*cluster,0.35+0.62*sat(v),a);
    }
    var b: vec2f = spin(p,0.19);
    c = mantle(c,b,t,a);

    for (var j: i32 = 0; j<2; j++) {
        var k: f32 = f32(j);
        var base: vec2f = vec2f(0.447,0.082);
        var tip: vec2f = vec2f(0.771+0.057*k,0.111-0.178*k+0.028*sin(5.0*t+k));
        var bend: vec2f = vec2f(0.604+0.092*k,0.246-0.162*k);
        var feeler: f32 = min(lineDist(p,base,bend)-0.009,length(p-bend)-0.012);
        var seg: vec2f = tip-bend;
        var bow: vec2f = vec2f(-seg.y,seg.x)*0.52;
        var w: f32 = sat(dot(p-bend,seg)/dot(seg,seg));
        var loc: vec2f = bend+seg*w+bow*w*(1.0-w);
        var ridges: f32 = 0.5+0.5*cos(63.0*w);
        feeler = min(feeler,length(p-loc)-0.0085-0.002*sq(w)+0.0007*sq(ridges));
        var horn: vec3f = dark+vec3f(0.054,0.023,0.003)*glow(feeler,0.0037)*(0.35+0.66*ridges);
        c = mix(c,horn,ink(feeler,a));
    }
    var skull: vec2f = spin(p-vec2f(0.375,-0.071),-0.34);
    var face: vec2f = skull/vec2f(0.204+0.068*skull.y,0.233);
    var head: f32 = length(face)-1.0;
    var mouth: f32 = lineDist(p,vec2f(0.511,-0.207),vec2f(0.604,-0.327));
    var tongue: f32 = lineDist(p,vec2f(0.597,-0.318),vec2f(0.776,-0.493));
    var jaw: f32 = min(mouth-0.026,tongue-0.007);
    c = mix(c,dark+vec3f(0.23,0.064,0.015)*glow(jaw,0.003),ink(jaw,a));
    if (head<0.61) {
        var r: f32 = length(face);
        var arc: f32 = angleOf(face)+0.12*head;
        var sun: f32 = sat(face.x*0.76+face.y*0.59+0.12);
        var hair: f32 = noise2(unit(arc)*73.0+vec2f(21.0*head));
        var lint: vec3f = mix(vec3f(0.021,0.009,0.003),vec3f(0.221,0.141,0.052),sat(0.23+sun+0.13*hair));
        var chin: vec3f = lint*(0.36+0.44*dust+hair)*glow(head+0.21,0.29);
        c = mix(c,chin,ink(head-0.046*hair,a*4.6));
        c = brush(c,arc-0.19*head,(r-0.73)/0.31,154.0,0.009,43.0,0.25*sun,lint,a);
        c = brush(c,arc+0.04*sin(11.0*arc+4.0*head),(r-0.91)/0.277,118.0,0.012,69.0,0.74*sun,lint,a);
        c = dusting(c,skull,0.041,0.59*uniforms.pollen*ink(head-0.046,0.11),0.41+sun,a);
        // Ommatidia compress at grazing incidence. The sun and horizon
        // reflect across the facets as one continuous, convex dark surface.
        var eye: vec2f = (skull-vec2f(-0.022,0.049))/vec2f(0.117,0.164);
        eye.x += 0.22*eye.y*eye.y;
        var lens: f32 = length(eye)-1.0;
        if (lens<0.21) {
            var grid: vec2f = eye*vec2f(5.13,7.15)*(1.0+0.38*dot(eye,eye));
            var stepUV: vec2f = vec2f(1.0,1.732051);
            var tile: vec2f = grid-stepUV*floor(grid/stepUV+vec2f(0.5));
            var alt: vec2f = grid-stepUV*(floor(grid/stepUV)+vec2f(0.5));
            if (dot(alt,alt)<dot(tile,tile)) { tile = alt; }
            var mosaic: f32 = hashCell(floor(2.0*(grid-tile)+vec2f(31.1)));
            var facet: f32 = max(abs(tile.x),dot(abs(tile),vec2f(0.5,0.866)));
            var bevel: f32 = ink(facet-0.39,0.105);
            var dome: vec2f = eye+tile*0.057;
            var sky: f32 = smoothstep(0.0,0.64,dome.y+0.25*dome.x);
            var point: f32 = length(dome-vec2f(0.144,0.589));
            var iris: vec3f = mix(vec3f(0.003,0.002,0.005),vec3f(0.013,0.056,0.075),sky);
            iris += vec3f(0.066,0.041,0.059)*glow(lens+0.067,0.066);
            iris += vec3f(0.23,0.361,0.33)*glow(dome.y-0.49+0.33*dome.x-0.24*sq(dome.x),0.059);
            iris *= (0.53+0.69*mosaic)*(0.56+0.52*bevel);
            iris += vec3f(2.99,2.41,1.31)*glow(point,0.067);
            c *= 1.0-0.74*glow(lens-0.018,0.108)*ink(lens-0.124,0.086);
            c = mix(c,iris,ink(lens,6.0*a));
        }
    }

    var root: vec2f = p-rootWing;
    c = gauze(c,root*1.34,2.98+0.3*beat*uniforms.flutter,0.64,a);
    return gauze(c,root,2.62+0.403*beat*uniforms.flutter,0.73-0.176*beat,a);
}
// Dust leaves the flower in looping eddies. Each seed has its own
// launch point, age, spin and depth relative to the focal plane.
fn pollenCloud(base: vec3f, v: vec2f, t: f32, a: f32) -> vec3f {
    if (v.x< -0.591 || v.x>0.484 || v.y< -0.142 || v.y>0.563 || uniforms.pollen<0.002) { return base; }
    var c: vec3f = base;
    var breath: f32 = 0.59+0.33*(1.0-uniforms.hover)+0.08*sin(6.0*t);
    for (var j: i32 = 0; j<77; j++) {
        var key: f32 = f32(j);
        var h: f32 = hashCell(vec2f(key,13.0));
        var seed: f32 = hashCell(vec2f(key,99.0));
        var age: f32 = fract((2.0+floor(3.0*seed))*fract(uniforms.time)+h);
        var surge: f32 = age*(1.75-0.75*age);
        var wind: f32 = 6.2831853*seed;
        var k: f32 = fract(27.12*h);
        var x: f32 = (seed-0.5)*(0.217+age*0.431)-0.091*surge;
        var drift: f32 = 0.044*sin(9.0*age+wind+2.0*t)+0.139*(uniforms.breeze-0.5);
        x += drift*surge;
        if (abs(v.x-x)>0.033) { continue; }
        var y: f32 = 0.079-0.054*abs(seed-0.5)+0.047*cos(wind*4.0);
        y += (0.139+0.312*k)*age-0.14*age*age+surge*0.042*sin(7.0*age+wind+t);
        var delta: vec2f = v-vec2f(x,y);
        if (abs(delta.y)>0.033) { continue; }
        var z: f32 = fract(h*11.78);
        var defocus: f32 = abs(z-uniforms.focus);
        var size: f32 = 0.00108+0.00168*sq(k)+0.00042*z;
        var blur: f32 = 0.66*a+sq(defocus)*0.0081;
        var w: vec2f = spin(delta,wind+age*13.0);
        var d: f32 = length(w*vec2f(0.823,1.173));
        var alpha: f32 = smoothstep(0.0,0.12,age)*(1.0-smoothstep(0.64,1.0,age));
        alpha *= uniforms.pollen*breath*(1.0-smoothstep(0.02,0.032,length(delta)));
        var fade: f32 = size/(size+0.86*blur);
        var glint: f32 = glow(length(delta-vec2f(0.33,0.39)*size),size*0.38+blur);
        var grain: vec3f = mix(vec3f(0.37,0.083,0.001),vec3f(1.8,0.579,0.018),sat(0.55+delta.y/size));
        grain += vec3f(3.48,2.52,0.91)*glint*(0.52+0.48*cos(23.0*age+wind));
        var coverage: f32 = ink(d-size-0.53*blur,blur);
        c = mix(c,grain,sat(1.46*fade*alpha*coverage));
        c += vec3f(0.39,0.175,0.025)*alpha*glow(d,size+blur)*fade;
    }
    return c;
}

fn draw(pixel: vec2f) -> vec4f {
    var p: vec2f = meadow(pixel);
    var t: f32 = 6.2831853*fract(uniforms.time);
    var c: vec3f = textureLoad(sceneTex,vec2i(pixel),0).rgb;
    c = pollenCloud(c,p-flower(),t,scaleView());
    var loc: vec2f = flower()+vec2f(-0.146-0.194*uniforms.hover,0.191+0.089*uniforms.hover+0.022*sin(8.0*t));
    var q: vec2f = spin((p-loc)/0.205,0.307-0.22*uniforms.hover+0.058*sin(7.0*t));
    if (dot(q,q)<2.61) { c = hive(c,q,t,scaleView()*4.83); }
    for (var i: i32 = 0; i<6; i++) {
        var l: f32 = f32(i);
        var v: vec2f = (p+vec2f(0.094*l*uniforms.travel,0.0))*(4.9+l)+unit(2.0*t+l)*0.28+vec2f(l*11.7,3.0*fract(uniforms.time));
        var id: vec2f = floor(v);
        var h: f32 = hashCell(vec2f(id.x,3.0*fract(id.y/3.0)+l*8.0+0.1));
        var r: f32 = length(fract(v)-vec2f(0.19+0.62*h,0.45+0.26*cos(34.0*h)));
        var dof: f32 = abs(l/5.0-uniforms.focus);
        c += vec3f(0.71,0.416,0.101)*uniforms.pollen*sq(sq(h))*smoothstep(0.66,0.92,h)*glow(r,0.005+0.031*dof)*ink(r-0.123,0.046)/(0.26+1.23*dof);
    }
    return vec4f(film(c*1.09),1.0);
}

@fragment
fn main(@builtin(position) pos: vec4f) -> @location(0) vec4f { return draw(pos.xy); }
