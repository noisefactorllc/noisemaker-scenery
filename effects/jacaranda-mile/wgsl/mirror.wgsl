// SPDX-FileCopyrightText: 2026 Noise Factor LLC
// SPDX-License-Identifier: MIT

struct Uniforms {
    resolution: vec2f,
    time: f32,
    travel: f32,
    approach: f32,
    altitude: f32,
    flowers: f32,
    breeze: f32,
    sunlight: f32,
    petals: f32,
    wetness: f32,
    lamps: f32,
}
@group(0) @binding(0) var<uniform> uniforms: Uniforms;
@group(0) @binding(1) var woodTex: texture_2d<f32>;
@group(0) @binding(2) var binsTex: texture_2d<f32>;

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

fn season() -> f32 { return 6.28318530718*fract(uniforms.time); }
fn bell(x: f32) -> f32 { return exp(-x*x); }
fn center(z: f32, size: f32) -> f32 { return size*(fract(z/size+0.5)-0.5); }
fn street(z: f32) -> f32 {
    var a: f32 = 6.28318530718 * fract(z / 40.0);
    return 0.78 * sin(a - 0.17) + 0.14 * cos(a * 2.0 + 1.271);
}

fn camera() -> vec3f {
    var z: f32 = 40.0*fract(uniforms.travel);
    return vec3f(street(z)-0.711+1.291*(uniforms.approach-0.5),0.974+0.966*uniforms.altitude+0.039*sin(4.0*season()),z);
}
fn viewRay(uv: vec2f) -> vec3f {
    var t: f32 = season();
    var tall: f32 = 1.0-smoothstep(0.67,1.51,uniforms.resolution.x/uniforms.resolution.y);
    var p: vec2f = (uv-vec2f(0.5))*uniforms.resolution/min(uniforms.resolution.y,1.137*uniforms.resolution.x);
    p = turn(p,0.017*sin(2.0*t+0.411));
    var angle: f32 = 0.005*cos(2.0*t)+(street(40.0*fract(uniforms.travel)+18.0)-camera().x)/18.0;
    var yz: vec2f = turn(vec2f(p.y,1.061-0.291*tall),-0.062-0.012*cos(t)-0.071*tall);
    var xz: vec2f = turn(vec2f(p.x,yz.y),-angle);
    return normalize(vec3f(xz.x,yz.x,xz.y));
}
fn sun() -> vec3f { return normalize(vec3f(-0.319,0.424,1.0)); }

fn shadeTrunk(p: vec3f, n: vec3f, axis: vec3f, ray: vec3f) -> vec3f {
    var t: vec3f = normalize(cross(axis,vec3f(0.271,0.211,0.837)));
    var b: vec3f = cross(t,axis);
    var s: f32 = dot(p,axis);
    var a: f32 = dot(t,p)+0.39*dot(b,p)+0.073*dot(b,n);
    a += 0.106*noise2(vec2f(a*5.0,s*1.63))+0.039*sin(s*5.31+7.1*a);
    var st: vec2f = vec2f(a,s);
    var groove: f32 = fbm(st*vec2f(41.11,6.93));
    var hair: f32 = noise2(st*vec2f(211.17,21.71));
    var ridges: f32 = sat(0.61*groove+0.41*hair+0.11*noise2(p.xz*127.1));
    var cleft: f32 = smoothstep(0.31,0.65,0.81*groove+0.19*hair);
    var fibre: f32 = noise2(vec2f(97.0*a,s*7.531));
    var gnarl: vec3f = normalize(n+t*0.41*(cleft-0.481)+b*0.47*(fibre-0.41));
    var l: f32 = sat(dot(gnarl,sun())+0.61*(hair-0.461)+0.093);
    var rim: f32 = pow(1.0-sat(dot(-ray,n)),3.0);
    var bark: vec3f = mix(vec3f(0.017,0.011,0.019),vec3f(0.266,0.157,0.087),smoothstep(0.29,0.747,ridges));
    var shade: vec3f = vec3f(0.703,0.719,0.901)*(0.791+0.31*n.y);
    var highlight: vec3f = vec3f(3.719,2.313,1.317)*l*(0.19+0.81*smoothstep(0.27,0.61,groove));
    return bark*(shade+highlight)*(0.281+0.976*cleft)+vec3f(0.371,0.171,0.071)*rim*l;
}
fn clusters(p: vec3f, n: vec3f, ray: vec3f, id: f32, depth: f32) -> vec3f {
    var uv: vec2f = p.xy + p.z * vec2f(-0.311, -0.71);
    var layer: vec2f = p.zy + p.x * vec2f(0.391, 0.781);
    var spray: f32 = 0.56 * fbm(uv * 7.2) + 0.44 * fbm(layer * 6.0);
    var petal: f32 = 0.46 * noise2(uv * 82.0) + 0.54 * noise2(layer * 58.0);
    var floret: f32 = noise2(uv * 165.0 + vec2f(3.1 * spray));
    var moss: f32 = noise2(uv * 2.55);
    var sunAlign: f32 = sat(dot(ray, sun()));
    var key: f32 = sat(dot(sun(), n) + 0.30 + 0.68 * (petal - 0.46));
    var hot: f32 = bell(3.3 * length(ray - sun()));
    var deepPlum: vec3f = vec3f(0.071, 0.023, 0.179);
    var richViolet: vec3f = vec3f(0.47, 0.159, 0.891);
    var brightLilac: vec3f = vec3f(0.86, 0.54, 1.24);
    var k: f32 = smoothstep(0.32, 0.78, 0.48 * spray + 0.32 * petal + 0.20 * floret);
    var c: vec3f = mix(deepPlum, richViolet, smoothstep(0.0, 0.58, k));
    c = mix(c, brightLilac, smoothstep(0.45, 1.0, k));
    var sunLeafZone: f32 = smoothstep(0.867, 0.981, sunAlign) * smoothstep(0.441, 0.63, moss + 0.29 * hashCell(vec2f(id, 11.0)));
    var sparseTwig: f32 = smoothstep(0.84, 0.94, 0.62 * hashCell(vec2f(id, 11.0)) + 0.45 * moss);
    var green: f32 = sat(sunLeafZone*1.17+sparseTwig*0.41)*(1.0-smoothstep(6.391,14.71,depth));
    green *= 1.0-smoothstep(-0.19,0.11,ray.x);
    var leafCol: vec3f = mix(vec3f(0.032, 0.072, 0.014), vec3f(0.431, 0.529, 0.037), k);
    c = mix(c, leafCol, green);
    var hole: f32 = smoothstep(0.34, 0.60, spray);
    var f: f32 = 0.357+0.131*n.y+0.28*petal+0.27*sq(1.0-sat(dot(-ray,n)));
    var sunlit: vec3f = vec3f(2.85, 1.74, 1.48) * key * (0.16 + 0.74 * hole);
    var scatter: vec3f = vec3f(0.44, 0.24, 0.86) * hole * petal * (1.0 - 0.78 * green);
    var glint: vec3f = vec3f(2.65, 1.18, 0.54) * hot * sq(petal) * hole;
    glint += leafCol*(vec3f(1.761,1.517,0.41)*green*bell(3.13*length(ray-sun())));
    return c * (vec3f(0.71, 0.73, 1.231) * f + sunlit) + scatter + glint;
}

// Ray entry into the envelope of the linearly varying radius.
// Use the closest station on the ray as the origin for the quadratic
// to preserve the silhouette of fine limbs in the distance.
fn limb(ray: vec3f, a: vec3f, axis: vec3f, base: f32, tip: f32, limit: f32) -> vec2f {
    var t: f32 = dot(ray,a);
    var k: f32 = dot(ray,axis);
    var p: vec3f = a-ray*t;
    var q: vec3f = axis-ray*k;
    var h: f32 = base*base-dot(p,p);
    var endH: f32 = tip*tip-dot(p+q,p+q);
    var best: vec2f = vec2f(limit,0.0);
    if (h>0.0 && t>0.0) { best.x = min(best.x,t-sqrt(h)); }
    if (endH>0.0 && t+k>0.0 && t+k-sqrt(endH)<best.x) { best = vec2f(t+k-sqrt(endH),1.0); }
    var dr: f32 = tip-base;
    var b: f32 = base*dr-dot(p,q);
    var c: f32 = dot(q,q)-dr*dr;
    if (h<=0.0 && endH<=0.0) {
        if (b<=0.0 || b>=c) { return best; }
        var middle: f32 = b/c;
        var nearestAxis: vec3f = p+middle*q;
        var r: f32 = base+middle*dr;
        if (dot(nearestAxis,nearestAxis)>r*r) { return best; }
    }
    var denom: f32 = dot(axis,axis)-dr*dr;
    var disc: f32 = (b*b+h*c)*denom;
    if (denom>0.000001 && disc>0.0 && (k*b>=0.0 || c!=0.0)) {
        var root: f32 = sqrt(disc);
        var u: f32 = 0.0;
        if (k*b<0.0) { u = (b*k-root)/c; }
        else { u = -(denom*h+b*b)/max(root+k*b,0.0000001); }
        var s: f32 = (b+u*k)/denom;
        if (s>0.0 && s<1.0 && t+u>0.0 && t+u<best.x) { best = vec2f(t+u,s); }
    }
    return best;
}

// Enter a lobe of a blossom spray. The silhouette cuts are evaluated
// on the surface in branch space so they track both the breeze and parallax.
fn panicle(dir: vec3f, origin: vec3f, size: f32, seed: vec2f, hit: vec4f) -> vec4f {
    var invLen: f32 = 1.0/dot(dir,dir);
    var along: f32 = dot(origin,dir)*invLen;
    if (along<0.0 || along-size*sqrt(invLen)>=hit.w) { return hit; }
    var side: vec3f = (dir*along-origin)/size;
    var h: f32 = 1.0-dot(side,side);
    if (h<0.0) { return hit; }
    var delta: f32 = sqrt(h*invLen);
    var depth: f32 = along-size*delta;
    if (depth>=hit.w) { return hit; }
    var n: vec3f = side-dir*delta;
    var plane: vec2f = n.xy+n.z*vec2f(0.687,-0.41);
    var spikes: f32 = noise2(plane*5.33+seed);
    var buds: f32 = noise2((n.zy+0.41*n.xy)*21.37+seed);
    if (h+spikes*0.51+buds*0.611<0.611 || spikes+buds<0.36) { return hit; }
    return vec4f(n,depth);
}

fn canopy(ray: vec3f, bg: vec4f, mirrorEye: i32) -> vec4f {
    if (ray.z <= 0.0) { return bg; }
    var q: vec2f = ray.xy/(abs(ray.xy)+vec2f(ray.z));
    var cell: vec2i = clamp(vec2i(floor((q+vec2f(1.0))*vec2f(28.0,23.0))),vec2i(0),vec2i(55,45));
    cell.y += 46*mirrorEye;
    var dy: f32 = 2.0*camera().y*f32(mirrorEye);
    var nearest: f32 = bg.a;
    var normal: vec3f = vec3f(0.0,1.0,0.0);
    var point: vec3f = vec3f(0.0);
    var tangent: vec3f = vec3f(0.0);
    var leaf: f32 = -1.0;
    for (var i: i32 = 0; i < 16; i++) {
        var words: vec4f = textureLoad(binsTex,cell+vec2i(56*i,0),0);
        if (dot(vec4f(1.0),words)<0.5) { continue; }
        for (var lane: i32 = 0; lane < 4; lane++) {
            var bits: u32 = u32(words[lane]);
            for (var j: i32 = 0; j < 24; j++) {
                if (bits == 0u) { break; }
                var k: i32 = 24*lane+i32(bitcast<u32>(f32(bits & (~bits+1u)))>>23u)-127;
                bits = bits & (bits-1u);
                var a: vec4f = textureLoad(woodTex,vec2i(k,2*i),0);
                var b: vec4f = textureLoad(woodTex,vec2i(k,2*i+1),0);
                a.y += dy;
                b.y += dy;
                var tip: f32 = b.w;
                if (k >= 44 && k<90) { tip = min(0.013,a.w*0.371); }
                var leafAxis: vec3f = b.xyz-a.xyz;
                var axis: vec3f = leafAxis;
                var contact: vec2f = vec2f(nearest,0.0);
                if (k>=44 && k<84) {
                    // The bent joint fits inside the hull of the base and
                    // bloom spheres, so the existing tile mask covers it.
                    var mid: vec4f = textureLoad(woodTex,vec2i(k,33+i),0);
                    mid.y += dy;
                    axis = mid.xyz-a.xyz;
                    contact = limb(ray,a.xyz,axis,a.w,mid.w,nearest);
                    var outer: vec2f = limb(ray,mid.xyz,b.xyz-mid.xyz,mid.w,tip,contact.x);
                    if (outer.x < contact.x) {
                        a = mid;
                        axis = b.xyz-mid.xyz;
                        contact = outer;
                    }
                } else { contact = limb(ray,a.xyz,axis,a.w,tip,nearest); }
                if (contact.x<nearest && contact.x>0.0) {
                    nearest = contact.x;
                    normal = normalize(ray*nearest-(a.xyz+axis*contact.y));
                    point = ray*nearest-a.xyz;
                    if (k<4 || k>=90) {
                        point = ray*nearest-textureLoad(woodTex,vec2i(0,2*i),0).xyz-vec3f(0.0,dy,0.0);
                    }
                    tangent = normalize(axis);
                    if (k<4 || k>=90) { tangent = vec3f(0.0,1.0,0.0); }
                    leaf = -1.0;
                }
                if (k < 44 || k>=90 || b.z-b.w*1.13 > nearest*ray.z) { continue; }
                var radius: f32 = b.w*(0.73+0.391*uniforms.flowers);
                var scale: vec3f = vec3f(1.0,1.171,1.0);
                var v: vec3f = b.xyz*scale;
                var dir: vec3f = ray*scale;
                var u: f32 = dot(v,dir)/dot(dir,dir);
                if (u<0.0 || u-radius>=nearest) { continue; }
                var off: vec3f = u*dir-v;
                if (dot(off,off)>radius*radius) { continue; }
                var seed: vec2f = vec2f(f32(k),f32(i%8));
                var along: vec3f = vec3f(leafAxis.x,0.0,leafAxis.z);
                var axisU: vec3f = along*inverseSqrt(max(0.001,dot(along,along)))*radius;
                var axisV: vec3f = vec3f(axisU.z,0.0,-axisU.x);
                var axisW: vec3f = vec3f(0.0,radius,0.0);
                var hit: vec4f = panicle(dir,v-0.071*axisW,0.611*radius,seed,vec4f(0.0,0.0,0.0,nearest));
                hit = panicle(dir,v+0.511*axisU-0.053*axisW,0.461*radius,seed+vec2f(5.71),hit);
                hit = panicle(dir,v+0.429*axisV+0.21*axisW,0.479*radius,seed+vec2f(13.13),hit);
                hit = panicle(dir,v-0.51*axisV+0.109*axisU,0.417*radius,seed+vec2f(11.39),hit);
                if (hit.w>=nearest) { continue; }
                nearest = hit.w;
                point = ray*nearest-b.xyz;
                normal = normalize(hit.xyz*scale);
                leaf = f32(k+96*(i%8));
            }
        }
    }
    if (nearest >= bg.a) { return bg; }
    var c: vec3f = vec3f(0.0);
    if (leaf < 0.0) {
        c = shadeTrunk(point,normal,tangent,ray);
        var h: f32 = camera().y*(1.0-2.0*f32(mirrorEye))+nearest*ray.y;
        c *= 0.33+0.67*smoothstep(0.091,0.719,h);
    }
    else { c = clusters(point,normal,ray,leaf,nearest); }
    var amount: f32 = 1.0-smoothstep(49.0,62.0,nearest);
    return vec4f(mix(bg.rgb,c,amount),mix(bg.a,nearest,amount));
}

fn sky(ray: vec3f) -> vec3f {
    var d: f32 = length(ray-sun());
    var light: vec3f = vec3f(19.71,8.11,2.471)*bell(d*31.31)+vec3f(3.17,1.17,0.31)*bell(d*6.9);
    var cloud: f32 = smoothstep(0.337,0.617,fbm(ray.xy*17.137));
    var c: vec3f = mix(vec3f(0.241,0.471,0.713),vec3f(1.419,1.39,1.371),cloud);
    c += light*uniforms.sunlight;
    return c;
}

fn bands(d: f32, r: f32, aa: f32) -> f32 {
    return 1.0-smoothstep(max(0.0,r-aa),r+aa,abs(d));
}
fn pedestal(x: f32, h: f32, slope: f32, span: f32, d: f32, bg: vec4f) -> vec4f {
    var u: f32 = 1.0;
    var bevel: f32 = 0.0;
    var radius: f32 = 0.0;
    var a: vec2f = textureLoad(woodTex,vec2i(0,32),0).xy;
    for (var i: i32 = 1; i<16; i++) {
        var b: vec2f = textureLoad(woodTex,vec2i(i,32),0).xy;
        var gradient: f32 = (b.y-a.y)/(b.x-a.x);
        var r: f32 = a.y+gradient*(h-a.x);
        var v: f32 = slope*gradient;
        var den: f32 = 1.0-v*v;
        var disc: f32 = r*r-den*x*x;
        if (disc>=0.0 && (r*v>0.0 || den!=0.0)) {
            var root: f32 = sqrt(disc);
            var t: f32 = 0.0;
            if (r*v>0.0) { t = (x*x-r*r)/(r*v+root); }
            else { t = (r*v-root)/den; }
            var y: f32 = h+slope*t;
            if (y>=a.x-0.0000002 && y<=b.x+0.0000002 && t<u && abs(t)<0.29) {
                u = t;
                bevel = gradient;
                radius = max(0.001,r+v*t);
            }
        }
        a = b;
    }
    // Close both ends, including the view from below the reflected eye.
    if (abs(slope)>0.000001) {
        for (var end: i32 = 0; end<2; end++) {
            var cap: vec2f = textureLoad(woodTex,vec2i(end*15,32),0).xy;
            var t: f32 = (cap.x-h)/slope;
            if (t<u && t*t+x*x<=cap.y*cap.y) {
                u = t;
                bevel = (1.0-2.0*f32(end))*100.0;
                radius = cap.y;
            }
        }
    }
    var depth: f32 = d+u/span;
    if (u>0.29 || depth>=bg.a) { return bg; }
    var h2: f32 = h+u*slope;
    var r: f32 = x/radius;
    var facing: f32 = -u/radius;
    var edge: f32 = clamp(-bevel/sqrt(1.0+bevel*bevel),-1.0,1.0);
    var knobs: f32 = 0.5+0.5*sin(16.0*atan2(r,facing+0.000001));
    var flutes: f32 = smoothstep(0.417,0.466,h2)*(1.0-smoothstep(0.849,0.897,h2));
    var ribs: f32 = 0.39+0.47*flutes*knobs;
    var gloss: f32 = bell((r+0.447+0.17*knobs*flutes)*17.1)+0.453*bell((r-0.767)*31.0);
    var iron: vec3f = vec3f(0.057,0.063,0.089)*(ribs+0.43*abs(r))+vec3f(0.59,0.371,0.149)*gloss;
    iron += max(0.0,edge)*(0.41+0.59*facing)*vec3f(0.391,0.233,0.147);
    iron *= (1.0+min(0.0,edge)*0.81)*(0.211+0.789*smoothstep(0.151,0.271,h2));
    return vec4f(iron,depth);
}

fn lanternProfile(y: f32) -> f32 {
    var body: f32 = 0.067+0.039*bell((y-0.39)*0.97);
    body += 0.111*(1.0-smoothstep(0.83,0.971,y))+0.071*bell(13.1*(y-0.21));
    body += 0.067*bell((y-1.03)*19.0)+0.079*bell((y-3.131)*17.0);
    if (y>3.191) {
        body = 0.171+0.121*sat((y-3.191)/0.57)+0.049*bell((y-3.79)*41.0);
        body *= 1.0-smoothstep(3.791,4.041,y);
        body += 0.043*bell((y-4.039)*19.1);
    }
    return body;
}
fn lanterns(eye: vec3f, ray: vec3f, bg: vec4f) -> vec4f {
    var front: vec4f = bg;
    var cosY: f32 = length(ray.xz);
    var rd: vec2f = ray.xz/max(0.001,cosY);
    for (var j: i32 = 0; j<8; j++) {
        var side: f32 = 2.0*f32(j%2)-1.0;
        var z: f32 = 4.88+10.0*f32(j/2)+1.761*side;
        var pos: vec2f = vec2f(street(z)+4.27*side-eye.x,40.0*fract((z-eye.z+1.0)/40.0)-1.0);
        var along: f32 = dot(rd,pos);
        var crossX: f32 = pos.x*rd.y-pos.y*rd.x;
        if (abs(crossX)>1.11 || along<0.537) { continue; }
        var d: f32 = along/cosY;
        if (d-0.53 > front.a) { continue; }
        var h: f32 = eye.y+ray.y*d;
        if (h>4.77) { continue; }
        if (h<1.59 && abs(crossX)<0.28) {
            var plinth: vec4f = pedestal(crossX,h,ray.y/cosY,cosY,d,front);
            front = mix(front,plinth,1.0-smoothstep(31.0,37.71,d));
        }
        if (h<1.33) { continue; }
        var beam: f32 = uniforms.lamps*bell(3.0*length(vec2f(crossX,h-3.51)));
        var fire: vec3f = vec3f(3.17,1.319,0.271);
        front = vec4f(front.rgb+fire*0.19*beam*(1.0-smoothstep(32.0,37.71,d)),front.a);
        var w: f32 = lanternProfile(h);
        var r: f32 = crossX/max(0.001,w);
        var aa: f32 = 0.79*d/uniforms.resolution.y;
        var occ: f32 = bands(crossX,w,aa);
        if (occ<0.01 || h>4.11) { continue; }
        var facing: f32 = sqrt(max(0.0,1.0-r*r));
        var gloss: f32 = bell((r+0.471)*19.0)+0.47*bell((r-0.73)*31.0);
        var ribs: f32 = 0.31+0.271*pow(abs(sin(r*14.17)),7.0);
        var c: vec3f = vec3f(0.071,0.071,0.091)*(ribs+0.311*abs(r))+vec3f(0.581,0.309,0.119)*gloss;
        if (h>3.247 && h<3.739) {
            var glass: f32 = smoothstep(0.041,0.147,abs(abs(r)-0.481))*smoothstep(0.017,0.159,1.0-abs(r));
            var core: f32 = bell(11.1*(h-3.471))*bell(2.67*r);
            c += glass*(vec3f(0.271,0.161,0.091)*facing+fire*uniforms.lamps*(0.29+core*3.111));
        }
        if (d-w*facing/cosY >= front.a) { continue; }
        var a: f32 = occ*(1.0-smoothstep(31.0,37.71,d));
        front = mix(front,vec4f(c,d-w*facing/cosY),a);
    }
    return front;
}

fn draw(uv: vec2f) -> vec4f {
    var ray: vec3f = viewRay(uv)*vec3f(1.0,-1.0,1.0);
    if (ray.y < 0.0) { return vec4f(0.0); }
    var bg: vec4f = vec4f(sky(ray),111.0);
    return lanterns(camera()*vec3f(1.0,-1.0,1.0),ray,canopy(ray,bg,1));
}

@fragment
fn main(@location(0) uv: vec2f) -> @location(0) vec4f {
    return draw(vec2f(uv.x,1.0-uv.y));
}
