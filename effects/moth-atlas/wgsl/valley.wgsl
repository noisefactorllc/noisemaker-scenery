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
@group(0) @binding(1) var bedTex: texture_2d<f32>;
@group(0) @binding(2) var fieldTex: texture_2d<f32>;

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
fn bank(p: vec2f) -> f32 {
    var x: f32 = abs(p.x+0.071*sin(2.11*p.y+0.029*p.x));
    var coast: f32 = x-0.627-0.087*sin(p.y*1.761)+0.074*cos(p.y*4.81);
    var h: f32 = 0.537*coast+0.163*max(0.0,x-1.311);
    var rocks: f32 = noise2(p*vec2f(3.367,2.714))+0.43*noise2(p*11.91);
    return h+0.306*(rocks-0.697)+0.041*cos(5.81*x+2.311*p.y);
}

fn moonlight(rd: vec3f, t: f32) -> vec3f {
    var u: vec2f = rd.xy/max(0.031,rd.z);
    var q: vec2f = u-vec2f(0.231,0.704);
    var r: f32 = length(q);
    var c: vec3f = mix(vec3f(0.014,0.094,0.139),vec3f(0.089,0.51,0.63),exp(-4.11*r));
    var veil: f32 = fbm(u*vec2f(4.27,7.61)+vec2f(sin(t),cos(t))*0.17);
    c *= 0.61+0.76*veil;
    c += vec3f(0.817,1.916,2.461)*(1.0-smoothstep(0.039,0.044,r))*(0.47+0.76*fbm(q*121.0));
    return c;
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
        var side: f32 = sign(eye.x+rd.x*z);
        var id: f32 = hashCell(vec2f(k,11.0*side));
        var span: f32 = 1.986+0.19*k+0.79*id;
        var yaw: f32 = -0.081+0.171*sin(k*2.73);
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
        var radius: f32 = (0.281+0.381*id+0.27*exp(-1.31*stem.y*top));
        var gap: f32 = stem.x-radius;
        var center: vec3f = mix(root,end,stem.y);
        var at: f32 = stem.z;
        var amount: f32 = 1.0;
        var a: vec3f = mix(root,end,(top+2.91)/crown*(0.241+0.143*id+0.139*cos(k*2.147+side)));
        var b: vec3f = a+vec3f(-side*span*(0.296+0.571*id),-0.411+id*1.793+0.731*sin(k+side*1.81),0.619+id);
        b.x = side*max(0.171,side*b.x);
        var middle: vec3f = mix(a,b,0.53)+vec3f(0.0,0.247+0.341*sin(4.1*k+side),0.227);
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
        var arm: f32 = (0.106+0.081*id)*(1.0-0.83*fork.y);
        if (fork.x-arm < gap) {
            center = branch;
            gap = fork.x-arm;
            radius = arm;
            at = fork.z;
            amount = 0.341;
        }
        if (gap > 0.619) { continue; }
        var p: vec3f = eye+rd*at;
        var q: vec2f = vec2f(p.x+p.z*0.413,p.y);
        var moss: f32 = noise2(q*vec2f(5.37,3.817));
        var tuft: f32 = noise2(q*vec2f(53.7,9.41));
        var cover: f32 = (0.101+0.181*(1.0-amount))*sq(tuft)*(0.29+1.19*sq(moss));
        cover += 0.093*noise2(q*vec2f(2.71,5.413))*amount;
        if (gap > cover) { continue; }
        var edge: f32 = gap-cover;
        var d: f32 = at-sqrt(max(0.0,-edge*(2.0*radius+edge)));
        if (d >= depth) { continue; }
        var n: vec3f = normalize(eye+d*rd-center+vec3f(0.001));
        var key: f32 = sat(dot(n,normalize(vec3f(-side,0.631,1.391)))+0.13);
        var grit: f32 = fbm(q*vec2f(21.7,1.911));
        var foliage: vec3f = mix(vec3f(0.007,0.011,0.008),vec3f(0.089,0.171,0.036),sq(moss));
        var fissure: f32 = noise2(q*vec2f(53.11,4.151)+vec2f(1.841*grit));
        foliage *= (0.131+0.981*sq(tuft)+0.721*grit)*(0.51+1.137*fissure)*(0.161+1.79*sq(key));
        foliage += vec3f(0.173,0.49,0.341)*exp(33.0*edge)*sq(tuft)*(0.181+key);
        var haze: f32 = 1.0-exp(-0.081*(d-1.41));
        var fog: vec3f = vec3f(0.056,0.239,0.273)*(0.39+0.73*vapor+0.71*streak);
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
fn hill(eye: vec3f, rd: vec3f, limit: f32) -> f32 {
    if (eye.y > 0.17 && rd.y > 0.68*abs(rd.x)+0.071) { return 112.0; }
    var d: f32 = 0.041;
    var last: f32 = 0.0;
    for (var j: i32 = 0; j < 63; j++) {
        if (d >= min(limit,29.0)) { break; }
        var p: vec3f = eye+d*rd;
        var height: f32 = p.y-bank(p.xz);
        if (height < 0.001) {
            for (var k: i32 = 0; k < 6; k++) {
                var mid: f32 = 0.5*(last+d);
                var q: vec3f = eye+mid*rd;
                if (q.y > bank(q.xz)) { last = mid; }
                else { d = mid; }
            }
            return d;
        }
        last = d;
        d += max(0.027+0.047*d,0.461*height);
    }
    return 112.0;
}
fn peat(p: vec3f, rd: vec3f, depth: f32) -> vec3f {
    var uv: vec2f = p.xz;
    var grain: f32 = noise2(uv*261.0);
    var flock: f32 = fbm(uv*23.11);
    var wet: f32 = 1.0-smoothstep(0.001,0.169,p.y+0.031*flock);
    var stone: f32 = smoothstep(0.521,0.723,noise2(uv*5.97)-flock*0.13+wet*0.176);
    var e: vec2f = vec2f(0.008,0.0);
    var n: vec3f = normalize(vec3f(bank(uv-e.xy)-bank(uv+e.xy),0.016,bank(uv-e.yx)-bank(uv+e.yx)));
    var normal: vec3f = normalize(n+vec3f(0.711*(flock-0.51),0.11*(grain-0.5),0.52*(grain-0.5)));
    var reflected: vec3f = reflect(rd,normal);
    var src: vec3f = normalize(vec3f(0.24,0.61,0.981));
    var rim: f32 = fourth(1.0-sat(-dot(rd,normal)));
    var light: f32 = sat(0.31+0.91*dot(src,normal));
    var green: vec3f = mix(vec3f(0.009,0.033,0.005),vec3f(0.391,0.513,0.057),sq(flock));
    var rock: vec3f = vec3f(0.031,0.036,0.034)*(0.27+0.76*grain);
    var base: vec3f = mix(green,rock,stone);
    base *= (0.14+1.97*grain)*(0.26+1.47*sq(flock));
    var amber: f32 = exp(-2.36*abs(abs(p.x)-1.071))*(0.63+0.37*cos(3.41*p.z));
    var gold: vec3f = vec3f(3.139,1.091,0.071)*(0.24+uniforms.lanterns)*amber;
    gold *= 0.49+1.87*smoothstep(0.023,0.31,p.y);
    var spec: f32 = pow(sat(dot(reflected,src)),43.0);
    var flint: f32 = pow(sat(dot(reflected,normalize(vec3f(-sign(p.x),0.631,0.479)))),37.0);
    var outCol: vec3f = base*(vec3f(0.071,0.211,0.146)+gold*(0.23+sq(light))+vec3f(0.537,0.899,0.329)*sq(light));
    outCol += (0.026+wet+0.101*stone)*(vec3f(0.177,0.611,0.979)*spec+gold*flint)*(0.491+grain*1.36);
    outCol += rim*vec3f(0.099,0.191,0.049)*(0.11+0.37*light);
    return mix(outCol,vec3f(0.026,0.147,0.167),smoothstep(2.19,23.0,depth)*(0.31+uniforms.mist));
}

fn toadstools(eye: vec3f, rd: vec3f, bg: vec4f, reflected: i32, t: f32) -> vec4f {
    var tile: vec2i = clamp(vec2i(floor(32.0*rd.xy/rd.z))+vec2i(48,24),vec2i(0),vec2i(95,79));
    tile.y += 80*reflected;
    var hit: vec4f = bg;
    var halo: f32 = 0.0;
    var glow: f32 = 0.436+1.13*uniforms.lanterns;
    var kind: f32 = -1.0;
    var normal: vec3f = vec3f(0.0);
    var axis: vec3f = normal;
    var st: vec3f = normal;
    var id: f32 = 0.0;
    for (var g: i32 = 0; g < 5; g++) {
        var bins: vec4f = textureLoad(fieldTex,tile+vec2i(96*g,0),0);
        for (var c: i32 = 0; c < 4; c++) {
            var bits: u32 = u32(bins[c]);
            for (var j: i32 = 0; j < 24; j++) {
                if (bits == 0u) { break; }
                var on: u32 = bits & 1u;
                bits = bits >> 1u;
                if (on == 0u) { continue; }
                var i: i32 = g*96+c*24+j;
                var stem: vec4f = textureLoad(bedTex,vec2i(0,i),0);
                var head: vec4f = textureLoad(bedTex,vec2i(1,i),0);
                var r: f32 = stem.w;
                var up: vec3f = normalize(head.xyz-stem.xyz);
                var foot: vec3f = nearest(eye,rd,stem.xyz,head.xyz);
                if (i >= 384) {
                    if (head.w < 0.0) {
                        if (foot.x < r && foot.z < hit.a) {
                            kind = 6.0;
                            hit.a = foot.z;
                            st = foot;
                        }
                        continue;
                    }
                    if (foot.x > 1.19*r) { continue; }
                    var across: vec3f = normalize(cross(up,vec3f(0.027,0.131,1.0)));
                    var face: vec3f = cross(across,up);
                    var den: f32 = dot(face,rd);
                    if (abs(den) < 0.081) { continue; }
                    var d: f32 = dot(stem.xyz-eye,face)/den;
                    var len: f32 = length(head.xyz-stem.xyz);
                    var rel: vec3f = eye+rd*d-stem.xyz;
                    var v: f32 = dot(rel,up)/len;
                    if (v <= 0.0 || v >= 1.0) { continue; }
                    var u: f32 = dot(rel,across)/r;
                    var shape: f32 = sin(v*3.14159);
                    d += (0.479*shape-0.317*abs(u))*r/den;
                    rel = eye+rd*d-stem.xyz;
                    v = dot(rel,up)/len;
                    u = dot(rel,across)/r;
                    if (v <= 0.0 || v >= 1.0 || d >= hit.a) { continue; }
                    var width: f32 = pow(sin(3.14159265*v),0.717)*(0.877+0.093*sin(27.41*v+head.w*8.1));
                    if (abs(u) > width) { continue; }
                    hit.a = d;
                    kind = 5.0;
                    st = vec3f(u,v,width-abs(u));
                    normal = -sign(den)*normalize(face+0.41*sign(u)*across-0.473*cos(v*3.14159)*up);
                    id = head.w;
                    continue;
                }
                if (i >= 192) {
                    var size: f32 = r;
                    if (i >= 288) { size = 0.00169; }
                    if (foot.x < size) {
                        var d: f32 = foot.z-sqrt(max(0.0,size*size-foot.x*foot.x));
                        if (d < hit.a) {
                            normal = normalize(eye+rd*d-mix(stem.xyz,head.xyz,foot.y));
                            st = vec3f(foot.x/size,foot.y,f32(i));
                            hit.a = d;
                            id = head.w;
                            kind = 3.0;
                        }
                    }
                    if (i >= 288) {
                        var drop: vec4f = orb(eye,rd,head.xyz,vec3f(r));
                        if (drop.a < hit.a && drop.a < 119.0) {
                            normal = drop.xyz;
                            st = head.xyz;
                            id = head.w;
                            kind = 4.0;
                            hit.a = drop.a;
                        }
                    }
                    continue;
                }
                var thickness: f32 = r*(0.071+0.041*sq(foot.y)+0.047*(1.0-foot.y));
                if (foot.x < thickness) {
                    var d: f32 = foot.z-sqrt(max(0.0,thickness*thickness-foot.x*foot.x));
                    if (d < hit.a) {
                        normal = normalize(eye+rd*d-mix(stem.xyz,head.xyz,foot.y));
                        st = vec3f(foot.x/thickness,foot.y,0.0);
                        kind = 0.0;
                        id = head.w;
                        hit.a = d;
                    }
                }
                var rel: vec3f = eye-head.xyz;
                var mid: f32 = -dot(rd,rel);
                var q: vec3f = (rel+rd*mid)/r;
                var dist: f32 = dot(q,q);
                if (dist > 4.81 || mid-r > bg.a) { continue; }
                halo += exp(-1.691*dist)*(0.31+0.69*head.w)*(1.0-smoothstep(11.0,29.0,mid));
                if (dist > 1.0 || mid-r > hit.a) { continue; }
                var tilt: f32 = dot(rd,up);
                var h: f32 = dot(q,up);
                var aspect: f32 = 0.427+0.271*head.w;
                var e: f32 = 1.0/(aspect*aspect)-1.0;
                var a: f32 = 1.0+e*tilt*tilt;
                var b: f32 = e*h*tilt;
                var disc: f32 = b*b-a*(dist+e*h*h-1.0);
                if (disc < 0.0) { continue; }
                var dx: f32 = (-b-sqrt(disc))/a;
                var cap: f32 = 1.0;
                if (h+tilt*dx < 0.0) {
                    if (tilt <= 0.000001) { continue; }
                    dx = -h/tilt;
                    if (dot(q+rd*dx,q+rd*dx) > 1.0) { continue; }
                    cap = 2.0;
                }
                var d: f32 = mid+r*dx;
                if (d < hit.a) {
                    st = q+rd*dx;
                    normal = normalize(st+e*up*dot(st,up));
                    axis = up;
                    kind = cap;
                    id = head.w;
                    hit.a = d;
                }
            }
        }
    }
    var color: vec3f = bg.rgb;
    if (kind >= 0.0) {
        var pulse: f32 = glow*(0.851+0.149*sin(2.0*t+id*93.4));
        var src: vec3f = normalize(vec3f(0.161,0.61,0.819));
        var spec: f32 = pow(sat(dot(reflect(rd,normal),src)),41.0);
        var rim: f32 = fourth(1.0-sat(-dot(rd,normal)));
        var amber: vec3f = vec3f(1.71,0.53,0.041)*pulse;
        if (kind == 6.0) {
            color = vec3f(0.027,0.027,0.013);
        } else if (kind == 5.0) {
            var vein: f32 = repeatAt(9.11*st.y-0.961*abs(st.x)+0.171*sq(st.x));
            var blade: f32 = 1.0-smoothstep(0.021,0.061,abs(st.x));
            var crystal: f32 = noise2(st.xy*vec2f(37.0,171.0));
            color = mix(vec3f(0.004,0.027,0.007),vec3f(0.109,0.269,0.027),id);
            color *= 0.27+0.31*sq(crystal)+0.39*sat(dot(normal,src))+0.29*rim;
            color *= 0.43+0.57*smoothstep(0.021,0.079,vein);
            color += vec3f(0.167,0.207,0.046)*(0.41*blade+exp(-26.1*st.z))*crystal;
            color += vec3f(0.213,0.871,1.471)*spec*sq(crystal);
            color += vec3f(0.317,1.13,1.73)*sq(crystal)*smoothstep(0.641,0.921,crystal)*exp(-14.3*st.z);
        } else if (kind == 4.0) {
            var key: vec3f = reflect(rd,normal);
            var transmission: vec3f = refract(rd,normal,0.751);
            var sky: f32 = smoothstep(0.11,0.61,key.y);
            var dropLight: f32 = pow(sat(dot(key,normalize(vec3f(0.311,0.46,-0.681)))),27.0);
            var gleam: f32 = exp(-13.3*sq(dot(transmission,src)+0.44));
            color = bg.rgb*0.173+vec3f(0.023,0.19,0.169)*(0.29+0.53*sky);
            color += vec3f(0.49,1.193,1.67)*(0.629*rim+2.41*spec+5.131*dropLight);
            color += vec3f(0.961,0.681,0.136)*gleam*(0.11+rim);
        } else if (kind == 3.0) {
            var velvet: f32 = noise2(st.xy*47.13+vec2f(st.z));
            color = vec3f(0.51,0.611,0.047)*(0.411+0.841*sq(velvet));
            color *= 0.27+1.771*sat(0.261+dot(normal,src))+1.261*rim;
            if (st.z >= 288.0) { color *= 0.23; }
        } else if (kind == 0.0) {
            color = amber*(0.013+0.781*sq(st.y))*(0.31+0.69*sat(0.41+dot(normal,src)));
            var striae: f32 = noise2(st.xy*vec2f(33.0,4.1));
            color *= 0.489+0.781*striae;
            color *= 0.51+0.49*smoothstep(0.29,0.331+0.211*id,abs(st.y-0.33));
            color += vec3f(0.141,0.079,0.021)*(0.31+0.69*sat(dot(src,normal)));
        } else {
            var across: vec3f = normalize(cross(axis,vec3f(0.0,0.0,1.0)));
            var theta: f32 = atan2(dot(st,cross(axis,across)),dot(st,across)+0.00001);
            var r: f32 = length(st-dot(st,axis)*axis);
            var gills: f32 = 0.5+0.5*sin(theta*floor(34.0+19.0*id)+0.41*sin(5.0*r));
            var skin: f32 = fbm(vec2f(theta*21.7,r*73.1));
            if (kind > 1.5) {
                color = amber*(0.134+2.111*sq(gills)+0.213*skin)*(1.11-0.46*r);
                color += vec3f(3.31,1.47,0.311)*pulse*exp(-6.71*r*r);
            } else {
                color = amber*(0.071+0.239*fourth(r)+0.083*gills)*(0.541+0.89*skin);
                color += vec3f(0.491,1.361,1.913)*(0.189+1.81*sq(skin))*(spec+rim*0.319);
            }
            color += amber*1.31*smoothstep(0.949,1.0,r);
        }
        color = mix(color,vec3f(0.056,0.196,0.193),smoothstep(2.61,24.0,hit.a)*0.871);
    }
    return vec4f(color+vec3f(0.381,0.121,0.011)*halo*glow,hit.a);
}

fn draw(uv: vec2f) -> vec4f {
    var t: f32 = phase();
    var eye: vec3f = camera();
    var rd: vec3f = viewRay(uv);
    var d: f32 = 110.0;
    if (rd.y < -0.001) { d = -eye.y/rd.y; }
    var pool: bool = d < 27.0;
    var stone: f32 = hill(eye,rd,d);
    var hit: vec4f = vec4f(0.0,0.0,0.0,100.0);
    if (stone < d) {
        hit = vec4f(peat(eye+rd*stone,rd,stone),stone);
        if (stone > 3.211 && rd.y > 0.017) {
            var woods: vec4f = canopy(eye,rd,t);
            if (woods.a < stone) { hit = woods; }
        }
    } else if (pool) {
        var p: vec3f = eye+rd*d;
        var flow: vec2f = vec2f(0.51*sin(2.0*t),0.43*cos(t));
        var wave: f32 = fbm(p.xz*vec2f(8.31,31.91)+flow);
        var ripple: f32 = noise2(p.xz*vec2f(4.741,17.31)-flow);
        var rr: vec3f = reflect(rd,vec3f(0.0,1.0,0.0));
        rr = normalize(rr+vec3f(0.087*(wave-0.5),0.147*(ripple-0.5),0.0)*(0.19+uniforms.ripples));
        rr.y = max(0.021,rr.y);
        rr = normalize(rr);
        var o: vec3f = vec3f(eye.x,-eye.y,eye.z);
        var waterT: f32 = eye.y/max(0.0001,rr.y);
        p = o+rr*waterT;
        var land: f32 = hill(p+rr*0.009,rr,19.0);
        var water: vec3f = vec3f(0.091,0.296,0.36)*(0.19+1.47*sq(wave));
        if (land < 24.0) { water = peat(p+rr*(land+0.009),rr,land+d); }
        var mirror: vec4f = toadstools(o,rr,vec4f(water,land+waterT),1,t);
        var shine: f32 = smoothstep(0.643,0.771,wave+0.31*ripple);
        var glint: vec3f = vec3f(0.069,0.299,0.376)*sq(shine);
        hit = vec4f(mirror.rgb*(0.57+0.73*ripple)+glint,d);
        hit = vec4f(hit.rgb*(0.067+0.76*fourth(1.0+rd.y))+vec3f(0.007,0.017,0.021),d);
    } else {
        hit = canopy(eye,rd,t);
    }
    return toadstools(eye,rd,hit,0,t);
}

@fragment
fn main(@location(0) uv: vec2f) -> @location(0) vec4f {
    return draw(vec2f(uv.x,1.0-uv.y));
}
