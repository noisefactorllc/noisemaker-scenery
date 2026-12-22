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
    spines: f32,
    swell: f32,
}
@group(0) @binding(0) var<uniform> uniforms: Uniforms;
@group(0) @binding(1) var poseTex: texture_2d<f32>;
@group(0) @binding(2) var boundsTex: texture_2d<f32>;
@group(0) @binding(3) var solarTex: texture_2d<f32>;
@group(0) @binding(4) var landTex: texture_2d<f32>;
@group(0) @binding(5) var crownTex: texture_2d<f32>;
@group(0) @binding(6) var peakTex: texture_2d<f32>;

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
    var phase: f32 = 6.28318530718*fract(uniforms.time);
    return vec3f(1.61*(uniforms.travel-0.5),0.47+0.66*uniforms.altitude+0.27*uniforms.swell*sin(phase*2.0),2.19*(uniforms.approach-0.5));
}

fn viewRay(uv: vec2f) -> vec3f {
    var film: vec2f = (uv-vec2f(0.5))*uniforms.resolution/min(uniforms.resolution.y,uniforms.resolution.x*1.17);
    var phase: f32 = 6.28318530718*fract(uniforms.time);
    film = turn(film,0.047*sin(phase+0.7));
    var yz: vec2f = turn(vec2f(film.y,0.83),-(0.13+0.041*uniforms.swell));
    var narrow: f32 = 1.0-smoothstep(0.69,1.37,uniforms.resolution.x/uniforms.resolution.y);
    var xz: vec2f = turn(vec2f(film.x,yz.y),0.153*(uniforms.travel-0.5)-0.279*narrow);
    return normalize(vec3f(xz.x,yz.x,xz.y));
}

fn skeleton(normal: vec3f, spin: f32) -> vec4f {
    var r: vec2f = turn(normal.xz,spin);
    var a: f32 = 0.0;
    if (dot(r,r)>0.0000001) { a = atan2(r.y,r.x); }
    var grid: vec2f = vec2f(a,asin(clamp(normal.y,-1.0,1.0)))*122.2309963+vec2f(383.5,191.5);
    grid.y = clamp(grid.y,0.0,382.999);
    var f: vec2f = fract(grid);
    var i: i32 = (i32(floor(grid.x))+768)%768;
    var j: i32 = (i+1)%768;
    var k: i32 = i32(grid.y);
    var u: vec4f = mix(textureLoad(crownTex,vec2i(i,k),0),textureLoad(crownTex,vec2i(j,k),0),f.x);
    var v: vec4f = mix(textureLoad(crownTex,vec2i(i,k+1),0),textureLoad(crownTex,vec2i(j,k+1),0),f.x);
    return mix(u,v,f.y);
}
fn spinOf(group: f32, layer: f32) -> f32 {
    var side: f32 = 2.0*step(0.25,fract(0.5*group))-1.0;
    var phase: f32 = 6.28318531*fract(uniforms.time);
    var spin: f32 = side*phase;
    if (layer<0.8) { spin = -spin+1.97; }
    if (layer<0.5) { spin = 2.0*side*phase-1.27; }
    return spin+0.713*group;
}
fn inverseRay(d: vec3f) -> vec3f {
    return (2.0*step(vec3f(0.0),d)-vec3f(1.0))/max(abs(d),vec3f(0.0000001));
}
fn trace(eye: vec3f, ray: vec3f, limit: f32, footprint: f32) -> vec3f {
    var best: vec3f = vec3f(limit,-1.0,0.0);
    var inv: vec3f = inverseRay(ray);
    for (var g: i32 = 0; g < 12; g++) {
        var lo: vec4f = textureLoad(boundsTex,vec2i(0,g),0);
        var hi: vec4f = textureLoad(boundsTex,vec2i(1,g),0);
        var t0g: vec3f = (lo.xyz-eye)*inv;
        var t1g: vec3f = (hi.xyz-eye)*inv;
        var entry: vec3f = min(t0g,t1g);
        var exitT: vec3f = max(t0g,t1g);
        var start: f32 = max(0.0,max(entry.x,max(entry.y,entry.z)));
        if (start >= best.x || start > min(exitT.x,min(exitT.y,exitT.z))) { continue; }
        for (var i: i32 = i32(lo.w); i < i32(hi.w); i++) {
            var rel: vec3f = eye-textureLoad(poseTex,vec2i(0,i),0).xyz;
            var u: vec4f = textureLoad(poseTex,vec2i(1,i),0);
            var v: vec4f = textureLoad(poseTex,vec2i(2,i),0);
            var w: vec4f = textureLoad(poseTex,vec2i(3,i),0);
            var o: vec3f = vec3f(dot(u.xyz,rel),dot(v.xyz,rel),dot(w.xyz,rel));
            var d: vec3f = vec3f(dot(u.xyz,ray),dot(v.xyz,ray),dot(w.xyz,ray));
            var extent: vec3f = vec3f(u.w,v.w,w.w);
            var a: vec3f = o/extent;
            var b: vec3f = d/extent;
            var scale: f32 = 1.0/dot(b,b);
            var mid: f32 = -dot(a,b)*scale;
            var foot: vec3f = a+b*mid;
            var r2: f32 = 1.0-dot(foot,foot);
            if (r2 <= 0.0) { continue; }
            var halfT: f32 = sqrt(r2*scale);
            var nearT: f32 = mid-halfT;
            var farT: f32 = mid+halfT;
            if (nearT>=best.x || farT<=0.0) { continue; }
            if (i==i32(lo.w)) {
                // Scan the near walls first, then the inside of the far
                // walls. Empty openings leave the ray in free space.
                for (var lane: i32 = 0;lane<6;lane++) {
                    var layer: f32 = 1.0;
                    if (lane==1 || lane==4) { layer = 0.687; }
                    if (lane==2 || lane==3) { layer = 0.396; }
                    var disc: f32 = layer*layer-dot(foot,foot);
                    if (disc<=0.0) { continue; }
                    var side: f32 = 2.0*step(2.5,f32(lane))-1.0;
                    var z: f32 = mid+side*sqrt(disc*scale);
                    if (z<=0.0 || z>=best.x) { continue; }
                    var point: vec3f = normalize(rel+ray*z);
                    var spin: f32 = spinOf(f32(g),layer);
                    var lattice: vec4f = skeleton(point,spin);
                    var edge: f32 = (layer-1.0)*0.0013;
                    edge += min(0.016,footprint*z/max(0.071,extent.x*layer));
                    if (lattice.x<edge) {
                        best = vec3f(z,f32(i),side*layer);
                        break;
                    }
                }
            } else if (nearT > 0.0 && nearT < min(farT,best.x)) {
                // Intersect the rounded base with a tapered cap. Work
                // around the chord midpoint to retain precision at range.
                var edge: vec3f = foot-b*halfT;
                var rim: f32 = 1.037-0.947*edge.y;
                var enter: f32 = nearT;
                if (dot(edge.xz,edge.xz)>rim*rim) {
                    var stride: vec3f = 2.0*halfT*b;
                    var tilt: f32 = 0.947*stride.y;
                    var qa: f32 = dot(stride.xz,stride.xz)-tilt*tilt;
                    var qb: f32 = dot(edge.xz,stride.xz)+rim*tilt;
                    var qc: f32 = dot(edge.xz,edge.xz)-rim*rim;
                    var root: f32 = qb*qb-qa*qc;
                    if (root<=0.0) { continue; }
                    var den: f32 = sqrt(root)-qb;
                    if (den<=qc) { continue; }
                    enter += 2.0*halfT*(qc/den);
                }
                if (enter<best.x) { best = vec3f(enter,f32(i),farT-enter); }
            }
        }
    }
    return best;
}
fn sun() -> vec3f { return normalize(vec3f(0.23,0.24,1.0)); }

fn transmission(p: vec3f) -> f32 {
    var xy: vec2f = (p.xy-p.z*sun().xy/sun().z)/0.077+vec2f(255.5,127.5);
    if (min(xy.x,xy.y) < 0.0 || xy.x > 510.99 || xy.y > 254.99) { return 1.0; }
    var base: vec2i = vec2i(floor(xy));
    var f: vec2f = fract(xy);
    var z: vec4f = vec4f(textureLoad(solarTex,base,0).x,textureLoad(solarTex,base+vec2i(1,0),0).x,
                  textureLoad(solarTex,base+vec2i(0,1),0).x,textureLoad(solarTex,base+vec2i(1,1),0).x);
    var amount: vec4f = smoothstep(vec4f(-0.15),vec4f(0.36),vec4f(p.z)-z+vec4f(0.29));
    var light: f32 = mix(mix(amount.x,amount.y,f.x),mix(amount.z,amount.w,f.x),f.y);
    var border: f32 = min(min(xy.x,xy.y),min(511.0-xy.x,255.0-xy.y));
    return mix(1.0,light,smoothstep(0.0,19.0,border));
}

fn floorAt(p: vec2f) -> vec4f {
    var grid: vec2f = clamp(p/0.084+vec2f(319.5,85.5),vec2f(0.0),vec2f(638.999,510.999));
    var i: vec2i = vec2i(grid);
    var f: vec2f = fract(grid);
    var a: vec4f = mix(textureLoad(landTex,i,0),textureLoad(landTex,i+vec2i(1,0),0),f.x);
    var b: vec4f = mix(textureLoad(landTex,i+vec2i(0,1),0),textureLoad(landTex,i+vec2i(1),0),f.x);
    return mix(a,b,f.y);
}
// Skip empty tiles. Within a cell the height along the ray is quadratic
// because the same bilinear floor is used for contact and shading.
fn terrain(eye: vec3f, ray: vec3f, limit: f32, layer: i32) -> f32 {
    var gridOrigin: vec2f = eye.xz/0.084+vec2f(319.5,85.5);
    var velocity: vec2f = ray.xz/0.084;
    var dir: vec2f = step(vec2f(0.0),velocity);
    var inv: vec2f = (dir*2.0-vec2f(1.0))/max(abs(velocity),vec2f(0.0000001));
    var bounds: vec2f = vec2f(638.997,510.997);
    if (min(gridOrigin.x,gridOrigin.y)<0.0 || gridOrigin.x>=bounds.x || gridOrigin.y>=bounds.y) { return 180.0; }
    var exitT: vec2f = (mix(vec2f(0.001),bounds,dir)-gridOrigin)*inv;
    var span: f32 = min(limit,min(exitT.x,exitT.y));
    var a: f32 = 0.0;
    // Above the largest swell, including ripple and breaker amplitudes.
    if (layer==1 && eye.y>0.457) {
        if (ray.y>=0.0) { return 180.0; }
        a = (0.457-eye.y)/ray.y;
    }
    var checkTo: f32 = 0.0;
    for (var k: i32 = 0; k<1197; k++) {
        if (a>=span) { break; }
        var h: f32 = eye.y+ray.y*a;
        if (ray.y>0.0 && h>3.95) { break; }
        var g: vec2f = gridOrigin+velocity*(a+0.000026);
        if (a>=checkTo-0.000001) {
            var tile: vec2f = floor(g*0.125);
            var boundary: vec2f = ((tile+dir)*8.0-gridOrigin)*inv;
            checkTo = min(span,min(boundary.x,boundary.y));
            var ceiling: f32 = textureLoad(peakTex,vec2i(tile),0)[layer];
            if (min(h,eye.y+ray.y*checkTo)>ceiling) {
                a = max(a+0.00001,checkTo);
                continue;
            }
        }
        var cell: vec2f = floor(g);
        var next: vec2f = (cell+dir-gridOrigin)*inv;
        var b: f32 = min(span,min(next.x,next.y));
        var i: vec2i = vec2i(cell);
        var j: vec2i = i+vec2i(1);
        var h00: f32 = textureLoad(landTex,i,0)[layer];
        var h10: f32 = textureLoad(landTex,vec2i(j.x,i.y),0)[layer];
        var h01: f32 = textureLoad(landTex,vec2i(i.x,j.y),0)[layer];
        var h11: f32 = textureLoad(landTex,j,0)[layer];
        if (min(h,eye.y+ray.y*b)<=max(max(h00,h10),max(h01,h11))) {
            var uv: vec2f = gridOrigin+velocity*a-cell;
            var sl: vec2f = vec2f(h10-h00,h01-h00);
            var twist: f32 = h00-h10-h01+h11;
            var c: f32 = h-h00-dot(uv,sl)-twist*uv.x*uv.y;
            if (c<=0.0) { return a; }
            var m: f32 = ray.y-dot(velocity,sl)-twist*dot(uv,velocity.yx);
            var q: f32 = -twist*velocity.x*velocity.y;
            var disc: f32 = m*m-4.0*q*c;
            if (disc>=0.0) {
                var denom: f32 = sqrt(disc)-m;
                if (denom>0.0000001) {
                    var root: f32 = a+2.0*c/denom;
                    if (root<=b) { return root; }
                }
            }
        }
        a = max(a+0.00001,b);
    }
    return 180.0;
}
fn horizon(eye: vec3f, ray: vec3f, t: f32) -> vec3f {
    var slope: vec2f = ray.xy / max(0.15, ray.z);
    var h: f32 = max(0.0, ray.y);
    var radius: f32 = length(ray - sun());

    // Deep midnight indigo-slate space sky
    var color: vec3f = mix(vec3f(0.008, 0.026, 0.056), vec3f(0.002, 0.006, 0.018), smoothstep(0.0, 0.55, h));
    // Subtle diagonal Milky Way stardust veil
    var mw: f32 = exp(-sq((slope.x * 0.65 - slope.y * 0.75 + 0.18) * 3.8));
    var dust: f32 = fbm(slope * vec2f(4.2, 5.8) + vec2f(0.05 * cos(t), 0.04 * sin(t)));
    color += vec3f(0.051, 0.13, 0.234) * mw * sq(dust);

    // Crisp pinpoint multi-scale starfield
    var sA: vec2f = slope * 177.0;
    var iA: vec2f = floor(sA);
    var fA: vec2f = fract(sA) - vec2f(0.5);
    var hA: f32 = hashCell(iA);
    var jA: vec2f = (vec2f(hashCell(iA + vec2f(17.0, 5.0)), hashCell(iA + vec2f(9.0, 31.0))) - vec2f(0.5)) * 0.62;
    var starA: f32 = smoothstep(0.965, 0.999, hA) * exp(-28.1 * dot(fA - jA, fA - jA));
    var sB: vec2f = slope * 351.0 + vec2f(37.0, 19.0);
    var hB: f32 = hashCell(floor(sB));
    var fB: vec2f = fract(sB) - vec2f(0.5);
    var starB: f32 = smoothstep(0.984, 0.999, hB) * exp(-23.7 * dot(fB, fB));
    color += vec3f(0.76, 0.92, 1.15) * (starA * 1.13 + starB * 0.57) * (0.76 + 0.24 * cos(t * 2.0 + hA * 63.0));

    var band: f32 = exp(-11.1*h);
    color += vec3f(0.167,0.224,0.32)*band*(0.51+dust);
    color += vec3f(0.173,0.217,0.312)*exp(-7.41*radius);
    var coast: vec2f = vec2f(eye.x*0.0197+slope.x,1.2);
    var isle: f32 = 0.171*fbm(coast*6.11)+0.015*noise2(coast*93.0)-0.057;
    isle *= 1.0-0.51*smoothstep(0.0,0.81,coast.x);
    var dark: f32 = 1.0-smoothstep(isle-0.002,isle+0.002,slope.y);
    color = mix(color,vec3f(0.026,0.038,0.057)*(0.41+dust),dark);
    return mix(vec3f(0.078,0.097,0.154)*(0.27+dust),color,smoothstep(-0.027,-0.018,slope.y));
}
fn floorNormal(p: vec2f, layer: i32) -> vec3f {
    var d: vec2f = vec2f(0.039,0.0);
    return normalize(vec3f(floorAt(p-d)[layer]-floorAt(p+d)[layer],0.078,
                          floorAt(p-d.yx)[layer]-floorAt(p+d.yx)[layer]));
}

fn ground(p: vec3f, ray: vec3f, t: f32, sunlit: f32) -> vec3f {
    var norm: vec3f = floorNormal(p.xz,0);
    var q: vec2f = p.xz+vec2f(-0.581,-0.431)*p.y;
    var fine: f32 = 0.63*fbm(q*12.7)+0.37*noise2(p.yz*17.9);
    var cliff: f32 = noise2(p.yz*vec2f(36.11,5.79)+vec2f(4.9*fine));
    var micro: f32 = noise2(q*58.0);
    var gold: f32 = smoothstep(0.38,0.69,fine+0.31*(noise2(q*2.9)-0.5));
    var n: vec3f = normalize(norm+vec3f((micro-0.5)*0.73,(cliff-0.5)*0.671,(fine-0.5)*0.83));
    var grain: f32 = noise2(p.yz*68.0+p.xz*37.0);
    n = normalize(n+vec3f(0.13,-0.38,0.37)*(grain-0.5));
    var reflected: vec3f = reflect(ray,n);
    var light: f32 = sat(dot(n,sun()))*sunlit;
    var wet: f32 = sat(dot(reflected,sun()));
    var gloss: f32 = (0.029+0.137*fine)*(pow(wet,18.0)+5.71*pow(wet,149.0));
    var basalt: vec3f = mix(vec3f(0.004,0.009,0.017),vec3f(0.027,0.041,0.054),gold);
    var col: vec3f = basalt*(0.11+0.61*light+0.57*cliff);
    col += vec3f(0.147,0.107,0.036)*smoothstep(0.49,0.78,grain)*sq(gold)*cliff;
    var back: f32 = sat(dot(reflected,normalize(vec3f(-0.69,0.781,0.37))));
    col += vec3f(0.47,0.64,1.0)*(gloss*sunlit+pow(back,37.0)*0.26+1.37*pow(cliff,13.0));
    var bounce: f32 = exp(-max(0.0,p.y-0.065)*6.8);
    col += vec3f(0.019,0.117,0.134)*bounce*(0.21+fine)*sq(noise2(q*3.0+vec2f(sin(t))));
    // Rock pools collect green films and pearled air along the tide line.
    var tuft: f32 = smoothstep(0.37,0.67,0.54*gold+0.29*cliff+0.31*fine);
    var weeds: f32 = 0.39*tuft*exp(-3.163*abs(p.y-0.119))*smoothstep(-0.33,0.79,norm.y)*(0.37+0.89*grain);
    col += vec3f(0.129,0.163,0.051)*weeds*(0.231+0.857*sunlit);
    var pool: vec2f = vec2f(9.0*(p.x-p.y),8.31*p.z+4.71*p.y);
    var cell: vec2f = floor(pool);
    var local: vec2f = fract(pool)-vec2f(0.5);
    var seed: f32 = hashCell(cell);
    local += 0.317*(vec2f(seed,hashCell(cell+vec2f(7.0)))-vec2f(0.5));
    var diameter: f32 = 0.031+0.107*sq(seed);
    var lens: f32 = (length(local)-diameter)*61.0;
    var cap: vec2f = local/diameter;
    var hot: vec2f = cap-vec2f(-0.36,0.47);
    var dome: f32 = 1.0-smoothstep(0.55,1.0,dot(cap,cap));
    var dew: f32 = smoothstep(0.33,0.83,norm.y)*(0.069*exp(-lens*lens)+dome*(0.073+1.27*exp(-17.0*dot(hot,hot))));
    col += vec3f(0.671,0.851,0.947)*dew*smoothstep(0.71,0.943,seed)*(0.271+0.711*weeds)*(1.0-smoothstep(2.91,7.71,p.z));
    return col;
}
fn objectLight(p: vec3f, ray: vec3f, hit: vec3f, t: f32, sunlit: f32) -> vec3f {
    var i: i32 = i32(hit.y);
    var origin: vec4f = textureLoad(poseTex,vec2i(0,i),0);
    var u: vec4f = textureLoad(poseTex,vec2i(1,i),0);
    var v: vec4f = textureLoad(poseTex,vec2i(2,i),0);
    var w: vec4f = textureLoad(poseTex,vec2i(3,i),0);
    var rel: vec3f = p-origin.xyz;
    if (origin.w>1.5) {
        var grad: vec3f = vec3f(dot(rel,u.xyz)/sq(u.w),dot(rel,v.xyz)/sq(v.w),dot(rel,w.xyz)/sq(w.w));
        var height: f32 = dot(rel,v.xyz)/v.w;
        var radius: f32 = 1.037-0.947*height;
        var cone: f32 = smoothstep(-0.019,0.017,1.0-height*height-radius*radius);
        grad.y = mix(grad.y,0.947*radius/v.w,cone);
        var n: vec3f = normalize(grad.x*u.xyz+grad.y*v.xyz+grad.z*w.xyz);
        var rim: f32 = pow(1.0-sat(-dot(n,ray)),2.3);
        var caustic: f32 = pow(sat(dot(reflect(ray,n),sun())),13.0);
        var wave: f32 = pow(0.5+0.5*sin(12.0*dot(rel,v.xyz)/v.w-3.0*t),6.0);
        var tip: f32 = smoothstep(0.039,0.971,height);
        var fiber: f32 = pow(sat(dot(n,normalize(vec3f(-0.691,0.591,-0.71)))),11.0);
        var glass: vec3f = mix(vec3f(0.027,0.167,0.199),vec3f(0.197,0.493,0.571),tip);
        glass *= 0.157+0.917*rim+0.417*wave+0.271*sunlit;
        var soft: f32 = 1.0-0.641*smoothstep(7.1,31.7,p.z);
        var edgeLight: vec3f = vec3f(1.11,1.91,2.71)*caustic+vec3f(0.81,1.073,1.37)*(fiber+0.227*sq(tip));
        return soft*(glass+edgeLight);
    }
    var n: vec3f = normalize(rel);
    var spin: f32 = spinOf(f32(i/32),abs(hit.z));
    var strut: vec4f = skeleton(n,spin);
    var east: vec3f = normalize(vec3f(-n.z,0.000001,n.x));
    var north: vec3f = cross(n,east);
    var a: vec4f = skeleton(normalize(n+0.008*east),spin);
    var b: vec4f = skeleton(normalize(n+0.008*north),spin);
    var bent: vec3f = normalize(n+63.0*((a.x-strut.x)*east+(b.x-strut.x)*north));
    var rim: f32 = pow(1.0-sat(abs(dot(ray,n))),2.7);
    var depth: f32 = 0.291+0.61*abs(hit.z);
    if (hit.z>0.0) { depth *= 0.472; }
    var light: f32 = sat(0.39+0.63*dot(bent,normalize(vec3f(-0.27,0.67,-0.71))));
    var spec: f32 = pow(sat(dot(reflect(ray,bent),sun())),13.0);
    var line: f32 = sat(0.77+0.63*strut.z-0.37*strut.y);
    var underside: f32 = smoothstep(-0.13,0.87,-n.y);
    var glint: f32 = smoothstep(0.68,0.99,strut.z);
    var milk: vec3f = vec3f(0.791,0.741,0.661)*(0.171+0.619*light)*line;
    milk += vec3f(0.117,0.157,0.197)*glint*light;
    var silica: vec3f = mix(milk,vec3f(0.049,0.87,1.09)*(0.379+0.87*light),underside);
    silica += vec3f(0.113,0.39,0.571)*rim*(0.431+sunlit);
    silica += vec3f(1.19,1.51,1.94)*spec;
    var filigree: f32 = 1.0-smoothstep(0.001,0.009,abs(strut.x+0.0061));
    silica *= 0.71+0.57*filigree;
    silica += vec3f(0.431,0.791,0.871)*glint*(0.61+0.39*sunlit);
    return silica*depth;
}
// The reflected image is integrated over the wave footprint. Cache
// receiver depth separately so nearby swash never blurs over breakers.
fn draw(uv: vec2f) -> vec4f {
    var t: f32 = 6.28318530718*fract(uniforms.time);
    var eye: vec3f = camera();
    var ray: vec3f = viewRay(uv);
    var distanceToWater: f32 = terrain(eye,ray,70.0,1);
    if (distanceToWater>=70.0) { return vec4f(0.0); }
    var p: vec3f = eye+ray*distanceToWater;
    var flow: vec2f = vec2f(sin(3.0*t),cos(3.0*t));
    var fine: f32 = noise2(p.xz*vec2f(8.0,19.1)+flow);
    var n: vec3f = normalize(floorNormal(p.xz,1)+vec3f(0.028*(noise2(p.xz*4.13+flow)-0.5),0.0,(fine-0.5)*0.043));
    var bounce: vec3f = reflect(ray,n);
    bounce.y = max(0.002,bounce.y);
    bounce = normalize(bounce);
    var wallT: f32 = terrain(p,bounce,42.0,0);
    var footprint: f32 = 0.537/min(uniforms.resolution.x,uniforms.resolution.y);
    var rh: vec3f = trace(p,bounce,min(wallT,65.0),footprint);
    var reflection: vec3f = vec3f(0.0);
    if (rh.y > -0.5) {
        var rp: vec3f = p+bounce*rh.x;
        reflection = objectLight(rp,bounce,rh,t,transmission(rp));
        var body: i32 = i32(rh.y);
        if (body%32==0) {
            var core: vec3f = textureLoad(poseTex,vec2i(0,body),0).xyz;
            var gap: f32 = skeleton(normalize(rp-core),spinOf(f32(body/32),abs(rh.z))).x;
            var aa: f32 = min(0.016,footprint*rh.x/max(0.071,length(rp-core)));
            var edge: f32 = (abs(rh.z)-1.0)*0.0013;
            var cover: f32 = 1.0-smoothstep(edge-aa,edge+aa,gap);
            reflection = mix(horizon(p,bounce,t),reflection,cover);
        }
    } else if (wallT<42.0) {
        var rock: vec3f = p+bounce*wallT;
        reflection = ground(rock,bounce,t,transmission(rock));
    } else { reflection = horizon(p,bounce,t); }
    reflection = reflection/(vec3f(1.0)+0.89*reflection);
    return vec4f(reflection,distanceToWater);
}

@fragment
fn main(@location(0) uv: vec2f) -> @location(0) vec4f {
    return draw(vec2f(uv.x,1.0-uv.y));
}
