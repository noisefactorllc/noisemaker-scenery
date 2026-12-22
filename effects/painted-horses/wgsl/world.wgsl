// SPDX-FileCopyrightText: 2026 Noise Factor LLC
// SPDX-License-Identifier: MIT

struct Uniforms {
    resolution: vec2f,
    time: f32,
    travel: f32,
    approach: f32,
    altitude: f32,
    ochre: f32,
    torch: f32,
    karst: f32,
    skylight: f32,
    embers: f32,
    pools: f32,
}
@group(0) @binding(0) var<uniform> uniforms: Uniforms;
@group(0) @binding(1) var fieldSampler: sampler;
@group(0) @binding(2) var paintTex: texture_2d<f32>;
@group(0) @binding(3) var rockTex: texture_2d<f32>;
@group(0) @binding(4) var contactTex: texture_2d<f32>;
@group(0) @binding(5) var vaporTex: texture_2d<f32>;

fn hashCell(p: vec2f) -> f32 {
    var h: u32 = (u32(i32(p.x))*1597334677u) ^ (u32(i32(p.y))*3812015801u);
    h = (h ^ (h >> 16u))*2246822519u;
    h = (h ^ (h >> 13u))*3266489917u;
    return f32(h ^ (h >> 16u)) * 2.32830643654e-10;
}

fn sat(a: f32) -> f32 { return clamp(a,0.0,1.0); }
fn sq(a: f32) -> f32 { return a*a; }
fn turn(p: vec2f, a: f32) -> vec2f {
    return p*cos(a)+vec2f(-p.y,p.x)*sin(a);
}

fn cycle() -> f32 { return 6.28318530718*fract(uniforms.time); }
fn bell(x: f32) -> f32 { return exp(-x*x); }
fn cellAt(x: f32, d: f32) -> f32 { return (fract(x/d+0.5)-0.5)*d; }
fn tile(p: vec2f, size: f32) -> f32 {
    var l: vec2f = floor(p);
    var f: vec2f = fract(p);
    f *= f*(vec2f(3.0)-2.0*f);
    var a: vec2f = l-floor(l/size)*size;
    var b: vec2f = a+vec2f(1.0);
    b -= floor(b/size)*size;
    return mix(mix(hashCell(a),hashCell(vec2f(b.x,a.y)),f.x),
               mix(hashCell(vec2f(a.x,b.y)),hashCell(b),f.x),f.y);
}
fn mineral(p: vec2f, size: f32) -> f32 {
    var v: vec2f = vec2f(p*size/12.0);
    return 0.53*tile(v,size)+0.27*tile(v*2.0,size*2.0)+0.139*tile(v*4.0,size*4.0)+0.061*tile(v*8.0,size*8.0);
}

fn camera() -> vec3f {
    var t: f32 = cycle();
    return vec3f(-0.323+0.619*(uniforms.approach-0.5)+0.181*sin(t*2.0),0.989+0.431*uniforms.altitude+0.031*cos(t*5.0),12.0*fract(uniforms.travel));
}
fn viewRay(uv: vec2f) -> vec3f {
    var portrait: f32 = 1.0-smoothstep(0.63,1.317,uniforms.resolution.x/uniforms.resolution.y);
    var p: vec2f = (uv-vec2f(0.5))*uniforms.resolution/min(uniforms.resolution.y,uniforms.resolution.x*1.23);
    p = turn(p,0.019*cos(cycle()));
    var yz: vec2f = turn(vec2f(p.y,0.953-0.31*portrait),-0.089-0.037*sin(cycle()*2.0));
    var xz: vec2f = turn(vec2f(p.x,yz.y),-0.637-0.031*cos(cycle())-0.157*portrait);
    return normalize(vec3f(xz.x,yz.x,xz.y));
}

// The blue light and the ceiling share the same broken limestone opening.
fn rift(z: f32) -> vec2f {
    var t: f32 = z*0.5235987756;
    var fault: f32 = tile(vec2f(1.0,z*2.0),24.0)-0.5;
    var lip: f32 = tile(vec2f(13.0,z*7.0),84.0)-0.5;
    var mid: f32 = 0.497+0.137*sin(2.0*t+0.4)+0.11*cos(3.0*t)+0.127*fault;
    var span: f32 = 0.391+0.177*sin(t*4.0)+0.101*cos(t*7.0)+0.113*lip;
    return vec2f(mid,max(0.063,span));
}
fn fissure(p: vec2f) -> f32 {
    var split: vec2f = rift(p.y);
    return split.y-abs(p.x-split.x);
}
// Inside a grid cell the ray cuts each bilinear patch in a quadratic.
// Use the nearer positive root, including a tangent within the interval.

fn corners(cell: vec2i, index: i32) -> vec4f {
    var j: i32 = (cell.y%768+768)%768;
    var k: i32 = (j+1)%768;
    var i: i32 = cell.x;
    return vec4f(textureLoad(rockTex,vec2i(i,j),0)[index],textureLoad(rockTex,vec2i(i+1,j),0)[index],
                textureLoad(rockTex,vec2i(i,k),0)[index],textureLoad(rockTex,vec2i(i+1,k),0)[index]);
}

// Intersect the enclosing gallery in its two wall charts and floor chart.
// Rising reflected rays can still graze the bank before reaching the roof.

fn chart(p: vec3f, id: i32) -> vec2f {
    if (id==0 || id==3) { return p.yz; }
    return p.xz+vec2f(3.75,0.0);
}
fn stone(uv: vec2f, id: i32) -> f32 {
    var g: vec2f = uv*64.0;
    g.x = clamp(g.x,0.0,511.999);
    var h: vec4f = corners(vec2i(floor(g)),id);
    var f: vec2f = fract(g);
    return mix(mix(h.x,h.y,f.x),mix(h.z,h.w,f.x),f.y);
}
fn normalAt(p: vec3f, id: i32, dist: f32) -> vec3f {
    var uv: vec2f = chart(p,id);
    var eps: f32 = min(0.029,0.0083+0.00111*dist);
    var dx: vec2f = vec2f(eps,0.0);
    var x: f32 = stone(uv-dx,id)-stone(uv+dx,id);
    var z: f32 = stone(uv-dx.yx,id)-stone(uv+dx.yx,id);
    if (id==0) { return normalize(vec3f(-2.0*eps,x,z)); }
    if (id==3) { return normalize(vec3f(2.0*eps,x,z)); }
    if (id==1) { return normalize(vec3f(x,2.0*eps,z)); }
    return normalize(vec3f(x,-2.0*eps,z));
}
// Never blend separate sides of a silhouette or across the waterline.
fn related(s: vec3f, anchor: vec3f) -> f32 {
    if (s.y!=anchor.y || s.z*anchor.z<0.0) { return 0.0; }
    return 1.0-smoothstep(0.063,0.237,abs(s.x-anchor.x)/max(0.571,anchor.x));
}
fn gatherHit(uv: vec2f) -> vec4f {
    var dim: vec2i = vec2i(textureDimensions(contactTex,0));
    var pos: vec2f = clamp(uv*vec2f(dim)-vec2f(0.5),vec2f(0.0),vec2f(dim)-vec2f(1.001));
    var i: vec2i = vec2i(pos);
    var f: vec2f = fract(pos);
    var a: vec3f = textureLoad(contactTex,i,0).xyz;
    var b: vec3f = textureLoad(contactTex,i+vec2i(1,0),0).xyz;
    var c: vec3f = textureLoad(contactTex,i+vec2i(0,1),0).xyz;
    var d: vec3f = textureLoad(contactTex,i+vec2i(1),0).xyz;
    var anchor: vec3f = textureLoad(contactTex,vec2i(pos+vec2f(0.5)),0).xyz;
    var area: vec4f = vec4f(1.0-f.x,f.x,1.0-f.x,f.x)*vec4f(1.0-f.y,1.0-f.y,f.y,f.y);
    var weights: vec4f = area*vec4f(related(a,anchor),related(b,anchor),related(c,anchor),related(d,anchor));
    var depth: f32 = dot(weights,vec4f(a.x,b.x,c.x,d.x))/max(0.01,dot(weights,vec4f(1.0)));
    var sky: f32 = dot(area,step(vec4f(5.5),vec4f(a.y,b.y,c.y,d.y)));
    return vec4f(depth,anchor.y,anchor.z,sky);
}
fn volumeAt(p: vec3f) -> vec2f {
    var q: vec3f = min(fract(p)*64.0,vec3f(63.99991));
    var z: f32 = floor(q.z);
    var tile: vec2f = vec2f(z-8.0*floor(z/8.0),floor(z/8.0));
    var coord: vec2f = q.xy+tile*65.0;
    let f = textureSampleLevel(vaporTex,fieldSampler,(coord+vec2f(0.5))/520.0,0.0);
    return mix(f.xz,f.yw,fract(q.z));
}
fn readPaint(uv: vec2f) -> vec4f {
    var p: vec2f = clamp(uv*vec2f(896.0,448.0)-vec2f(0.5),vec2f(0.0),vec2f(894.99,446.99));
    var i: vec2i = vec2i(floor(p));
    var f: vec2f = fract(p);
    return mix(mix(textureLoad(paintTex,i,0),textureLoad(paintTex,i+vec2i(1,0),0),f.x),
               mix(textureLoad(paintTex,i+vec2i(0,1),0),textureLoad(paintTex,i+vec2i(1),0),f.x),f.y);
}
fn mural(pos: vec2f) -> vec4f {
    var z: f32 = 12.0*fract((pos.x-0.47)/12.0);
    var bay: f32 = floor(z/4.0);
    var phase: f32 = 4.0*fract(z/4.0);
    var altitudeY: f32 = 1.917+0.073*sin(2.517*bay);
    var u: f32 = 1.0-(phase-0.017)/3.966;
    var v: f32 = 0.5-(pos.y-altitudeY)/1.811;
    v += (u-0.51)*0.039-0.193*sq(u-0.61);
    if (bay>0.5) {
        var h: f32 = max(0.0,0.39-v);
        v += (u-0.51)*(0.29-0.19*bay);
        v += 0.087*bay*smoothstep(0.83,1.0,u)*h;
        u += (bay-0.89)*smoothstep(0.61,1.0,v)*(0.51-u)*0.211*smoothstep(0.0,0.231,min(u,1.0-u));
        v -= 0.039*bay*bell((u-0.69)*17.0);
        v -= 0.031*bay*bell((u-0.891)*11.0);
        u += 0.051*bay*smoothstep(0.51,0.93,v)*bell((u-0.69)*13.0);
    }
    var uv: vec2f = vec2f(u,v);
    if (min(u,v)<0.0 || max(u,v)>=1.0) { return vec4f(0.0); }
    var ink: vec4f = readPaint(uv);
    var fade: vec2f = smoothstep(vec2f(0.0),vec2f(0.061),min(uv,vec2f(1.0)-uv));
    return ink*fade.x*fade.y;
}

fn handStroke(p: vec2f, root: vec2f, tip: vec2f) -> f32 {
    var q: vec2f = p-root;
    var axis: vec2f = tip-root;
    var t: f32 = sat(dot(q,axis)/dot(axis,axis));
    return length(q-axis*t)-mix(0.041,0.027,t);
}
fn stencil(p: vec2f) -> f32 {
    var q: vec2f = turn(p,0.19);
    var d: f32 = (length(q*vec2f(0.91,0.73))-0.131)*1.13;
    d = min(d,handStroke(q,vec2f(-0.079,0.009),vec2f(-0.233,0.113)));
    d = min(d,handStroke(q,vec2f(-0.091,0.091),vec2f(-0.147,0.359)));
    d = min(d,handStroke(q,vec2f(-0.031,0.117),vec2f(-0.031,0.401)));
    d = min(d,handStroke(q,vec2f(0.039,0.119),vec2f(0.079,0.367)));
    d = min(d,handStroke(q,vec2f(0.092,0.081),vec2f(0.171,0.291)));
    var mist: f32 = bell(length(q-vec2f(0.0,0.071))*3.1);
    return smoothstep(-0.011,0.017,d)*smoothstep(0.117,0.611,mist);
}

fn daub(p: vec2f, seed: f32) -> f32 {
    if (dot(p,p)>0.061) { return 0.0; }
    var mark: f32 = 1.0-smoothstep(0.031,0.049,length(p));
    for (var i: i32 = 0; i<6; i++) {
        var b: f32 = hashCell(vec2f(f32(i),seed));
        var offset: vec2f = turn(vec2f(0.091+0.073*b,0.0),f32(i)*1.04719755+0.229*b+seed);
        var dist: f32 = length((p-offset)*vec2f(0.941,1.111));
        mark += (1.0-smoothstep(0.021+0.013*b,0.041+0.013*b,dist))*(0.411+0.559*b);
    }
    return mark;
}
// Oxide settles in the pores and erodes on the exposed ridges.
fn pigmentRefined(base: vec3f, p: vec3f, grain: f32, wet: f32) -> vec3f {
    var ink: vec4f = mural(p.zy+vec2f(grain-0.5,wet-0.5)*0.021);
    var upper: vec2f = vec2f(1.0-6.0*fract((p.z-2.701)/6.0)/2.491, (3.179-p.y)/1.11);
    if (min(upper.x, upper.y) >= 0.0 && max(upper.x, upper.y) < 1.0) {
        var older: vec4f = readPaint(upper);
        var age: f32 = 0.797*smoothstep(0.17,0.541,grain)*smoothstep(2.247,2.559,p.y);
        ink += older * smoothstep(0.0,0.037,min(upper.x,1.0-upper.x))*age * (1.0 - sat(ink.b));
    }

    var salt: f32 = tile(p.yz*31.0+vec2f(p.x*4.19,0.0),372.0);
    var spatter: f32 = tile(p.yz * 92.0, 1104.0);

    var erosion: f32 = smoothstep(0.391, 0.591, 0.31*salt+0.271*grain+0.139*wet+0.31*spatter);
    var mask: f32 = 0.113 + 0.831 * erosion;

    var rawOchre: vec3f = mix(vec3f(0.239, 0.043, 0.009), vec3f(0.117, 0.013, 0.004), spatter);
    var charcoal: vec3f = vec3f(0.006, 0.005, 0.007);
    var wash: vec3f = vec3f(0.839,0.511,0.283)*(0.773+0.373*salt);
    var calcite: vec3f = mix(base,wash,sat(ink.b*(0.37+0.391*mask)));
    var c: vec3f = mix(calcite,rawOchre,sat((ink.r*1.237+ink.b*(0.147+0.14*salt))*mask));
    c = mix(c, charcoal, sat(1.27 * ink.g * (0.437+0.69*mask)));

    var printZ: f32 = cellAt(p.z - 1.791, 4.0);
    var q: vec2f = vec2f(-printZ, p.y - 0.973) * 1.417;
    var hand: f32 = stencil(q + vec2f(grain - 0.5, salt - 0.5) * 0.047)*(0.417+0.831*salt);

    var spotHi: vec2f = vec2f(cellAt(p.z - 2.131, 4.0), p.y - 2.791);
    var spotLo: vec2f = vec2f(cellAt(p.z-2.817,4.0),p.y-1.057);
    var spread: vec2f = vec2f(grain-0.5,wet-0.5)*0.053;
    var dotsHi: f32 = daub(spotHi+spread,13.0);
    var dotsLo: f32 = daub(spotLo+spread,29.0);
    var stencilOchre: vec3f = vec3f(0.143, 0.017, 0.003);
    c = mix(c, stencilOchre, sat((hand*1.23+dotsHi*1.89+dotsLo*1.93)*(0.359+0.691*mask)*uniforms.ochre));
    return c * (0.56 + 0.88 * grain);
}

// Continuous mineral veins under the iron oxide. Keep all octaves locked
// to the same length of gallery as the horse and the wall relief.
fn weathering(p: vec3f) -> vec4f {
    var poolBand: f32 = 1.0-smoothstep(0.39,1.171,p.y);
    var bedding: vec2f = vec2f(0.617*p.x+0.931*p.y,p.z+0.373*p.x-0.301*p.y);
    var flint: f32 = mineral(bedding,9.0);
    var warp: vec2f = bedding+vec2f(0.131*flint,0.071*flint);
    var chalk: f32 = mineral(warp,37.0);
    var chip: vec2f = volumeAt(p*(13.0/12.0)+vec3f(0.117*chalk));
    var speck: vec2f = volumeAt(p*(97.0/12.0)+vec3f(0.147*flint));
    var split: f32 = abs(0.493-(0.619*flint+0.381*chalk));
    var line: f32 = 1.0-smoothstep(0.0011,0.013,split+0.011*(chip.x-0.47));
    var vein: f32 = 1.0-smoothstep(0.003,0.031,abs(chalk-0.341+0.183*(flint-0.41)));
    var micro: f32 = tile(warp*273.0,3276.0);
    var pores: f32 = sat(0.437+1.37*(speck.x-0.431)+0.617*(micro-0.471));
    var grit: f32 = 0.517*chip.x+0.317*chalk+0.371*pores;
    var wet: f32 = sat(0.49*poolBand+0.34*chip.x+0.63*flint+0.271*grit);
    return vec4f(grit,flint,wet,0.687*line+0.277*vein);
}
fn fireVisibility(p: vec3f, dir: vec3f, id: i32) -> vec2f {
    var shadow: f32 = 1.0;
    var ambient: f32 = 1.0;
    for (var j: i32 = 0; j<4; j++) {
        var d: f32 = 0.039+0.093*sq(f32(j));
        var u: vec3f = p+dir*d;
        var height: f32 = -u.x;
        if (id==1) { height = u.y; }
        if (id==2) { height = -u.y; }
        if (id==3) { height = u.x; }
        var gap: f32 = height-stone(chart(u,id),id);
        shadow = min(shadow,smoothstep(-0.121,0.191,gap/d));
        ambient = min(ambient,0.19+0.81*smoothstep(-0.537,0.357,gap/d));
    }
    return vec2f(shadow,ambient);
}

fn shaft(p: vec3f) -> f32 {
    var portal: vec2f = p.xz+vec2f(0.163,0.273)*(5.617-p.y);
    if (portal.x< -0.583 || portal.x>1.923) { return 0.0; }
    var gap: f32 = fissure(portal);
    var stria: f32 = tile(portal*vec2f(31.0,2.0),24.0);
    return smoothstep(-0.191,0.123,gap)*(0.447+0.79*stria);
}
fn shade(eye: vec3f, ray: vec3f, hit: vec2f) -> vec3f {
    var p: vec3f = eye+ray*hit.x;
    var t: f32 = cycle();
    var sky: vec3f = vec3f(0.221,0.429,0.731)*uniforms.skylight;
    // Backscattered light wraps the high edge of the opening.
    var daylight: vec3f = vec3f(0.0);
    var scatter: f32 = 0.0;
    if (p.y>4.39 && (hit.y==6.0 || hit.y==2.0)) {
        var mineralRim: f32 = sat(0.481+3.19*fissure(p.xz));
        var cloud: f32 = volumeAt(p/3.0+vec3f(0.0,fract(uniforms.time),0.0)).x;
        var edge: f32 = 0.5*cloud+0.5*tile(p.xz*17.0,204.0);
        daylight = sky*(1.391+1.911*edge+1.711*mineralRim);
        if (hit.y==6.0) { return daylight; }
        var depth: f32 = 5.617-p.y;
        scatter = exp(-depth*(6.91+8.31*edge));
        scatter += 0.113*bell(depth*2.31)*(0.617+cloud);
        scatter = sat(scatter);
    }
    if (hit.y>=4.0) { return sky*(0.071+0.397*bell((p.y-1.071)*1.61)); }
    var id: i32 = i32(hit.y);
    var n: vec3f = normalAt(p,id,hit.x);
    var crust: vec4f = weathering(p);
    var grain: f32 = crust.x;
    var flint: f32 = crust.y;
    var wet: f32 = crust.z;
    var chip: vec2f = volumeAt(p*(107.0/12.0));
    var bump: vec3f = vec3f(grain-0.53,chip.y*0.09,chip.x-0.51);
    if (id==1) {
        var sand: f32 = tile(vec2f(p.x*131.0+37.0*p.y,p.z*147.0+117.0*p.y),1764.0);
        grain = sat(0.51+1.453*(grain-0.531)+0.271*(sand-0.5));
        bump = vec3f(grain-0.5,chip.y*0.19,chip.x+0.67*sand-0.821)*1.531;
        wet *= 0.79+0.21*smoothstep(0.23,0.71,grain+0.31*(sand-0.5));
    }
    var normal: vec3f = normalize(n+0.317*bump);
    var base: vec3f = mix(vec3f(0.199,0.111,0.063),vec3f(0.879,0.681,0.537),smoothstep(0.29,0.719,0.611*flint+0.391*grain));
    // Fade the paint into the overhang using clearance from the opposite
    // chart. Shadow the crease from either face with the same falloff.
    var joinAO: f32 = 1.0;
    var marble: f32 = smoothstep(1.713,2.951,p.x)*(1.0-smoothstep(2.579,3.731,p.y));
    if (id==0) {
        if (p.y>2.019) {
            var clearance: f32 = -stone(chart(p,2),2)-p.y;
            joinAO = smoothstep(0.0,0.451,clearance);
        }
        base = mix(base,pigmentRefined(base,p,grain,wet),0.317+0.683*joinAO);
    } else if (id==2) {
        if (p.x>1.471) {
            var clearance: f32 = -stone(chart(p,0),0)-p.x;
            joinAO = smoothstep(0.0,0.451,clearance);
        }
    }
    base *= (0.317+0.683*marble)*(0.473+0.527*joinAO);
    base *= (0.287+1.131*grain)*(1.0-0.863*crust.w);

    var flame: vec3f = camera()+vec3f(1.571+0.11*cos(5.0*t),-0.119+0.157*sin(3.0*t),1.231+0.317*cos(4.0*t));
    var l: vec3f = flame-p;
    var dir: vec3f = normalize(l);
    var vis: vec2f = fireVisibility(p,dir,id);
    var glow: f32 = 0.937+0.051*sin(t*11.0)+0.037*sin(21.0*t+1.41)+0.021*cos(43.0*t);
    var diffuse: f32 = sat(dot(normal,dir));
    var lit: f32 = diffuse*vis.x+0.193*vis.y;
    var bias: f32 = 0.181+0.819*smoothstep(2.031,3.39,p.x+0.471);
    var fire: vec3f = vec3f(15.39,8.417,3.31)*uniforms.torch*glow/(1.131+dot(l,l));
    var bounced: vec3f = vec3f(0.239,0.119,0.061)*uniforms.torch*vis.y;
    var further: f32 = bell((hit.x-5.71)*0.53);
    bounced += vec3f(1.11,0.413,0.111)*further*uniforms.torch;
    var spill: f32 = smoothstep(1.173,2.571,abs(p.y-1.491));
    var dark: f32 = (1.0-0.781*spill)*(0.239+0.761*smoothstep(0.317,1.073,p.y));
    var light: f32 = shaft(p);
    var key: vec3f = normalize(vec3f(0.163,1.0,0.273));
    var blue: f32 = sat(dot(normal,key)+0.137);
    var r: vec3f = reflect(ray,normal);
    var rim: f32 = pow(sat(dot(r,normalize(vec3f(-0.271,0.191,0.771)))),7.3);
    var fres: f32 = pow(1.0-sat(dot(-ray,normal)),3.0);
    var shine: f32 = pow(sat(dot(r,dir)),47.0);
    var poolBand: f32 = bell((p.y-0.391)*2.19);
    var oil: f32 = pow(wet,7.0)*(0.081+1.493*poolBand+0.231*spill);
    if (id==1) { oil *= 0.49+0.791*grain; }
    var dist: f32 = smoothstep(3.31,11.31,hit.x);
    var cool: vec3f = sky*(0.013+blue*(1.171*light+0.593*dist)+0.093*dist);
    var gloss: vec3f = fire*(0.121*shine*vis.x+0.013*fres);
    gloss += sky*(0.47*rim+0.391*light*fres+0.039*poolBand*fres);
    var heat: vec3f = (fire*lit+bounced)*dark*(0.297+0.703*bias);
    var rake: f32 = smoothstep(0.17,0.661,abs(normal.x));
    var pendant: vec3f = mix(sky*0.691,vec3f(0.657,0.271,0.051)*uniforms.torch,smoothstep(-0.21,0.39,normal.x));
    var overhang: f32 = smoothstep(2.239,3.431,p.y)*(0.231+0.769*wet);
    var collar: f32 = (0.117+0.237*fres)*rake*(0.39+grain);
    var caveFire: f32 = smoothstep(1.939,2.487,p.x)*bell((p.y-0.263)*5.317)*uniforms.torch*bell((p.z-camera().z-0.391)*1.63);
    var foot: f32 = smoothstep(0.17,0.43,p.y)*(1.0-smoothstep(0.61,0.93,p.y));
    heat *= 1.0-0.617*foot*sat(1.0-normal.y);
    var back: f32 = bell((p.y-1.3)*0.877)*dist;
    cool += sky*(0.317+0.731*rim)*back;
    gloss += sky*dist*(0.231*rim+0.197*fres);
    if (id==1) { heat += uniforms.torch*vec3f(1.831,0.661,0.191)*sat(normal.y); }
    var lower: vec3f = vec3f(0.663,0.217,0.047)*poolBand*oil*(0.059+0.337*shine)*uniforms.torch;
    var color: vec3f = base*(cool+heat+vec3f(0.014))+gloss*oil+lower+vec3f(1.813,0.397,0.061)*caveFire*(0.037+0.971*grain)+pendant*overhang*(collar+0.411*rim);
    return mix(color,daylight,scatter);
}
// Integrate lit dust along the eye ray. The same shaft test illuminates
// the nearest rock. Drift travels a full field period each loop.
fn veil(eye: vec3f, ray: vec3f, hit: vec2f, color: vec3f) -> vec3f {
    var farZ: f32 = min(hit.x,18.9);
    if (farZ<3.0 || ray.x>0.411) { return color; }
    var through: f32 = 1.0;
    var sum: vec3f = vec3f(0.0);
    var span: f32 = farZ/14.0;
    var t: f32 = fract(uniforms.time);
    var sky: vec3f = vec3f(0.191,0.361,0.577)*uniforms.skylight;
    for (var i: i32 = 0; i<14; i++) {
        var d: f32 = (f32(i)+0.5)*span;
        var p: vec3f = eye+d*ray;
        var q: vec3f = p*vec3f(0.117,0.193,0.08333333333)-vec3f(t,0.0,0.0);
        var vapor: vec2f = volumeAt(q);
        var wet: f32 = bell((p.y-0.731)*1.513);
        var fog: f32 = smoothstep(0.27,0.711,vapor.x+0.131*wet);
        var beam: f32 = shaft(p)*smoothstep(1.791,5.31,d);
        var density: f32 = (0.071+0.143*wet+0.073*beam)*fog;
        var a: f32 = 1.0-exp(-density*span);
        var second: f32 = smoothstep(5.0,11.71,d);
        var cloud: f32 = smoothstep(0.271,0.733,vapor.x+0.071*vapor.y);
        var source: vec3f = sky*(0.073+1.511*beam+0.053*wet);
        source += vec3f(0.437,0.671,0.941)*uniforms.skylight*second*(0.079+0.913*cloud)*(wet+0.271);
        sum += source*a*through;
        through *= 1.0-a;
    }
    return mix(color,sum+through*color,smoothstep(3.0,6.31,farZ)*(1.0-smoothstep(0.191,0.411,ray.x)));
}
// Mirror the gallery across the pool. Each drop expands into a fading
// packet of capillaries. Both the drop positions and the wave slope wrap.
fn poolRefined(eye: vec3f, ray: vec3f, depth: f32) -> vec4f {
    var p: vec3f = eye+ray*depth;
    var t: f32 = cycle();
    var q: vec2f = p.xz*vec2f(1.0,3.0);
    var surge: f32 = tile(q*3.5-vec2f(0.0,0.331*sin(t)),126.0);
    var choppy: f32 = tile(q*6.5+vec2f(0.317*cos(t*2.0),0.491*sin(t)),234.0);
    var cell: vec2f = floor(p.xz);
    var seed: f32 = hashCell(vec2f(cell.x,cell.y-12.0*floor(cell.y/12.0)));
    var age: f32 = fract(5.0*fract(uniforms.time)+seed*41.3);
    var delta: vec2f = fract(p.xz)-vec2f(0.37+0.26*seed,0.51+0.11*cos(73.1*seed));
    var radius: f32 = length(delta);
    var s: f32 = radius-0.359*age;
    var ring: f32 = sin(s*229.7)*bell(s*17.0)*sq(sin(3.14159*age))*smoothstep(0.17,0.67,seed);
    var ripple: vec2f = 0.017*ring*delta/max(0.011,radius);
    var n: vec3f = normalize(vec3f(0.017*(surge-0.5)+ripple.x,1.0,0.027*(choppy-0.5)+ripple.y));
    var fresnel: f32 = 0.147+0.791*pow(1.0-sat(-dot(ray,n)),3.0);
    var edge: f32 = smoothstep(0.0,0.141,0.163-stone(chart(p,1),1));
    return vec4f(reflect(ray,n),uniforms.pools*(fresnel+0.37)*(0.59+0.41*edge));
}
fn draw(uv: vec2f) -> vec4f {
    var eye: vec3f = camera();
    var ray: vec3f = viewRay(uv);
    var record: vec4f = gatherHit(uv);
    var h: vec2f = record.xy;
    var c: vec3f = vec3f(0.0);
    var z: f32 = h.x;
    var origin: vec3f = eye;
    var dir: vec3f = ray;
    var gain: f32 = 1.0;
    if (record.z<0.0) {
        z = (eye.y-0.163)/min(-0.0001,ray.y);
        var bounce: vec4f = poolRefined(eye,ray,-z);
        origin = eye-ray*z;
        dir = bounce.xyz;
        gain = bounce.w;
    }
    c = shade(origin,dir,h);
    if (record.w>0.0 && record.w<1.0) {
        var upper: f32 = smoothstep(4.51,5.551,origin.y+dir.y*h.x);
        var lip: vec3f = vec3f(0.073,0.163,0.27)*uniforms.skylight;
        if (h.y==6.0) { c = mix(lip,c,mix(sq(record.w),1.0,upper)); }
        else { c = mix(c,lip*4.1,record.w*(1.0-upper)); }
    }
    if (z<0.0) {
        c = vec3f(0.013,0.009,0.009)+c*gain/(vec3f(1.0)+0.419*c);
        h = vec2f(-z,5.0);
    }
    return vec4f(veil(eye,ray,h,c),z);
}

@fragment
fn main(@location(0) uv: vec2f) -> @location(0) vec4f {
    return draw(vec2f(uv.x,1.0-uv.y));
}
