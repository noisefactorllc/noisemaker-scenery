// SPDX-FileCopyrightText: 2026 Noise Factor LLC
// SPDX-License-Identifier: MIT

struct Uniforms {
    resolution: vec2f,
    time: f32,
    travel: f32,
    drift: f32,
    altitude: f32,
    canopy: f32,
    sunbeams: f32,
    leaves: f32,
    mist: f32,
    warmth: f32,
}
@group(0) @binding(0) var<uniform> uniforms: Uniforms;
@group(0) @binding(1) var rootTex: texture_2d<f32>;
@group(0) @binding(2) var laneTex: texture_2d<f32>;
@group(0) @binding(3) var branchTex: texture_2d<f32>;
@group(0) @binding(4) var listTex: texture_2d<f32>;
@group(0) @binding(5) var floorTex: texture_2d<f32>;
@group(0) @binding(6) var patchTex: texture_2d<f32>;
@group(0) @binding(7) var sunTex: texture_2d<f32>;
@group(0) @binding(8) var budTex: texture_2d<f32>;

const TAU: f32 = 6.28318530718;
const PERIOD_Z: f32 = 32.0;

fn sat(x: f32) -> f32 { return clamp(x, 0.0, 1.0); }
fn sq(x: f32) -> f32 { return x * x; }
fn wrapMod(x: f32, m: f32) -> f32 { return x - m * floor(x / m); }

fn hash21(p: vec2f) -> f32 {
    var h: u32 = (u32(i32(floor(p.x*71.0+4.0)))*1597334677u) ^ (u32(i32(floor(p.y*83.0+3.0)))*3812015801u);
    h = (h^(h>>16u))*2246822519u;
    h = (h^(h>>13u))*3266489917u;
    return f32(h^(h>>16u))*2.32830643654e-10;
}

fn trail(z: f32) -> f32 {
    var a: f32 = z*TAU/PERIOD_Z;
    return 1.66*sin(a-0.16)-0.691*cos(2.0*a+0.62)+0.236*cos(3.0*a+0.74);
}
fn walker() -> vec3f {
    var z: f32 = PERIOD_Z*fract(uniforms.travel);
    var t: f32 = TAU*fract(uniforms.time);
    var x: f32 = trail(z)+1.18*(uniforms.drift-0.5)+0.045*sin(2.0*t);
    return vec3f(x,1.371+0.051*cos(3.0*t)+0.67*(uniforms.altitude-0.5),z);
}
fn mappedNoise(p: vec2f, period: f32) -> f32 {
    var i: vec2f = floor(p);
    var f: vec2f = fract(p);
    var u: vec2f = f*f*(vec2f(3.0)-2.0*f);
    var y0: f32 = wrapMod(i.y,period);
    var y1: f32 = wrapMod(i.y+1.0,period);
    return mix(mix(hash21(vec2f(i.x,y0)),hash21(vec2f(i.x+1.0,y0)),u.x),
               mix(hash21(vec2f(i.x,y1)),hash21(vec2f(i.x+1.0,y1)),u.x),u.y);
}

fn till(p: vec2f) -> vec4f {
    var q: vec2f = vec2f(clamp(p.x/0.046875+319.5,0.0,638.999),clamp(wrapMod(p.y*32.0-0.5,1024.0),0.0,1023.9999));
    var i: vec2i = vec2i(q);
    var j: vec2i = vec2i(i.x,(i.y+1)%1024);
    var f: vec2f = fract(q);
    return mix(mix(textureLoad(floorTex,i,0),textureLoad(floorTex,i+vec2i(1,0),0),f.x),
               mix(textureLoad(floorTex,j,0),textureLoad(floorTex,j+vec2i(1,0),0),f.x),f.y);
}

fn heightAt(p: vec2f) -> f32 {
    var q: vec2f = vec2f(clamp(p.x/0.046875+319.5,0.0,638.999),clamp(wrapMod(p.y*32.0-0.5,1024.0),0.0,1023.9999));
    var f: vec2f = fract(q);
    var h: vec4f = textureLoad(patchTex,vec2i(q),0);
    return mix(mix(h.x,h.y,f.x),mix(h.z,h.w,f.x),f.y);
}

fn trailHit(eye: vec3f, ray: vec3f) -> f32 {
    var d: f32 = 0.15;
    var prev: f32 = 0.0;
    for (var j: i32 = 0; j<392; j++) {
        var p: vec3f = eye+d*ray;
        if (d>=35.5 || p.y>4.35) { break; }
        var gap: f32 = p.y-heightAt(p.xz);
        if (gap<=0.0) {
            for (var k: i32 = 0; k<6; k++) {
                var test: f32 = (d+prev)*0.5;
                var u: vec3f = eye+test*ray;
                if (u.y<heightAt(u.xz)) { d = test; } else { prev = test; }
            }
            return d;
        }
        prev = d;
        d += max((gap-0.017)*0.375,0.0105+0.0017*d);
    }
    return 35.5;
}

fn solar(p: vec3f) -> vec2f {
    var q: vec2f = vec2f(22.0*(p.z-0.79*p.x),16.0*(p.y-0.48*p.x+7.0));
    return vec2f(clamp(wrapMod(q.x,704.0),0.0,703.9999),clamp(q.y,0.0,303.999));
}
fn beam(p: vec3f) -> f32 {
    var data: vec2f = textureLoad(sunTex,vec2i(solar(p)),0).xy;
    return data.y*mix(0.032,1.0,smoothstep(-0.15,0.09,p.x+0.19-data.x));
}
fn insolation(p: vec3f) -> f32 {
    var e: vec2f = vec2f(0.031,0.0);
    var sun: f32 = 0.28*beam(p);
    sun += 0.18*(beam(p+e.yxy)+beam(p-e.yxy)+beam(p+e.yyx)+beam(p-e.yyx));
    return sun*(0.41+1.02*uniforms.sunbeams);
}
fn buds(q: vec2f, period: f32, anchor: f32) -> f32 {
    var f: vec2f = fract(q);
    var u: vec2f = f*f*(vec2f(3.0)-2.0*f);
    var x: f32 = floor(q.x)+160.0-anchor;
    var y: f32 = wrapMod(floor(q.y),period);
    if (x<0.0 || x>=320.0) { return mappedNoise(q,period); }
    var values: vec4f = textureLoad(budTex,vec2i(i32(x),i32(y)),0);
    if (y==95.0 && period==96.0) { values = vec4f(values.xy,textureLoad(budTex,vec2i(i32(x),0),0).xy); }
    return mix(mix(values.x,values.y,u.x),mix(values.z,values.w,u.x),u.y);
}
fn bearing(id: i32) -> bool {
    var s: i32 = id%64;
    if (s<32) { return s==3 || (s>=8 && (s-8)%3>0); }
    return s%8>=3;
}
fn extent(id: i32) -> f32 {
    if (id%64>=32) { return 1.19; }
    return 0.785;
}

fn mineralAt(p: vec3f, cycles: f32) -> f32 {
    var v: vec3f = p*(cycles*64.0/PERIOD_Z);
    var y: f32 = floor(v.y);
    var f: f32 = fract(v.y);
    var q: vec2f = vec2f(v.x+113.0*y,v.z);
    return mix(mappedNoise(q,cycles*64.0),mappedNoise(q+vec2f(113.0,0.0),cycles*64.0),f*f*(3.0-2.0*f));
}

fn crownHit(eye: vec3f, d: vec3f, top: vec3f, id: i32, limit: f32) -> vec4f {
    var scale: vec3f = vec3f(1.0,1.81,1.0)/extent(id);
    var u: vec3f = d*scale;
    var v: vec3f = (eye-top)*scale;
    var A: f32 = dot(u,u);
    var B: f32 = dot(v,u);
    var C: f32 = dot(v,v)-0.969;
    var disc: f32 = B*B-A*C;
    if (disc<=0.0) { return vec4f(0.0,0.0,0.0,limit); }
    var nearT: f32 = (-B-sqrt(disc))/A;
    if (nearT>limit) { return vec4f(0.0,0.0,0.0,limit); }
    var farT: f32 = (-B+sqrt(disc))/A;
    var wind: f32 = 0.27*sin(0.8*top.x+fract(uniforms.time)*TAU+top.z*TAU/8.0);
    for (var i: i32 = 0; i<2; i++) {
        var dist: f32 = mix(nearT,farT,0.24+0.52*f32(i));
        if (dist>limit) { break; }
        if (dist<0.03) { continue; }
        var p: vec3f = eye+d*dist;
        var rel: vec3f = v+u*dist;
        var span: f32 = dot(rel,rel);
        var q: vec2f = vec2f(3.74*p.x-4.62*p.y,p.z*3.0+4.62*p.y);
        var a: f32 = buds(q,96.0,floor(eye.x));
        var b: f32 = buds(vec2f(8.71*p.x+wind,9.0*p.z+6.71*p.y+a),288.0,floor(eye.x));
        var leaf: f32 = mineralAt(p+vec3f(0.071*wind,0.012*b,0.0),13.0);
        var density: f32 = a*0.32+b*0.17+leaf*0.51;
        if (density<0.557+0.311*span-0.123*uniforms.canopy) { continue; }
        // A vector of length above two carries leaf radiance parameters.
        return vec4f(2.0+leaf,b,rel.y+0.4*a,dist);
    }
    return vec4f(0.0,0.0,0.0,limit);
}

// Intersect a tapered circular frustum and close each end with a sphere.
// Keep the normal in world coordinates for grazing and wet-bark highlights.
fn limbHit(eye: vec3f, ray: vec3f, a: vec4f, b: vec4f, clipDepth: f32, limit: f32) -> vec4f {
    var axis: vec3f = b.xyz-a.xyz;
    var len: f32 = max(0.001,length(axis));
    axis /= len;
    var q: vec3f = eye-a.xyz;
    var w: f32 = dot(axis,ray);
    var s: f32 = dot(axis,q);
    var slope: f32 = (b.w-a.w)/len;
    var delta: vec3f = q-axis*s;
    var v: vec3f = ray-axis*w;
    var r: f32 = a.w+s*slope;
    var k: f32 = w*slope;
    var A: f32 = dot(v,v)-k*k;
    var B: f32 = dot(v,delta)-k*r;
    var C: f32 = dot(delta,delta)-r*r;
    var disc: f32 = B*B-A*C;
    var d: f32 = limit;
    var normal: vec3f = vec3f(0.0);
    if (disc>0.0 && abs(A)>1e-7) {
        var t: f32 = (-B-sqrt(disc))/A;
        var h: f32 = s+t*w;
        if (h>=0.0 && h<=len && t>clipDepth && t<d) {
            d = t;
            normal = (delta+t*v)-axis*(slope*(r+k*t));
        }
    }
    var nearT: f32 = -dot(q,ray);
    var da: vec3f = q+ray*nearT;
    var da2: f32 = a.w*a.w-dot(da,da);
    if (da2>0.0) {
        var t: f32 = nearT-sqrt(da2);
        if (t>clipDepth && t<d) { d = t; normal = q+t*ray; }
    }
    var db: vec3f = da-axis*len+ray*(w*len);
    var db2: f32 = b.w*b.w-dot(db,db);
    if (db2>0.0) {
        var t: f32 = nearT+w*len-sqrt(db2);
        if (t>clipDepth && t<d) { d = t; normal = q-axis*len+t*ray; }
    }
    return vec4f(normal,d);
}

fn trees(eye: vec3f, ray: vec3f, limit: f32) -> vec4f {
    var clipDepth: f32 = 0.025;
    var uv: vec2f = ray.xy/max(ray.z,0.001)*vec2f(0.3125,0.45)+vec2f(0.5);
    var tile: vec2i = vec2i(clamp(uv,vec2f(0.0),vec2f(0.99999))*vec2f(64.0,44.0));
    var closest: vec4f = vec4f(0.0,0.0,0.0,limit);
    var lanes: vec4f = textureLoad(laneTex,tile,0);
    var first: u32 = u32(lanes.x) | (u32(lanes.y)<<12u);
    var last: u32 = u32(lanes.z) | (u32(lanes.w)<<12u);
    for (var j: i32 = 0; j<48; j++) {
        var groupId: i32 = 0;
        if (first==0u) {
            if (last==0u) { break; }
            groupId = 24+i32(bitcast<u32>(f32(last&(~last+1u)))>>23u)-127;
            last &= last-1u;
        } else {
            groupId = i32(bitcast<u32>(f32(first&(~first+1u)))>>23u)-127;
            first &= first-1u;
        }
        // Include the rear stands, cell phase and branch reach.
        if (f32(groupId/2)*2.0-13.7>closest.w*ray.z) { break; }
        var bits: vec4f = textureLoad(listTex,tile+vec2i((groupId%24)*64,(groupId/24)*44),0);
        for (var c: i32 = 0; c<4; c++) {
            var mask: u32 = u32(bits[c]);
            for (var i: i32 = 0; i<16; i++) {
                if (mask==0u) { break; }
                var lowBit: u32 = mask & (~mask+1u);
                var index: i32 = i32(bitcast<u32>(f32(lowBit)) >> 23u)-127;
                mask = mask & (mask-1u);
                var id: i32 = groupId*64+c*16+index;
                var a: vec4f = textureLoad(branchTex,vec2i(id%1536,(id/1536)*2+0),0);
                var b: vec4f = textureLoad(branchTex,vec2i(id%1536,(id/1536)*2+1),0);
                if (bearing(id) && b.z-eye.z-extent(id)<=closest.w*ray.z) {
                    var leaf: vec4f = crownHit(eye,ray,b.xyz,id,closest.w);
                    if (leaf.w<closest.w) { closest = leaf; }
                }
                // The canopy is wider than its branch. A tile can contain
                // the foliage with no chance of reaching the tapered wood.
                var reach: f32 = max(a.w,b.w)+0.0031;
                var nearZ: f32 = min(a.z,b.z)-eye.z-reach;
                if (nearZ>closest.w*ray.z) { continue; }
                var plane: vec3f = cross(a.xyz-eye,b.xyz-a.xyz);
                var offset: f32 = dot(plane,ray)*max(0.0,nearZ);
                if (offset*offset>sq(reach*ray.z)*dot(plane,plane)+0.000001) { continue; }
                var hit: vec4f = limbHit(eye,ray,a,b,clipDepth,closest.w);
                if (hit.w<closest.w) {
                    var k: f32 = f32(id%64);
                    if (k>=32.0) { k = wrapMod(k,8.0); }
                    if (k>3.5) { hit = vec4f(normalize(hit.xyz)*0.014,hit.w); }
                    closest = hit;
                }
            }
        }
    }
    return closest;
}
// Roots creep across the lower rut before turning back under the duff.
fn rootsAt(p: vec2f) -> f32 {
    var dz: f32 = wrapMod(p.y+4.0,8.0)-4.0;
    var phase: f32 = floor((p.y+4.0)/8.0);
    var id: f32 = wrapMod(phase,4.0);
    var x: f32 = (p.x-trail(p.y))*(1.0-2.0*wrapMod(id,2.0));
    var run: f32 = dz-0.317*x-0.109*sin(5.53*x+id)-0.051*sin(10.71*x+4.63*id);
    var tip: f32 = 1.0-smoothstep(0.14,0.56,x);
    var toe: f32 = smoothstep(-1.98,-1.01,x);
    var root: f32 = sat(1.0-sq(run/(0.041+0.024*tip)));
    var finger: f32 = sat(1.0-sq((run+0.27+0.37*x)/(0.032+0.016*toe)));
    var fork: f32 = finger*smoothstep(-0.81,-0.64,x)*(1.0-smoothstep(-0.56,-0.14,x));
    return max(root,0.73*fork)*toe*tip;
}

// Fold each rosette into radial sectors. The spines arch up from the
// litter and carry alternating pairs of tapered leaflets.
fn rosette(p: vec2f) -> vec2f {
    var t: vec2f = p*vec2f(0.865,0.84375);
    var id: vec2f = floor(t);
    id.y = wrapMod(id.y,27.0);
    var seed: f32 = hash21(id+vec2f(0.28));
    var u: vec2f = fract(t)-vec2f(0.5)+0.22*(vec2f(seed,hash21(id+vec2f(4.78)))-vec2f(0.5));
    var r: f32 = length(u);
    var angle: f32 = atan2(u.y,u.x+0.000013)+11.4*seed;
    var n: f32 = 7.0+floor(seed*4.78);
    var sector: f32 = angle*n/TAU;
    var j: f32 = wrapMod(floor(sector+0.5),n);
    var side: f32 = (fract(sector+0.5)-0.5)*r*TAU/n;
    var curl: f32 = hash21(id+vec2f(3.71*j));
    var s: f32 = r/(0.286+0.122*curl);
    var arc: f32 = max(0.0,3.54*s*(1.0-s));
    var f: f32 = abs(side)/(0.009+0.051*arc);
    var vane: f32 = 1.0-smoothstep(0.28,1.08,f);
    var rib: f32 = fract(11.0*s-abs(side)*17.0+0.12*sign(side));
    var teeth: f32 = max(1.0-smoothstep(0.21,0.52,abs(rib-0.5)),1.0-smoothstep(0.0,0.14,f));
    var life: f32 = smoothstep(0.32,0.64,seed)*smoothstep(0.0,0.21,1.0-s);
    return vec2f(life*(0.042+0.29*arc)*(0.313+0.731*vane),life*vane*teeth);
}

// Irregular lenticels interrupt the silvery paper. The lower trunk
// splits vertically as its young outer bark gives way to cork.
fn birch(p: vec3f, n: vec3f, d: vec3f, radius: f32, depth: f32) -> vec3f {
    var sun: vec3f = normalize(vec3f(1.0,0.48,0.79));
    var rise: f32 = abs(n.y);
    var baseY: f32 = p.y-heightAt(p.xz);
    var old: f32 = 1.0-smoothstep(0.12,1.24,baseY);
    var q: vec2f = vec2f(p.y+0.219*p.x+0.073*sin(2.0*p.y+2.0*p.x),p.z+0.714*p.x);
    var pebble: f32 = mineralAt(p,12.0);
    var burl: f32 = mineralAt(p*vec3f(1.0,0.481,1.0),6.0);
    var grime: f32 = mineralAt(p,26.0);
    var grain: f32 = mix(mineralAt(p,48.0),0.53,smoothstep(5.0,11.4,depth));
    var split: f32 = mappedNoise(vec2f(q.x*26.31+0.61*burl+0.18*grime,6.5*q.y),208.0);
    var peel: f32 = mappedNoise(vec2f(79.18*q.x+1.03*pebble,15.0*q.y),480.0);
    var scars: f32 = 0.49*split+0.27*peel+0.33*pebble+0.17*grain;
    var knots: f32 = smoothstep(0.67,0.814,burl+0.27*split-0.11*pebble);
    var cork: f32 = mineralAt(p*vec3f(1.0,0.14,1.0),13.0);
    var ageLines: f32 = 1.0-smoothstep(0.053,0.214,abs(cork-0.49));
    var crack: f32 = smoothstep(0.679,0.863,scars+knots*0.28+old*(0.07+0.31*ageLines-0.28*grime));
    var age: f32 = 0.14+0.18*burl+0.22*pebble+0.19*peel+0.23*grime+0.26*grain;
    var paper: f32 = smoothstep(0.016,0.076,radius)*(1.0-0.49*old);
    var pale: vec3f = vec3f(0.805,0.786,0.723)*age;
    var carbon: vec3f = vec3f(0.029,0.024,0.017)*sq(0.26+1.44*grime+0.43*grain);
    var col: vec3f = mix(carbon,pale,paper*(1.0-crack));
    var wrap: f32 = sat(dot(n,sun)*0.79+0.21+(pebble-0.5)*0.33);
    var key: f32 = insolation(p);
    var sky: vec3f = vec3f(0.339,0.351,0.371)*(0.65+0.35*burl)*(1.0-0.47*old);
    sky *= (0.64+0.61*sat(n.x*0.39+n.y*0.61+0.57))*(1.0-0.57*ageLines*old);
    var rim: f32 = pow(1.0-sat(-dot(d,n)),3.0);
    var moss: f32 = 1.0-smoothstep(0.02,0.29,baseY+0.27*grime-0.16*burl);
    var root: vec3f = mix(vec3f(0.078,0.059,0.013),vec3f(0.153,0.172,0.017),cork);
    col = mix(col,root*(0.31+0.97*peel),moss*0.91);
    var sunKiss: f32 = smoothstep(0.28,0.87,n.x)*rim;
    col += vec3f(0.48,0.284,0.081)*sunKiss*(1.0-old);
    return col*(sky+vec3f(1.52,1.156,0.76)*key*wrap)+vec3f(0.212,0.139,0.075)*rim*key*(0.49+0.51*rise);
}

fn blade(p: vec3f, d: vec3f, data: vec3f) -> vec3f {
    var value: f32 = data.x-2.0;
    var hue: f32 = data.y;
    var shade: f32 = data.z;
    var r: f32 = mineralAt(p,22.0);
    var backlight: f32 = pow(sat(dot(d,normalize(vec3f(1.0,0.48,0.79)))),3.0);
    var base: vec3f = mix(vec3f(0.248,0.064,0.0076),vec3f(0.992,0.524,0.061),sat(0.72*hue+0.45*r));
    var light: f32 = sat(0.12+0.48*value+0.53*shade+0.54*r-0.34);
    return base*(0.108+light*light*(0.31+insolation(p)*1.72+backlight));
}

// Offset the curled blades within each patch of leaf litter. Darkness
// accumulates on the folded midrib and where one leaf overlaps another.
fn litter(p: vec3f, depth: f32) -> vec3f {
    var ground: vec4f = till(p.xz);
    var stepSize: f32 = 0.014+min(depth,23.0)*0.0017;
    var e: vec2f = vec2f(stepSize,0.0);
    var n: vec3f = normalize(vec3f(heightAt(p.xz-e)-heightAt(p.xz+e),2.0*e.x,heightAt(p.xz-e.yx)-heightAt(p.xz+e.yx)));
    var a: f32 = mineralAt(p,5.0);
    var b: f32 = mineralAt(p,13.0);
    var c: f32 = mineralAt(p,29.0);
    var v: f32 = mineralAt(p,68.0);
    var turf: f32 = ground.y;
    var dirt: vec3f = mix(vec3f(0.164,0.113,0.067),vec3f(0.397,0.231,0.139),a);
    var bracken: vec3f = mix(vec3f(0.037,0.039,0.007),vec3f(0.148,0.174,0.029),sat(ground.w));
    var col: vec3f = mix(dirt,bracken,turf*sat(0.313+ground.z));
    var crease: f32 = 0.0;
    for (var j: i32 = 0; j<2; j++) {
        var q: vec2f = p.xz*(10.5+f32(j)*3.5)+vec2f(4.17*f32(j));
        var k: vec2f = floor(q);
        k.y = wrapMod(k.y,336.0+112.0*f32(j));
        var seed: f32 = hash21(k);
        var tone: f32 = hash21(k+vec2f(74.55));
        var u: vec2f = fract(q)-vec2f(0.5)+vec2f(seed-0.5,tone-0.5)*0.167;
        var ang: f32 = seed*TAU;
        var f: vec2f = vec2f(dot(u,vec2f(sin(ang),cos(ang))),dot(u,vec2f(-cos(ang),sin(ang))));
        var w: f32 = abs(f.x)*2.42+sq(f.y*2.69)+0.51*abs(f.y)+0.32*(v-0.5);
        var amount: f32 = smoothstep(0.312,0.569,0.38*seed+0.31*a+0.16*uniforms.leaves+0.13*turf+0.31*tone);
        var cover: f32 = (1.0-smoothstep(0.62,1.03,w))*amount;
        crease = max(crease,cover*exp(-sq(28.7*f.y)));
        var leaf: vec3f = mix(vec3f(0.237,0.049,0.0039),vec3f(0.958,0.531,0.092),tone);
        col = mix(col,leaf*(0.36+0.97*b),cover);
    }
    var stone: f32 = smoothstep(0.11,0.71,-ground.w);
    var fern: f32 = rosette(p.xz).y*turf;
    var frond: vec3f = mix(vec3f(0.089,0.151,0.014),vec3f(0.34,0.327,0.033),a);
    col = mix(col,frond*(0.52+1.28*c),fern);
    col = mix(col,vec3f(0.126,0.139,0.136)*(0.41+0.72*a+0.37*c),stone);
    var rootMask: f32 = rootsAt(p.xz);
    col = mix(col,vec3f(0.087,0.045,0.019)*(0.49+1.38*c),smoothstep(0.12,0.53,rootMask));
    var key: f32 = insolation(p);
    var nd: f32 = sat(dot(n,normalize(vec3f(1.0,0.48,0.79)))+0.27*(c-0.5));
    var sky: vec3f = vec3f(0.247,0.267,0.291)*sat(n.y+0.22);
    col *= (sky+vec3f(1.93,1.33,0.79)*key*nd)*(0.76+0.94*c)*sq(0.42+0.96*v)*(1.0-0.68*crease);
    col += vec3f(0.114,0.091,0.041)*key*turf*ground.z*sq(c);
    var nearest: f32 = 2.0;
    var row: i32 = i32(floor(wrapMod(p.z,32.0)*0.5));
    for (var side: i32 = 0; side<4; side++) {
        for (var j: i32 = -1; j<=1; j++) {
            var root: vec4f = textureLoad(rootTex,vec2i(side,(row+j+16)%16),0);
            var delta: vec2f = vec2f(p.x-root.x,wrapMod(p.z-root.z+16.0,32.0)-16.0);
            nearest = min(nearest,length(delta)-1.21*root.w);
        }
    }
    var ambient: f32 = smoothstep(0.0,0.39,nearest);
    return col*(0.28+0.72*ambient);
}

// Extend the grove behind the path. Fade the distant ranks at both
// ends of the walk and wrap their seeds with the terrain.
fn receding(eye: vec3f, d: vec3f, sunlit: vec3f) -> vec3f {
    if (d.z<=0.46 || d.y>0.44) { return sunlit; }
    var result: vec3f = sunlit;
    var amount: f32 = smoothstep(0.46,0.79,d.z)*(1.0-smoothstep(0.32,0.435,d.y));
    for (var j: i32 = 6; j>=0; j--) {
        var k: f32 = floor(eye.z*0.25)+f32(j)+8.0;
        var row: f32 = wrapMod(k,8.0);
        var dz: f32 = 4.0*k+1.97+1.31*sin(row*2.46)-eye.z;
        var cover: f32 = smoothstep(31.5,36.4,dz)*(1.0-smoothstep(48.3,54.3,dz));
        if (cover<0.001) { continue; }
        var p: vec3f = eye+(dz/d.z)*d;
        var a: f32 = row*0.761;
        var lean: f32 = 0.056*cos(a*8.13);
        var cell: f32 = (p.x+p.y*lean+0.061*sin(p.y*1.66+a))*0.86+a;
        var key: vec2f = vec2f(floor(cell),row);
        var seed: f32 = hash21(key);
        var u: f32 = fract(cell)-0.13-0.74*seed;
        var trunk: f32 = 1.0-smoothstep(0.041,0.123,abs(u)*(1.0+0.084*p.y));
        var fork: f32 = abs(u)+0.191*(2.91+seed*2.46-p.y);
        var limb: f32 = 1.0-smoothstep(0.003,0.036,abs(fork));
        var uv: vec2f = p.xy+vec2f(a*4.73,0.0);
        var lobe: f32 = mappedNoise(uv*vec2f(0.81,0.97),192.0);
        var gold: f32 = mappedNoise(uv*vec2f(3.13,4.31),512.0);
        var leaf: f32 = mappedNoise(uv*vec2f(8.5,10.1),1024.0);
        var head: f32 = smoothstep(0.44,0.65,0.43*lobe+0.39*gold+0.41*leaf);
        var crown: f32 = smoothstep(2.51,6.62,p.y+1.5*lobe)*head;
        var heath: f32 = (1.0-smoothstep(0.06,1.45,p.y-1.77*gold))*head;
        var leafMask: f32 = max(heath,crown);
        var paper: f32 = max(trunk,limb)*(1.0-smoothstep(6.47,10.82,p.y));
        var ochre: vec3f = mix(vec3f(0.087,0.051,0.014),vec3f(0.541,0.274,0.036),leaf*lobe);
        var bark: vec3f = vec3f(0.072,0.052,0.034)*(0.47+gold+0.45*leaf+3.75*sat(u*12.0));
        var color: vec3f = mix(bark,ochre,leafMask);
        var haze: f32 = smoothstep(28.0,68.0,dz);
        var alpha: f32 = max(leafMask,paper)*cover*amount;
        result = mix(result,mix(color,sunlit,0.13+0.73*haze),alpha);
    }
    return result;
}

// The hedge goes beyond the last rank of birches. Intersect tapered
// spindles along each contour, then cut slots through the lower boughs.
fn thicket(eye: vec3f, d: vec3f) -> vec3f {
    var sun: f32 = sat(dot(d,normalize(vec3f(1.0,0.48,0.79))));
    var sky: vec3f = mix(vec3f(0.46,0.326,0.168),vec3f(1.32,1.18,0.92),smoothstep(0.054,0.26,d.y));
    sky += vec3f(0.89,0.72,0.49)*pow(sun,9.0);
    if (d.y>0.135) {
        var driftZ: f32 = cos(TAU*fract(uniforms.travel));
        var ridge: vec2f = vec2f(eye.x+27.0*d.x+driftZ,eye.y+d.y*27.0);
        var plume: f32 = mappedNoise(ridge*vec2f(0.673,0.163),64.0);
        var broad: f32 = mappedNoise(ridge*vec2f(0.804,1.78),256.0);
        var vein: f32 = smoothstep(0.26,0.54,0.59*plume+0.41*broad);
        sky = mix(sky,vec3f(0.088,0.070,0.019),0.41*vein*(1.0-smoothstep(0.135,0.25,d.y))*smoothstep(0.135,0.18,d.y));
    }
    sky = receding(eye,d,sky);
    if (abs(d.x)<0.16) { return sky; }
    var result: vec3f = sky;
    for (var j: i32 = 4; j>=0; j--) {
        var x: f32 = (10.3+f32(j)*1.62)*sign(d.x);
        var t: f32 = (x-eye.x)/d.x;
        if (t>42.0) { continue; }
        var p: vec3f = eye+d*t;
        var z: f32 = p.z*0.5625+f32(j)*0.731+0.031*p.y;
        var id: f32 = wrapMod(floor(z),18.0);
        var h: f32 = hash21(vec2f(id,f32(j)));
        var f: f32 = fract(z)-0.17-h*0.66;
        var center: f32 = 9.57+3.11*hash21(vec2f(id+12.0,f32(j)));
        var shaft: f32 = 1.0-smoothstep(0.018,0.042,abs(f));
        var tufts: f32 = mappedNoise(vec2f(5.371*p.y,3.75*p.z),120.0);
        var leaf: f32 = mineralAt(p,5.0);
        var span: f32 = (center-p.y)*(0.055+0.081*tufts);
        var branches: f32 = smoothstep(0.0,0.07,span-abs(f)-0.39*leaf);
        var distanceToTip: f32 = center-p.y;
        var whorl: f32 = fract(distanceToTip*2.16+1.32*abs(f)+0.19*h);
        var fringe: f32 = 0.67-0.61*sq(whorl)+0.48*tufts;
        var spread: f32 = min(0.467,max(0.0,0.073*distanceToTip))*fringe;
        var spruce: f32 = smoothstep(0.0,0.067,spread-abs(f)-leaf*0.16);
        var pine: f32 = smoothstep(0.17,0.66,h)*(1.0-smoothstep(-0.59,-0.06,d.x));
        branches = mix(branches,spruce,pine);
        var thick: f32 = max(branches,shaft*smoothstep(0.0,0.27,center-p.y));
        var dust: f32 = mappedNoise(vec2f(p.y*14.3,p.z*11.0),352.0);
        var alder: vec3f = mix(vec3f(0.043,0.046,0.014),vec3f(0.192,0.121,0.023),dust*tufts);
        var wood: vec3f = mix(vec3f(0.146,0.127,0.106),alder,branches);
        wood = mix(wood,vec3f(0.018,0.024,0.009)*(0.39+tufts*0.91+dust),pine*branches);
        wood *= 0.37+0.86*dust+0.81*sq(dust);
        wood *= (0.39+1.34*leaf)*(0.35+1.21*tufts);
        result = mix(result,wood,(1.0-smoothstep(18.0,42.0,t))*thick);
    }
    return result;
}

// Integrate illuminated mist only up to the first opaque surface.
// Dappled light follows the same projected gaps as the path underneath.
fn air(eye: vec3f, d: vec3f, depth: f32, color: vec3f) -> vec3f {
    var sun: vec3f = normalize(vec3f(1.0,0.48,0.79));
    var mu: f32 = sat(dot(d,sun));
    var fog: f32 = 1.0-exp(-depth*(0.005+0.021*uniforms.mist));
    var phase: f32 = 0.044/pow(max(0.073,1.851-1.79*mu),1.41);
    var stride: f32 = min(depth,28.0)/14.0;
    var shaft: f32 = 0.0;
    for (var j: i32 = 0; j<14; j++) {
        var t: f32 = (f32(j)+0.49+0.29*sin(f32(j)*14.13))*stride;
        var p: vec3f = eye+d*t;
        shaft += beam(p)*(1.0-smoothstep(1.41,6.17,p.y))*exp(-t*0.038);
    }
    var veil: vec3f = vec3f(0.093,0.067,0.044)+vec3f(0.231,0.154,0.087)*mu;
    var col: vec3f = mix(color,veil,fog);
    col += vec3f(1.0,0.684,0.351)*shaft*stride*uniforms.sunbeams*(0.005+0.106*phase)*(0.19+uniforms.mist);
    return col;
}

fn falling(eye: vec3f, d: vec3f, limit: f32, bg: vec3f) -> vec3f {
    var t: f32 = TAU*fract(uniforms.time);
    var col: vec3f = bg;
    for (var j: i32 = 5; j>=0; j--) {
        var row: f32 = floor(eye.z*0.5)+f32(j);
        var id: f32 = wrapMod(row,16.0);
        var z: f32 = 2.0*row+1.14+0.33*sin(t+3.74*id);
        var depth: f32 = (z-eye.z)/d.z;
        if (depth<0.39 || depth>=limit || depth>=9.95) { continue; }
        var p: vec3f = eye+depth*d;
        var phase: f32 = fract(fract(uniforms.time)+id*0.359);
        var xy: vec2f = vec2f(p.x+0.38*sin(2.0*t+id),p.y+phase*4.73+2.17*sin(id*3.31))*1.29;
        var k: vec2f = floor(xy)+vec2f(id*15.17);
        var seed: f32 = hash21(k);
        if (seed<0.853) { continue; }
        var roll: f32 = t*3.0+TAU*seed*24.4+id*5.1;
        var u: vec2f = fract(xy)-vec2f(0.5)+(vec2f(seed*5.0-4.53,hash21(k+vec2f(7.0))-0.5))*0.53;
        var q: vec2f = vec2f(dot(u,vec2f(cos(roll),sin(roll))),dot(u,vec2f(-sin(roll),cos(roll))));
        var leaf: f32 = abs(q.x)*18.1+abs(q.y)*(14.0+14.1*abs(cos(roll)))+sq(19.0*q.y);
        var fade: f32 = smoothstep(0.39,1.79,depth)*(1.0-smoothstep(7.5,9.95,depth));
        fade *= smoothstep(0.06,0.46,p.y-heightAt(p.xz))*(1.0-smoothstep(3.97,5.51,p.y));
        var alpha: f32 = (1.0-smoothstep(0.52,1.29,leaf))*fade*uniforms.leaves*sin(3.14159265*phase);
        col = mix(col,vec3f(0.956,0.427,0.032)*(0.42+0.78*cos(roll)*cos(roll)),alpha);
    }
    return col;
}

fn draw(uv: vec2f) -> vec4f {
    var eye: vec3f = walker();
    var film: vec2f = (uv-vec2f(0.5))*uniforms.resolution/max(1.0,min(uniforms.resolution.y,1.24*uniforms.resolution.x));
    var f: vec3f = normalize(vec3f(trail(eye.z+7.7)-eye.x,0.044+0.17*(uniforms.altitude-0.5),8.94));
    var r: vec3f = normalize(cross(vec3f(0.0,1.0,0.0),f));
    var d: vec3f = normalize(f*0.935+r*film.x+cross(f,r)*film.y);
    var ground: f32 = trailHit(eye,d);
    var hit: vec4f = trees(eye,d,ground);
    var p: vec3f = eye+d*hit.w;
    var background: vec3f = vec3f(0.0);
    if (hit.w>29.5) { background = thicket(eye,d); }
    var color: vec3f = background;
    if (hit.w<ground) {
        if (hit.x>1.9) { color = blade(p,d,hit.xyz); }
        else { color = birch(p,normalize(hit.xyz),d,length(hit.xyz),hit.w); }
    } else if (ground<35.5) { color = litter(p,ground); }
    color = mix(color,background,smoothstep(29.5,35.5,hit.w));
    color = air(eye,d,hit.w,color);
    return vec4f(falling(eye,d,hit.w,color),1.0);
}

@fragment
fn main(@location(0) uv: vec2f) -> @location(0) vec4f {
    return draw(vec2f(uv.x,1.0-uv.y));
}
