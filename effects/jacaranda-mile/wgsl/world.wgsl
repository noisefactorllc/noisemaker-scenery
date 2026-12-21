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
@group(0) @binding(3) var mirrorTex: texture_2d<f32>;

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

// Blend the two ends of the avenue before the origin is recycled.
fn grainAt(p: vec2f, f: f32) -> f32 {
    var q: vec2f = vec2f(p.x,40.0*fract(p.y/40.0));
    var a: f32 = noise2(q*f);
    if (q.y < 35.0) { return a; }
    return mix(a,noise2((q-vec2f(0.0,40.0))*f),smoothstep(35.0,40.0,q.y));
}
fn dapples(p: vec3f) -> f32 {
    var s: vec2f = p.xz+sun().xz*((5.57-p.y)/sun().y);
    s += uniforms.breeze*vec2f(0.171*cos(season()*3.0+0.12*s.x),0.089*sin(season()*4.0));
    var m: f32 = grainAt(s,0.657);
    var n: f32 = grainAt(s,1.71);
    var k: f32 = grainAt(s,7.73);
    return smoothstep(0.473,0.613,0.359*m+0.323*n+0.263*k+0.077*grainAt(s,15.73));
}
fn bands(d: f32, r: f32, aa: f32) -> f32 {
    return 1.0-smoothstep(max(0.0,r-aa),r+aa,abs(d));
}
// Shadows lock to the foot of each trunk and lamp, including at the loop join.
fn rootShadow(p: vec3f) -> f32 {
    var side: f32 = 2.0*step(street(p.z),p.x)-1.0;
    var n: f32 = floor((p.z-9.73-0.761*side)/10.0+0.5);
    var id: f32 = 8.0*fract(n*0.25)+step(0.0,side);
    var z: f32 = 9.73+10.0*n+side*0.761+1.317*(hashCell(vec2f(id,11.0))-0.5);
    var x: f32 = street(z)+side*(4.811+0.31*hashCell(vec2f(id,3.0)));
    var s: vec2f = p.xz-vec2f(x,z);
    var a: f32 = bell(1.231*length(s));
    var shadow: vec2f = s+sun().xz*clamp(-dot(s,sun().xz),0.0,4.0);
    var b: f32 = bell(length(shadow)*1.211);
    var lz: f32 = 4.88+1.761*side;
    var dz: f32 = center(p.z-lz,10.0);
    var dx: f32 = p.x-street(p.z-dz)-side*4.27;
    var c: f32 = bell(3.31*length(vec2f(dx,dz)));
    return 1.0-sat(0.91*a+0.57*b+0.97*c);
}
// Periodic, staggered debris layers. Keep each folded petal inside its cell.
// Blend subpixel petals into the local mean coverage along the avenue.
fn fallen(p: vec2f, density: f32, pixel: f32, f: f32, layer: f32) -> vec4f {
    var q: vec2f = p*f+vec2f(3.61,5.17)*layer;
    q.x += 0.5*floor(q.y);
    var id: vec2f = floor(q);
    id.x -= 0.5*id.y;
    id.y = floor(id.y)-40.0*f*floor(id.y/(40.0*f));
    var a: f32 = hashCell(id+vec2f(51.0,91.0));
    var b: f32 = hashCell(id);
    var c: vec2f = fract(q)-vec2f(0.5)+0.221*(vec2f(a,b)-vec2f(0.5));
    var st: vec2f = turn(c,51.39*b+17.13*layer);
    var lobe: f32 = 0.061*sin(st.x*11.0);
    st.y = 1.41*(st.y+0.51*lobe+0.511*st.x*st.x);
    var d: f32 = length(st);
    var width: f32 = 0.19+0.169*a;
    var aa: f32 = max(0.011,pixel*f*0.213);
    var cup: f32 = bands(d,width,aa);
    var edge: f32 = smoothstep(0.063,width,d);
    var lit: f32 = sat(0.17+0.41*a+0.67*edge+1.91*st.y);
    var color: vec3f = mix(vec3f(0.046,0.006,0.137),vec3f(0.403,0.129,0.877),lit);
    color += vec3f(0.216,0.109,0.319)*edge*edge;
    var survive: f32 = smoothstep(0.0,0.19,density-hashCell(id+vec2f(137.0,83.0)));
    var coverage: f32 = mix(cup*survive,0.019*density,smoothstep(0.21,0.81,aa));
    return vec4f(color,coverage);
}

fn pave(p: vec3f, ray: vec3f, d: f32, reflected: vec3f) -> vec3f {
    var x: f32 = abs(p.x - street(p.z));
    var pw: f32 = max(0.001, d / uniforms.resolution.y);
    var footprint: f32 = pw / max(0.19, -ray.y);
    var wet: f32 = grainAt(p.xz, 1.391) * 0.48 + grainAt(p.xz, 5.91) * 0.141 + grainAt(p.xz, 0.59) * 0.381;
    var b: f32 = mix(grainAt(p.xz, 61.3), 0.5, smoothstep(0.013, 0.051, footprint));
    var aggregate: f32 = grainAt(p.xz, 21.71);
    var grain: f32 = mix(aggregate, 0.5, smoothstep(0.021, 0.09, footprint));
    var a: f32 = mix(grainAt(p.xz, 153.0), grain, smoothstep(0.005, 0.019, footprint));
    var mottling: f32 = smoothstep(0.311, 0.731, 0.097 * wet + 0.33 * b + 0.581 * a);
    var edge: f32 = smoothstep(2.551, 3.69, x);
    var puddle: f32 = smoothstep(0.63, 0.721, wet + 0.363 * edge) * (0.012+0.988*edge) * uniforms.wetness;
    var soot: f32 = sat(0.193 + 0.319 * mottling + 0.167 * wet);
    var base: vec3f = mix(vec3f(0.036, 0.026, 0.028), vec3f(0.158, 0.148, 0.151), soot);
    var grit: f32 = 0.561 + 0.88 * a;
    if (p.y > 0.05) {
        var blocks: f32 = min(abs(center(p.z, 1.0)), abs(center(x, 0.71)));
        var seam: f32 = bands(blocks, 0.017, pw) * min(1.0, 0.027 / pw);
        base = mix(vec3f(0.401, 0.299, 0.151), vec3f(0.11, 0.091, 0.081), mottling) * grit * (1.0 - 0.87 * seam);
        puddle *= 0.08;
    }
    var curbBank: f32 = bell((x-4.031)*1.137)+0.57*bell((x-5.63)*1.391);
    var driftNoise: f32 = 0.44*wet+0.307*aggregate+0.249*grainAt(p.xz,3.3);
    var bank: f32 = sat(0.493*curbBank+driftNoise-0.241);
    var mat: f32 = smoothstep(0.833,1.117,bank+0.611*(aggregate-0.51)+0.431*(a-0.57));
    var loadFactor: f32 = smoothstep(0.241,0.691,bank);
    var flake: vec4f = fallen(p.xz,loadFactor,footprint,9.0,0.0);
    var second: vec4f = fallen(p.xz,loadFactor,footprint,17.0,1.0);
    var flakes: f32 = sat(mat+flake.w+second.w)*uniforms.flowers*(0.53+0.69*sat(1.91*loadFactor-0.671));
    var fleece: vec3f = mix(vec3f(0.071,0.011,0.149),vec3f(0.419,0.151,0.917),sat(0.09+0.491*sq(a)+0.39*b));
    var petalCol: vec3f = mix(mix(fleece,flake.rgb,flake.w),second.rgb,second.w);
    var direct: f32 = dapples(p) * uniforms.sunlight * (1.0 - smoothstep(30.0, 54.0, d));
    var fresnel: f32 = pow(1.0 - sat(-ray.y), 3.0);
    var color: vec3f = mix(base, petalCol, flakes);
    var diffuse: vec3f = vec3f(0.32, 0.34, 0.56) + vec3f(4.691, 3.131, 1.971) * direct;
    var shine: f32 = bell((ray.x + 0.22) * 6.8) * bell((ray.y + 0.27) * 3.5);
    var chroma: f32 = 0.291 + 0.79 * fresnel;
    var gloss: f32 = (0.417 + 0.69 * a) * (0.239+0.591*mottling) * (0.34 + 0.64 * uniforms.wetness);
    var spec: vec3f = vec3f(1.733, 1.237, 0.791) * direct * gloss * (shine + 0.134) * (1.0 - flakes*0.83);
    color = color * diffuse + spec + vec3f(0.042, 0.046, 0.135) * uniforms.wetness * fresnel;
    color = mix(color, reflected * reflected / (reflected+vec3f(0.137,0.171,0.191)) * chroma, puddle * (1.0 - 0.85 * flakes));
    color *= 1.0 - 0.68 * bell((x - 3.81) * 9.1);
    var s: f32 = abs(x - 0.83);
    var groove: f32 = bands(s, 0.071, pw);
    var track: f32 = bands(s, 0.032, pw);
    var line: f32 = bands(s - 0.023, 0.0055, pw) * min(1.0, 0.011 / pw);
    var bright: f32 = smoothstep(0.18, 0.78, grainAt(vec2f(x * 11.0, p.z), 0.71));
    var gold: f32 = 0.183 + 0.931 * direct + bright * 0.88;
    var railBody: vec3f = vec3f(0.68, 0.34, 0.12) * gold * (0.32 + 1.15 * shine) + vec3f(0.08, 0.06, 0.07) * grit;
    color = mix(color, color * 0.20, groove);
    color = mix(color, railBody, track) + line * vec3f(2.85, 1.65, 0.58) * gold * (0.31 + 0.85 * shine);
    return color * rootShadow(p);
}

fn ground(eye: vec3f, ray: vec3f, bg: vec4f, reflected: vec3f) -> vec4f {
    if (ray.y>=-0.006) { return bg; }
    var d: f32 = -eye.y/ray.y;
    var p: vec3f = eye+ray*d;
    var h: f32 = (0.159-eye.y)/ray.y;
    var q: vec3f = eye+ray*h;
    if (abs(q.x-street(q.z)) > 3.81) {
        d = h;
        p = q;
    } else if (abs(p.x-street(p.z)) > 3.81) {
        for (var i: i32 = 0; i < 7; i++) {
            var mid: f32 = (d+h)*0.5;
            var t: vec3f = eye+ray*mid;
            if (abs(t.x-street(t.z)) > 3.81) { d = mid; } else { h = mid; }
        }
        if (d > bg.a) { return bg; }
        p = eye+ray*d;
        var join: f32 = bands(center(p.z,0.8),0.013,d/uniforms.resolution.y);
        var level: f32 = smoothstep(0.0,0.161,p.y);
        var stone: vec3f = vec3f(0.241,0.187,0.171)*(0.39+0.931*level)*(0.39+mix(grainAt(vec2f(p.y,p.z),57.11),0.5,smoothstep(6.0,20.0,d)));
        return vec4f(stone*(0.39+1.51*dapples(p))*(1.0-0.73*join),d);
    }
    if (d > bg.a) { return bg; }
    return vec4f(pave(p,ray,d,reflected),d);
}

fn masonry(p: vec2f, side: f32, pw: f32) -> vec3f {
    var tile: vec2f = vec2f(0.371, 0.141);
    var q: vec2f = p / tile;
    q.x += 0.5 * floor(q.y);
    var bond: vec2f = abs(fract(q) - vec2f(0.5)) * tile;
    var seam: f32 = min(0.5 * tile.x - bond.x, 0.5 * tile.y - bond.y) + 0.007 * noise2(p * 39.11);
    var value: f32 = hashCell(floor(q));
    var sandstone: vec3f = vec3f(0.64, 0.44, 0.22);
    var redBrick: vec3f = vec3f(0.46, 0.14, 0.055);
    var tileCol: vec3f = mix(sandstone, redBrick, sat(side));
    tileCol *= (0.56 + 0.56 * value) * (0.54 + 0.84 * noise2(p * 17.61));
    var mortar: vec3f = mix(vec3f(0.36, 0.28, 0.19), vec3f(0.28, 0.24, 0.21), sat(side));
    return mix(tileCol, mortar, bands(seam, 0.007, pw) * min(1.0, 0.013 / pw));
}

fn house(zy: vec2f, side: f32, aa: f32) -> vec3f {
    var u: f32 = abs(center(zy.x,2.5));
    var v: f32 = center(zy.y-2.31,3.917);
    if (zy.y<1.017) { return masonry(zy*0.411,side,aa); }
    var bay: f32 = 16.0*fract(floor(zy.x/2.5+0.5)/16.0);
    var hue: f32 = hashCell(vec2f(bay,side));
    var c: vec3f = masonry(zy,side,aa);
    var arch: f32 = length(vec2f(u,max(0.0,v-0.53)));
    var bottom: f32 = -0.89;
    var door: bool = (zy.y<3.71 && fract(bay/4.0)<0.211);
    if (door) { bottom = -1.243; }
    var radius: f32 = max(arch,-v+bottom+0.69);
    if (radius < 0.89) {
        var trim: f32 = 0.57+0.29*cos(54.0*radius)+0.11*noise2(41.0*zy);
        c = vec3f(0.891,0.691,0.451)*trim;
        if (radius < 0.671) {
            var mullion: f32 = max(bands(center(v-0.43,0.63),0.027,aa),bands(u,0.031,aa));
            c = mix(vec3f(0.017,0.023,0.041),vec3f(0.181,0.231,0.271),sq(noise2(zy*3.17)));
            c += vec3f(0.971,0.371,0.113)*uniforms.lamps*pow(hue,7.0);
            c = mix(c,vec3f(0.41,0.29,0.173),mullion);
            if (door && v<0.61) {
                var panel: vec2f = abs(vec2f(u-0.297,center(v-0.07,0.91)));
                var frame: f32 = max(panel.x*2.0,panel.y);
                c = mix(vec3f(0.011,0.071,0.057),vec3f(0.231,0.019,0.011),step(0.51,hue));
                c *= 0.81+0.47*cos(frame*37.0);
            }
            c *= 0.171+0.711*smoothstep(0.0,0.37,0.671-radius);
        }
    }
    c *= 0.31+0.79*smoothstep(0.0,0.711,1.67-v);
    return c;
}

// Intersect the tread, riser and cheek of each sandstone step independently.
// Along a flight this short a ray can meet at most one entrance per tread.
fn stoops(eye: vec3f, ray: vec3f, houseHit: vec4f) -> vec4f {
    if (abs(ray.x)<0.117 || ray.y>0.051 || ray.z<0.011) { return houseHit; }
    var side: f32 = sign(ray.x);
    var bg: vec4f = houseHit;
    var run: f32 = 0.319;
    var rise: f32 = 0.133;
    var start: f32 = (6.839-eye.x*side)/abs(ray.x);
    var dw: f32 = run/abs(ray.x);
    var zEye: f32 = eye.z+side*0.87;
    for (var j: i32 = 0; j<9; j++) {
        var low: f32 = start+f32(j)*dw;
        if (low>=bg.a || low>37.0) { break; }
        var high: f32 = low+dw;
        var z: f32 = center(zEye+(low+high)*0.5*ray.z,10.0);
        var front: f32 = (low+high)*0.5+(-0.957-z)/ray.z;
        var back: f32 = front+1.914/ray.z;
        var y: f32 = 0.159+rise*(1.0+f32(j));
        var tread: f32 = (y-eye.y)/min(ray.y,-0.0001);
        var nearD: f32 = max(max(low,front),tread);
        if (nearD>=min(min(back,high),bg.a) || eye.y+nearD*ray.y>y+0.00003) { continue; }
        var p: vec3f = eye+ray*nearD;
        var q: vec2f = vec2f(p.x+p.y,center(p.z+side*0.87,10.0));
        var grain: f32 = 0.48+0.29*noise2(q*5.711)+0.47*noise2(q*51.117);
        var seam: f32 = bands(y-p.y,0.017,nearD/uniforms.resolution.y);
        var stone: vec3f = vec3f(0.311,0.171,0.107);
        if (nearD==tread) { stone = vec3f(0.631,0.441,0.311); }
        else if (nearD==front) { stone = vec3f(0.179,0.093,0.059); }
        else { stone *= 0.51+seam; }
        stone *= vec3f(0.41,0.471,0.71)+vec3f(2.17,1.47,0.71)*uniforms.sunlight*dapples(p);
        var fade: f32 = 1.0-smoothstep(27.0,37.0,nearD);
        bg = mix(bg,vec4f(stone*grain,nearD),fade);
        break;
    }
    return bg;
}
// Clumps of leaves grow through the iron fence. Work in the front
// strip of each bed, tracing the depth of each individual shrub.
fn garden(eye: vec3f, ray: vec3f, side: f32, backdrop: vec4f) -> vec4f {
    var mid: f32 = (side*7.941-eye.x)/ray.x;
    var halfD: f32 = 0.637/abs(ray.x);
    if (mid-halfD>=backdrop.w || mid-halfD>51.0 || eye.y+(mid-halfD)*ray.y>3.01) { return backdrop; }
    var fg: vec4f = backdrop;
    var z: f32 = eye.z+side*0.87;
    var row: f32 = floor((z+ray.z*(mid-halfD)-0.71)*1.2);
    var n: vec3f = vec3f(0.0);
    var local: vec3f = vec3f(0.0);
    var tint: f32 = 0.0;
    for (var k: i32 = 0; k < 20; k++) {
        var label: f32 = row+f32(k);
        var anchor: f32 = (label+0.5)/1.2;
        if (anchor-z>ray.z*(mid+halfD)+0.93) { break; }
        if (abs(center(anchor,10.0))<1.0) { continue; }
        var id: f32 = 48.0*fract(label/48.0);
        var seed: vec2f = vec2f(floor(id+0.5),side);
        var f: f32 = hashCell(seed);
        var g: f32 = hashCell(seed+vec2f(31.0,3.0));
        var crown: vec3f = vec3f(side*(7.893+0.13*g)-eye.x,1.289+0.373*f-eye.y,anchor-z);
        var axes: vec3f = vec3f(1.917,0.861+0.41*g,1.479);
        var hit: vec4f = panicle(ray*axes,crown*axes,1.01,seed,vec4f(0.0,0.0,0.0,fg.w));
        if (hit.w>=fg.w) { continue; }
        fg.w = hit.w;
        n = normalize(hit.xyz*axes);
        local = hit.xyz;
        tint = f;
    }
    if (fg.w >= backdrop.w) { return backdrop; }
    var p: vec3f = eye+ray*fg.w;
    var bed: vec2f = local.zy+vec2f(0.71,0.39)*local.x;
    var leaf: f32 = noise2(bed*vec2f(11.21,19.13));
    var spray: f32 = noise2(bed*5.13);
    var edge: f32 = noise2(bed*41.717);
    var l: f32 = sat(0.19+0.57*n.y+0.531*dot(n,sun())+0.37*(edge-0.391));
    var sunlit: f32 = dapples(p)*uniforms.sunlight;
    var light: f32 = 0.531*leaf+0.431*edge+0.211*spray;
    var c: vec3f = mix(vec3f(0.0071,0.0231,0.0131),vec3f(0.29,0.443,0.039),sq(sat(light)));
    var clustered: f32 = smoothstep(0.647,0.74,0.71*spray+0.29*tint);
    var floret: f32 = smoothstep(0.521,0.811,edge)*clustered;
    c = mix(c,vec3f(0.53,0.149,1.179)*(1.171+leaf),floret);
    c *= vec3f(0.15,0.19,0.25)+vec3f(2.671,1.89,1.191)*(0.49+sunlit)*l;
    c += vec3f(0.541,0.291,0.041)*pow(sat(light),11.0)*l;
    return mix(backdrop,vec4f(c,fg.w),1.0-smoothstep(39.0,51.0,fg.w));
}

fn terrace(eye: vec3f, ray: vec3f, bg: vec4f) -> vec4f {
    if (abs(ray.x)<0.07) { return bg; }
    var side: f32 = sign(ray.x);
    var seen: vec4f = bg;
    for (var layer: i32 = 0; layer<4; layer++) {
        var x: f32 = 9.71;
        if (layer == 1) { x = 8.45; }
        if (layer == 2) {
            seen = garden(eye,ray,side,seen);
            continue;
        }
        if (layer == 3) { x = 7.03; }
        var d: f32 = (x*side-eye.x)/ray.x;
        if (d>=seen.a || d>71.0) { continue; }
        var p: vec3f = eye+ray*d;
        // Meet at the dividing pier, away from the cut glass and panel paint.
        var z: f32 = 40.0*fract((p.z+side*0.87+1.25)/40.0)-1.25;
        var aa: f32 = max(0.002,d/uniforms.resolution.y);
        var zy: vec2f = vec2f(z,p.y);
        var col: f32 = abs(center(z-1.25,2.5));
        var gate: f32 = abs(center(z,10.0));
        var v: f32 = center(p.y-4.311,3.917);
        if (p.y<2.311) { v = p.y-4.311; }
        var cv: f32 = abs(v);
        var c: vec3f = vec3f(0.0);
        var opacity: f32 = 1.0;
        if (layer==0) {
            if (p.y>8.23) { continue; }
            c = house(zy,side,aa)*(0.51+0.36*smoothstep(0.0,1.791,-v));
        } else if (layer==1) {
            if (p.y>8.37) { continue; }
            var post: f32 = bands(col,0.059+0.093*bell((cv-0.39)*7.7),aa);
            var cornice: f32 = bands(v,0.143,aa);
            var rail: f32 = max(bands(v-0.913,0.039,aa),bands(v-0.211,0.027,aa));
            var rod: f32 = bands(center(z,0.25),0.013,aa);
            var stem: f32 = center(z+0.125,0.25);
            var arch: f32 = abs(stem)-0.071*cos(11.41*(v-0.491));
            var curl: f32 = bands(arch,0.011,aa);
            var ring: f32 = length(vec2f(center(z+0.125,0.25),center(v,0.297)));
            var scroll: f32 = bands(ring-0.089,0.012,aa);
            var lace: f32 = max(rod,max(scroll,curl))*bands(v-0.49,0.41,aa);
            var hem: f32 = 0.247+0.071*cos(31.416*z)+0.291*bell(col*4.13);
            var frieze: f32 = max(max(scroll,curl),rod)*bands(v+0.149,hem,aa);
            opacity = max(max(post,cornice),max(rail,max(lace,frieze)));
            c = vec3f(0.93,0.811,0.711)*(0.79+0.171*cos(col*53.1)+0.151*sin(v*37.7));
            c *= 1.0-0.67*bands(v+0.073,0.031,aa);
            c *= 1.0-0.61*bands(v+0.191,0.017,aa);
            if (cv < 0.17) { c *= vec3f(0.61,0.49,0.33); }
        } else {
            if (gate<0.91 || p.y>2.131) { continue; }
            var column: f32 = bands(col,0.17,aa);
            if (p.y < 0.917+0.51*column) {
                c = masonry(zy*0.47,side,aa)*vec3f(1.19,1.571,1.93);
                var moss: f32 = noise2(zy*vec2f(3.71,0.931));
                c *= (0.39+0.817*noise2(zy*51.31))*(0.57+0.911*moss);
                c *= 1.0-0.41*bell((col-0.179)*37.0)*column;
                c *= 0.59+0.831*bands(p.y-0.861,0.041,aa);
            } else {
                var tip: f32 = 0.019+0.041*bell((p.y-1.87)*13.0);
                opacity = max(bands(center(z,0.25),tip,aa),max(bands(p.y-1.73,0.039,aa),bands(p.y-1.19,0.027,aa)));
                opacity *= 1.0-smoothstep(1.811,2.131,p.y);
                c = vec3f(0.013,0.013,0.017)+vec3f(0.079,0.049,0.021)*bands(p.y-1.761,0.017,aa);
            }
        }
        if (opacity<0.01) { continue; }
        var light: f32 = 0.357+0.73*dapples(p);
        c *= vec3f(0.251,0.261,0.419)+vec3f(2.11,1.371,0.681)*light*uniforms.sunlight*(0.67+0.17*side);
        opacity *= 1.0-smoothstep(51.0,71.0,d);
        seen = mix(seen,vec4f(c,d),opacity);
    }
    return seen;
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

// Continue past the individual limb detail with a simpler second stand.
// Reuse the trunk anchors so a bend in the rails leads into the same street.
fn farGrove(ray: vec3f, bg: vec4f) -> vec4f {
    if (bg.w<47.0 || ray.z<0.91 || ray.y>0.209 || ray.y< -0.053 || abs(ray.x)>0.219) { return bg; }
    var scene: vec4f = bg;
    for (var t: i32 = 0; t<16; t++) {
        var tree: i32 = t%8;
        var side: f32 = 2.0*f32(t%2)-1.0;
        var base: vec3f = textureLoad(woodTex,vec2i(0,tree*2),0).xyz;
        base.z = 47.0+40.0*fract((base.z-47.0)/40.0)+40.0*f32(t/8);
        if (base.z>113.0 || base.z-4.0>scene.w) { continue; }
        var cover: f32 = smoothstep(47.0,58.0,base.z)*(1.0-smoothstep(97.0,113.0,base.z));
        var seed: f32 = hashCell(vec2f(f32(tree),73.0));
        var bough: vec3f = vec3f(-side*(0.431+0.67*seed),3.37+seed,0.23);
        var branch: vec3f = base+bough;
        var arch: vec3f = vec3f(-side*(3.47+1.61*seed),1.81+seed,0.57);
        var trunkD: f32 = limb(ray,base,bough,0.571,0.337,scene.w).x;
        trunkD = limb(ray,branch,arch,0.337,0.077,trunkD).x;
        trunkD = limb(ray,branch,vec3f(side*1.77,2.17,-0.77),0.27,0.091,trunkD).x;
        if (trunkD<scene.w) {
            var g: f32 = 0.791+0.61*seed;
            scene = mix(scene,vec4f(vec3f(0.107,0.053,0.047)*g,trunkD),cover);
        }
        var centerB: vec3f = branch+0.79*arch;
        var scale: vec3f = vec3f(0.77,1.339,0.73);
        var dir: vec3f = ray*scale;
        var tile: vec2f = vec2f(13.37*side,seed*93.0);
        var hit: vec4f = panicle(dir,centerB*scale,2.471+0.31*seed,tile,vec4f(0.0,0.0,0.0,scene.w));
        hit = panicle(dir,(branch+vec3f(1.951*side,2.31,0.631))*scale,2.61,tile+vec2f(11.0),hit);
        if (hit.w<scene.w) {
            var sunlit: f32 = sat(dot(sun(),normalize(hit.xyz*scale))*0.61+0.39);
            var light: f32 = noise2(hit.xy*14.31+tile)*0.63+0.61*sunlit;
            var flowersFar: vec3f = mix(vec3f(0.151,0.063,0.317),vec3f(0.951,0.551,1.091),light);
            scene = mix(scene,vec4f(flowersFar,hit.w),cover);
        }
    }
    return scene;
}

fn avenueVista(srcRgb: vec3f, dist: f32, ray: vec3f) -> vec3f {
    var d: f32 = length(ray - sun());
    var mist: f32 = 1.0 - exp(-0.0115 * max(0.0, dist - 6.5));
    var goldenHaze: vec3f = vec3f(0.691, 0.51, 0.571) + vec3f(0.38, 0.24, 0.08) * bell(d * 3.8);
    var c: vec3f = mix(srcRgb, goldenHaze, mist * 0.221);
    var y: f32 = ray.y / max(0.01, ray.z);
    if (dist > 36.0 && y < 0.34) {
        // Distant sunlit leafy hillside dotted with pastel terrace roofs & distant jacaranda domes.
        var hill: f32 = 0.199+0.029*sin(9.2*ray.x+0.41)+0.051*fbm(vec2f(ray.x*22.0,4.71))+0.019*noise2(vec2f(ray.x*171.0,8.31));
        var foliage: f32 = fbm(vec2f(ray.x * 84.0, y * 68.0));
        var bloomPatch: f32 = smoothstep(0.54, 0.76, fbm(vec2f(ray.x * 38.0 + 1.3, y * 34.0)));
        var hillGreen: vec3f = mix(vec3f(0.051, 0.101, 0.089), vec3f(0.57, 0.541, 0.171), foliage);
        var farJacaranda: vec3f = vec3f(0.56, 0.36, 0.86) * (0.65 + 0.55 * foliage);
        var ridge: vec3f = mix(hillGreen, farJacaranda, bloomPatch * 0.91);
        // Subtle sunlit distant villa walls tucked into the hillside.
        var township: vec2f = vec2f(ray.x*67.0,y*144.0);
        var blocks: f32 = hashCell(floor(township));
        var house: vec2f = abs(fract(township)-vec2f(0.5));
        var houses: f32 = step(0.871,blocks)*(1.0-smoothstep(0.31,0.421,max(house.x,house.y+0.31*house.x)));
        ridge = mix(ridge, vec3f(0.92, 0.84, 0.74), houses * 0.93);
        var hillCol: vec3f = mix(goldenHaze, ridge, 0.79+0.191*smoothstep(-0.026, 0.14, y));
        c = mix(c, hillCol, smoothstep(93.0, 111.0, dist) * (1.0 - smoothstep(hill, hill + 0.003, y)));
    }
    c += vec3f(0.44, 0.19, 0.046) * bell(d * 8.9) * uniforms.sunlight;
    return c;
}

fn glimmer(uv: vec2f, eye: vec3f, ray: vec3f) -> vec3f {
    var offset: vec2f = vec2f(0.0);
    if (ray.y < -0.017) {
        var p: vec2f = eye.xz-ray.xz*(eye.y/ray.y);
        offset = vec2f(grainAt(p,57.0),grainAt(p,21.0))-vec2f(0.5);
    }
    var size: vec2i = vec2i(textureDimensions(mirrorTex,0));
    var p: vec2f = clamp(uv*vec2f(size)-vec2f(0.5)+offset*vec2f(1.1,3.1),vec2f(0.0),vec2f(size)-vec2f(1.01));
    var v: vec2i = vec2i(floor(p));
    var f: vec2f = fract(p);
    return mix(mix(textureLoad(mirrorTex,v,0).rgb,textureLoad(mirrorTex,v+vec2i(1,0),0).rgb,f.x),
               mix(textureLoad(mirrorTex,v+vec2i(0,1),0).rgb,textureLoad(mirrorTex,v+vec2i(1),0).rgb,f.x),f.y);
}
fn draw(uv: vec2f) -> vec4f {
    var eye: vec3f = camera();
    var ray: vec3f = viewRay(uv);
    var bg: vec4f = vec4f(sky(ray),111.0);
    bg = canopy(ray,bg,0);
    if (abs(ray.x)*bg.a+abs(eye.x)>6.81) { bg = stoops(eye,ray,terrace(eye,ray,bg)); }
    if (ray.y < -0.006 && eye.y+ray.y*bg.a<=0.159) {
        bg = ground(eye,ray,bg,glimmer(uv,eye,ray));
    }
    var src: vec4f = lanterns(eye,ray,bg);
    src = farGrove(ray,src);
    return vec4f(avenueVista(src.rgb,src.a,ray),src.a);
}

@fragment
fn main(@location(0) uv: vec2f) -> @location(0) vec4f {
    return draw(vec2f(uv.x,1.0-uv.y));
}
