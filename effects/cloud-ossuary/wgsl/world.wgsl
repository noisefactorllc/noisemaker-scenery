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
    breath: f32,
    curl: f32,
}
@group(0) @binding(0) var<uniform> uniforms: Uniforms;
@group(0) @binding(1) var poseTex: texture_2d<f32>;
@group(0) @binding(2) var boundsTex: texture_2d<f32>;
@group(0) @binding(3) var solarTex: texture_2d<f32>;
@group(0) @binding(4) var landSampler: sampler;
@group(0) @binding(5) var landTex: texture_2d<f32>;
@group(0) @binding(6) var strataSampler: sampler;
@group(0) @binding(7) var strataTex: texture_2d<f32>;
@group(0) @binding(8) var bankTex: texture_2d<f32>;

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

fn spine(z: f32) -> f32 {
    return 0.213*z+0.197*sin(0.493*z)+0.276*smoothstep(4.0,8.0,z)+10.63*smoothstep(11.0,26.0,z);
}
fn scaleAt(z: f32) -> f32 {
    return 1.0-0.842*smoothstep(11.0,27.0,z);
}
fn crest(z: f32) -> f32 {
    return 0.251*sin(z*0.631)+0.049*z+1.137*smoothstep(16.0,22.0,z)-1.31*smoothstep(22.0,26.3,z);
}
fn camera() -> vec3f {
    var phase: f32 = 6.28318530718*fract(uniforms.time);
    return vec3f(spine(6.3*uniforms.approach-0.27)+0.113+0.591*(uniforms.travel-0.5),1.419+0.699*uniforms.altitude+crest(6.3*uniforms.approach-0.27),6.3*uniforms.approach-0.27);

}

fn viewRay(uv: vec2f) -> vec3f {
    var film: vec2f = (uv-vec2f(0.5))*uniforms.resolution/min(uniforms.resolution.y,uniforms.resolution.x*1.24);
    var phase: f32 = 6.28318530718*fract(uniforms.time);
    film = turn(film,0.013*cos(phase));
    var yz: vec2f = turn(vec2f(film.y,0.749),0.211+0.021*sin(phase));
    var xz: vec2f = turn(vec2f(film.x,yz.y),-(0.029*cos(0.417*(6.3*uniforms.approach+2.47))+0.417));
    return normalize(vec3f(xz.x,yz.x,xz.y));
}


fn trace(eye: vec3f, ray: vec3f, limit: f32) -> vec3f {
    var best: vec3f = vec3f(limit,-1.0,0.0);
    var inv: vec3f = vec3f(1.0)/(ray+vec3f(1e-8));
    for (var g: i32 = 0; g < 28; g++) {
        var lo: vec4f = textureLoad(boundsTex,vec2i(0,g),0);
        var hi: vec4f = textureLoad(boundsTex,vec2i(1,g),0);
        var t0g: vec3f = (lo.xyz-eye)*inv;
        var t1g: vec3f = (hi.xyz-eye)*inv;
        var entry: vec3f = min(t0g,t1g);
        var exitT: vec3f = max(t0g,t1g);
        var start: f32 = max(0.0,max(entry.x,max(entry.y,entry.z)));
        if (start >= best.x || start > min(exitT.x,min(exitT.y,exitT.z))) { continue; }
        for (var i: i32 = i32(lo.w); i < i32(hi.w); i++) {

            // A swept sphere with linearly changing radius. Intersect the
            // tangent cone between its end caps and both spherical joints.
            var startP: vec4f = textureLoad(poseTex,vec2i(0,i),0);
            var endP: vec4f = textureLoad(poseTex,vec2i(1,i),0);
            var basis: vec4f = textureLoad(poseTex,vec2i(2,i),0);
            var o: vec3f = eye-startP.xyz;
            var len: f32 = abs(basis.w);
            var k: f32 = (startP.w-endP.w)/len;
            var axial: f32 = dot(o,basis.xyz);
            var proj: f32 = dot(ray,basis.xyz);
            var rel: f32 = dot(o,ray);
            var rem: f32 = dot(o,o);
            var ortho: f32 = 1.0-k*k;
            var a: f32 = ortho-proj*proj;
            var b: f32 = ortho*rel+proj*(k*startP.w-axial);
            var c: f32 = ortho*rem-axial*axial+2.0*k*startP.w*axial-startP.w*startP.w;
            var disc: f32 = b*b-a*c;
            if (disc>0.0 && abs(a)>0.0000001) {
                var at: f32 = (-b-sqrt(disc))/a;
                var h: f32 = axial+at*proj;
                if (h>=k*startP.w && h<=len+k*endP.w && at>0.0 && at<best.x) {
                    best = vec3f(at,f32(i),sqrt(disc));
                }
            }
            var r: f32 = rel*rel-rem+startP.w*startP.w;
            if (r>0.0) {
                var t: f32 = -rel-sqrt(r);
                if (t>0.0 && t<best.x) { best = vec3f(t,f32(i),sqrt(r)); }
            }
            // Assign shared joints to the next segment's initial sphere.
            // Preserve an enlarged cap when the taper had to be limited.
            var tail: vec3f = eye-endP.xyz;
            var u: f32 = dot(tail,ray);
            var v: f32 = u*u-dot(tail,tail)+endP.w*endP.w;
            if (v>0.0 && basis.w>0.0) {
                var t: f32 = -u-sqrt(v);
                if (t>0.0 && t<best.x) { best = vec3f(t,f32(i),sqrt(v)); }
            }
        }
    }
    return best;
}
fn sun() -> vec3f { return normalize(vec3f(1.213,0.396,1.0)); }
fn transmission(p: vec3f) -> f32 {
    var xy: vec2f = (p.xy-p.z*sun().xy/sun().z)/0.091+vec2f(457.5,170.5);
    if (min(xy.x,xy.y) < 0.0 || xy.x > 510.99 || xy.y > 254.99) { return 1.0; }
    var base: vec2i = vec2i(floor(xy));
    var f: vec2f = fract(xy);
    var z: vec4f = vec4f(textureLoad(solarTex,base,0).x,textureLoad(solarTex,base+vec2i(1,0),0).x,
                  textureLoad(solarTex,base+vec2i(0,1),0).x,textureLoad(solarTex,base+vec2i(1,1),0).x);
    var amount: vec4f = smoothstep(vec4f(-0.15),vec4f(0.36),vec4f(p.z)-z+vec4f(0.139));
    var light: f32 = mix(mix(amount.x,amount.y,f.x),mix(amount.z,amount.w,f.x),f.y);
    var border: f32 = min(min(xy.x,xy.y),min(511.0-xy.x,255.0-xy.y));
    return mix(1.0,light,smoothstep(0.0,19.0,border));
}


fn floorAt(p: vec2f) -> f32 {
    var pixel: vec2f = clamp(vec2f((p.x-spine(p.y))/0.014,p.y/0.027)+vec2f(159.5,64.5),vec2f(0.0),vec2f(318.999,1150.999));
    return textureSampleLevel(landTex,landSampler,(pixel+vec2f(0.5))/vec2f(320.0,1152.0),0.0).x;
}
fn terrain(eye: vec3f, ray: vec3f, limit: f32) -> f32 {
    if (ray.y>0.163) { return 180.0; }
    var d: f32 = 0.35;
    var last: f32 = 0.0;
    for (var k: i32 = 0; k < 66; k++) {
        d = min(d,min(38.0,limit));
        var p: vec3f = eye+ray*d;
        if (p.z>28.0) { break; }
        var separation: f32 = abs(p.x-spine(p.z))-2.103;
        if (separation>0.5) {
            if (d>=limit || d>=38.0) { break; }
            last = d;
            d += separation/(abs(ray.x)+0.511*abs(ray.z)+0.001+1.291*smoothstep(6.0,13.0,p.z));
            continue;
        }
        var h: f32 = p.y-floorAt(p.xz);
        if (h < 0.0) {
            for (var i: i32 = 0; i < 7; i++) {
                var mid: f32 = (last+d)*0.5;
                var pos: vec3f = eye+ray*mid;
                if (pos.y > floorAt(pos.xz)) { last = mid; } else { d = mid; }
            }
            return d;
        }
        if (d >= limit || d >= 38.0) { break; }
        last = d;
        d += max(0.013+d*0.009,min(0.52+d*0.037,h*0.39));
    }
    return 180.0;
}


fn mineral(p: vec2f) -> vec4f {
    var uv: vec2f = (abs(fract(p*0.5)*2.0-vec2f(1.0))*638.999+vec2f(0.5))/640.0;
    return textureSampleLevel(strataTex,strataSampler,uv,0.0);
}

fn cancellous(p: vec3f, rawN: vec3f, ray: vec3f, patchUV: vec2f, tangent: vec3f, weathering: f32, distance: f32, lit: f32) -> vec3f {
    var n: vec3f = rawN;
    var east: vec3f = normalize(tangent);
    var north: vec3f = cross(n,east);
    var stepUV: vec2f = vec2f(0.0029,0.0)*max(1.0,0.19*distance);
    var quality: f32 = 1.0-smoothstep(3.0,23.0,distance);
    var slope: vec2f = vec2f(dot(ray,east),dot(ray,north));
    var uv: vec2f = patchUV;
    // The compact crust gives way to a cellular core. Intersect the
    // visible wall before sampling its normal and aperture to the sky.
    var view: f32 = sat(-dot(ray,n));
    var delta: vec2f = slope*(0.049*quality/(0.47+0.53*view));
    var lumen: f32 = mineral(patchUV).z*weathering;
    var recess: f32 = 0.0;
    if (lumen>0.017 && quality>0.03) {
        var prev: f32 = lumen;
        for (var j: i32 = 1; j<=9; j++) {
            var level: f32 = f32(j)*0.111111111;
            var gap: f32 = mineral(patchUV+delta*level).z*weathering-level;
            if (gap<0.0) {
                recess = level-0.111111111*(-gap)/max(0.0001,prev-gap);
                break;
            }
            prev = gap;
            recess = level;
        }
        uv = patchUV+delta*recess;
    }
    var base: vec4f = mineral(uv);
    var micro: vec4f = mineral(uv*4.0);
    var fibers: vec4f = mineral(uv*vec2f(3.0,0.331));
    var density: f32 = sat(weathering*(0.57+base.x));
    var coarse: f32 = base.y+(0.371-0.86*density)*base.z;
    var du: vec4f = mineral(uv+stepUV);
    var dv: vec4f = mineral(uv+stepUV.yx);
    var ex: f32 = du.y+(0.371-0.86*density)*du.z-coarse;
    var ey: f32 = dv.y+(0.371-0.86*density)*dv.z-coarse;
    var fissure: f32 = smoothstep(0.62,0.81,micro.z+0.23*base.z);
    var knot: f32 = smoothstep(0.39,0.81,fibers.x+base.y*0.31);
    var rough: f32 = sat(0.19+0.273*base.x+0.173*micro.a+0.213*weathering+0.19*recess);
    n = normalize(n-(east*ex+north*ey)*(0.471+1.61*quality)+north*(micro.w-0.5)*0.173*quality+east*(fibers.y-0.449)*0.351*quality);
    var wear: f32 = sat(0.013+0.873*base.x+0.34*micro.y+0.32*knot);
    var ivory: vec3f = mix(vec3f(0.246,0.19,0.151),vec3f(0.957,0.897,0.803),wear);
    var ambient: f32 = sat(0.517+0.431*n.y);
    var direct: f32 = sat(dot(n,sun()))*lit;
    var rim: f32 = pow(sat(1.0-dot(n,-ray)),4.0);
    var occl: f32 = 1.0-sat(0.543*recess+0.351*lumen+0.193*fissure*density*quality);
    var lateralSun: vec2f = vec2f(dot(east,sun()),dot(north,sun()));
    var roof: f32 = mineral(uv+lateralSun*0.017).z*weathering;
    var recessShadow: f32 = smoothstep(0.031,0.471,recess-roof);
    direct *= 1.0-0.93*recessShadow;
    var up: f32 = sat(0.311-0.547*n.y);
    var diffuse: vec3f = vec3f(0.447,0.451,0.486)*(0.219+1.087*ambient);
    diffuse += vec3f(0.899,0.471,0.203)*up*(0.721+0.417*uniforms.veil)*sat(1.0-0.37*recess);
    diffuse += vec3f(4.59,3.17,1.91)*direct;
    // Mineral gloss follows the individual lamellae. Broad porous patches
    // scatter their glint across a wider angle than polished ivory.
    var alpha: f32 = max(0.084,rough*rough);
    var hv: vec3f = sun()-ray;
    var halfDir: vec3f = hv*inverseSqrt(max(0.0001,dot(hv,hv)));
    var nv: f32 = max(0.021,dot(n,-ray));
    var nl: f32 = sat(dot(n,sun()));
    var nh: f32 = sat(dot(n,halfDir));
    var vm: f32 = nv*sqrt(sq(nl)*(1.0-sq(alpha))+sq(alpha));
    var lm: f32 = nl*sqrt(sq(nv)*(1.0-sq(alpha))+sq(alpha));
    var d: f32 = sq(alpha)/max(0.00001,3.14159265*sq(1.0+sq(nh)*(sq(alpha)-1.0)));
    var fresnel: f32 = 0.038+0.962*pow(1.0-sat(dot(sun(),halfDir)),5.0);
    var glaze: f32 = nl*d*0.5*fresnel/max(0.005,vm+lm);
    var backlit: vec3f = vec3f(1.0,0.673,0.418)*(0.613*rim*(0.19+0.81*lit)+3.31*glaze*lit);
    var contact: f32 = mix(0.867,1.0,smoothstep(0.07,1.11,p.y-crest(p.z)));
    var poreTint: vec3f = mix(vec3f(1.0),vec3f(1.29,0.839,0.533),sat(1.1*recess));
    return (poreTint*ivory*diffuse*mix(0.793,1.253,micro.w)+backlit)*(0.227+0.773*occl)*contact;
}

fn objectLight(p: vec3f, ray: vec3f, hit: vec3f, lit: f32) -> vec3f {
    var i: i32 = i32(hit.y);
    var a: vec4f = textureLoad(poseTex,vec2i(0,i),0);
    var basis: vec4f = textureLoad(poseTex,vec2i(2,i),0);
    var key: vec4f = textureLoad(poseTex,vec2i(3,i),0);
    var k: f32 = key.x;
    var f: f32 = clamp((dot(p-a.xyz,basis.xyz)-k*a.w)/(1.0-k*k),0.0,abs(basis.w));
    var n: vec3f = normalize(p-a.xyz-f*basis.xyz);
    // Wrap once over the transported radial frame. Arc length fixes
    // the position along the bone as its joints articulate.
    var lateral: vec3f = normalize(cross(vec3f(0.0,0.0,1.0),basis.xyz));
    var field: vec3f = cross(basis.xyz,lateral);
    var circle: vec2f = vec2f(-dot(n,field),dot(n,lateral));
    var phi: f32 = atan2(circle.y,circle.x+0.00001)*0.3183098862;
    var s: f32 = key.z+f+dot(n,basis.xyz)*0.219;
    var uv: vec2f = vec2f(phi+0.21*key.y,s*0.769+key.y*3.611);
    uv += vec2f(0.047,-0.037)*mineral(uv).x;
    var tangent: vec3f = cross(basis.xyz,n)+0.00001*lateral;
    var damage: f32 = 0.063+0.811*(1.0-smoothstep(0.0,2.491,s));
    damage += 0.191*smoothstep(0.53,0.78,mineral(uv).x);
    if (key.w>0.5) {
        damage = 0.197+0.311*key.y;
        uv = vec2f(p.z+0.319*p.y,p.x+0.547*p.y)*0.491;
    }
    damage = min(1.0,damage);
    var foot: f32 = 0.717+0.283*smoothstep(-0.17,0.203,p.y-floorAt(p.xz+n.xz*0.13));
    return foot*cancellous(p,n,ray,uv,tangent,damage,hit.x,lit);
}

fn ground(p: vec3f, ray: vec3f, d: f32, lit: f32) -> vec3f {
    var e: vec2f = vec2f(0.021+min(0.073,d*0.0043),0.0);
    var n: vec3f = normalize(vec3f(floorAt(p.xz-e)-floorAt(p.xz+e),2.0*e.x,floorAt(p.xz-e.yx)-floorAt(p.xz+e.yx)));
    var center: f32 = (p.x-spine(p.z))/scaleAt(p.z);
    var drift: f32 = 0.079*sin(1.97*p.z)+0.129*(mineral(p.xz*0.267).x-0.47);
    var dirt: f32 = 1.0-smoothstep(0.389,1.011,abs(center+drift));
    // Local horizons also shade the recesses between transverse ridges.
    var horizon: f32 = 0.0;
    for (var j: i32 = 0; j<5; j++) {
        var stepSize: f32 = 0.048*pow(2.0,f32(j));
        var testP: vec3f = p+stepSize*sun();
        horizon = max(horizon,(floorAt(testP.xz)-testP.y-0.007)/stepSize);
    }
    var visible: f32 = 1.0-smoothstep(0.021,0.191,horizon);
    var q: vec2f = vec2f(p.x-0.29*spine(p.z),p.z+0.18*p.y);
    var bone: vec3f = cancellous(p,n,ray,q*0.79,vec3f(n.y,-n.x,0.0),0.029+0.271*(1.0-dirt),d,lit*visible);
    var pebbles: f32 = mineral(p.xz*0.941).y;
    var off: vec2f = vec2f(0.21,0.0);
    var bowl: f32 = floorAt(p.xz+off)+floorAt(p.xz-off)+floorAt(p.xz+off.yx)+floorAt(p.xz-off.yx)-4.0*p.y;
    var cavities: f32 = smoothstep(0.0,0.391,bowl);
    var gravel: vec4f = mineral(q*2.317);
    var driftSand: f32 = mineral(q*0.381+vec2f(gravel.x*0.013)).x;
    var pigment: vec3f = mix(vec3f(0.291,0.19,0.103),vec3f(0.549,0.387,0.273),sat(pebbles+0.31*gravel.a));
    var warmSun: vec3f = vec3f(3.83,2.37,1.39)*lit*visible*sat(dot(n,sun()));
    var gravelLight: vec3f = vec3f(0.363,0.343,0.349)*(0.69+0.431*n.y)+warmSun;
    var track: vec3f = pigment*gravelLight*(0.379+0.871*gravel.a+0.317*driftSand);
    return (1.0-0.571*cavities*(1.0-0.769*dirt))*mix(bone,track,dirt*0.763);
}

fn background(uv: vec2f) -> vec4f {
    var dim: vec2i = vec2i(textureDimensions(bankTex,0));
    var q: vec2f = clamp(vec2f(dim)*uv-vec2f(0.5),vec2f(0.0),vec2f(dim)-vec2f(1.001));
    var f: vec2f = fract(q);
    var i: vec2i = vec2i(q);
    return mix(mix(textureLoad(bankTex,i,0),textureLoad(bankTex,i+vec2i(1,0),0),f.x),
               mix(textureLoad(bankTex,i+vec2i(0,1),0),textureLoad(bankTex,i+vec2i(1,1),0),f.x),f.y);
}

fn draw(uv: vec2f) -> vec4f {
    var eye: vec3f = camera();
    var ray: vec3f = viewRay(uv);
    var cloud: vec4f = background(uv);
    var front: vec3f = viewRay(vec2f(0.5));
    var glare: f32 = 0.679*length(ray/dot(ray,front)-sun()/max(dot(sun(),front),0.13));
    var bg: vec3f = cloud.rgb+vec3f(2.37,1.88,1.61)*(1.0-smoothstep(0.016,0.021,glare));
    var hit: vec3f = trace(eye,ray,180.0);
    var landT: f32 = terrain(eye,ray,hit.x);
    var ledge: vec3f = eye+ray*landT;
    if (ledge.y<crest(ledge.z)-0.327*scaleAt(ledge.z) || ledge.z>23.87) { landT = 180.0; }
    var depth: f32 = min(hit.x,landT);
    var p: vec3f = eye+ray*depth;
    if (depth>=179.0 || p.y< -4.5) { return vec4f(bg,cloud.w); }
    var color: vec3f = vec3f(0.0);
    var lit: f32 = transmission(p);
    if (landT<hit.x) {
        color = ground(p,ray,depth,lit);
    } else {
        color = objectLight(p,ray,hit,lit);
    }
    var air: f32 = 1.0-exp(-0.013*depth*(0.48+uniforms.veil));
    var edge: f32 = max(smoothstep(23.0,32.0,depth),1.0-smoothstep(-4.21,-1.01,p.y));
    var mist: vec3f = vec3f(0.621,0.479,0.411)*(0.471+0.611*exp(-4.17*glare));
    color = mix(color,mist,air);
    return vec4f(mix(color,bg,edge),depth);
}

@fragment
fn main(@location(0) uv: vec2f) -> @location(0) vec4f {
    return draw(vec2f(uv.x,1.0-uv.y));
}
