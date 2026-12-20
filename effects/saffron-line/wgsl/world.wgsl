// SPDX-FileCopyrightText: 2026 Noise Factor LLC
// SPDX-License-Identifier: MIT

struct Uniforms {
    resolution: vec2f,
    time: f32,
    travel: f32,
    approach: f32,
    altitude: f32,
    curve: f32,
    snowline: f32,
    sunburst: f32,
    gold: f32,
    windage: f32,
    needles: f32,
    focus: f32,
}
@group(0) @binding(0) var<uniform> uniforms: Uniforms;
@group(0) @binding(1) var cutTex: texture_2d<f32>;
@group(0) @binding(2) var rootsTex: texture_2d<f32>;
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

fn clockPhase() -> f32 { return 6.28318530718*fract(uniforms.time); }
fn lineZ() -> f32 { return 48.0*fract(uniforms.travel); }
fn curveX(z: f32) -> f32 {
    return 0.0043*z*z*(0.58+0.89*uniforms.curve);
}
fn camera() -> vec3f {
    var t: f32 = clockPhase();
    var sway: f32 = sin(6.0*t+0.61)*0.025+sin(t*4.0)*0.037;
    return vec3f(-0.218+0.38*(uniforms.approach-0.5)+sway,1.34+0.51*(uniforms.altitude-0.5)+0.013*sin(t*8.0),0.0);
}
fn viewRay(uv: vec2f) -> vec3f {
    var t: f32 = clockPhase();
    var up: f32 = 1.0-smoothstep(0.56,1.53,uniforms.resolution.x/uniforms.resolution.y);
    var p: vec2f = (uv-vec2f(0.5))*uniforms.resolution/min(uniforms.resolution.y,uniforms.resolution.x*1.26);
    p = turn(p,0.011*sin(4.0*t)+0.004*cos(6.0*t));
    var yz: vec2f = turn(vec2f(p.y,1.04-0.172*up),0.066+0.023*sin(2.0*t+0.36));
    var xz: vec2f = turn(vec2f(p.x,yz.y),0.15-0.116*up+0.048*sin(t)-0.06*(uniforms.approach-0.5));
    return normalize(vec3f(xz.x,yz.x,xz.y));
}

fn saw(p: f32, size: f32) -> f32 { return p-floor(p/size)*size; }
fn ridge(p: f32, width: f32) -> f32 { return exp(-sq(p/width)); }

fn periodic(p: vec2f, cells: f32) -> f32 {
    var q: vec2f = vec2f(p.x,p.y*cells/48.0);
    var f: vec2f = fract(q);
    f = f*f*(vec2f(3.0)-2.0*f);
    var a: vec2f = floor(q);
    var y: f32 = saw(a.y,cells);
    var z: f32 = saw(a.y+1.0,cells);
    return mix(mix(hashCell(vec2f(a.x,y)),hashCell(vec2f(a.x+1.0,y)),f.x),
               mix(hashCell(vec2f(a.x,z)),hashCell(vec2f(a.x+1.0,z)),f.x),f.y);
}

fn sunward() -> vec3f { return normalize(vec3f(-1.079,0.389,0.877)); }

// Ridged limestone spines and bowls with a high snow line. Displace
// the snow boundary down the shadowed gullies and expose bare crests.
fn alpine(ray: vec3f, t: f32) -> vec3f {
    var x: f32 = ray.x/ray.z-0.083*cos(t)+0.013*sin(t*2.0);
    var y: f32 = ray.y/ray.z;
    var sun: vec3f = sunward();
    var lobe: f32 = sat(dot(ray,sun));
    var p: vec2f = vec2f(x,y);
    var wind: vec2f = 0.18*vec2f(sin(t),cos(t));
    // Accumulate only the visible strata, from the lake toward the sky.
    var result: vec3f = vec3f(0.0);
    var transmission: f32 = 1.0;
    var coast: f32 = -0.151-0.162*ridge(x+1.032,0.365)+0.019*(fbm(vec2f(x*36.0,4.3))-0.46);
    if (y < coast) {
        var water: vec2f = ray.xz/max(0.06,-ray.y);
        var glimmer: f32 = fbm(water*vec2f(15.23,48.13)+wind);
        var stripe: f32 = fbm(vec2f(24.91*x,1.3+4.211*y)+wind*0.3);
        var bank: f32 = exp((y-coast)*9.3);
        var jade: vec3f = mix(vec3f(0.025,0.485,0.581),vec3f(0.026,0.167,0.182),bank);
        jade += vec3f(0.18,0.424,0.577)*stripe*stripe*bank;
        jade *= 0.73+0.456*glimmer;
        jade += vec3f(1.346,1.165,0.876)*sq(glimmer)*ridge(x+0.979,0.146);
        var cover: f32 = smoothstep(0.0,0.003,coast-y);
        result += cover*jade;
        transmission = 1.0-cover;
        if (transmission == 0.0) { return result; }
    }
    for (var i: i32 = 0; i < 4; i++) {
        if (y > 0.451) { break; }
        var f: f32 = f32(3-i);
        var u: f32 = x-0.014*f*cos(t);
        var pos: f32 = u*5.44+f*16.38;
        var mass: f32 = 0.14-0.057*f+0.079*ridge((u+0.3-0.082*f),0.169);
        mass += 0.059*ridge(u-0.169,0.093)-0.134*ridge(u+0.563,0.235)*smoothstep(1.0,3.0,f);
        if (y > mass+0.219) { continue; }
        var jag: f32 = abs(fbm(vec2f(pos,f))-0.493);
        var h: f32 = mass+0.224*jag-0.034+0.079*abs(noise2(vec2f(pos*1.793,f+0.032))-0.57);
        h += 0.037*(fbm(vec2f(pos*7.41,3.51))-0.5);
        h += 0.029*ridge(u+0.254,0.029);
        var d: f32 = h-y;
        if (d < -0.002) { continue; }
        var cliff: vec2f = vec2f(pos,y*6.77);
        var bed: f32 = fbm(cliff*4.41);
        var ice: f32 = fbm(vec2f(4.3*pos+27.41*d,y*15.81)+vec2f(bed*1.46));
        var cut: f32 = fbm(vec2f(pos-d*4.17,2.65*y)*8.12+vec2f(ice*0.63));
        var fissure: f32 = noise2(vec2f(pos-d*7.8,y*4.629)*21.62);
        var glint: f32 = sat((ice*0.993+cut*0.56-0.697)*2.6);
        var forest: f32 = fbm(vec2f(61.31*u,42.73*y));
        var glacier: f32 = smoothstep(0.134,0.193,y+0.306*(ice-0.451)+0.104*(cut-0.5)+0.086*sat(2.518*d)-0.071*f+uniforms.snowline*0.071);
        var shade: vec3f = mix(vec3f(0.044,0.099,0.187),vec3f(0.179,0.199,0.219),f*0.27);
        var sunlit: vec3f = vec3f(0.882,0.631,0.34)*(0.27+cut*1.18);
        var granite: vec3f = mix(shade,sunlit,glint)*(0.69+0.574*fissure);
        var snow: vec3f = mix(vec3f(0.237,0.393,0.719),vec3f(1.78,1.68,1.49),smoothstep(0.452,0.758,cut+0.266*glint));
        var rock: vec3f = mix(granite,snow,glacier);
        var strata: f32 = fbm(vec2f(101.7*u-49.8*y,287.9*y-122.3*d)+vec2f(ice*3.21));
        var chasm: f32 = smoothstep(0.0,0.13,abs(strata+0.17*cut-0.583));
        rock *= (0.89+0.284*strata)*(1.0-0.51*(1.0-chasm)*smoothstep(0.021,0.117,d));
        var woods: f32 = sat((0.074-y)*12.0+(forest-0.6)*2.44);
        rock = mix(rock,mix(vec3f(0.032,0.093,0.084),vec3f(0.272,0.243,0.094),glint*forest),woods);
        rock += vec3f(0.446,0.265,0.057)*sq(glint)*smoothstep(0.48,0.83,forest)*woods;
        var haze: f32 = (0.244-0.042*f)+0.144*exp(-sq((y+0.06)*5.3));
        rock = mix(rock,vec3f(0.155,0.388,0.675),haze);
        var cover: f32 = smoothstep(-0.0015,0.0015,d);
        result += transmission*cover*rock;
        transmission *= 1.0-cover;
        if (transmission == 0.0) { return result; }
    }
    var vapor: f32 = fbm(p*vec2f(3.22,16.0)+wind);
    var streak: f32 = fbm(p*vec2f(7.4,41.6)+vec2f(vapor*2.04)+wind);
    var sky: vec3f = mix(vec3f(0.247,0.668,1.388),vec3f(0.017,0.138,0.497),smoothstep(0.102,0.419,y));
    sky += vec3f(0.745,0.792,0.706)*smoothstep(0.51,0.809,vapor*0.63+streak*0.493);
    sky += vec3f(1.721,0.89,0.352)*pow(lobe,15.0);
    return result+transmission*sky;
}

fn slopeData(x: f32, z: f32) -> vec4f {
    var g: vec2f = vec2f(clamp(x/0.047+271.5,0.0,638.99),16.0*(z+lineZ())-0.5);
    var f: vec2f = fract(g);
    var y: i32 = i32(saw(floor(g.y),768.0));
    var a: vec2i = vec2i(i32(g.x),y);
    var b: vec2i = vec2i(i32(g.x),(y+1)%768);
    var c: vec4f = mix(textureLoad(cutTex,a,0),textureLoad(cutTex,a+vec2i(1,0),0),f.x);
    var d: vec4f = mix(textureLoad(cutTex,b,0),textureLoad(cutTex,b+vec2i(1,0),0),f.x);
    return mix(c,d,f.y);
}
fn elevation(p: vec3f) -> f32 {
    return slopeData(p.x-curveX(p.z),p.z).x;
}

fn hillside(eye: vec3f, ray: vec3f) -> f32 {
    // The cliff rises at most 1.131 times lateral travel minus an
    // offset. Below the track the lake bank is always below the eye.
    if (ray.y >= 1.14*max(0.0,ray.x)) { return 134.0; }
    var d: f32 = 0.619;
    var last: f32 = d;
    for (var j: i32 = 0; j < 102; j++) {
        var q: vec3f = eye+ray*d;
        var x: f32 = q.x-curveX(q.z);
        // Once past the bend apex the cut can only fall away.
        if (x < 0.97 && q.y > 0.48 && ray.y >= 0.0 && ray.x <= 0.0086*(0.58+0.89*uniforms.curve)*q.z*ray.z) { break; }
        if (x < -12.42 || q.z > 74.0) { break; }
        var h: f32 = slopeData(x,q.z).x;
        if (h >= q.y) {
            for (var k: i32 = 0; k < 5; k++) {
                var probe: f32 = (d+last)*0.5;
                var p: vec3f = eye+ray*probe;
                if (p.y > elevation(p)) { last = probe; } else { d = probe; }
            }
            return (d+last)*0.5;
        }
        last = d;
        d += max(0.047+0.034*d,0.341*(q.y-h));
    }
    return 134.0;
}

fn sunlight(p: vec3f) -> f32 {
    var x: f32 = p.x-curveX(p.z);
    var z: f32 = p.z+lineZ()+0.547*x+0.166*p.y;
    var sun: f32 = periodic(vec2f(0.51*x,z),13.0);
    var leaf: f32 = periodic(vec2f(2.17*x,z),136.0);
    var bole: f32 = ridge(saw(z-0.43,8.0)-4.0,0.17);
    var mast: f32 = ridge(saw(p.z+lineZ()+0.732*(x+1.654)-4.1,12.0)-6.0,0.116);
    return 1.0-0.816*sat(smoothstep(0.626,0.891,sun+leaf*0.281)+bole+mast);
}

fn gravel(p: vec3f, rd: vec3f, dist: f32) -> vec3f {
    var x: f32 = p.x-curveX(p.z);
    var z: f32 = p.z+lineZ();
    var cell: vec4f = slopeData(x,p.z);
    var h: f32 = 0.033+0.0013*dist;
    var dx: f32 = slopeData(x+h,p.z).x-slopeData(x-h,p.z).x;
    var dz: f32 = slopeData(x,p.z+h).x-slopeData(x,p.z-h).x;
    var n: vec3f = normalize(vec3f(-dx,h*2.0,-dz));
    var grit: f32 = periodic(vec2f(x*25.13+2.9*p.y,z),1311.0);
    var shard: f32 = periodic(vec2f(x*63.3-23.79*p.y,z),2719.0);
    var line: f32 = periodic(vec2f(12.1*x-32.0*p.y,z),531.0);
    var silt: f32 = 0.38*cell.y+0.58*cell.w+0.63*grit;
    var sun: f32 = sunlight(p);
    var key: f32 = sat(dot(n,sunward())+0.33*shard);
    var gloss: f32 = pow(sat(dot(reflect(rd,n),sunward())),9.0);
    var mineral: vec3f = mix(vec3f(0.059,0.036,0.029),vec3f(0.649,0.545,0.498),sat(silt-0.192));
    var dry: f32 = smoothstep(0.49,0.717,cell.z+grit*0.211);
    var edge: f32 = smoothstep(1.07,2.61,abs(x));
    mineral = mix(mineral,vec3f(0.654,0.314,0.042)*(0.3+line),dry*edge*0.43);
    mineral *= 0.338+0.64*line+0.68*shard;
    var fall: f32 = smoothstep(0.721,0.919,grit+shard*0.2);
    mineral = mix(mineral,vec3f(1.163,0.474,0.038),fall*uniforms.gold*0.79);
    var steel: f32 = abs(abs(x-0.129)-0.738);
    var timber: f32 = abs(saw(z+0.32,0.60)-0.3);
    sun *= 1.0-0.86*max(ridge(steel,0.157),ridge(x-0.09,0.108));
    mineral *= 1.0-0.793*(1.0-smoothstep(0.087,0.209,timber))*(1.0-smoothstep(1.017,1.16,abs(x)));
    if (x > 1.12) {
        // Oblique bedding planes intersect the cut. Shadow the undercut
        // and break the upper faces with a fine silvery mica grain.
        var oldStone: vec3f = mineral;
        var tilt: f32 = 2.11*p.y+2.79*x;
        var fault: f32 = periodic(vec2f(tilt,z),47.0);
        var seam: f32 = saw(tilt+0.87*fault+0.626*cell.y+0.068*grit,1.0);
        var face: f32 = periodic(vec2f(117.3*x+127.1*p.y,z),3982.0);
        var grit2: f32 = periodic(vec2f(318.5*p.y-73.45*x,z),13712.0);
        var cleft: f32 = smoothstep(0.0,0.172,seam)*(1.0-smoothstep(0.84,1.0,seam));
        mineral *= (0.49+0.68*fault)*(0.441+0.607*cleft)*(0.36+0.89*face+0.31*grit2);
        mineral += vec3f(0.406,0.354,0.319)*ridge(seam-0.841,0.081)*sq(shard+face*0.18);
        mineral += vec3f(0.771,0.636,0.518)*pow(grit2,12.0)*face*face;
        mineral = mix(oldStone,mineral,smoothstep(1.12,1.74,x));
    }
    if (abs(x) < 1.99 && dist < 16.1) {
        // Nearest two centres give a broken stone face with a recessed
        // joint. Wrap the lattice at the same spacing as the ballast.
        var pts: vec2f = vec2f(x*22.93,z*23.0);
        var anchor: vec2f = floor(pts);
        var rel: vec2f = fract(pts);
        var a: f32 = 4.0;
        var b: f32 = 4.0;
        var axis: vec2f = vec2f(0.0);
        var graniteMix: f32 = 0.0;
        for (var j: i32 = 0; j < 9; j++) {
            var cellId: vec2f = vec2f(f32(j%3),f32(j/3))-vec2f(1.0);
            var tile: vec2f = anchor+cellId;
            tile = vec2f(tile.x,saw(tile.y,1104.0));
            var m: f32 = hashCell(tile);
            var grain: vec2f = vec2f(m,hashCell(tile+vec2f(2437.0,17.0)));
            var dr: vec2f = rel-cellId-vec2f(0.166)-grain*0.668;
            var r2: f32 = dot(dr,dr);
            if (r2 < a) {
                b = a;
                a = r2;
                axis = dr;
                graniteMix = m;
            } else {
                b = min(b,r2);
            }
        }
        var face: f32 = sat(0.51+0.384*shard+dot(axis,vec2f(-0.97,0.59)));
        var gap: f32 = smoothstep(0.0,0.225,b-a);
        var pebble: vec3f = mix(vec3f(0.081,0.076,0.061),vec3f(0.629,0.543,0.491),sq(graniteMix));
        pebble *= (0.16+0.93*gap)*(0.173+1.12*face);
        pebble += vec3f(1.29,0.583,0.061)*sq(face)*smoothstep(0.678,0.928,shard+0.24*graniteMix)*uniforms.gold;
        mineral = mix(mineral,pebble,0.698*(1.0-smoothstep(4.71,16.1,dist))*(1.0-smoothstep(1.23,1.99,abs(x))));
    }
    var diffuse: vec3f = vec3f(0.118,0.145,0.22)+vec3f(2.131,1.516,1.068)*sun*key;
    var color: vec3f = mineral*diffuse+vec3f(0.46,0.301,0.21)*gloss*grit*sun;
    return mix(color,vec3f(0.29,0.42,0.587),smoothstep(8.0,78.0,dist)*0.72);
}

// Rail, rail head, rack, fastenings and ties each have their own depth.
// Fade tooth and sleeper contrast before the gaps go subpixel.
fn track(eye: vec3f, ray: vec3f, below: vec4f) -> vec4f {
    if (ray.y >= -0.012) { return below; }
    var hit: vec4f = below;
    for (var k: i32 = 0; k < 5; k++) {
        var h: f32 = 0.197;
        if (k == 1) { h = 0.151; }
        if (k == 2) { h = 0.107; }
        if (k == 3) { h = 0.081; }
        if (k == 4) { h = 0.057; }
        var d: f32 = (h-eye.y)/ray.y;
        if (d >= hit.a || d > 72.0) { break; }
        var p: vec3f = eye+d*ray;
        var x: f32 = p.x-curveX(p.z);
        if (abs(x) > 1.16) { continue; }
        var z: f32 = p.z+lineZ();
        var side: f32 = abs(x)-0.738;
        var gauge: f32 = abs(side);
        var u: f32 = abs(saw(z+0.3,0.60)-0.3);
        var teeth: f32 = saw(z,0.125);
        var albedo: vec3f = vec3f(0.0);
        var spec: f32 = 0.0;
        if (k == 0 && gauge < 0.041) {
            var bevel: f32 = 1.0-smoothstep(0.029,0.041,gauge);
            albedo = mix(vec3f(0.103,0.048,0.024),vec3f(0.328,0.309,0.268),bevel);
            spec = 0.041+0.57*ridge(side-0.029,0.004)+0.29*ridge(side+0.023,0.009);
        } else if (k == 1 && abs(x) < 0.054) {
            // Intersect the near vertical face of the next tooth when the
            // ray passes through a gap. Distance to that face is in rail space.
            var recess: f32 = smoothstep(0.042,0.057,teeth);
            var advance: f32 = recess*(0.125-teeth)/ray.z;
            var travelD: f32 = min(advance,-0.035/ray.y);
            d += travelD;
            p = eye+d*ray;
            var wearMask: f32 = 1.0-smoothstep(5.0,18.0,d);
            var lip: f32 = ridge(teeth-0.007,0.005);
            var front: f32 = 1.0-smoothstep(0.0,0.021,-ray.y*travelD);
            var top: f32 = mix(0.48,1.0-recess,wearMask);
            albedo = vec3f(0.024,0.016,0.013)+vec3f(0.211,0.153,0.115)*top;
            albedo *= 0.59+0.41*front;
            spec = (0.084*top+0.238*lip*wearMask+0.091*ridge(abs(x)-0.049,0.004))*front;
        } else if (k == 2 && gauge < 0.152 && u < 0.072) {
            var r: f32 = length(vec2f(gauge-0.104,u));
            var nut: f32 = 1.0-smoothstep(0.019,0.024,r);
            albedo = vec3f(0.042,0.025,0.014)*(0.81+nut+0.39*ridge(r-0.037,0.004));
            spec = 0.237*ridge(r-0.021,0.003)+0.172*nut+0.059*ridge(u-0.066,0.004);
        } else if (k == 3 && (gauge < 0.068 || abs(x) < 0.068)) {
            albedo = vec3f(0.032,0.017,0.011);
            spec = 0.039*ridge(gauge-0.061,0.005);
        } else if (k == 4 && u < 0.108 && abs(x) < 1.084) {
            var fiber: f32 = periodic(vec2f(x*5.2,z),2381.0);
            var split: f32 = periodic(vec2f(x*1.9,z),5143.0);
            albedo = mix(vec3f(0.106,0.051,0.029),vec3f(0.443,0.328,0.251),fiber*split);
            albedo *= (0.231+0.77*smoothstep(0.0,0.031,0.109-u))*(0.218+smoothstep(0.031,0.145,gauge));
            albedo = mix(albedo,below.rgb,0.72*smoothstep(13.0,45.0,d));
        } else { continue; }
        var sun: f32 = sunlight(p);
        var wear: f32 = periodic(vec2f(x*39.0,z),79.0);
        var speck: f32 = periodic(vec2f(59.12*x,z),2124.0);
        albedo *= 0.39+0.537*wear+0.586*speck;
        spec *= 0.637+0.56*speck;
        if (k == 0) {
            var grazing: f32 = ridge(d-6.33-1.87*sin(2.0*clockPhase()+sign(x)),0.684);
            spec += grazing*(0.274+0.457*speck);
        }
        var lit: vec3f = albedo*(vec3f(0.185,0.215,0.288)+vec3f(1.458,0.923,0.421)*sun);
        lit += spec*vec3f(1.047,0.985,0.929)*(0.43+sun)*(0.676+wear);
        hit = vec4f(mix(lit,vec3f(0.27,0.389,0.57),smoothstep(14.0,69.0,d)*0.86),d);
        break;
    }
    return hit;
}

fn outline(q: vec2f, b: vec2f) -> f32 {
    var s: vec2f = abs(q)-b;
    return length(max(s,vec2f(0.0)))+min(0.0,max(s.x,s.y));
}

fn powerline(eye: vec3f, ray: vec3f, bg: vec4f) -> vec4f {
    var hit: vec4f = bg;
    var oz: f32 = lineZ()-10.1;
    var stepZ: f32 = 12.0;
    var z0: f32 = -saw(oz,stepZ);
    for (var k: i32 = 1; k < 8; k++) {
        var z: f32 = z0+f32(k)*stepZ;
        var d: f32 = z/ray.z;
        if (d > hit.a+0.49 || d > 74.0) { break; }
        var x0: f32 = curveX(z)-1.712;
        var q: vec2f = eye.xy+ray.xy*d-vec2f(x0,0.0);
        var width: f32 = 0.053+0.041*sat(1.0-q.y/4.91);
        if (q.x < -0.381 || q.x > 1.961 || q.y < -0.78 || q.y > 5.01) { continue; }
        var brass: bool = false;
        var lens: bool = false;
        var rock: bool = false;
        var e: f32 = max(abs(q.x)-width,abs(q.y-2.557)-2.25);
        var horiz: f32 = outline(q-vec2f(0.814,4.38),vec2f(0.941,0.033));
        e = min(e,horiz);
        var dome: f32 = length(q-vec2f(0.0,4.825))-0.082;
        e = min(e,dome);
        if (dome < 0.0) { brass = true; }
        var ring: f32 = min(abs(q.y-4.547),min(abs(q.y-0.641),abs(q.y-3.584)));
        var collar: f32 = max(abs(q.x)-width-0.044,ring-0.043);
        e = min(e,collar);
        if (collar < 0.0) { brass = true; }
        var plinth: f32 = outline(q-vec2f(0.0,-0.145),vec2f(0.226,0.527));
        e = min(e,plinth);
        if (plinth <= 0.0) { rock = true; }
        if (q.y > 3.50) {
            if (q.x > 0.0 && q.x < 0.883 && q.y < 4.38) {
                var hoop: f32 = abs(length(q-vec2f(0.88,3.5))-0.837)-0.019;
                e = min(e,hoop);
                e = min(e,abs(length(q-vec2f(0.216,4.148))-0.133)-0.012);
                e = min(e,abs(length(q-vec2f(0.121,3.898))-0.058)-0.008);
            }
            var c: f32 = min(abs(q.x-0.216),abs(q.x-0.907));
            var glass: f32 = max(c-0.038-0.016*cos(74.0*q.y),abs(q.y-4.393)-0.114);
            if (glass < 0.0) { lens = true; }
            e = min(e,glass);
            e = min(e,outline(q-vec2f(1.712,4.247),vec2f(0.022,0.151)));
            if (q.x > 0.204 && q.x < 1.712) {
                e = min(e,abs(q.y-4.291+0.115*q.x)-0.012);
            }
        }
        if (e < 0.0 && d < hit.a) {
            var glint: f32 = ridge(q.x+0.031,0.017);
            var sheen: f32 = 0.014+0.049*ridge(q.y-4.407,0.01)+0.57*glint+0.063*ridge(q.x-0.045,0.021);
            var iron: vec3f = vec3f(0.034,0.024,0.027)+vec3f(0.671,0.482,0.367)*max(0.0,sheen);
            iron += vec3f(0.247,0.214,0.183)*ridge(e,0.007);
            if (brass) { iron = iron*2.68+vec3f(0.163,0.073,0.01); }
            if (rock) {
                var granite: f32 = fbm(q*14.11)+0.34*noise2(q*131.47);
                iron = vec3f(0.318,0.263,0.218)*sq(granite)*(0.531+1.84*ridge(q.x+0.166,0.036));
                iron += vec3f(0.698,0.428,0.171)*ridge(q.y-0.369,0.01);
            }
            if (lens) { iron = vec3f(0.16,0.837,0.626)*(0.696+0.64*sin(q.y*87.0)); }
            var fog: f32 = smoothstep(6.0,86.0,d);
            hit = vec4f(mix(iron,vec3f(0.308,0.402,0.566),fog),d);
        }
    }
    if (ray.y > 0.028) {
        // Find the nearest point on each sagging wire in the plane
        // transverse to the view. A height solve alone misses nearly
        // tangent rays when the far wire crosses the horizon.
        var slope: vec2f = ray.xy/ray.z;
        var footprint: f32 = 1.0/max(100.0,min(uniforms.resolution.y,uniforms.resolution.x*1.26));
        for (var k: i32 = 0; k < 7; k++) {
            var a: f32 = z0+f32(k)*stepZ;
            if (a > 68.0 || a > hit.a*ray.z) { break; }
            var origin: vec2f = vec2f(curveX(a),4.09)-eye.xy-slope*a;
            var delta: vec2f = vec2f(curveX(a+stepZ)-curveX(a),0.0)-slope*stepZ;
            if (origin.y < -0.42 || origin.y+delta.y > 0.35) { continue; }
            if (abs(origin.x) > abs(delta.x)+0.38) { continue; }
            for (var i: i32 = 0; i < 2; i++) {
                var start: vec2f = origin+vec2f(0.0,0.29*f32(i));
                var sag: f32 = 0.06+0.56*f32(i);
                var u: f32 = sat(-dot(start,delta)/max(0.0001,dot(delta,delta)));
                for (var j: i32 = 0; j < 3; j++) {
                    var tangent: vec2f = delta+vec2f(0.0,sag*(2.0*u-1.0));
                    var offset: vec2f = start+u*delta-vec2f(0.0,sag*u*(1.0-u));
                    u = sat(u-dot(tangent,offset)/max(0.0001,dot(tangent,tangent)));
                }
                var d: f32 = (a+u*stepZ)/ray.z;
                if (d <= 0.1 || d > 68.0 || d > hit.a) { continue; }
                var gap: f32 = length(start+u*delta-vec2f(0.0,sag*u*(1.0-u)));
                var px: f32 = 0.67*footprint*d;
                var mask: f32 = 1.0-smoothstep(0.011-px,0.011+px,gap);
                if (mask > 0.0) {
                    var tint: vec3f = mix(vec3f(0.035,0.025,0.017),vec3f(0.42,0.54,0.761),smoothstep(12.0,67.0,d));
                    hit = vec4f(mix(hit.rgb,tint,mask),d);
                }
            }
        }
    }
    return hit;
}

// Approximate a whorl of drooping larch boughs in cylindrical coordinates.
// The individual sprays are resolved at several depths in the tree.
fn bole(ro: vec3f, rd: vec3f, bg: vec4f, axis: vec4f, seed: f32, t: f32, sentinel: bool) -> vec4f {
    var hit: vec4f = bg;
    var height: f32 = axis.w;
    var r: f32 = 0.192*height;
    var rel: vec3f = axis.xyz-ro;
    var mid: f32 = dot(rel.xz,rd.xz)/max(0.01,dot(rd.xz,rd.xz));
    var local: vec3f = (rd*mid-rel)/height;
    var span: f32 = length(local.xz);
    var q: f32 = mid/height;
    if (span > 0.201 || q < -0.21 || mid-r*1.72 > bg.a || local.y < -0.24 || local.y > 1.22) { return bg; }
    var barkR: f32 = 0.0018+0.023*sat(1.0-local.y);
    var d: f32 = mid-height*sqrt(max(0.0,sq(barkR)-sq(span))/max(0.02,dot(rd.xz,rd.xz)));
    if (span < barkR && d < bg.a && d > 0.0 && local.y < 0.921 && local.y > -0.017) {
        var p: vec3f = rd*d-rel;
        var n: vec2f = normalize(p.xz);
        var light: f32 = sat(dot(n,normalize(vec2f(-0.846,0.54))));
        var detail: f32 = fbm(vec2f(14.01*n.x+5.77*n.y,5.216*p.y));
        var groove: f32 = noise2(vec2f(46.19*n.x+8.7*n.y,15.87*p.y)+vec2f(detail*3.18));
        var bark: vec3f = vec3f(0.289,0.181,0.093)*sq(0.471+detail)*(0.126+groove*1.061);
        bark *= vec3f(0.336,0.389,0.453)+vec3f(1.944,1.24,0.538)*light;
        var knot: f32 = noise2(vec2f(162.3*n.x+115.77*n.y,69.11*p.y)+vec2f(groove*4.36));
        bark *= 0.308+knot*1.023+0.391*detail;
        bark += vec3f(0.153,0.138,0.098)*sq(knot)*smoothstep(0.5,0.74,groove);
        hit = vec4f(bark,d);
    }

    // Forks grow out on radial axes. Successive ranks alternate sides
    // and bend under the weight of the finer pendulous shoots.
    if (sentinel) {
        for (var j: i32 = 0; j < 13; j++) {
            var k: f32 = f32(j);
            var a: f32 = 2.4*k+seed*10.37+0.34*sin(k*5.12+seed*91.0);
            var axisB: vec2f = vec2f(cos(a),sin(a));
            var plane: vec2f = vec2f(-axisB.y,axisB.x);
            var c: f32 = dot(plane,rd.xz);
            if (abs(c) < 0.029) { continue; }
            var d0: f32 = dot(plane,rel.xz)/c;
            if (d0 < 0.128 || d0 > hit.a) { continue; }
            var p: vec3f = (rd*d0-rel)/height;
            var s: f32 = dot(p.xz,axisB);
            if (s < 0.0 || s > 0.201 || p.y < 0.12 || p.y > 1.0) { continue; }
            var sway: f32 = 0.47*uniforms.windage*sin(2.0*t+6.0*seed+9.1*p.y+2.13*k)*s;
            var tier: f32 = (p.y+(0.38+0.24*cos(seed*7.0+k*12.97))*s-1.86*s*s)*6.38+0.438*k+0.34*cos(k*2.7+seed*18.1)+0.093*k*p.y+sway;
            var rank: f32 = floor(tier);
            var h: f32 = hashCell(vec2f(k,rank));
            var tip: f32 = 0.031+0.214*(1.076-p.y)*(0.52+0.48*h);
            var v: f32 = s/min(tip,0.2);
            if (v > 1.0) { continue; }
            var x: f32 = s*(85.0+48.6*h);
            var offset: f32 = fract(tier)-0.52+0.007*sin(2.64*x)+0.023*sin(0.69*x+6.28*h);
            var noiseA: f32 = noise2(vec2f(x*2.0,offset*19.0)+vec2f(h*83.0));
            var jets: f32 = fract(x+0.29*noiseA+0.172*sign(offset))-0.5;
            var stems: f32 = abs(offset)-(0.002+0.018*(1.0-v));

            var forks: f32 = abs(jets-1.83*abs(offset));
            var spray: f32 = (0.038+0.204*noiseA)*sin(3.064*v)+0.034;
            var fuzz: f32 = noise2(vec2f(x*6.91,offset*52.7)+vec2f(21.14*h));
            var hairs: f32 = abs(fract(26.0*offset+1.241*jets)-0.5);
            var coverage: f32 = 0.063+0.48*sq(fuzz)+0.116*noiseA-0.396*hairs;
            coverage += 0.125*(1.0-smoothstep(0.024,0.131,abs(offset)));
            var leaf: f32 = smoothstep(-0.029,0.047,coverage-forks)*(1.0-smoothstep(spray*0.46,spray,abs(offset)));
            var stick: f32 = (1.0-smoothstep(-0.007,0.009,stems))*(1.0-smoothstep(0.56,1.0,v));
            var opacity: f32 = max(stick,leaf)*smoothstep(0.029,0.362,abs(c));
            opacity *= (1.0-smoothstep(0.885,0.991,p.y))*smoothstep(0.12,0.28,p.y)*(1.0-smoothstep(0.86,1.0,v));
            if (opacity < 0.01) { continue; }
            var key: f32 = sat(0.72+0.234*axisB.y-0.24*axisB.x+0.58*offset);
            var leafCol: vec3f = vec3f(2.49,1.16,0.02)*sq(key)*(0.37+fuzz)*(0.17+1.41*noiseA);
            leafCol += vec3f(0.135,0.042,0.009);
            var barkCol: vec3f = vec3f(0.157,0.072,0.029)*(noiseA+0.217)*(0.318+key);
            leafCol += vec3f(1.0,0.317,0.031)*sq(fuzz)*sq(key);
            var lit: vec3f = mix(leafCol,barkCol,stick);
            hit = vec4f(mix(hit.rgb,lit,opacity),d0);
        }
    }
    // Sample along a chord of the conifer. Use tree-local coordinates
    // for the shadowed bark, stalks, branching sprays and sunlit tips.
    var span2: f32 = sq(span);
    var slope2: f32 = max(0.01,dot(rd.xz,rd.xz));
    for (var i: i32 = 0; i < 10; i++) {
        var side: f32 = 1.0;
        if (i >= 5) { side = -1.0; }
        var shell: f32 = 0.023+0.038*abs(f32(i)-4.5);
        shell *= 1.0-0.175*sq(sin(57.1*seed+f32(i)*0.42));
        if (span2 > sq(shell)) { continue; }
        var along: f32 = side*sqrt(max(0.0,sq(shell)-span2)/slope2);
        var z: f32 = mid+along*height;
        if (z >= hit.a || z < 0.17) { continue; }
        var u: vec3f = local+rd*along;
        var l: f32 = length(u.xz);
        if (u.y < 0.111 || u.y > 1.0 || l > 0.222*(1.0-u.y)+0.067) { continue; }
        var a: f32 = atan2(u.z,u.x);
        var bough: f32 = sin(4.0*a+seed*15.3);
        var sway: f32 = 0.024*uniforms.windage*cos(2.0*t+seed*17.0+u.y*8.6)*l;
        var needleUV: vec2f = vec2f(u.x+0.79*u.z,u.y+0.211*u.z+sway)*height;
        var mass: f32 = noise2(needleUV*5.39);
        var whorl: f32 = (u.y+sway+0.21*l-0.456*l*l)*15.31+0.31*bough;
        var ring: f32 = floor(whorl);
        var phase: f32 = a*1.273239545+ring*0.618+seed;
        var twist: f32 = fract(phase)-0.5;
        var serial: f32 = floor(phase);
        var tip: f32 = 0.611+0.481*hashCell(vec2f(ring,serial-8.0*floor(serial/8.0)));
        var reach: f32 = 0.185*(1.039-u.y)*tip+0.019*mass+0.029;
        var v: f32 = l/reach;
        if (v > 1.07) { continue; }
        var lane: f32 = fract(whorl)-0.501-0.118*twist;
        var twig: f32 = sin(34.0*twist+1.21*ring);
        var branch: f32 = abs(lane);
        var bark: f32 = 1.0-smoothstep(0.013,0.046+0.16*z/71.0,branch);
        var spine: f32 = abs(lane-0.157*abs(twig));
        var spray: f32 = noise2(needleUV*23.77+vec2f(seed*21.0));
        var fine: f32 = noise2(needleUV*95.72);
        var leaflets: f32 = 0.48*mass+0.26*spray+0.374*fine-0.288*abs(twist);
        var fill: f32 = leaflets-0.162*v-0.184-1.19*min(spine,branch);
        var opacity: f32 = smoothstep(-0.061,0.103,fill)*smoothstep(0.0,0.23,1.065-v);
        opacity *= smoothstep(0.122,0.26,u.y+0.122*mass-0.079);
        var stick: f32 = bark*sat(1.17-1.46*abs(twist))*(1.0-smoothstep(0.43,0.98,v));
        opacity = max(stick,opacity);
        opacity *= (0.53+0.47*smoothstep(0.013,0.104,l));
        opacity *= smoothstep(0.0,0.031,shell-span);
        opacity *= 1.0-smoothstep(0.883,1.0,u.y);
        opacity *= 1.0-smoothstep(0.28,0.501,abs(twist));
        if (sentinel) { opacity *= 0.247+0.64*smoothstep(6.0,14.0,z); }
        if (opacity < 0.029) { continue; }
        var direct: f32 = sat(0.321+0.538*dot(normalize(u.xz),vec2f(-0.881,0.466))+0.232*mass+0.21*v);
        var glow: f32 = sat(0.08+0.61*direct+0.297*v+0.524*(spray-0.51)+0.51*(fine-0.5));
        var sun: f32 = smoothstep(0.934,1.032,seed+uniforms.gold);
        var spruce: vec3f = vec3f(0.063,0.075,0.026)*(0.127+2.75*sq(glow));
        var autumn: vec3f = mix(vec3f(0.114,0.044,0.007),vec3f(2.267,1.037,0.025),sq(glow)*glow);
        var leaf: vec3f = mix(spruce,autumn,sun);
        leaf += vec3f(0.34,0.172,0.044)*pow(fine,6.0)*sun;
        leaf *= (0.26+1.31*v)*(0.14+1.17*mass);
        leaf = mix(leaf,vec3f(0.045,0.022,0.012),stick);
        var mist: f32 = smoothstep(10.0,43.0,z);
        leaf = mix(leaf,vec3f(0.228,0.343,0.511),mist*0.31);
        hit = vec4f(mix(hit.rgb,leaf,opacity),z);
    }
    return hit;
}

fn forest(ro: vec3f, rd: vec3f, bg: vec4f, t: f32) -> vec4f {
    var hit: vec4f = bg;
    var tile: vec2i = clamp(vec2i(floor(32.0*rd.xy/rd.z))+vec2i(48,40),vec2i(0),vec2i(95,79));
    var masks: vec4f = textureLoad(tilesTex,tile,0);
    for (var group: i32 = 0; group < 4; group++) {
        var bits: u32 = u32(masks[group]);
        for (var k: i32 = 0; k < 24; k++) {
            if (bits == 0u) { break; }
            var first: u32 = bits & (~bits+1u);
            var slot: i32 = i32(bitcast<u32>(f32(first)) >> 23u)-127;
            bits = bits & (bits-1u);
            var j: i32 = group*24+slot;
            var axis: vec4f = textureLoad(rootsTex,vec2i(0,j),0);
            var z: f32 = axis.z;
            if (z < -1.87 || z > 44.0 || z > hit.a*rd.z+2.76) { continue; }
            var p: vec3f = ro+rd*(z/rd.z);
            if (abs(p.x-axis.x) > 0.39*axis.w || p.y > axis.y+axis.w*1.32 || p.y < axis.y-0.32*axis.w) { continue; }
            var seed: f32 = hashCell(vec2f(f32(j),29.0));
            var tree: vec4f = bole(ro,rd,hit,axis,seed,t,group == 2 && j%8 == 1);
            var mask: f32 = smoothstep(-1.87,-0.56,z)*(1.0-smoothstep(35.0,44.0,z));
            if (tree.a < hit.a) {
                hit = vec4f(mix(hit.rgb,tree.rgb,mask),tree.a);
            }
        }
    }
    return hit;
}

fn draw(uv: vec2f) -> vec4f {
    var t: f32 = clockPhase();
    var eye: vec3f = camera();
    var ray: vec3f = viewRay(uv);
    var d: f32 = hillside(eye,ray);
    var hit: vec4f = vec4f(0.0);
    if (d < 120.0) {
        var p: vec3f = eye+ray*d;
        var base: vec3f = gravel(p,ray,d);
        if (d > 46.0) { base = mix(base,alpine(ray,t),smoothstep(46.0,69.0,d)); }
        hit = vec4f(base,d);
    } else {
        hit = vec4f(alpine(ray,t),d);
    }
    hit = track(eye,ray,hit);
    hit = powerline(eye,ray,hit);
    hit = forest(eye,ray,hit,t);
    var lobe: f32 = pow(sat(dot(ray,sunward())),27.0);
    hit = vec4f(hit.rgb+vec3f(0.974,0.566,0.235)*lobe*uniforms.sunburst,hit.a);
    return hit;
}

@fragment
fn main(@location(0) uv: vec2f) -> @location(0) vec4f {
    return draw(vec2f(uv.x,1.0-uv.y));
}
