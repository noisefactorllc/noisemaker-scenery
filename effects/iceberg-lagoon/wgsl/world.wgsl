// SPDX-FileCopyrightText: 2026 Noise Factor LLC
// SPDX-License-Identifier: MIT

struct Uniforms {
    resolution: vec2f,
    time: f32,
    travel: f32,
    drift: f32,
    altitude: f32,
    icebergs: f32,
    glacierBlue: f32,
    ripples: f32,
    twilight: f32,
    warmth: f32,
}
@group(0) @binding(0) var<uniform> uniforms: Uniforms;
@group(0) @binding(1) var floeTex: texture_2d<f32>;
@group(0) @binding(2) var groupTex: texture_2d<f32>;
@group(0) @binding(3) var ridgeTex: texture_2d<f32>;
@group(0) @binding(4) var grainTex: texture_2d<f32>;
@group(0) @binding(5) var cloudTex: texture_2d<f32>;
@group(0) @binding(6) var stonesTex: texture_2d<f32>;
@group(0) @binding(7) var mirrorTex: texture_2d<f32>;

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

fn wrapMod(x: f32, m: f32) -> f32 { return x-m*floor(x/m); }
fn bell(x: f32) -> f32 { return exp(-x*x); }
fn phase() -> f32 { return 6.28318530718*fract(uniforms.time); }
fn shore(x: f32) -> f32 {
    var t: f32 = x*0.2617993878;
    return 2.411+0.191*sin(t)+0.139*sin(3.0*t+0.36)+0.085*sin(8.0*t+2.17);
}

fn noise2Z(p: vec2f, repY: f32) -> f32 {
    var i: vec2f = floor(p);
    var f: vec2f = fract(p);
    var u: vec2f = f * f * (vec2f(3.0) - 2.0 * f);
    var y0: f32 = wrapMod(i.y, repY);
    var y1: f32 = wrapMod(i.y + 1.0, repY);
    return mix(
        mix(hashCell(vec2f(i.x, y0)), hashCell(vec2f(i.x + 1.0, y0)), u.x),
        mix(hashCell(vec2f(i.x, y1)), hashCell(vec2f(i.x + 1.0, y1)), u.x),
        u.y
    );
}

fn mineral(p: vec2f) -> vec4f {
    var q: vec2f = abs(fract(p*0.5)*2.0-vec2f(1.0))*574.999;
    var i: vec2i = vec2i(q);
    var f: vec2f = fract(q);
    return mix(mix(textureLoad(grainTex,i,0),textureLoad(grainTex,i+vec2i(1,0),0),f.x),
               mix(textureLoad(grainTex,i+vec2i(0,1),0),textureLoad(grainTex,i+vec2i(1,1),0),f.x),f.y);
}

fn skyLight(ray: vec3f) -> vec3f {
    var az: f32 = atan2(ray.x,max(ray.z,0.00001));
    var q: vec2f = clamp(vec2f(((az+0.479)/2.24+0.5)*1024.0,sqrt(abs(ray.y))*256.0)-vec2f(0.5),vec2f(0.0),vec2f(1022.99,254.99));
    var uv: vec2i = vec2i(q);
    var f: vec2f = fract(q);
    return mix(mix(textureLoad(cloudTex,uv,0).rgb,textureLoad(cloudTex,uv+vec2i(1,0),0).rgb,f.x),
        mix(textureLoad(cloudTex,uv+vec2i(0,1),0).rgb,textureLoad(cloudTex,uv+vec2i(1,1),0).rgb,f.x),f.y);
}

fn massif(p: vec2i) -> vec4f {
    return textureLoad(ridgeTex,clamp(p,vec2i(0),vec2i(1439,111)),0);
}

// Follow a radial cross-section through the moraine, tongue and cirque.
fn valley(ray: vec3f) -> vec3f {
    var col: vec3f = skyLight(ray);
    if (ray.y>0.174) { return col; }
    var az: f32 = atan2(ray.x,max(0.0001,ray.z))+0.479;
    var x: f32 = clamp((az/2.24+0.5)*1440.0-0.5,0.0,1438.99);
    var y: f32 = max(-0.017,ray.y);
    var lastH: f32 = -0.033;
    for (var i: i32 = 0; i<112; i++) {
        var cell: vec2i = vec2i(i32(x),i);
        var a: vec4f = massif(cell);
        var b: vec4f = massif(cell+vec2i(1,0));
        var h: f32 = mix(a.x,b.x,fract(x));
        if (h>=y) {
            var v: f32 = sat((y-lastH)/max(0.00001,h-lastH));
            var data: vec4f = mix(a,b,fract(x));
            var previous: vec4f = mix(massif(cell-vec2i(0,1)),massif(cell+vec2i(1,-1)),fract(x));
            var soil: vec4f = mix(previous,data,v);
            var dz: f32 = h-lastH;
            var dx: f32 = mix(previous.w,b.x-a.x,v);
            var n: vec3f = normalize(vec3f(-dx*531.0,1.0,-dz*94.0));
            var sun: f32 = sat(dot(n,normalize(vec3f(-1.0,0.51,-0.16))));
            var snow: f32 = smoothstep(0.137,0.519,soil.y-0.481*(1.0-n.y)+0.381*(soil.z-0.761));
            var rock: vec3f = vec3f(0.017,0.023,0.037)*(0.73+0.903*soil.z);
            var glacier: vec3f = vec3f(0.159,0.199,0.261)*(0.27+soil.z);
            var outcrop: vec3f = mix(rock,glacier,snow);
            outcrop *= vec3f(0.279,0.371,0.431)*(0.41+n.y)+vec3f(1.031,0.754,0.541)*sun;
            var f: f32 = f32(i)/112.0;
            var air: vec3f = vec3f(0.026,0.031,0.049)*(0.123+0.873*f);
            return outcrop+air;
        }
        lastH = h;
    }
    return col;
}

fn slab(i: i32, j: i32) -> vec4f { return textureLoad(floeTex,vec2i(j,i),0); }

fn relative(p: vec3f, origin: vec3f) -> vec3f {
    var delta: vec3f = p-origin;
    return vec3f(wrapMod(delta.x+12.0,24.0)-12.0,delta.yz);
}

// Intersect the front and rear faces of each convex cut, retaining
// the entry facet and the chord length through cold ice.
fn traceIce(eye: vec3f, ray: vec3f, limit: f32, gems: bool) -> vec4f {
    var best: vec4f = vec4f(limit,-1.0,0.0,0.0);
    var slope: f32 = ray.x/max(0.007,ray.z);
    var first: i32 = 0;
    var end: i32 = 21;
    if (gems) { first = 21; end = 39; }
    for (var cluster: i32 = first; cluster<end; cluster++) {
        var center: vec4f = textureLoad(groupTex,vec2i(0,cluster),0);
        var extent: vec4f = textureLoad(groupTex,vec2i(1,cluster),0);
        var dz: f32 = center.z-eye.z;
        if (dz+extent.z<0.0 || dz-extent.z>ray.z*best.x) { continue; }
        var gap: f32 = wrapMod(eye.x+dz*slope-center.x+12.0,24.0)-12.0;
        if (abs(gap)>extent.x+extent.z*abs(slope)) { continue; }
        var rise: f32 = ray.y/max(0.007,ray.z);
        if (abs(eye.y+rise*dz-center.y)>extent.y+extent.z*abs(rise)) { continue; }
        for (var i: i32 = i32(center.w); i<i32(extent.w); i++) {
            var sphere: vec4f = slab(i,0);
            var shift: f32 = 24.0*floor((eye.x+slope*(sphere.z-eye.z)-sphere.x+12.0)/24.0);
            var o: vec3f = eye-sphere.xyz-vec3f(shift,0.0,0.0);
            var ahead: f32 = -dot(ray,o);
            if (ahead< -sphere.w || ahead>best.x+sphere.w) { continue; }
            var d: vec3f = o+ray*ahead;
            if (dot(d,d)>sphere.w*sphere.w) { continue; }
            var lo: f32 = -1000.0;
            var hi: f32 = best.x+5.0;
            var face: f32 = 0.0;
            for (var j: i32 = 1; j<13; j++) {
                var plane: vec4f = slab(i,j);
                var u: f32 = dot(o,plane.xyz);
                var v: f32 = dot(ray,plane.xyz);
                var div: f32 = 1.0/max(abs(v),0.0000001);
                if (v<0.0) { div = -div; }
                var m: f32 = -u*div;
                var span: f32 = abs(plane.w*div);
                if (m-span>lo) { lo = m-span; face = -sign(div)*f32(j); }
                hi = min(hi,m+span);
            }
            if (lo<hi && hi>0.001 && lo<best.x) {
                // An undercut at the waterline and the uneven cleavage of
                // the surface trim the same solid in both views.
                var q: vec3f = (o+ray*max(0.0,lo))/sphere.w;
                var erosionUV: vec2f = vec2f(q.x+0.49*q.z,q.y-0.557*q.z);
                var peel: vec4f = mineral(erosionUV*0.343+vec2f(f32(i)));
                var loss: f32 = 0.004+0.067*sq(peel.x)+0.004*(1.0-peel.z);
                if (gems) {
                    var split: f32 = sat(1.0-abs(q.x-0.347*q.y+0.249*q.z)*3.971);
                    loss += 0.249*split*split*sat(q.y+0.217);
                } else {
                    loss += 0.039*bell((eye.y+ray.y*lo-0.083)*9.13);
                }
                var cut: f32 = sphere.w*loss;
                if (lo+cut<hi-cut && lo+cut<best.x) {
                    best = vec4f(max(0.0,lo+cut),f32(i),face,hi-lo-2.0*cut);
                }
            }
        }
    }
    return best;
}

fn floorNode(i: vec2i) -> vec4f {
    return textureLoad(stonesTex,vec2i(i.x%1536,i.y),0);
}
fn bed(p: vec2f) -> vec4f {
    var q: vec2f = vec2f(wrapMod(p.x*64.0-0.5,1536.0),clamp(p.y*64.0-0.5,0.0,286.999));
    var i: vec2i = vec2i(q);
    var f: vec2f = fract(q);
    return mix(mix(floorNode(i),floorNode(i+vec2i(1,0)),f.x),
               mix(floorNode(i+vec2i(0,1)),floorNode(i+vec2i(1,1)),f.x),f.y);
}
fn beach(eye: vec3f, ray: vec3f, end: f32) -> f32 {
    var d: f32 = max(0.07,(eye.y-0.529)/max(0.001,-ray.y));
    var last: f32 = 0.0;
    for (var i: i32 = 0; i<42; i++) {
        d = min(d,end);
        var p: vec3f = eye+ray*d;
        if (p.z>4.49) { break; }
        var drop: f32 = p.y-bed(p.xz).x;
        if (drop<0.0) {
            for (var k: i32 = 0; k<7; k++) {
                var mid: f32 = (last+d)*0.5;
                var m: vec3f = eye+ray*mid;
                if (m.y<bed(m.xz).x) { d = mid; } else { last = mid; }
            }
            return d;
        }
        if (d>=end) { break; }
        last = d;
        d += max(0.009,drop*0.61);
    }
    return 110.0;
}

fn sunDir() -> vec3f { return normalize(vec3f(-0.882,0.137,0.47)); }

fn basalt(p: vec3f, ray: vec3f) -> vec3f {
    var e: vec2f = vec2f(0.013,0.0);
    var rock: vec4f = bed(p.xz);
    var dx: f32 = bed(p.xz+e).x-bed(p.xz-e).x;
    var dz: f32 = bed(p.xz+e.yx).x-bed(p.xz-e.yx).x;
    var wet: f32 = 1.0-smoothstep(0.029,0.131,p.y+0.031*(rock.w-0.5));
    var grit: f32 = noise2Z(p.zx*109.0,2616.0);
    var n: vec3f = normalize(vec3f(-dx,0.026,-dz)+0.003*vec3f(grit-0.5,0.0,rock.a-0.5));
    var spot: f32 = pow(sat(dot(n,normalize(sunDir()-ray))),73.0+119.0*wet);
    var rim: f32 = 1.0-sat(dot(-ray,n));
    var sheen: f32 = (0.039+0.37*pow(rim,3.71))*(0.253+0.551*wet);
    var spec: vec3f = skyLight(reflect(ray,n))*sheen+vec3f(0.189,0.121,0.089)*spot;
    var occlusion: f32 = (0.551+0.449*n.y)*(0.414+rock.z*0.69);
    var sand: vec3f = vec3f(0.021,0.025,0.035)*(0.447+1.217*rock.y+0.35*grit);
    var silt: f32 = 1.0-smoothstep(0.021,0.049,p.y+0.006*(grit-0.5));
    var film: vec3f = skyLight(reflect(ray,normalize(vec3f((rock.a-0.5)*0.07,1.0,0.039+0.13*(grit-0.5)))));
    return occlusion*(sand+spec+film*silt*0.119)*(0.37+1.129*grit);
}

fn iceSurface(p: vec3f, ray: vec3f, hit: vec4f, clear: bool) -> vec3f {
    var i: i32 = i32(hit.y);
    var center: vec4f = slab(i,0);
    var local: vec3f = relative(p,center.xyz);
    var axis: vec3f = sign(hit.z)*slab(i,i32(abs(hit.z))).xyz;
    var u: vec3f = slab(i,1).xyz;
    var v: vec3f = slab(i,2).xyz;
    var w: vec3f = slab(i,3).xyz;
    var q: vec3f = vec3f(dot(local,u),dot(local,v),dot(local,w))/center.w;
    var uv: vec2f = vec2f(q.x+q.z*0.83,q.y-0.337*q.z)*0.327+vec2f(hit.y*0.324,0.491);
    var frost: vec4f = mineral(uv);
    var grit: vec4f = mineral(uv*3.671);
    var flutes: vec4f = mineral(uv*vec2f(1.73,0.378));
    var fine: f32 = grit.y+0.26*frost.a;
    var cracks: f32 = sat((1.0-frost.z)*0.87+(1.0-grit.z)*0.37);
    var radial: vec3f = vec3f(0.0);
    for (var j: i32 = 1; j<13; j++) {
        var plane: vec4f = slab(i,j);
        var depth: f32 = dot(plane.xyz,local);
        var edge: f32 = sat(1.0-(plane.w-abs(depth))/(center.w*0.23));
        radial += plane.xyz*(sign(depth)*edge*edge);
    }
    var rounded: vec3f = normalize(radial+0.01*axis);
    var wave: f32 = flutes.x*0.613+flutes.y-0.831;
    var n: vec3f = normalize(mix(rounded,axis,0.161)+u*wave*1.337+v*(fine-0.648)*1.079+w*(frost.x-0.5)*0.691);
    var grazing: f32 = 1.0-sat(-dot(n,ray));
    var r: vec3f = reflect(ray,n);
    var roughness: f32 = clamp(0.26+0.671*(grit.y-0.281)+0.151*cracks,0.21,0.781);
    var alpha2: f32 = sq(sq(roughness));
    var halfDir: vec3f = normalize(sunDir()-ray);
    var lobe: f32 = (alpha2-1.0)*sq(sat(dot(n,halfDir)))+1.0;
    var shine: f32 = min(1.93,0.0231*alpha2/(lobe*lobe))*sat(dot(n,sunDir()));
    var glint: vec3f = vec3f(1.07,0.613,0.321)*shine;
    var factor: f32 = 0.018+0.891*pow(grazing,4.6);
    var sky: vec3f = skyLight(r);
    if (clear) {
        // Follow the refracted ray to the first exit plane of the same
        // convex chip. At a grazing exit part of the sky reflects inside.
        var facet: vec3f = n;
        if (dot(ray,n)>-0.011) { facet = axis; }
        var through: vec3f = refract(ray,facet,0.763);
        var chord: f32 = 2.0*center.w;
        var rear: vec3f = -axis;
        for (var j: i32 = 1; j<13; j++) {
            var plane: vec4f = slab(i,j);
            var cosExit: f32 = dot(through,plane.xyz);
            var path: f32 = (plane.w-sign(cosExit)*dot(local,plane.xyz))/max(0.00001,abs(cosExit));
            if (path<chord && abs(cosExit)>0.00001) {
                chord = max(0.0,path);
                rear = sign(cosExit)*plane.xyz;
            }
        }
        var exitPoint: vec3f = p+chord*through;
        var ct: f32 = sat(dot(rear,through));
        var bent: vec3f = refract(through,-rear,1.31);
        var bounce: vec3f = reflect(through,rear);
        var total: f32 = 1.0-smoothstep(0.611,0.687,ct);
        var behind: vec3f = normalize(mix(bent,through,total)+through*0.0001);
        var ground: vec3f = exitPoint+behind*clamp((exitPoint.y-bed(exitPoint.xz).x)/max(-behind.y,0.075),0.0,0.341);
        var below: vec3f = mix(basalt(ground,behind),skyLight(behind),smoothstep(-0.11,0.09,behind.y));
        var absorb: vec3f = exp(-chord*vec3f(3.571,1.519,0.811));
        below = below*absorb+vec3f(0.037,0.096,0.129)*(vec3f(1.0)-absorb);
        var prism: vec3f = skyLight(bounce);
        below += prism*(0.057+0.331*total)*smoothstep(-0.33,0.46,bounce.y);
        var bubbles: f32 = smoothstep(0.56,0.907,0.911*grit.y+0.211*frost.x);
        var fleck: f32 = smoothstep(0.17,0.961,bubbles+cracks);
        var band: f32 = pow(sat(0.49+0.51*dot(n,sunDir())),3.671);
        var fault: f32 = 1.0-smoothstep(0.011,0.032,abs(0.33*q.x+q.y+0.19*(grit.y-0.39)-0.219));
        var rim: f32 = sat(grazing+0.731*abs(n.x));
        var core: vec3f = below+prism*(0.032+0.109*band)+vec3f(0.153,0.217,0.311)*(fleck+rim*0.219+fault*0.33);
        core += vec3f(1.031,0.593,0.279)*band*(0.417*fleck+0.069);
        return mix(core,sky,factor)+1.411*glint;
    }
    var az: f32 = hashCell(vec2f(floor(hit.y/5.0),0.57));
    var bedding: f32 = q.y*(1.13-az)+q.x*(az+0.167)+q.z*0.184+0.59*(frost.x-0.5)+0.193*(grit.y-0.5);
    var carbon: f32 = 1.0-smoothstep(0.017,0.061,min(abs(bedding),abs(bedding-0.071)*2.37));
    var ash: f32 = carbon*smoothstep(0.241,0.703,flutes.x+0.11*az);
    var rim: f32 = smoothstep(0.39,0.87,n.y+0.391*(grit.y-0.417));
    var frostCover: f32 = sat(0.391*rim+0.411*flutes.y+0.149*cracks+0.41*(flutes.x-0.511))*smoothstep(0.0,0.391,p.y);
    var albedo: vec3f = mix(vec3f(0.146,0.167,0.21),vec3f(0.039,0.172,0.216),uniforms.glacierBlue);
    var deep: vec3f = albedo*exp(-vec3f(1.473,0.649,0.519)*hit.w);
    var light: vec3f = vec3f(0.847,0.911,1.0)*(0.383+0.591*sat(n.y));
    light += vec3f(1.0,0.59,0.391)*sat(dot(n,sunDir()))*uniforms.twilight;
    var col: vec3f = mix(0.17*albedo+deep,vec3f(0.376,0.421,0.518),frostCover);
    col *= light*(0.321+frost.y+0.411*grit.y);
    col += vec3f(0.004,0.026,0.031)*uniforms.glacierBlue*(1.0-rim);
    col = mix(col,vec3f(0.019,0.023,0.036),ash);
    col += (sky*((1.0-roughness)*0.211*factor)+glint*0.413)*(1.0-0.881*ash);
    // Sparse buried ash laminae and brighter wind-abraded planes.
    var vein: f32 = 0.39*q.y+0.221*q.x+0.671*q.z+0.047*flutes.x+0.016*(grit.y-0.51);
    var seam: f32 = 1.0-smoothstep(0.002,0.016,abs(vein-0.147*az));
    var melt: f32 = 1.0-smoothstep(0.041,0.241,p.y+0.081*(frost.x-0.5));
    col *= 1.0-0.46*seam*smoothstep(0.31,0.69,frost.x);
    col += vec3f(0.061,0.093,0.121)*melt*uniforms.glacierBlue*sat(n.y+0.56);
    col += vec3f(0.219,0.232,0.256)*frostCover*sat((n.y-0.34)*1.51)*smoothstep(0.32,0.63,grit.y);
    var waterline: f32 = smoothstep(-0.03,0.187,p.y);
    return col*(0.298+0.702*waterline);
}

fn camera() -> vec3f {
    var t: f32 = phase();
    return vec3f(9.481+24.0*fract(uniforms.travel)-0.713*sin(t),0.912+uniforms.altitude*0.811+0.037*cos(2.0*t),0.07*sin(t));
}
fn glacialIce(eye: vec3f, ray: vec3f, hit: vec4f) -> vec3f {
    var p: vec3f = eye+ray*hit.x;
    var shade: vec3f = iceSurface(p,ray,hit,false);
    return mix(shade,vec3f(0.103,0.134,0.181),0.63*smoothstep(12.0,51.0,hit.x));
}
// Sheltered swash eases into still water beyond the shallow shelf.
// Store slope and displacement in the same evaluation.
fn swash(p: vec2f, t: f32) -> vec3f {
    var f: f32 = sat((p.y-3.3)/2.61);
    var fade: f32 = 1.0-f*f*(3.0-2.0*f);
    var df: f32 = -6.0*f*(1.0-f)/2.61;
    var scale: f32 = 0.006+0.013*uniforms.ripples;
    var a: f32 = dot(p,vec2f(0.785398163,4.01))+2.0*t;
    var b: f32 = dot(p,vec2f(-1.832595715,6.39))+3.0*t+1.08;
    var c: f32 = dot(p,vec2f(2.879793266,9.91))+5.0*t+2.17;
    var h: f32 = 0.59*sin(a)+0.267*sin(b)+0.143*sin(c);
    var grad: vec2f = 0.59*cos(a)*vec2f(0.785398163,4.01)
        +0.267*cos(b)*vec2f(-1.832595715,6.39)
        +0.143*cos(c)*vec2f(2.879793266,9.91);
    return vec3f(fade*grad+vec2f(0.0,h*df),fade*h)*scale;
}

// Start at the still surface. Along the near bank refine the first
// crossing, staying inside the largest possible trough and crest.
fn waterHit(eye: vec3f, ray: vec3f, still: f32, t: f32) -> f32 {
    if (ray.y>=-0.01 || eye.z+ray.z*still>6.17) { return still; }
    var a: f32 = max(0.0,still-0.026/(-ray.y));
    var b: f32 = still+0.026/(-ray.y);
    for (var i: i32 = 0; i<7; i++) {
        var m: f32 = 0.5*(a+b);
        var p: vec3f = eye+ray*m;
        if (p.y>swash(p.xz,t).z) { a = m; } else { b = m; }
    }
    return 0.5*(a+b);
}

fn silver(p: vec2f) -> vec4f {
    var q: vec2f = clamp(p,vec2f(0.0),vec2f(1150.99,254.99));
    var i: vec2i = vec2i(q);
    var f: vec2f = fract(q);
    return mix(mix(textureLoad(mirrorTex,i,0),textureLoad(mirrorTex,i+vec2i(1,0),0),f.x),
               mix(textureLoad(mirrorTex,i+vec2i(0,1),0),textureLoad(mirrorTex,i+vec2i(1,1),0),f.x),f.y);
}

fn mirrorUV(ray: vec3f) -> vec2f {
    var az: f32 = atan2(ray.x,max(0.00001,ray.z));
    return vec2f(((az+0.479)/2.24+0.5)*1152.0,sqrt(abs(ray.y)/0.89)*256.0)-vec2f(0.5);
}

fn contact(p: vec3f) -> f32 {
    var x: i32 = i32(floor(wrapMod(p.x+0.5,24.0)));
    var cover: f32 = 1.0;
    for (var row: i32 = 0; row<3; row++) {
        for (var k: i32 = -1; k<=1; k++) {
            var i: i32 = 105+row*24+(x+24+k)%24;
            var gem: vec4f = slab(i,0);
            var delta: vec3f = relative(p,gem.xyz);
            var size: f32 = length(delta.xz)/gem.w;
            var touch: f32 = smoothstep(0.331,0.911,size);
            cover *= 0.197+0.803*touch;
        }
    }
    return cover;
}

fn water(p: vec3f, ray: vec3f, d: f32) -> vec3f {
    var t: f32 = phase();
    var uv: vec2f = p.zx+vec2f(0.37*sin(t*2.0),0.16*cos(t));
    var a: f32 = noise2Z(uv*vec2f(33.73,8.0),192.0)-0.5;
    var b: f32 = noise2Z(uv*vec2f(59.0,16.0)+vec2f(0.981*sin(t),0.431*cos(t)),384.0)-0.5;
    var c: f32 = sin(p.z*31.0+9.42477796*p.x-5.0*t+1.71*a);
    var amount: f32 = (0.008+0.049*uniforms.ripples)/(1.0+0.019*d)*(1.0-0.83*smoothstep(15.0,41.0,d));
    var n: vec3f = normalize(vec3f(amount*(0.431*a-0.15*b),1.0,amount*(0.086*c+0.61*b+0.821*a)));
    if (p.z<5.91) {
        var slope: vec2f = swash(p.xz,t).xy;
        n = normalize(n-vec3f(slope.x,0.0,slope.y)*0.48);
    }
    var direction: vec3f = reflect(ray,n);
    var bounce: vec3f = normalize(vec3f(direction.x,max(0.001,direction.y),direction.z));
    var origin: vec2f = mirrorUV(ray);
    var base: vec4f = silver(origin);
    var anchor: f32 = sat((base.w-d)/max(0.17,base.w));
    var uvHit: vec2f = mix(origin,mirrorUV(bounce),anchor*(1.0-smoothstep(19.0,74.0,d)));
    var blur: vec2f = vec2f(0.0,0.671+anchor*2.891);
    var view: vec3f = silver(uvHit).rgb*0.37;
    view += (silver(uvHit-blur).rgb+silver(uvHit+blur).rgb)*0.23;
    view += (silver(uvHit-2.41*blur).rgb+silver(uvHit+2.41*blur).rgb)*0.085;
    view = mix(base.rgb,view,smoothstep(0.013,0.181,anchor));
    // Nearby transparent ice has too much parallax for the distant
    // reflection buffer. Follow the actual outgoing ray at the wave.
    if (p.z<4.1 && direction.y>0.0 && direction.z>0.01) {
        var chip: vec4f = traceIce(p,bounce,3.0,true);
        if (chip.y>=0.0 && chip.x>0.0001) {
            var edge: f32 = smoothstep(0.001,0.018,chip.w)*(1.0-smoothstep(1.71,2.99,chip.x));
            var reflected: vec3f = iceSurface(p+bounce*chip.x,bounce,chip,true);
            view = mix(view,reflected,0.781*edge);
        }
    }
    var capillary: f32 = 0.991+0.621*a+0.357*b+0.132*c;
    var weight: f32 = 0.291+0.441*pow(1.0-sat(dot(n,-ray)),3.71);
    capillary = mix(capillary,1.0,smoothstep(11.0,43.0,d));
    var result: vec3f = mix(vec3f(0.013,0.026,0.053),view,weight*capillary);
    var depth: f32 = p.y+(p.z-shore(p.x))*0.091;
    if (depth<0.147) {
        var shelf: vec4f = bed(p.xz);
        var edge: f32 = p.y-shelf.x;
        var trans: f32 = (1.0-smoothstep(0.0,0.071,edge))*(1.0-smoothstep(0.073,0.146,depth));
        result = mix(result,view*0.31+vec3f(0.021,0.027,0.032)*(0.23+shelf.y+0.53*shelf.z),trans);
        var line: f32 = 0.007+0.004*sin(2.35619449*p.x-3.0*t)+0.003*b;
        var froth: f32 = bell((edge-line+0.007*a)*114.0);
        var foam: f32 = noise2Z(uv*46.0,1104.0);
        result *= (0.56+0.44*smoothstep(0.0,0.12,depth))*contact(p);
        result += vec3f(0.139,0.149,0.152)*froth*foam*foam*(0.39+0.61*shelf.a);
    }
    return result;
}

fn draw(uv: vec2f) -> vec4f {
    var film: vec2f = (uv-vec2f(0.5))*uniforms.resolution/max(uniforms.resolution.x*0.409,min(uniforms.resolution.y,uniforms.resolution.x*1.24));
    var t: f32 = phase();
    var yaw: f32 = -0.479+0.317*(uniforms.drift-0.5);
    var yz: vec2f = turn(vec2f(film.y,1.046),0.135+0.011*cos(t));
    var xz: vec2f = turn(vec2f(film.x,yz.y),-yaw);

    var ray: vec3f = normalize(vec3f(xz.x,yz.x,xz.y));
    var eye: vec3f = camera();
    var waterT: f32 = waterHit(eye,ray,min(104.0,eye.y/max(0.0001,-ray.y)),t);
    var groundT: f32 = 110.0;
    if (ray.y< -0.063) {
        groundT = beach(eye,ray,waterT);
        var jewel: vec4f = traceIce(eye,ray,min(waterT,groundT),true);
        if (jewel.y>=0.0) { return vec4f(iceSurface(eye+ray*jewel.x,ray,jewel,true),1.0); }
    }
    if (groundT<waterT) { return vec4f(basalt(eye+ray*groundT,ray)*contact(eye+ray*groundT),1.0); }
    if (waterT>4.73 && ray.y<0.49) {
        var ice: vec4f = traceIce(eye,ray,waterT,false);
        if (ice.y>=0.0) {
            return vec4f(glacialIce(eye,ray,ice),1.0);
        }
    }
    if (waterT>=104.0) { return vec4f(valley(ray),1.0); }
    var lake: vec3f = water(eye+ray*waterT,ray,waterT);
    if (waterT<=81.0) { return vec4f(lake,1.0); }
    return vec4f(mix(lake,valley(ray),smoothstep(81.0,104.0,waterT)),1.0);
}

@fragment
fn main(@location(0) uv: vec2f) -> @location(0) vec4f {
    return draw(vec2f(uv.x,1.0-uv.y));
}
