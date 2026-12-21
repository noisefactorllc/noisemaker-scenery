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

fn magnification() -> f32 {
    var ratio: f32 = uniforms.resolution.x/uniforms.resolution.y;
    var frame: f32 = min(max(1.12,ratio)/1.76,1.0);
    return frame*(0.92+0.17*uniforms.approach);
}

fn flower() -> vec2f {
    return vec2f(0.39+0.066*(uniforms.breeze-0.5),-0.231+0.017*sin(12.566371*fract(uniforms.time)));
}

fn thorax(t: f32) -> vec2f {
    return flower()+vec2f(-0.575-0.119*uniforms.hover,0.355+0.107*uniforms.hover+0.019*sin(8.0*t));
}

// Ease the camera into the swept envelope of the wings, independent
// of the current beat, so the framing follows the bee without jitter.
fn protect(x: f32, limit: f32) -> f32 {
    return min(x,limit)-0.045*sq(max(0.0,1.0-abs(x-limit)/0.18));
}

fn meadow(pix: vec2f) -> vec2f {
    var t: f32 = 6.2831853*fract(uniforms.time);
    var mag: f32 = magnification();
    var track: vec2f = vec2f(0.149*(uniforms.travel-0.5),0.069*(uniforms.altitude-0.5));
    var anchor: vec2f = thorax(t);
    var lift: f32 = 0.345+0.064*uniforms.flutter-0.102*uniforms.hover+0.013*sin(7.0*t);
    track.x = anchor.x+protect(track.x-anchor.x,0.88/mag-0.548);
    track.y = anchor.y-protect(anchor.y-track.y,0.5/mag-lift);
    return view(pix)/mag+track;
}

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
    var pile: vec3f = mix(vec3f(0.014,0.004,0.001),vec3f(0.749,0.341,0.045),sq(gold));
    var wool: vec3f = pile*(0.073+0.37*nap+0.59*sq(vane));
    wool += vec3f(1.96,0.951,0.269)*rim*sun*sq(vane);
    var c: vec3f = mix(base,wool,ink(r-0.24-0.034*nap-0.033*vane,a));
    // Short overlapping underfur, then longer, sparser backlit guard hairs.
    for (var j: i32 = 0; j<3; j++) {
        var k: f32 = f32(j);
        var radius: f32 = 0.239-0.049*k;
        var count: f32 = 188.0-27.0*k;
        var u: f32 = (r-radius)/(0.069+0.023*nap);
        var angle: f32 = phi+0.17*k+0.021*k*sin(arc*4.0+7.0*r+2.1*k);
        c = brush(c,angle,u,count,6.2831853*max(r,0.085)/count,11.0+k,sun*(0.034+rim*1.16),pile,a);
    }
    var reach: f32 = 0.079+0.048*nap+0.019*n.y;
    c = brush(c,phi+0.55+0.091*sin(6.0*arc-6.5*r),(r-0.251)/reach,139.0,0.014,72.0,1.55*sun*rim,pile,a);
    c = brush(c,phi-0.72+0.23*r,(r-0.238)/(0.073+0.036*nap),217.0,0.0096,46.0,sun*rim*0.67,pile,a);
    var jacket: f32 = ink(r-0.229-0.048*nap,0.047);
    if (jacket>0.0) {
        var lay: vec2f = vec2f(-b.x,b.y+0.27*b.x+0.102*sin(6.0*b.x-2.1*b.y)+0.042*sin(10.0*b.y+3.1*b.x));
        var skylight: f32 = sat(0.57+2.0*b.y+0.35*b.x);
        var down: vec3f = mix(vec3f(0.019,0.004,0.001),vec3f(0.579,0.278,0.043),skylight*nap);
        var glint: f32 = glow(lay.y-0.087,0.079);
        var curl: f32 = noise2(lay*vec2f(21.0,141.0));
        var shade: vec3f = down*(0.35+0.78*curl)+vec3f(0.038,0.035,0.041)*glint*curl;
        c = mix(c,shade,jacket*ink(r-0.189,0.066));
        var overcoat: vec3f = floss(c,lay,0.078,(0.088+0.49*rim)*skylight*nap,down+glint*vec3f(0.057,0.041,0.037),a);
        lay.y += 0.019*sin(lay.x*15.0+8.0*lay.y)+0.31*lay.x+0.057;
        var tufts: vec3f = floss(overcoat,lay,0.097,0.337*sq(skylight),0.73*down,a);
        c = mix(c,mix(overcoat,tufts,0.7),jacket);
    }
    var clumps: f32 = smoothstep(0.26,0.85,noise2(b*vec2f(14.0,18.0)));
    return dusting(c,b,0.049,uniforms.pollen*clumps*1.11*ink(r-0.29,0.019),0.34+sun,a);
}

fn gauze(c: vec3f, v: vec2f, angle: f32, span: f32, a: f32) -> vec3f {
    var p: vec2f = spin(v, -angle);
    var x: f32 = p.x;
    if (x < -0.015 || x > 1.353) { return c; }
    p.y = (p.y - 0.132 * x * (1.28 - x)) / span;
    var width: f32 = 0.052 + 0.172 * x;
    var d: f32 = oval(p - vec2f(0.653, 0.0), vec2f(0.646, width));
    if (d > 0.05) { return c; }
    var y: f32 = p.y;
    var costa: f32 = abs(y - 0.039 * x + 0.041 * sin(5.38 * x));
    var radial: f32 = abs(y + 0.091 * x - 0.018 * sin(9.4 * x));
    var vein: f32 = min(min(costa, radial), abs(d + 0.014) * 1.42);
    var branch: f32 = lineDist(p, vec2f(0.357, -0.044), vec2f(0.659, 0.117));
    branch = min(branch, lineDist(p, vec2f(0.659, 0.117), vec2f(1.047, 0.127)));
    branch = min(branch, lineDist(p, vec2f(0.728, -0.059), vec2f(0.843, 0.121)));
    branch = min(branch, lineDist(p, vec2f(1.012, -0.091), vec2f(1.106, 0.171)));
    branch = min(branch, lineDist(p, vec2f(0.912, -0.157), vec2f(0.806, -0.06)));
    branch = min(branch, lineDist(p, vec2f(0.938, 0.123), vec2f(0.879, 0.188)));
    branch = min(branch, lineDist(p, vec2f(1.047, 0.127), vec2f(1.233, 0.055)));
    branch = min(branch,lineDist(p,vec2f(0.602,-0.114),vec2f(0.487,-0.035)));
    branch = min(branch,lineDist(p,vec2f(0.728,-0.059),vec2f(0.881,-0.024)));
    branch = min(branch,lineDist(p,vec2f(0.881,-0.024),vec2f(1.034,-0.118)));
    branch = min(branch,lineDist(p,vec2f(0.843,0.121),vec2f(0.763,0.173)));
    branch = min(branch,lineDist(p,vec2f(1.047,0.127),vec2f(1.128,-0.016)));
    var mesh: f32 = noise2(vec2f(41.0 * x, 71.0 * y));
    var filmAngle: f32 = 0.78 * span + 0.38 * cos(5.0 * x) + 1.14 * y + 0.067 * sin(8.0 * x + 17.0 * y);
    var rib: f32 = 0.5 + 0.5 * sin(179.0 * x + 56.0 * y + cos(44.0 * y));
    var opal: vec3f = 0.45 * cos(vec3f(0.18, 2.28, 4.32) + vec3f(filmAngle * 8.6 + 0.28 * rib)) + vec3f(0.55);
    var light: f32 = 0.092 + 0.65 * glow(filmAngle - 0.49, 0.168) + 0.24 * glow(filmAngle - 0.81, 0.075);
    var w: vec3f = 0.83 * c + (vec3f(0.065, 0.058, 0.044) + opal * 0.189) * light * (0.80 + 0.18 * mesh + 0.16 * rib);
    w += vec3f(0.14, 0.11, 0.05) * glow(d + 0.032, 0.024) * x;
    vein = min(vein, branch * 1.32);
    w *= 1.0 - 0.52 * glow(vein, 0.0085);
    w = mix(w, vec3f(0.072, 0.034, 0.010), ink(vein - 0.0038, 1.2 * a) * 0.84);
    w += vec3f(0.749, 0.34, 0.085) * glow(vein - 0.0040, 0.0018) * (0.47 + 0.9 * mesh);
    w += vec3f(2.24, 1.12, 0.39) * glow(d, 0.0036) * sat(0.38 + 3.2 * abs(y)) * (0.6 + 0.4 * uniforms.sunlight);
    var shine: f32 = noise2(vec2f(163.0*x,198.0*y));
    w *= 0.752 + 0.27*shine;
    w += vec3f(0.217,0.114,0.052)*sq(sq(shine))*glow(filmAngle-0.59,0.37);
    return mix(c, w, ink(d, 1.2 * a));
}

fn pollenBasket(under: vec3f, p: vec2f, knee: vec2f, elbow: vec2f, dust: f32, a: f32) -> vec3f {
    var c: vec3f = under;
    var anchor: vec2f = mix(knee, elbow, 0.44) + vec2f(0.018, 0.014);
    if (dot(p-anchor,p-anchor)>0.0484) { return c; }
    var sack: vec2f = spin(p - anchor, -1.21);
    var bumps: f32 = 0.022 * noise2(sack * 34.0) + 0.009 * sin(sack.x * 42.0 + sack.y * 28.0);
    var d: f32 = oval(sack, vec2f(0.148, 0.091)) - bumps;
    // Soft contact shadow onto the tibia behind the load.
    var dropSh: f32 = oval(sack + vec2f(0.014, 0.018), vec2f(0.152, 0.097));
    c *= 1.0 - 0.48 * ink(dropSh, 0.022);
    var sunTerm: f32 = sat(0.42 + 4.8 * sack.y + 2.4 * sack.x);
    var pollenBall: vec3f = mix(vec3f(0.22, 0.073, 0.001), vec3f(1.0, 0.393, 0.017), sunTerm);
    pollenBall *= 0.31 + 0.52 * dust;
    pollenBall = dusting(pollenBall * 0.74, sack, 0.028, 1.18, 0.56 + 0.85 * sunTerm, a);
    pollenBall = dusting(pollenBall, sack + vec2f(1.0), 0.048, 0.68, 0.66 + 0.75 * sunTerm, a);
    pollenBall += vec3f(0.839, 0.44, 0.055) * glow(d + 0.006, 0.012) * sunTerm;
    pollenBall *= vec3f(0.875,0.611,0.218)*(0.51+0.91*noise2(sack*161.0));
    return mix(c, pollenBall, ink(d, a));
}

fn legs(under: vec3f, p: vec2f, side: f32, dust: f32, t: f32, a: f32) -> vec3f {
    if (p.y>0.028 || p.y< -0.94 || p.x>0.752 || p.x< -0.856) { return under; }
    // Fore, middle and pollen-bearing hind legs on both sides.
    var c: vec3f = under;
    var dark: vec3f = vec3f(0.022,0.009,0.001);
    for (var j: i32 = 0; j<3; j++) {
        var n: f32 = f32(j);
        var gait: f32 = sin(t*5.0+n*1.87+2.0*side);
        var hip: vec2f = vec2f(-0.147+0.17*n,-0.098);
        var elbow: vec2f = hip+vec2f(-0.187+0.153*n+0.109*side,-0.213-0.043*gait);
        var knee: vec2f = elbow+vec2f(-0.073+0.106*n+0.077*side,-0.215+0.041*gait);
        var scoop: f32 = 0.5+0.50*sin(t*3.0+0.61*side);
        if (j==0) {
            elbow += vec2f(-0.052,0.081);
            knee += vec2f(-0.046+0.055*gait,-0.037);
        }
        if (j==1) {
            knee += vec2f(-0.062+0.047*gait,0.076+0.093*scoop);
            elbow.y += 0.032;
        }
        if (j==2) {
            elbow += vec2f(-0.051,0.057);
            knee += vec2f(-0.097-0.102*scoop,0.148+0.052*scoop);
        }
        var foot: vec2f = knee+vec2f(-0.114-0.037*gait,-0.114+0.016*n-0.058*sin(7.0*t+side+n));
        if (j==2) { foot += vec2f(0.06*scoop,-0.021); }
        if (j==0) { foot.y -= 0.043; }
        var axis: vec2f = normalize(knee-elbow);
        var v: vec2f = p-elbow;
        var taper: f32 = sat(dot(v,axis)/length(knee-elbow));
        var pad: f32 = lineDist(p,elbow,knee)-0.019-0.018*taper;
        var upper: f32 = lineDist(p,hip,elbow)-0.023;
        var joint: f32 = min(length(p-knee)-0.033,length(p-elbow)-0.023);
        var instep: vec2f = mix(knee,foot,0.52)+vec2f(-0.008,0.003);
        var claw: f32 = min(lineDist(p,knee,instep)-0.014,lineDist(p,instep,foot)-0.009);
        claw = min(claw,lineDist(p,foot,foot+vec2f(-0.043,0.001+0.027*gait))-0.006);
        var arm: f32 = min(min(upper,joint),min(pad,claw));
        if (arm<0.053) {
            var hairs: f32 = dot(v,axis)*76.0+arm*56.0+0.31*sin(v.x*138.0+16.0*arm);
            var seed: f32 = hashCell(vec2f(floor(hairs),n));
            var bristles: f32 = abs(fract(hairs)-0.16-0.68*fract(seed*51.13));
            var lengthwise: f32 = sat(1.0-abs(taper-0.5)*2.0);
            var bristle: f32 = ink(bristles-0.138,0.216)*ink(pad-0.031*sq(seed),a)*lengthwise;
            c = mix(c,vec3f(0.258,0.084,0.009),bristle);
            var shin: f32 = dot(v,vec2f(-axis.y,axis.x));
            var chitin: vec3f = dark+vec3f(0.138,0.061,0.012)*glow(arm,0.0035)*(0.27+0.63*dust);
            chitin += vec3f(0.164,0.106,0.057)*glow(shin-0.011,0.003)*lengthwise*ink(pad,a);
            chitin += vec3f(0.087,0.031,0.011)*glow(joint-0.004,0.0031)*sq(dust);
            var brushTip: f32 = ink(arm-0.012*seed,a)*ink(bristles-0.184,0.226);
            c = mix(c,vec3f(0.323,0.136,0.014)*(0.32+1.1*seed),brushTip);
            chitin += vec3f(1.27,0.476,0.082)*glow(arm+0.001,0.0031)*(0.28+0.92*dust)*sq(1.0-side*0.61);
            c = mix(c,chitin,ink(arm-0.004*dust,a));
        }

        if (j==0 && side<0.5) { c = pollenBasket(c,p,knee,elbow,dust,a); }
    }
    return c;
}

fn hive(under: vec3f, p: vec2f, t: f32, a: f32) -> vec3f {
    var c: vec3f = under;
    var beat: f32 = sin(47.0*t+1.37*sin(3.0*t));
    var rootWing: vec2f = vec2f(-0.035,0.16);
    var dark: vec3f = vec3f(0.009,0.004,0.001);
    var dust: f32 = noise2(96.0*p);
    var q: vec2f = spin(p+vec2f(0.178,-0.087),-0.751+0.077*sin(4.0*t))+vec2f(0.495,0.0);
    var sting: f32 = lineDist(q,vec2f(-0.512,0.007),vec2f(-0.615,-0.010));
    c = mix(c,dark,ink(sting-0.008,a));
    c = legs(c,p,1.0,dust,t,a);
    c = gauze(c,(p-rootWing)*1.19,2.642+0.22*beat*uniforms.flutter+0.116*uniforms.hover,0.65+0.187*beat,a);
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
        var comb: f32 = u*2.91-0.49*v*v+0.52+0.073*sin(u*9.0+0.62*v);
        comb -= 0.086*bristle+0.037*small;
        var joint: f32 = fract(comb);
        var strand: f32 = noise2(vec2f(26.0*q.x+4.0*v,v*66.0));
        var d: f32 = (radius-1.0)*0.316+0.011*sq(1.0-joint);
        var sheen: f32 = glow(v-0.454+0.058*u,0.178);
        var stripe: f32 = smoothstep(0.26,0.77,joint+strand*0.14)*ink(joint-0.96,0.048);
        var cuticle: vec3f = mix(vec3f(0.009,0.003,0.001),vec3f(0.45,0.117,0.007),stripe);
        cuticle *= (0.29+0.71*sat(v+0.51))*(0.52+0.79*strand);
        cuticle += vec3f(0.13,0.116,0.101)*sheen*(0.45+strand);
        cuticle += vec3f(1.62,0.741,0.147)*(glow(joint-0.94,0.061)+glow(d,0.014))*sat(v)*sq(strand);
        c = mix(c,cuticle,ink(d-0.011*strand,a));
        var sun: f32 = sq(sat(v+0.39))*smoothstep(0.75,1.1,radius);
        var fuzz: vec3f = 0.83*cuticle+vec3f(0.015,0.004,0.001);
        c = brush(c,phi-0.049*radius,(radius-0.893)/0.177,293.0,0.009,31.0,sun,fuzz,a);
        c = brush(c,phi+0.036*sin(16.0*arc-6.0*radius),(radius-0.959)/0.206,208.0,0.0127,37.0,1.33*sun,fuzz,a);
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
    c = legs(c,p,0.0,dust,t,a);
    var b: vec2f = spin(p,0.19);
    c = mantle(c,b,t,a);

    for (var j: i32 = 0; j<2; j++) {
        var k: f32 = f32(j);
        var base: vec2f = vec2f(0.447,0.082);
        var tip: vec2f = vec2f(0.771+0.057*k,0.111-0.178*k+0.029*sin(5.0*t+k));
        var bend: vec2f = vec2f(0.604+0.092*k,0.246-0.162*k);
        var feeler: f32 = min(lineDist(p,base,bend)-0.009,length(p-bend)-0.012);
        var seg: vec2f = tip-bend;
        var bow: vec2f = vec2f(-seg.y,seg.x)*0.52;
        var w: f32 = sat(dot(p-bend,seg)/dot(seg,seg));
        var loc: vec2f = bend+seg*w+bow*w*(1.0-w);
        var ridges: f32 = 0.5+0.5*cos(63.0*w);
        feeler = min(feeler,length(p-loc)-0.0085-0.002*sq(w)+0.0007*sq(ridges));
        var horn: vec3f = dark+vec3f(0.28,0.102,0.043)*glow(feeler,0.0037)*(0.35+0.66*ridges);
        c = mix(c,horn,ink(feeler,a));
    }
    var skull: vec2f = spin(p-vec2f(0.401,-0.073),-0.521);
    var face: vec2f = skull/vec2f(0.204+0.068*skull.y,0.233);
    var head: f32 = length(face)-1.0;
    var mouth: f32 = lineDist(p,vec2f(0.526,-0.207),vec2f(0.604,-0.327));
    var tongue: f32 = lineDist(p,vec2f(0.597,-0.318),vec2f(0.67,-0.393));
    var jaw: f32 = min(mouth-0.026,tongue-0.007);
    c = mix(c,dark+vec3f(0.23,0.064,0.015)*glow(jaw,0.003),ink(jaw,a));
    if (head<0.61) {
        var r: f32 = length(face);
        var arc: f32 = angleOf(face)+0.12*head;
        var sun: f32 = sat(face.x*0.76+face.y*0.59+0.12);
        var hair: f32 = noise2(unit(arc)*73.0+vec2f(21.0*head));
        var lint: vec3f = mix(vec3f(0.021,0.009,0.003),vec3f(0.338,0.181,0.057),sat(0.23+sun+0.13*hair));
        var chin: vec3f = lint*(0.36+0.44*dust+hair)*glow(head+0.21,0.29);
        c = mix(c,chin,ink(head-0.046*hair,a*4.6));
        c = brush(c,arc-0.19*head,(r-0.73)/0.31,154.0,0.009,43.0,0.76*sun,lint,a);
        c = brush(c,arc+0.04*sin(11.0*arc+4.0*head),(r-0.91)/0.277,118.0,0.012,69.0,1.41*sun,lint,a);
        c = dusting(c,skull,0.041,0.59*uniforms.pollen*ink(head-0.046,0.11),0.41+sun,a);
        // Ommatidia compress at grazing incidence. The sun and horizon
        // reflect across the facets as one continuous, convex dark surface.
        var eye: vec2f = (skull-vec2f(-0.022,0.049))/vec2f(0.11,0.171);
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
            var iris: vec3f = mix(vec3f(0.003,0.002,0.005),vec3f(0.023,0.015,0.009),sky);
            iris += vec3f(0.083,0.043,0.016)*glow(lens+0.067,0.066);
            iris += vec3f(0.064,0.061,0.069)*glow(dome.y-0.49+0.33*dome.x-0.24*sq(dome.x),0.059);
            iris *= (0.53+0.69*mosaic)*(0.56+0.52*bevel);
            iris += vec3f(1.07,0.926,0.87)*glow(point,0.046)+vec3f(0.139,0.117,0.162)*glow(dome.x-0.12-0.19*dome.y,0.039)*ink(abs(dome.y)-0.35,0.36);
            c *= 1.0-0.74*glow(lens-0.018,0.108)*ink(lens-0.124,0.086);
            c = mix(c,iris,ink(lens,5.1*a));
        }
    }

    var root: vec2f = p-rootWing;
    c = gauze(c,root*1.29,3.07+0.174*beat*uniforms.flutter,0.653,a);
    return gauze(c,root*0.935,2.969+0.216*beat*uniforms.flutter+0.072*uniforms.hover,0.91-0.186*beat,a);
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
    var px: f32 = scaleView()/magnification();
    c = pollenCloud(c,(p-flower())/1.79,t,px/1.79);
    var q: vec2f = spin((p-thorax(t))/0.357,0.201-0.146*uniforms.hover+0.042*sin(7.0*t));
    if (dot(q,q)<2.87) { c = hive(c,q,t,px/0.357); }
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
