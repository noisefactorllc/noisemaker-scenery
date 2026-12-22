// SPDX-FileCopyrightText: 2026 Noise Factor LLC
// SPDX-License-Identifier: MIT

struct Uniforms {
    resolution: vec2f,
    time: f32,
    travel: f32,
    approach: f32,
    altitude: f32,
    flight: f32,
    wingbeat: f32,
    silkTint: f32,
    lanterns: f32,
    mist: f32,
    ripples: f32,
    motes: f32,
    focus: f32,
}
@group(0) @binding(0) var<uniform> uniforms: Uniforms;
@group(0) @binding(1) var fieldSampler: sampler;
@group(0) @binding(2) var vaporTex: texture_2d<f32>;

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

fn polarity(x: f32) -> f32 { return 2.0*step(0.0,x)-1.0; }

fn phase() -> f32 { return 6.28318530718*fract(uniforms.time); }
fn camera() -> vec3f {
    var a: f32 = phase();
    return vec3f(0.179*(uniforms.travel-0.5)+0.041*sin(2.0*a),0.304+0.091*(uniforms.altitude-0.5)+0.018*sin(a*3.0),0.413*(uniforms.approach-0.5));
}
fn viewRay(uv: vec2f) -> vec3f {
    var t: f32 = phase();
    var p: vec2f = (uv-vec2f(0.5))*uniforms.resolution/min(uniforms.resolution.y,uniforms.resolution.x*1.33);
    p = turn(p,0.014*sin(t));
    var yz: vec2f = turn(vec2f(p.y,1.011),-0.231+0.023*(uniforms.altitude-0.5));
    var xz: vec2f = turn(vec2f(p.x,yz.y),0.051*(uniforms.travel-0.5)-0.017*sin(t));
    return normalize(vec3f(xz.x,yz.x,xz.y));
}

fn fourth(a: f32) -> f32 { return sq(sq(a)); }
fn repeatAt(v: f32) -> f32 { return abs(fract(v+0.5)-0.5); }
fn orb(eye: vec3f, rd: vec3f, p: vec3f, rad: vec3f) -> vec4f {
    var o: vec3f = (eye-p)/rad;
    var r: vec3f = rd/rad;
    var a: f32 = dot(r,r);
    var b: f32 = -dot(o,r)/a;
    var u: vec3f = o+b*r;
    var disc: f32 = 1.0-dot(u,u);
    if (b < 0.0 || disc <= 0.0) { return vec4f(0.0,0.0,0.0,120.0); }
    var h: f32 = sqrt(disc/a);
    return vec4f(normalize((u-r*h)/rad),b-h);
}
fn nearest(eye: vec3f, rd: vec3f, root: vec3f, tip: vec3f) -> vec3f {
    var axis: vec3f = tip-root;
    var side: vec3f = axis-rd*dot(rd,axis);
    var u: f32 = sat(dot(eye-root,side)/max(0.00000001,dot(side,side)));
    var t: vec3f = mix(root,tip,u)-eye;
    var d: f32 = dot(t,rd);
    return vec3f(length(t-d*rd),u,d);
}

fn volumeAt(p: vec3f) -> vec2f {
    var q: vec3f = min(fract(p)*64.0,vec3f(63.99991));
    var z: f32 = floor(q.z);
    var tile: vec2f = vec2f(z-8.0*floor(z/8.0),floor(z/8.0));
    var coord: vec2f = q.xy+tile*65.0;
    let f = textureSampleLevel(vaporTex,fieldSampler,(coord+vec2f(0.5))/520.0,0.0);
    return mix(f.xz,f.yw,fract(q.z));
}
fn moonlight(rd: vec3f, t: f32) -> vec3f {
    var u: vec2f = rd.xy/max(0.031,rd.z);
    var q: vec2f = u-vec2f(0.231,0.704);
    var r: f32 = length(q);
    var c: vec3f = mix(vec3f(0.014,0.094,0.139),vec3f(0.089,0.51,0.63),exp(-4.11*r));
    var veil: f32 = fbm(u*vec2f(4.27,7.61)+vec2f(sin(t),cos(t))*0.17);
    c *= 0.61+0.76*veil;
    c += vec3f(0.817,1.916,2.461)*(1.0-smoothstep(0.041,0.0435,r))*(0.131+1.27*sq(fbm(q*109.0)));
    return c;
}

// Integrate moonlight through suspended moisture. Overhead gaps in
// the crown project diagonal shafts through the opening over the brook.
fn scattering(eye: vec3f, rd: vec3f, depth: f32, t: f32) -> vec3f {
    var farD: f32 = min(21.0,depth);
    var axis: vec3f = normalize(vec3f(0.417,0.811,0.31));
    var wind: vec3f = vec3f(0.093*sin(t),0.043*cos(t),0.061*cos(2.0*t));
    var total: f32 = 0.0;
    var beam: f32 = 0.0;
    for (var i: i32 = 0; i<11; i++) {
        var z: f32 = 1.29+1.61*f32(i);
        if (z>farD) { break; }
        var p: vec3f = eye+rd*(z+0.59*sat((farD-z)/1.61));
        var gap: vec2f = p.xz-p.y*axis.xz/axis.y;
        var n: vec2f = volumeAt(p*vec3f(0.081,0.119,0.079)+wind);
        var vapor: f32 = sat(0.37+1.27*(n.x-0.39)+0.019*n.y);
        var shafts: f32 = noise2(gap*vec2f(1.941,0.437)+0.41*wind.xz);
        var spill: f32 = smoothstep(0.51,0.81,shafts+0.207*(noise2(gap*vec2f(7.97,1.171))-0.5));
        var center: f32 = exp(-0.169*sq(p.x-0.57)-0.077*sq(p.z-7.29));
        var width: f32 = smoothstep(0.0,1.61,farD-z);
        total += width*vapor*(0.311+0.67*exp(-abs(p.y)*1.17));
        beam += center*width*vapor*spill;
    }
    return (vec3f(0.002,0.0097,0.011)*total+vec3f(0.057,0.159,0.137)*beam)*(0.31+uniforms.mist);
}
// Depth-ordered, tapered boughs growing toward the light.
fn canopy(eye: vec3f, rd: vec3f, t: f32) -> vec4f {
    var color: vec3f = moonlight(rd,t);
    var plane: vec2f = rd.xy/max(0.051,rd.z);
    var depth: f32 = 91.0;
    var delta: vec2f = plane-vec2f(0.231,0.704);
    var angle: f32 = atan2(delta.y,delta.x);
    var shaft: f32 = noise2(vec2f(17.1*angle,2.73+0.271*sin(t)));
    var vapor: f32 = fbm(plane*vec2f(7.13,9.76)+vec2f(0.179*sin(t),0.131*cos(t)));
    var streak: f32 = exp(-2.07*length(delta))*smoothstep(-0.1,0.44,-delta.x-0.41*delta.y);
    for (var j: i32 = 0; j < 11; j++) {
        var k: f32 = f32(j);
        var z: f32 = 2.771+1.41*k+0.091*k*k;
        var side: f32 = polarity(eye.x+rd.x*z/max(0.001,rd.z));
        var id: f32 = hashCell(vec2f(k,11.0*side));
        var span: f32 = 1.986+0.19*k+0.79*id;
        var yaw: f32 = -0.039+0.141*sin(k*2.73);
        var top: f32 = 2.91+1.11*k;
        if (side > 0.0) { span += smoothstep(0.71,3.0,k)*0.619; }
        // Let the crowns on either side grow toward an opening in the canopy.
        if (side > 0.0) {
            var toLight: f32 = 0.231*z-yaw*(0.704*z+0.981);
            var gap: f32 = 0.754+0.077*z;
            if (span > toLight-0.411) { span = max(span,toLight+gap); }
            else { span = min(span,toLight-gap); }
        }
        var root: vec3f = vec3f(side*span,-0.71,z);
        var crown: f32 = max(top+2.91,1.419*z+2.0);
        var end: vec3f = root+vec3f(side*crown*yaw,crown,0.471*cos(2.1*k));
        var stem: vec3f = nearest(eye,rd,root,end);
        var radius: f32 = (0.169+0.271*id+0.27*exp(-1.31*stem.y*top));
        var knot: f32 = 0.079*sin(18.0*stem.y+91.7*id)+0.097*cos(11.13*stem.y+11.91*k)+0.143*noise2(vec2f(6.1*stem.y,k));
        radius += knot;
        var gap: f32 = stem.x-radius;
        var center: vec3f = mix(root,end,stem.y);
        var at: f32 = stem.z;
        var amount: f32 = 1.0;
        var a: vec3f = mix(root,end,(top+2.91)/crown*(0.241+0.143*id+0.139*cos(k*2.147+side)));
        var b: vec3f = a+vec3f(-side*span*(0.296+0.571*id),-0.411+id*1.793+0.731*sin(k+side*1.81),0.619+id);
        b.x = side*max(0.197,side*b.x);
        if (side>0.0) { b.y -= 0.89; b.x += 0.191; }
        var middle: vec3f = mix(a,b,0.53)+vec3f(0.0,0.461+0.341*sin(4.1*k+side),0.227);
        var first: vec3f = nearest(eye,rd,a,middle);
        var second: vec3f = nearest(eye,rd,middle,b);
        var fork: vec3f = first;
        var branch: vec3f = mix(a,middle,first.y);
        fork.y *= 0.53;
        if (second.x < first.x) {
            fork = second;
            branch = mix(middle,b,second.y);
            fork.y = 0.53+0.47*second.y;
        }
        var arm: f32 = (0.099+0.075*id)*(1.0-0.83*fork.y);
        if (fork.x-arm < gap) {
            center = branch;
            gap = fork.x-arm;
            radius = arm;
            at = fork.z;
            amount = 0.341;
        }
        if (gap > 0.919) { continue; }
        var p: vec3f = eye+rd*at;
        var q: vec2f = vec2f(p.x+p.z*0.413,p.y);
        var moss: f32 = noise2(q*vec2f(5.37,3.817));
        var tuft: f32 = noise2(q*vec2f(21.7,14.31));
        var cover: f32 = (0.119+0.141*(1.0-amount))*tuft*(0.29+1.19*sq(moss));
        var tendril: f32 = noise2(vec2f(q.x*33.7+1.179*sin(q.y*3.71+side+t),q.y*0.67));
        cover += (1.0-amount)*smoothstep(0.0,0.139,center.y-p.y)*0.931*fourth(tendril);
        cover += 0.093*noise2(q*vec2f(2.71,5.413))*amount;
        if (gap > cover) { continue; }
        var edge: f32 = gap-cover;
        var d: f32 = at-sqrt(max(0.0,-edge*(2.0*(radius+cover)+edge)));
        if (d >= depth) { continue; }
        var n: vec3f = normalize(eye+d*rd-center+vec3f(0.001));
        var key: f32 = sat(dot(n,normalize(vec3f(-side,0.631,1.391)))+0.13);
        var grit: f32 = fbm(q*vec2f(19.7,2.471));
        var foliage: vec3f = mix(vec3f(0.004,0.009,0.007),vec3f(0.211,0.287,0.036),sq(moss));
        var fissure: f32 = noise2(q*vec2f(53.11,4.151)+vec2f(1.841*grit));
        foliage *= (0.131+0.981*sq(tuft)+0.721*grit)*(0.51+1.137*fissure)*(0.191+2.19*sq(key));
        foliage += vec3f(0.319,0.659,0.311)*exp(33.0*edge)*sq(tuft)*(0.181+key);
        var leaves: f32 = noise2(q*17.1+vec2f(0.37*grit));
        foliage += vec3f(0.457,0.617,0.193)*sq(tuft)*pow(sat(leaves),4.0)*(0.27+key);
        // Split bark follows the trunk. Rain collects in the grooves,
        // while moss catches the moon along their raised shoulders.
        var bark: vec2f = vec2f(q.x+0.067*grit+0.033*sin(4.1*q.y+id),q.y);
        var seam: f32 = noise2(bark*vec2f(17.71,1.73));
        var lift: f32 = noise2(bark*vec2f(73.19,16.33)+vec2f(1.37*seam));
        var split: f32 = smoothstep(0.041,0.29,abs(seam-0.48)+0.11*(lift-0.5));
        var raised: f32 = sq(smoothstep(0.17,0.63,lift+0.21*tuft));
        var rind: vec3f = vec3f(0.063,0.049,0.019)*raised*(0.27+1.37*key);
        foliage = mix(rind,foliage,0.27+0.73*smoothstep(0.21,0.47,moss+0.18*lift));
        foliage *= (0.27+1.19*split)*(0.37+1.17*lift);
        foliage += vec3f(0.27,0.319,0.071)*smoothstep(0.51,0.97,moss+0.19*key)*sq(lift)*split;
        var haze: f32 = 1.0-exp(-0.069*(d-1.41));
        var fog: vec3f = vec3f(0.031,0.123,0.127)*(0.39+0.73*vapor+0.71*streak);
        depth = d;
        color = mix(foliage,fog,haze);
        if (gap < -0.13) { break; }
    }
    var fog: f32 = smoothstep(1.61,19.41,depth);
    var light: f32 = exp(-5.1*length(delta))*fog;
    color += vec3f(0.111,0.317,0.341)*light*(0.34+0.89*vapor);
    color += vec3f(0.117,0.551,0.581)*fog*(0.081+0.411*sq(shaft))*streak;
    color += vec3f(0.116,0.314,0.301)*uniforms.mist*sq(vapor)*exp(-4.71*abs(plane.y-0.151));
    return vec4f(color,depth);
}

fn draw(uv: vec2f) -> vec4f {
    var ray: vec3f = viewRay(uv);
    var eye: vec3f = camera();
    var t: f32 = phase();
    var woods: vec4f = canopy(eye,ray,t);
    return vec4f(woods.rgb+scattering(eye,ray,woods.a,t),woods.a);
}

@fragment
fn main(@location(0) uv: vec2f) -> @location(0) vec4f {
    return draw(vec2f(uv.x,1.0-uv.y));
}
