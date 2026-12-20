// SPDX-FileCopyrightText: 2026 Noise Factor LLC
// SPDX-License-Identifier: MIT

struct Uniforms {
    resolution: vec2f,
    time: f32,
    travel: f32,
    approach: f32,
    altitude: f32,
    twist: f32,
    lightning: f32,
    sunbreak: f32,
    wind: f32,
    focus: f32,
    motes: f32,
}
@group(0) @binding(0) var<uniform> uniforms: Uniforms;
@group(0) @binding(1) var hillsTex: texture_2d<f32>;
@group(0) @binding(2) var stormTex: texture_2d<f32>;
@group(0) @binding(3) var seedsTex: texture_2d<f32>;
@group(0) @binding(4) var cropTex: texture_2d<f32>;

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
    var t: f32 = 6.28318531*fract(uniforms.time);
    return vec3f(0.41*(uniforms.travel-0.5)+0.073*sin(2.0*t),1.61+0.4*(uniforms.altitude-0.5)+0.04*sin(3.0*t),0.86*(uniforms.approach-0.5));
}
fn viewRay(uv: vec2f) -> vec3f {
    var t: f32 = 6.28318531*fract(uniforms.time);
    var plane: vec2f = (uv-vec2f(0.5))*uniforms.resolution/min(uniforms.resolution.y,uniforms.resolution.x*1.42);
    plane = turn(plane,0.019*sin(t)+0.007*cos(3.0*t));
    var yz: vec2f = turn(vec2f(plane.y,0.986),-0.107+0.039*(uniforms.altitude-0.5)+0.014*sin(2.0*t));
    var xz: vec2f = turn(vec2f(plane.x,yz.y),0.081*(uniforms.travel-0.5)-0.028*cos(t)+0.254*(1.0-smoothstep(0.637,1.32,uniforms.resolution.x/uniforms.resolution.y)));
    return normalize(vec3f(xz.x,yz.x,xz.y));
}
fn pulse(phase: f32) -> f32 {
    var p: f32 = abs(fract(phase+0.5)-0.5);
    return exp(-187.0*p)+0.57*exp(-371.0*abs(p-0.021));
}
fn strike() -> f32 {
    return uniforms.lightning*(pulse(fract(uniforms.time)-0.002)+0.81*pulse(fract(uniforms.time)-0.639));
}

fn fieldData(p: vec2f) -> vec3f {
    var coord: vec2f = p/vec2f(0.25,0.19)+vec2f(255.5,10.5);
    var k: vec2i = clamp(vec2i(floor(coord)),vec2i(0),vec2i(510,382));
    var w: vec2f = fract(coord);
    var a: vec3f = textureLoad(hillsTex,k,0).xyz;
    var b: vec3f = textureLoad(hillsTex,k+vec2i(1,0),0).xyz;
    var c: vec3f = textureLoad(hillsTex,k+vec2i(0,1),0).xyz;
    var d: vec3f = textureLoad(hillsTex,k+vec2i(1),0).xyz;
    return mix(mix(a,b,w.x),mix(c,d,w.x),w.y);
}
fn rut(p: vec2f) -> f32 {
    var x: f32 = p.x+0.293*p.y+0.057*sin(1.24*p.y)-0.051;
    return abs(abs(x)-0.356);
}
fn furrow(p: vec2f) -> f32 {
    var rutDepth: f32 = 0.037+0.007*sin(p.y*6.21+1.6*sin(p.x*10.0));
    return -rutDepth*(1.0-smoothstep(0.023,0.214,rut(p)))*(1.0-smoothstep(8.1,15.1,p.y));
}
fn fieldHit(eye: vec3f, rd: vec3f) -> f32 {
    if (rd.y > 0.039) { return 131.0; }
    var t: f32 = max(1.09,(eye.y-0.91)/max(0.061,-rd.y));
    var past: f32 = t;
    var g: f32 = max(0.3,length(rd.xz));
    for (var i: i32 = 0; i < 154; i++) {
        var p: vec3f = eye+t*rd;
        if (p.z > 69.0 || abs(p.x) > 63.31) { break; }
        var h: f32 = fieldData(p.xz).x;
        if (p.z < 15.1) { h += furrow(p.xz); }
        if (p.y < h) {
            for (var j: i32 = 0; j < 5; j++) {
                var probe: f32 = 0.5*(past+t);
                var r: vec3f = eye+probe*rd;
                if (r.y > fieldData(r.xz).x+furrow(r.xz)) { past = probe; } else { t = probe; }
            }
            return 0.5*(past+t);
        }
        past = t;
        t += (0.057+0.0231*t*g)/g;
    }
    return 131.0;
}
fn keyLight(p: vec2f, t: f32) -> f32 {
    var ray: f32 = 0.24*p.x-0.77*p.y+sin(0.713*p.y+0.27*p.x)+0.62*sin(t*2.0);
    var v: f32 = 0.39+0.29*sin(ray+t)+0.41*noise2(p*0.33+vec2f(sin(t),cos(t)));
    var level: f32 = smoothstep(0.53,0.81,v);
    var ridge: f32 = exp(-sq(0.16*(p.x-13.1))-sq(0.37*(p.y-19.2)));
    return (0.31+0.81*max(level,ridge))*(0.181+0.96*uniforms.sunbreak);
}
fn fieldLight(p: vec3f, t: f32, depth: f32) -> vec3f {
    var g: vec2f = p.xz;
    var land: vec3f = fieldData(g);
    var sway: f32 = sin(1.27*g.y-2.71*g.x+4.0*t)+0.43*sin(4.16*g.y+1.41*g.x+2.0*t);
    var q: vec2f = vec2f(g.x+0.27*g.y+0.23*sin(g.y+0.16*g.x),g.y);
    var stripe: f32 = sq(sin(39.0*q.x+8.0*land.x));
    var fur: f32 = noise2(q*vec2f(57.0,16.0)+vec2f(sway*0.74,0.0));
    var heads: f32 = noise2(q*97.0+vec2f(3.47*sway));
    var shoal: f32 = noise2(g*0.773+vec2f(cos(3.0*t),sin(t)));
    var tissue: f32 = fbm(vec2f(q.x*6.61,q.y*1.13)+vec2f(sway*0.041));
    var sun: f32 = keyLight(g,t);
    // Apply the same shallow, compressed wheel rut to shading and to the blade roots.
    var slope: vec2f = land.yz;
    if (p.z < 15.1) {
        var du: vec2f = vec2f(0.019,0.0);
        slope += vec2f(furrow(g+du)-furrow(g-du),furrow(g+du.yx)-furrow(g-du.yx))/0.038;
    }
    var n: vec3f = normalize(vec3f(-slope.x,1.0,-slope.y));
    var side: f32 = sat(dot(n,normalize(vec3f(0.861,0.33,0.29)))+0.19*shoal);
    var hillSun: f32 = exp(-sq(0.229*(p.x-12.1))-sq(0.536*(p.z-18.89)));
    side += hillSun*0.46;
    var v: f32 = 0.21+0.66*sun+0.34*tissue;
    var windward: f32 = sat(0.42+0.34*sway+0.51*shoal);
    var green: vec3f = mix(vec3f(0.042,0.079,0.023),vec3f(0.19,0.21,0.023),0.61*smoothstep(0.26,0.71,windward));
    var tint: f32 = sq(sun)*sq(0.18+1.29*side);
    var col: vec3f = green*0.51*(0.51+side);
    col += (green*2.21+vec3f(0.39,0.293,0.048)*v)*tint;
    var proximity: f32 = 1.0-smoothstep(7.0,34.0,depth);
    col *= (0.43+0.89*tissue+0.24*windward)*(0.86+proximity*(0.38*(stripe-0.5)+0.57*(fur-0.5)+0.29*(heads-0.41)));
    if (p.z < 15.1) {
        var dirt: f32 = fbm(g*12.31);
        var track: f32 = (1.0-smoothstep(0.037,0.166,rut(g)+0.051*(dirt-0.53)))*(1.0-smoothstep(7.3,15.1,p.z));
        var clay: vec3f = vec3f(0.115,0.059,0.019)*(0.24+0.64*sun)*(0.21+sq(dirt)+0.49*sq(fur)+0.27*side);
        var scuff: f32 = noise2(vec2f((g.x+g.y*0.33)*104.0,g.y*21.6));
        clay *= 0.63+0.71*scuff+0.21*sq(sin(38.0*g.y+scuff));
        clay += vec3f(0.162,0.124,0.037)*sq(scuff)*smoothstep(0.43,0.66,dirt);
        col = mix(col,clay,track);
    }
    var shadow: vec2f = vec2f(p.x-11.23,p.z-19.41);
    var contact: f32 = 1.0-0.69*exp(-sq(shadow.x*0.803)-sq(shadow.y*0.97));
    // Low western light draws the roof, silo and the row of poplars over the ridge.
    if (g.y > 13.2 && g.y < 21.6 && g.x > 2.0 && g.x < 18.0) {
        var tower: vec2f = g-vec2f(12.58,19.13);
        var wall: f32 = abs(shadow.y-0.44*shadow.x);
        var barn: f32 = (1.0-smoothstep(0.74,1.06,wall))*smoothstep(-4.9,-2.9,shadow.x)*(1.0-smoothstep(0.12,0.83,shadow.x));
        var bin: f32 = 1.0-smoothstep(0.23,0.39,abs(tower.y-0.44*tower.x));
        bin *= smoothstep(-5.61,-3.1,tower.x)*(1.0-smoothstep(-0.07,0.26,tower.x));
        contact *= 1.0-0.724*max(bin,barn);
        var line: f32 = 0.0;
        for (var k: i32 = 0; k < 5; k++) {
            var j: f32 = f32(k);
            var seed: f32 = hashCell(vec2f(j,2.0));
            var q: vec2f = g-vec2f(13.36+0.666*j,19.23-0.14*j+0.26*seed);
            var y: f32 = abs(q.y-0.44*q.x+0.051*sin(21.0*q.x+t*3.0));
            var width: f32 = 0.057+0.154*smoothstep(0.0,1.16,-q.x);
            var height: f32 = 3.16+1.4*seed;
            var dark: f32 = (1.0-smoothstep(width*0.66,width+0.14,y))*smoothstep(-height,-0.61*height,q.x)*(1.0-smoothstep(-0.11,0.14,q.x));
            line = max(line,dark);
        }
        contact *= 1.0-0.641*line;
    }
    col *= contact;
    col += vec3f(0.052,0.081,0.111)*strike()*(0.48+side);
    return mix(col,vec3f(0.133,0.171,0.183)*(0.51+0.21*sun),0.84*smoothstep(10.0,79.0,depth));
}

// Jagged leaders with secondary forks sharing their parent's exact attachment point.
fn leader(u: f32, seed: f32) -> f32 {
    var pos: vec2f = vec2f(u,seed);
    return 0.027*(noise2(pos*7.1)-0.5)+0.011*(noise2(pos*23.1)-0.5)+0.0041*(noise2(pos*61.0)-0.5)+0.0017*(noise2(pos*129.1)-0.5);
}
fn branchPath(u: f32, key: f32) -> f32 {
    return 0.544-0.069*u+leader(u,key);
}
fn discharge(s: vec2f, bg: vec3f) -> vec3f {
    var pulseLight: f32 = strike();
    if (pulseLight < 0.0002 || s.y < -0.01 || s.y > 0.261 || s.x < 0.193 || s.x > 0.89) { return bg; }
    var v: f32 = (0.227-s.y)/0.239;
    var key: f32 = 2.0+step(0.39,fract(uniforms.time))*step(fract(uniforms.time),0.861);
    var d: f32 = abs(s.x-branchPath(v,key));
    var core: f32 = 1.0-smoothstep(0.00032,0.00236,d);
    var heat: f32 = 2.19*core+0.41*exp(-173.0*d);
    for (var i: i32 = 0; i < 8; i++) {
        var j: f32 = f32(i);
        var start: f32 = 0.061+0.094*j;
        if (v < start) { continue; }
        var base: f32 = branchPath(start,key);
        var z: f32 = v-start;
        var side: f32 = 1.0-4.0*fract(0.5*j);
        var path: f32 = base+side*z*(0.17+0.26*hashCell(vec2f(key,j)));
        path += 0.83*(leader(z,j)-leader(0.0,j));
        var width: f32 = abs(s.x-path);
        heat += 0.77*(1.0-smoothstep(0.0,0.00219,width))*(1.0-smoothstep(0.03,0.57,z));
    }
    var fade: f32 = smoothstep(-0.085,0.16,v)*(1.0-smoothstep(0.78,1.0,v));
    return bg+vec3f(0.641,0.733,1.02)*heat*fade*sqrt(pulseLight);
}

fn ridge(limits: vec2f, a: f32, b: f32, edge: f32) -> vec2f {
    var h: f32 = edge-a;
    if (abs(b) < 0.00001) {
        if (h < 0.0) { return vec2f(199.0,-1.0); }
        return limits;
    }
    if (b < 0.0) { return vec2f(max(limits.x,h/b),limits.y); }
    return vec2f(limits.x,min(limits.y,h/b));
}
fn ellipse(o: vec3f, d: vec3f, radii: vec3f) -> vec2f {
    var q: vec3f = o/radii;
    var ray: vec3f = d/radii;
    var b: f32 = dot(ray,ray);
    var t: f32 = -dot(q,ray)/b;
    var nearPos: vec3f = q+t*ray;
    var det: f32 = (1.0-dot(nearPos,nearPos))/b;
    if (det < 0.0) { return vec2f(199.0,-1.0); }
    var h: f32 = sqrt(det);
    return vec2f(t-h,t+h);
}

fn homestead(eye: vec3f, rd: vec3f, t: f32, bg: vec4f) -> vec4f {
    if (rd.x < 0.307*rd.z || rd.y < -0.192 || rd.y > 0.088 || bg.a < 17.0) { return bg; }
    var hit: vec4f = bg;
    var site: vec2f = vec2f(11.34,19.4);
    var base: f32 = fieldData(site).x-0.32;
    var center: vec3f = vec3f(site.x,base,site.y);
    var local: vec3f = eye-center;
    var ep: vec2f = turn(local.xz,-0.087);
    var rp: vec2f = turn(rd.xz,-0.087);
    var o: vec3f = vec3f(ep.x,local.y,ep.y);
    var ray: vec3f = vec3f(rp.x,rd.y,rp.y);
    // Extrude the gambrel profile between the gable walls, including both roof pitches.
    var block: vec2f = vec2f(0.0,199.0);
    for (var i: i32 = 0; i < 2; i++) {
        var side: f32 = 2.0*f32(i)-1.0;
        block = ridge(block,o.x*side,ray.x*side,0.634);
        block = ridge(block,o.z*side,ray.z*side,0.841);
        block = ridge(block,o.x*side*1.47+o.y,ray.x*side*1.47+ray.y,1.72);
        block = ridge(block,o.x*side*0.42+o.y,ray.x*side*0.42+ray.y,1.368);
    }
    if (block.x < block.y && block.x < hit.a) {
        var p: vec3f = o+ray*block.x;
        var rib: f32 = abs(p.x);
        var u: f32 = p.z;
        var gable: bool = abs(p.z) > 0.8407;
        if (gable) { u = p.x; }
        var grain: f32 = noise2(vec2f(43.0*u,14.0*p.y));
        var plank: f32 = abs(fract(13.0*u)-0.52);
        var color: vec3f = vec3f(0.32,0.051,0.026)*(0.11+grain)*(0.21+0.74*smoothstep(0.02,0.17,plank));
        if (gable && ((p.y < 0.75 && rib < 0.31) || (p.y > 0.91 && p.y < 1.16 && rib < 0.116))) {
            color *= 0.094;
            if (abs(p.y-0.71) < 0.03 || abs(rib-0.27) < 0.017 || abs(rib-abs(p.y-0.42)) < 0.014) {
                color += vec3f(0.181,0.089,0.029);
            }
        }
        var line: f32 = min(1.72-1.47*rib,1.368-0.42*rib);
        if (p.y > line-0.052) {
            var seam: f32 = sq(sin(18.0*p.z));
            color = mix(vec3f(0.061,0.032,0.021),vec3f(0.49,0.41,0.34),grain)*(0.56+0.36*seam);
            if (rib < 0.046 || gable) { color += vec3f(0.29,0.21,0.11); }
        } else if (p.y > 0.729 && p.y < 0.792) { color *= 0.16; }
        if (gable) { color *= 0.51; }
        hit = vec4f(color,block.x);
    }
    var silo: vec3f = center+vec3f(1.24,0.0,-0.28);
    var q: vec3f = eye-silo;
    var drum: vec2f = ellipse(q,rd,vec3f(0.272,671.0,0.272));
    drum = ridge(drum,q.y,rd.y,1.481);
    var dome: vec3f = q-vec3f(0.0,1.481,0.0);
    var cap: f32 = ellipse(dome,rd,vec3f(0.272,0.249,0.272)).x;
    var dist: f32 = cap;
    if (drum.x < drum.y) { dist = min(dist,drum.x); }
    if (dist < hit.a) {
        var p: vec3f = q+dist*rd;
        var n: vec3f = normalize(vec3f(p.x,max(0.0,p.y-1.481),p.z));
        var seam: f32 = smoothstep(0.72,0.93,sin(57.0*p.y));
        var side: f32 = sat(n.x*0.81+0.74*n.y+0.58);
        var alloy: vec3f = vec3f(0.221,0.191,0.161)*(0.097+side)*(1.0-0.26*seam);
        alloy += vec3f(1.21,0.794,0.336)*pow(side,7.0);
        if (p.y > 1.48) { alloy *= 0.31+0.35*sq(sin(41.0*n.x)); }
        hit = vec4f(alloy,dist);
    }
    // Sheared crown volumes break up into clumps, with a gust travelling along the row.
    for (var i: i32 = 0; i < 5; i++) {
        var j: f32 = f32(i);
        var id: f32 = hashCell(vec2f(j,2.0));
        var siteTree: vec2f = vec2f(13.36+0.666*j,19.23-0.14*j+0.26*id);
        var level: f32 = fieldData(siteTree).x-0.09;
        var root: vec3f = vec3f(siteTree.x,level,siteTree.y);
        var ro: vec3f = eye-root;
        var sway: f32 = 0.1+0.29*uniforms.wind+0.039*j+0.061*uniforms.wind*sin(t*3.0+j);
        var pos: vec3f = vec3f(ro.x-sway*ro.y,ro.y,ro.z);
        var dir: vec3f = vec3f(rd.x-sway*rd.y,rd.y,rd.z);
        var size: f32 = 0.79+0.59*id;
        var crown: vec3f = pos-vec3f(0.0,1.14*size,0.0);
        var span: vec2f = ellipse(crown,dir,vec3f(0.289,0.94*size,0.27));
        var trunk: vec2f = ellipse(pos,dir,vec3f(0.041,1.12*size,0.046));
        if (trunk.x < hit.a) { hit = vec4f(vec3f(0.031,0.021,0.007),trunk.x); }
        if (span.x >= hit.a) { continue; }
        for (var k: i32 = 0; k < 5; k++) {
            var h: f32 = mix(span.x,span.y,0.11*f32(k));
            var leaf: vec3f = crown+dir*h;
            var density: f32 = fbm(leaf.xy*vec2f(19.1,9.1)+vec2f(leaf.z*19.1,j*8.11));
            var r: f32 = length(leaf/vec3f(0.289,0.94*size,0.27));
            if (r < 0.37+0.97*density && h < hit.a) {
                var n: vec3f = normalize(leaf/vec3f(0.289,0.86,0.27));
                var edge: f32 = sat(n.x*0.71+n.y*0.47+0.29);
                var tree: vec3f = vec3f(0.027,0.037,0.007)*(0.38+1.41*density);
                tree += vec3f(1.04,0.849,0.16)*edge*sq(density)*(0.36+uniforms.sunbreak);
                hit = vec4f(tree,h);
                break;
            }
        }
    }
    if (hit.a < bg.a) {
        hit = vec4f(hit.rgb+vec3f(0.021,0.017,0.014)*(0.44+strike()),hit.a);
    }
    return hit;
}

// Intersect successive planted rows. Undo the common gust before finding the nearest blade.
// Each blade has its own curvature, crease, height and transmission.
fn barley(eye: vec3f, rd: vec3f, t: f32, bg: vec4f) -> vec4f {
    if (rd.y > -0.031) { return bg; }

    var coverage: f32 = 0.0;
    var light: vec3f = vec3f(0.0);
    var depth: f32 = bg.a;
    for (var j: i32 = 0; j < 46; j++) {
        var i: f32 = f32(j);
        var key: f32 = hashCell(vec2f(i,31.0));
        var z: f32 = 0.941+0.098*i+0.078*key+0.00154*i*i;
        var dist: f32 = (z-eye.z)/max(0.19,rd.z);
        if (dist < 0.21) { continue; }
        if (dist > bg.a+0.011) { break; }
        var p: vec3f = eye+rd*dist;
        if (p.y > 1.22) { continue; }
        var y: f32 = p.y-fieldData(p.xz).x-furrow(p.xz);
        var gust: f32 = 0.7*sin(2.0*t-2.34*z+0.79*p.x)+0.24*sin(3.0*t-3.62*p.x+z*2.8);
        var bend: f32 = (0.14+0.56*uniforms.wind+0.46*gust+0.33*(key-0.5))*sq(sat(y*1.13));
        var u: f32 = (p.x-bend)*13.71+71.0*key;
        var aa: f32 = min(0.204,dist*13.0/uniforms.resolution.y);

        for (var v: i32 = -1; v <= 1; v++) {
            var cell: f32 = floor(u)+f32(v);
            var column: i32 = i32(cell)+468;
            if (column < 0 || column >= 1024) { continue; }
            var plant: vec4f = textureLoad(cropTex,vec2i(column,j),0);
            var seed: f32 = plant.x;
            var arc: f32 = plant.y;
            var sun: f32 = plant.w;
            var id: f32 = fract(21.0*arc+seed);
            var height: f32 = plant.z*(0.83+0.109*gust+0.104*key);
            if (height <= 0.013 || y > height || y < 0.0) { continue; }
            var phase: f32 = seed*17.1+0.71*sin(2.0*t+z);
            var h: f32 = y/height;
            var dx: f32 = u-cell-0.5;
            var swept: f32 = (arc-0.37)*1.024*h*h;
            dx -= swept+0.17*(seed-0.5)+0.26*sin(3.6*h+phase)*h;
            var w: f32 = 0.174*sqrt(sat(1.0-h*h))*(0.83+1.41*arc)+0.016;
            var heads: f32 = smoothstep(0.79,0.85,h)*smoothstep(0.53,0.65,seed)*smoothstep(0.45,0.61,id);
            var grain: f32 = sq(cos(h*119.0+sign(dx)*0.83));
            w = mix(w,(0.107+grain*0.109)*sqrt(sat(9.0*(1.0-h))),heads);
            if (abs(dx) > w+aa) { continue; }
            var cover: f32 = (1.0-smoothstep(w-aa,w+aa,abs(dx)))*smoothstep(0.0,0.014,1.0-h);
            var n: f32 = clamp(dx/max(0.0001,w),-1.0,1.0);
            var fold: f32 = 0.24+0.71*sat(n*(arc-0.51)*2.0+0.41);
            var trans: f32 = (0.26+0.81*smoothstep(0.52,0.96,h))*sun;
            var vein: f32 = exp(-16.0*abs(n));
            var leaf: vec3f = mix(vec3f(0.014,0.054,0.009),vec3f(0.201,0.196,0.021),seed);
            var lit: vec3f = leaf*(0.17+0.84*fold+0.53*vein)*(0.191+1.13*h*h+trans);
            lit += vec3f(0.46,0.34,0.091)*trans*(0.53*sq(sq(n))+heads*(0.14+0.91*grain));
            lit *= 0.19+0.69*arc+0.51*id+0.076*gust;
            lit += vec3f(0.031,0.041,0.056)*strike()*h;
            var alpha: f32 = cover*(1.0-coverage);
            light += lit*alpha;
            coverage += alpha;
            depth = min(depth,dist+0.22*(1.0-cover));
        }
        if (coverage > 0.986) { break; }
    }
    return vec4f(light+bg.rgb*(1.0-coverage),depth);
}

fn limb(eye: vec3f, rd: vec3f, begin: vec3f, tip: vec3f) -> vec3f {
    var axis: vec3f = tip-begin;
    var p: vec3f = begin-eye;
    var ortho: vec3f = axis-rd*dot(rd,axis);
    var u: f32 = sat(-dot(ortho,p)/max(0.0000001,dot(ortho,ortho)));
    var q: vec3f = p+u*axis;
    var t: f32 = dot(q,rd);
    var d: vec3f = q-t*rd;
    return vec3f(length(d),u,t);
}

fn awns(eye: vec3f, rd: vec3f, t: f32, background: vec4f) -> vec4f {
    var hit: vec4f = background;
    var light: vec3f = normalize(vec3f(0.91,0.41,0.63));
    var px: f32 = 0.81/uniforms.resolution.y;
    for (var i: i32 = 0; i < 26; i++) {
        var uv: vec2f = rd.xy/rd.z;
        var bounds: vec4f = textureLoad(seedsTex,vec2i(4,i),0);
        if (uv.x < bounds.x || uv.x > bounds.z || uv.y < bounds.y || uv.y > bounds.w) { continue; }
        var root: vec4f = textureLoad(seedsTex,vec2i(0,i),0);
        if (root.w == 0.0 || root.z-eye.z > hit.a+0.33) { continue; }
        var k: f32 = f32(i);
        var mid: vec4f = textureLoad(seedsTex,vec2i(1,i),0);
        var pose: vec4f = textureLoad(seedsTex,vec2i(2,i),0);
        var tip: vec3f = pose.xyz;
        var joint: vec3f = mid.xyz;
        var base: vec3f = root.xyz;
        var b: f32 = mid.w;
        var c: f32 = pose.w;
        for (var j: i32 = 0; j < 2; j++) {
            var endPos: vec3f = joint;
            if (j == 1) { endPos = tip; }
            var stem: vec3f = limb(eye,rd,base,endPos);
            var width: f32 = 0.0086-0.0041*stem.y;
            if (j == 1) { width = 0.0045-0.0011*stem.y; }
            var cover: f32 = 1.0-smoothstep(width,width+stem.z*px,stem.x);
            if (cover > 0.01 && stem.z > 0.11 && stem.z < hit.a) {
                var color: vec3f = vec3f(0.193,0.191,0.023)*(1.16-0.76*sat(stem.x/width));
                hit = vec4f(mix(hit.rgb,color,cover),stem.z);
            }
            base = joint;
        }
        var head: vec3f = textureLoad(seedsTex,vec2i(3,i),0).xyz;
        var axis: vec3f = normalize(head-tip);
        var span: vec3f = limb(eye,rd,tip,head+axis*0.29);
        if (span.x > 0.186 || span.z > hit.a+0.24) { continue; }
        var left: vec3f = normalize(cross(axis,vec3f(0.0,0.0,1.0)));
        var back: vec3f = cross(axis,left);
        for (var j: i32 = 0; j < 19; j++) {
            var m: f32 = f32(j);
            var u: f32 = m/19.0;
            var theta: f32 = m*2.823+0.91*k;
            var outward: vec3f = left*cos(theta)+back*sin(theta);
            var point: vec3f = mix(tip,head,u)+outward*0.014*(1.0-u*0.37);
            var kernel: vec3f = limb(eye,rd,point-axis*0.016,point+axis*0.019+outward*0.006);
            if (kernel.x < 0.021) {
                var local: vec3f = eye-point;
                var q: vec3f = vec3f(dot(local,left),dot(local,back),dot(local,axis));
                var d: vec3f = vec3f(dot(rd,left),dot(rd,back),dot(rd,axis));
                var size: vec3f = vec3f(0.011,0.013,0.029)*(1.0-u*0.42);
                var dist: f32 = ellipse(q,d,size).x;
                if (dist < hit.a && dist > 0.0) {
                    var normal: vec3f = normalize((q+dist*d)/(size*size));
                    var n: vec3f = left*normal.x+back*normal.y+axis*normal.z;
                    var lit: f32 = 0.41+1.41*sat(dot(n,light))+0.21*sq(dot(n,rd));
                    var hull: vec3f = mix(vec3f(0.171,0.18,0.027),vec3f(0.92,0.69,0.179),u*0.56+c*0.36);
                    hit = vec4f(hull*lit*(0.43+0.51*uniforms.sunbreak),dist);
                }
            }
            var needle: vec3f = point+outward*(0.042+0.103*u)+axis*(0.133+0.139*b);
            var hair: vec3f = limb(eye,rd,point,needle);
            if (hair.z < hit.a && hair.z > 0.12) {
                var w: f32 = (1.0-smoothstep(0.0,0.00073+hair.z*px,hair.x))*(1.0-hair.y);
                var glint: vec3f = vec3f(0.694,0.496,0.146)*(0.54+0.42*b);
                hit = vec4f(mix(hit.rgb,glint,0.72*w),hit.a);
            }
        }
    }
    return hit;
}

fn stormAt(uv: vec2f) -> vec3f {
    var xy: vec2f = clamp(uv*vec2f(textureDimensions(stormTex,0))-vec2f(0.5),vec2f(0.0),vec2f(textureDimensions(stormTex,0))-vec2f(1.001));
    var k: vec2i = clamp(vec2i(floor(xy)),vec2i(0),vec2i(textureDimensions(stormTex,0))-vec2i(2));
    var f: vec2f = fract(xy);
    var a: vec3f = textureLoad(stormTex,k,0).rgb;
    var b: vec3f = textureLoad(stormTex,k+vec2i(1,0),0).rgb;
    var c: vec3f = textureLoad(stormTex,k+vec2i(0,1),0).rgb;
    var d: vec3f = textureLoad(stormTex,k+vec2i(1),0).rgb;
    return mix(mix(a,b,f.x),mix(c,d,f.x),f.y);
}

fn draw(uv: vec2f) -> vec4f {
    var eye: vec3f = camera();
    var rd: vec3f = viewRay(uv);
    var t: f32 = fract(uniforms.time)*6.28318531;
    var dist: f32 = fieldHit(eye,rd);
    var rgb: vec3f = vec3f(0.0);
    if (dist < 130.0) {
        rgb = fieldLight(eye+dist*rd,t,dist);
    } else {
        rgb = discharge(rd.xy/rd.z,stormAt(uv));
    }
    var hit: vec4f = vec4f(rgb,dist);
    hit = homestead(eye,rd,t,hit);
    hit = barley(eye,rd,t,hit);
    hit = awns(eye,rd,t,hit);
    return hit;
}

@fragment
fn main(@location(0) uv: vec2f) -> @location(0) vec4f {
    return draw(vec2f(uv.x,1.0-uv.y));
}
