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
@group(0) @binding(2) var peakTex: texture_2d<f32>;
@group(0) @binding(3) var ledgeTex: texture_2d<f32>;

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

fn sunward() -> vec3f { return normalize(vec3f(-0.957,0.379,0.901)); }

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
    var coast: f32 = -0.133-0.084*ridge(x+0.531,0.233)+0.019*(fbm(vec2f(x*36.0,4.3))-0.46);
    if (y < coast) {
        var water: vec2f = ray.xz/max(0.06,-ray.y);
        var glimmer: f32 = fbm(water*vec2f(15.23,48.13)+wind);
        var stripe: f32 = fbm(vec2f(24.91*x,1.3+4.211*y)+wind*0.3);
        var bank: f32 = exp((y-coast)*9.3);
        var jade: vec3f = mix(vec3f(0.035,0.559,0.713),vec3f(0.026,0.167,0.182),bank);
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
        mass += 0.059*ridge(u-0.169,0.093)-0.099*ridge(u+0.563,0.211)*smoothstep(1.0,3.0,f);
        if (y > mass+0.219) { continue; }
        var jag: f32 = abs(fbm(vec2f(pos,f))-0.493);
        var h: f32 = mass+0.221*jag-0.061+0.079*abs(noise2(vec2f(pos*1.793,f+0.032))-0.57);
        h += 0.037*(fbm(vec2f(pos*7.41,3.51))-0.5);
        h += 0.029*ridge(u+0.254,0.029);
        var d: f32 = h-y;
        if (d < -0.002) { continue; }
        var cliff: vec2f = vec2f(pos,y*6.77);
        var bed: f32 = fbm(cliff*4.41);
        var ice: f32 = fbm(vec2f(4.3*pos+27.41*d,y*15.81)+vec2f(bed*1.46));
        var cut: f32 = fbm(vec2f(pos-d*4.17,2.65*y)*8.12+vec2f(ice*0.63));
        var fissure: f32 = noise2(vec2f(pos-d*7.8,y*4.629)*21.62);
        var glint: f32 = sat((ice*0.991+cut*0.76-0.81)*3.81);
        var forest: f32 = fbm(vec2f(61.31*u,42.73*y));
        var glacier: f32 = smoothstep(0.131,0.163,y+0.167*(ice-0.497)+0.13*(cut-0.5)+0.086*sat(2.518*d)-0.089*f+uniforms.snowline*0.071);
        var shade: vec3f = mix(vec3f(0.059,0.121,0.208),vec3f(0.131,0.231,0.271),f*0.27);
        var sunlit: vec3f = vec3f(0.847,0.651,0.434)*(0.27+cut*1.18);
        var granite: vec3f = mix(shade,sunlit,glint)*(0.69+0.574*fissure);
        var snow: vec3f = mix(vec3f(0.217,0.357,0.627),vec3f(1.78,1.68,1.49),smoothstep(0.449,0.581,cut+0.071*glint+0.191*(fissure-0.5)));
        var spall: f32 = fbm(vec2f(213.0*u+124.0*y,61.0*y-91.0*d)+vec2f(ice*7.3));
        var veil: f32 = smoothstep(0.11,0.23,y);
        var rock: vec3f = mix(granite,snow,glacier*smoothstep(0.19,0.56,spall+0.14*veil));
        rock *= 0.641+0.73*spall;
        var strata: f32 = fbm(vec2f(101.7*u-49.8*y,287.9*y-122.3*d)+vec2f(ice*3.21));
        var chasm: f32 = smoothstep(0.0,0.13,abs(strata+0.17*cut-0.583));
        rock *= (0.89+0.284*strata)*(1.0-0.51*(1.0-chasm)*smoothstep(0.021,0.117,d));
        var woods: f32 = sat((0.074-y)*12.0+(forest-0.6)*2.44);
        rock = mix(rock,mix(vec3f(0.032,0.093,0.084),vec3f(0.272,0.243,0.094),glint*forest),woods);
        rock += vec3f(0.446,0.265,0.057)*sq(glint)*smoothstep(0.48,0.83,forest)*woods;
        var terrace: f32 = smoothstep(0.52,0.71,forest+0.31*cut-0.116)*ridge(y-coast-0.071,0.048);
        var river: f32 = abs(y-coast-0.062-0.031*sin(14.1*u)-0.029*forest);
        var farms: f32 = noise2(vec2f(u*253.0,y*571.0)+vec2f(3.17*bed));
        rock = mix(rock,vec3f(0.413,0.47,0.17)*(0.29+farms),terrace*woods*0.79);
        rock += vec3f(0.591,0.561,0.321)*ridge(river,0.0019)*woods*forest;
        rock += vec3f(0.79,0.611,0.47)*smoothstep(0.761,0.961,farms)*terrace;
        var haze: f32 = (0.259-0.037*f)+0.144*exp(-sq((y+0.06)*5.3));
        rock = mix(rock,vec3f(0.155,0.388,0.675),haze);
        var cover: f32 = smoothstep(-0.0015,0.0015,d);
        result += transmission*cover*rock;
        transmission *= 1.0-cover;
        if (transmission == 0.0) { return result; }
    }
    var vapor: f32 = fbm(p*vec2f(2.53,12.5)+wind);
    var streak: f32 = fbm(p*vec2f(6.8,34.1)+vec2f(vapor*1.97)+wind);
    var sky: vec3f = mix(vec3f(0.271,0.711,1.53),vec3f(0.019,0.199,0.731),smoothstep(0.061,0.451,y));
    var cloud: f32 = smoothstep(0.46,0.841,0.57*vapor+0.49*streak);
    sky = mix(sky,vec3f(1.03,1.08,1.15),0.79*cloud);
    sky += vec3f(0.92,0.65,0.391)*pow(lobe,57.0);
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
// Inside a grid cell the ray cuts each bilinear patch in a quadratic.
// Use the nearer positive root, including a tangent within the interval.
fn cutPatch(h: vec4f, uv: vec2f, vel: vec2f, height: f32, dy: f32, span: f32) -> f32 {
    if (height+min(dy,0.0)*span>max(max(h.x,h.y),max(h.z,h.w))) { return 100.0; }
    var sl: vec2f = h.yz-vec2f(h.x);
    var twist: f32 = h.x-h.y-h.z+h.w;
    var c: f32 = height-h.x-dot(uv,sl)-twist*uv.x*uv.y;
    if (c<=0.0) { return 0.0; }
    var m: f32 = dy-dot(vel,sl)-twist*dot(uv,vel.yx);
    var q: f32 = -twist*vel.x*vel.y;
    var disc: f32 = m*m-4.0*q*c;
    if (disc>=0.0) {
        var denom: f32 = sqrt(disc)-m;
        if (denom>0.0000001) {
            var root: f32 = 2.0*c/denom;
            if (root<=span) { return root; }
        }
    }
    return 100.0;
}

fn corners(cell: vec2i, index: i32) -> vec4f {
    var j: i32 = (cell.y%768+768)%768;
    var k: i32 = (j+1)%768;
    var i: i32 = cell.x;
    return vec4f(textureLoad(cutTex,vec2i(i,j),0)[index],textureLoad(cutTex,vec2i(i+1,j),0)[index],
                textureLoad(cutTex,vec2i(i,k),0)[index],textureLoad(cutTex,vec2i(i+1,k),0)[index]);
}

// Grid X follows the parabolic rail cut. Solve the exit on either
// side of its apex, then intersect a short chord in the finest cell.
fn exitSpan(g: vec2f, speed: vec2f, bend: f32, size: f32) -> f32 {
    var block: vec2f = floor(g/size);
    var z: f32 = (size*(block.y+1.0)-g.y)/speed.y;
    var dx: f32 = g.x-block.x*size;
    var disc: f32 = speed.x*speed.x-4.0*bend*(size-dx);
    var span: f32 = 0.0;
    if (speed.x > 0.0 && disc > 0.0) {
        span = 2.0*(size-dx)/(speed.x+sqrt(disc));
    } else {
        var v: f32 = sqrt(speed.x*speed.x+4.0*bend*dx);
        if (speed.x > 0.0) { span = 0.5*(speed.x+v)/bend; }
        else { span = 2.0*dx/max(0.000001,v-speed.x); }
    }
    return min(z,span);
}

fn hillside(eye: vec3f, ray: vec3f) -> f32 {
    if (ray.y>=1.17*max(0.0,ray.x)) { return 134.0; }
    var bend: f32 = curveX(ray.z)/0.047;
    var speed: vec2f = vec2f(ray.x/0.047,16.0*ray.z);
    var origin: vec2f = vec2f(eye.x/0.047+271.5,16.0*lineZ()-0.5);
    var a: f32 = 0.0;
    var coarse: f32 = 0.0;
    var fine: f32 = 0.0;
    for (var i: i32 = 0; i < 520; i++) {
        if (a > 74.0) { break; }
        var t: f32 = a+0.000021;
        var g: vec2f = origin+t*vec2f(speed.x-bend*t,speed.y);
        var v: vec2f = vec2f(speed.x-2.0*bend*t,speed.y);
        if (g.x < 1.0 || g.x >= 639.0) { break; }
        var y: f32 = eye.y+a*ray.y;
        if (g.x<292.0 && y>0.48 && ray.y>=0.0 && v.x<=0.0) { break; }
        if (t >= coarse) {
            coarse = t+exitSpan(g,v,bend,16.0);
            var tile: vec2i = vec2i(i32(g.x)/16,((i32(floor(g.y))+768)%768)/16);
            var top: f32 = textureLoad(peakTex,tile,0).x;
            if (min(y,eye.y+ray.y*coarse)>top+0.0001) {
                a = coarse;
                continue;
            }
        }
        if (t >= fine) {
            fine = t+exitSpan(g,v,bend,4.0);
            var tile: vec2i = vec2i(i32(g.x)/4,((i32(floor(g.y))+768)%768)/4);
            var top: f32 = textureLoad(ledgeTex,tile,0).x;
            if (min(y,eye.y+ray.y*fine)>top+0.0001) {
                a = fine;
                continue;
            }
        }
        var cell: vec2f = floor(g);
        var b: f32 = t+exitSpan(g,v,bend,1.0);
        var h: vec4f = corners(vec2i(cell),0);
        var uv: vec2f = origin+a*vec2f(speed.x-bend*a,speed.y)-cell;
        var chord: vec2f = vec2f(speed.x-bend*(a+b),speed.y);
        var root: f32 = cutPatch(h,uv,chord,y,ray.y,b-a);
        if (root < 99.0) { return a+root; }
        a = b;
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
    return 1.0-0.87*sat(smoothstep(0.591,0.841,sun+leaf*0.273)+bole+mast);
}

// The fallen needles lie at different angles on the ballast and sleepers.
fn litter(base: vec3f, x: f32, z: f32, d: f32) -> vec3f {
    if (d>15.0 || abs(x)>1.81) { return base; }
    var cover: f32 = periodic(vec2f(1.83*x,z),41.0);
    if (cover < 0.32) { return base; }
    var grid: vec2f = vec2f(17.0*x,16.0*z);
    var cell: vec2f = vec2f(floor(grid.x),saw(floor(grid.y),768.0));
    var p: vec2f = fract(grid)-vec2f(0.5);
    var id: f32 = hashCell(cell);
    var a: vec2f = turn(p,16.41*id);
    var b: vec2f = turn(p+vec2f(0.091,-0.042),29.1*id);
    var gap: f32 = min(max(abs(a.x)-0.023,abs(a.y)-0.31),max(abs(b.x)-0.033,abs(b.y)-0.36));
    var aa: f32 = clamp(9.1*d/min(uniforms.resolution.y,1.26*uniforms.resolution.x),0.018,0.331);
    var coverTip: f32 = 1.0-smoothstep(-aa,aa,gap);
    var seeds: f32 = smoothstep(0.39,0.78,cover+0.24*id);
    return mix(base,vec3f(1.19,0.51,0.027)*(0.39+0.71*id),uniforms.gold*seeds*coverTip*(1.0-smoothstep(5.0,15.0,d)));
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
        // Blocks split along the rake and across a second joint set.
        // Project the smaller seams across the escarpment and its ledges.
        var rake: f32 = x*0.98+z*0.25+0.34*cell.y+0.096*cell.z;
        var rift: f32 = -x*0.41+z*0.625+0.31*cell.y+0.041*cell.w;
        var tilt: f32 = 1.71*p.y-0.93*x+0.375*z+0.23*cell.y+0.037*grit;
        var fissure: f32 = abs(fract(tilt+0.083*cell.w)-0.5);
        var crack: f32 = min(abs(fract(rake+0.024*grit+0.41)-0.5),abs(fract(rift+0.034*line)-0.5));
        var joint: f32 = smoothstep(0.004,0.062,crack)*smoothstep(0.0,0.069,fissure);
        var layer: f32 = periodic(vec2f(9.3*p.y-4.21*x,z+0.11*p.y),297.0);
        var speck: f32 = periodic(vec2f(67.37*p.y-30.71*x,z+0.17*p.y),2513.0);
        var grain: f32 = periodic(vec2f(117.39*x+81.3*p.y,z+0.37*x),5324.0);
        var jointLight: f32 = ridge(crack-0.067,0.013)*(0.19+layer);
        var face: f32 = sat(0.17+0.61*cell.y+0.47*layer-0.21*cell.w);
        var shardLight: f32 = smoothstep(0.31,0.73,0.61*cell.z+0.48*fract(tilt));
        var mica: f32 = pow(sat(0.67*grain+0.55*line),12.0);
        var rock: vec3f = mix(vec3f(0.091,0.099,0.117),vec3f(0.73,0.68,0.61),sq(face));
        rock *= (0.251+0.47*speck+0.69*grain)*(0.16+0.94*joint)*(0.48+0.84*shardLight);
        rock += vec3f(0.21,0.19,0.159)*jointLight+vec3f(0.31,0.27,0.21)*mica*grit;
        var mat: f32 = smoothstep(0.49,0.91,cell.z+0.14*grit)*smoothstep(0.04,0.81,n.y);
        rock = mix(rock,vec3f(0.61,0.264,0.039)*sq(layer+0.31*line),mat);
        mineral = mix(mineral,rock,smoothstep(1.17,1.99,x));
        var ledge: f32 = slopeData(x-0.271,p.z+0.249).x;
        var bank: f32 = slopeData(x-0.72,p.z+0.67).x;
        sun *= mix(1.0,0.13+0.87*smoothstep(-0.071,0.067,min(p.y+0.097-ledge,p.y+0.263-bank)),smoothstep(1.41,2.41,x));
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
    mineral = litter(mineral,x,z,dist);
    var diffuse: vec3f = vec3f(0.163,0.198,0.261)+vec3f(2.31,1.743,1.294)*sun*key;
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
            albedo = mix(vec3f(0.103,0.048,0.024),vec3f(0.201,0.193,0.171),bevel);
            spec = 0.041+0.61*ridge(side-0.029,0.004)+0.29*ridge(side+0.023,0.009);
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
            albedo = litter(albedo,x,z,d);
            albedo = mix(albedo,below.rgb,0.72*smoothstep(13.0,45.0,d));
        } else { continue; }
        var sun: f32 = sunlight(p);
        var wear: f32 = periodic(vec2f(x*39.0,z),79.0);
        var speck: f32 = periodic(vec2f(59.12*x,z),2124.0);
        albedo *= 0.39+0.537*wear+0.586*speck;
        spec *= 0.637+0.56*speck;
        if (k == 0) {
            var grazing: f32 = ridge(d-6.33-1.87*sin(2.0*clockPhase()+(2.0*step(0.0,x)-1.0)),0.684);
            spec += grazing*(0.274+0.457*speck);
        }
        var lit: vec3f = albedo*(vec3f(0.214,0.26,0.343)+vec3f(1.881,1.32,0.688)*sun);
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

fn verge(eye: vec3f, ray: vec3f, bg: vec4f, t: f32) -> vec4f {
    if (ray.y>0.21 || (ray.x<0.0 && ray.y>0.0)) { return bg; }
    var side: f32 = 2.0*step(0.0,ray.x)-1.0;
    var bend: f32 = curveX(ray.z);
    var dist: f32 = bg.a;
    var color: vec3f = bg.rgb;
    for (var k: i32 = 0; k < 9; k++) {
        var f: f32 = f32(8-k);
        var x: f32 = side*(1.191+0.079*f+0.017*f*f);
        var dx: f32 = x-eye.x;
        var disc: f32 = ray.x*ray.x-4.0*bend*dx;
        if (disc < 0.0) { continue; }
        var d: f32 = 2.0*abs(dx)/max(0.0001,abs(ray.x)+sqrt(disc));
        if (d > bg.a || d>16.0) { continue; }
        var p: vec3f = eye+d*ray;
        var z: f32 = p.z+lineZ();
        var grid: f32 = z*6.0+2.43*f;
        var rootZ: f32 = p.z+(0.5-fract(grid))/6.0;
        var bank: vec4f = slopeData(x,rootZ);
        var y: f32 = p.y-bank.x;
        if (y<0.0 || y>0.49) { continue; }
        var seed: f32 = periodic(vec2f(x*3.77,rootZ+lineZ()),47.0);
        var mass: f32 = smoothstep(0.31,0.68,0.81*seed+0.36*bank.z);
        var reach: f32 = mass*(0.139+0.023*f)*smoothstep(0.11,0.41,bank.z);
        if (y>reach || reach<0.013) { continue; }
        var v: f32 = y/reach;
        var sway: f32 = uniforms.windage*sin(3.0*t+0.91629786*z+0.53*f);
        var row: f32 = grid;
        var tuft: f32 = hashCell(vec2f(saw(floor(row),288.0),f));
        var lateral: f32 = fract(row)-0.5;
        var phase: f32 = lateral*(19.0-12.11*v)+tuft*7.35+(2.9*sway+2.1*seed-1.0)*v*v;
        var h: f32 = 0.61+0.39*cos(floor(phase)*4.37+tuft*6.1);
        var lengthMask: f32 = 1.0-smoothstep(0.69,1.02,v*(1.0+0.51*abs(lateral))/max(0.19,h));
        var width: f32 = 0.34*(1.0-v*0.83);
        var aa: f32 = clamp(41.0*d/min(uniforms.resolution.y,uniforms.resolution.x*1.26),0.08,0.47);
        var tip: f32 = 1.0-smoothstep(width-aa,width+aa,abs(fract(phase)-0.5));
        var stem: f32 = mix(tip,width*2.0,smoothstep(0.26,0.47,aa));
        var opacity: f32 = stem*lengthMask*(1.0-smoothstep(0.31,0.5,abs(lateral)))*(1.0-smoothstep(9.0,16.0,d));
        opacity *= smoothstep(0.013,0.061,reach);
        if (opacity<0.019) { continue; }
        var foliage: vec3f = mix(vec3f(0.123,0.139,0.041),vec3f(1.39,0.593,0.049),sat(uniforms.gold*tuft+0.71*v));
        foliage *= (0.23+1.18*v)*(0.31+0.81*sunlight(p))*(0.41+0.91*h);
        color = mix(color,foliage,opacity);
        if (opacity>0.41) { dist = d; }
    }
    return vec4f(color,dist);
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
    hit = verge(eye,ray,hit,t);
    hit = powerline(eye,ray,hit);
    var lobe: f32 = pow(sat(dot(ray,sunward())),59.0);
    if (lobe<0.00001) { return hit; }
    var q: vec2f = ray.xy/ray.z-sunward().xy/sunward().z;
    var gleam: f32 = 0.0;
    for (var i: i32 = 0; i < 6; i++) {
        var v: vec2f = turn(q,0.523598776*f32(i)+0.07);
        gleam += ridge(v.x,0.003+0.031*abs(v.y))*ridge(v.y,0.123);
    }
    var core: f32 = ridge(length(q),0.023)+0.17*ridge(length(q),0.093);
    hit = vec4f(hit.rgb+vec3f(8.11,5.31,2.27)*uniforms.sunburst*(core+0.14*gleam)*smoothstep(3.0,13.0,hit.a),hit.a);
    hit = vec4f(hit.rgb+vec3f(0.21,0.13,0.056)*lobe*uniforms.sunburst,hit.a);
    return hit;
}

@fragment
fn main(@location(0) uv: vec2f) -> @location(0) vec4f {
    return draw(vec2f(uv.x,1.0-uv.y));
}
