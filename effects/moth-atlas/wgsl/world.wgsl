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
@group(0) @binding(1) var valleyTex: texture_2d<f32>;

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

// Eye spots consist of an ink ring, a translucent crescent and a pearly inner window.
fn eyeSpot(base: vec3f, delta: vec2f, fold: f32) -> vec3f {
    var r: f32 = length(delta);
    if (r > 1.79) { return base; }
    var c: vec3f = base*(1.0-0.36*exp(-sq((r-0.99)*3.31)));
    var rim: vec3f = vec3f(0.039,0.019,0.009);
    c = mix(c,rim,1.0-smoothstep(0.971,1.051,r));
    var eye: f32 = length(delta-vec2f(-0.126,-0.047));
    var cut: f32 = length(delta-vec2f(0.46,0.279));
    var amber: vec3f = mix(vec3f(0.067,0.031,0.009),vec3f(2.91,1.331,0.109),smoothstep(0.461,0.69,cut));
    amber *= 0.59+0.81*fold;
    c = mix(c,amber,1.0-smoothstep(0.793,0.861,eye));
    c = mix(c,vec3f(1.81,1.79,1.016),1.0-smoothstep(0.476,0.621,length(delta+vec2f(0.289,0.121))));
    c += vec3f(1.361,1.161,0.71)*exp(-71.0*dot(delta-vec2f(0.34,0.14),delta-vec2f(0.34,0.14)));
    return c;
}
// Wing coordinates are continuous from the thorax to the scalloped edge.
fn silk(p: vec2f, w: f32, h: f32, margin: f32, upper: f32, key: f32, scatter: f32, side: f32) -> vec3f {
    var r: f32 = length(p);
    var a: f32 = atan2(p.y,p.x);
    var rad: f32 = noise2(p*613.0);
    var scale: f32 = noise2(vec2f(491.0*a,83.0*r));
    var bend: f32 = a+0.243*p.x-0.149*p.y+0.041*sin(5.97*r+2.11*a);
    var vein: f32 = repeatAt(7.91*bend);
    var secondary: f32 = repeatAt(16.5*bend+0.043*sin(14.1*r));
    var rib: f32 = 1.0-smoothstep(0.003,0.019,vein*r);
    var veinlet: f32 = 1.0-smoothstep(0.006,0.041,secondary*r);
    var trim: f32 = min(upper,abs(margin));
    var membrane: vec3f = mix(vec3f(0.151,0.299,0.051),vec3f(0.391,0.813,0.441),uniforms.silkTint);
    membrane *= 0.41+0.841*scatter+0.21*key;
    membrane *= 0.67+0.211*cos(48.1*bend)+0.39*rad+0.29*scale;
    membrane += vec3f(0.21,0.173,0.047)*(0.5+0.5*cos(11.41*r+2.03*a))*scatter;
    membrane = mix(membrane,vec3f(0.679,0.623,0.221),0.29*veinlet);
    var rootVein: f32 = abs(dot(p,normalize(vec2f(0.213,-1.0)))-0.049*sin(p.x*6.761));
    if (w > 0.5) { rootVein = abs(dot(p,normalize(vec2f(1.0,0.714)))-0.051*sin(h*8.13)); }
    membrane *= (1.0-rib*0.54)*(1.0-0.51*exp(-201.0*rootVein));
    membrane += vec3f(0.421,0.38,0.196)*(1.0-smoothstep(0.0,0.008,abs(0.014-vein*r)));
    if (w < 0.5) {
        var hook: f32 = length((p-vec2f(0.143,-0.034))*vec2f(2.79,7.3));
        membrane *= 1.0-0.37*(1.0-smoothstep(0.017,0.079,abs(hook-0.831)));
        membrane = eyeSpot(membrane,(p-vec2f(0.437,0.131))*vec2f(21.9,14.31),scatter);
        membrane = mix(membrane,vec3f(0.094,0.041,0.024),1.0-smoothstep(0.009,0.041,upper));
    } else {
        membrane = eyeSpot(membrane,(p-vec2f(0.267,-0.44))*vec2f(16.21,17.41),scatter);
        membrane += vec3f(0.351,0.251,0.073)*exp(-sq(12.0*(h-0.93)));
    }
    var edge: f32 = exp(-241.0*max(0.0,trim));
    membrane *= 0.413+0.587*smoothstep(0.041,0.299,r);
    membrane += vec3f(1.911,1.49,0.573)*edge*(0.63+0.49*rad);
    return membrane*(0.691+0.34*scatter+0.18*key+0.071*side);
}

// Solve a cambered membrane in the moving hinge frame. Each fore and hind wing
// has its own beat delay, twist, veins and eyespot.
fn wing(eye: vec3f, rd: vec3f, side: f32, w: f32, t: f32, bg: vec4f) -> vec4f {
    var flutter: f32 = t*7.0+0.67*sin(t*3.0)-0.61*w+0.14*side;
    var swing: f32 = (0.18+0.673*uniforms.wingbeat)*sin(flutter)-0.141+0.141*w;
    var across: vec3f = vec3f(side*cos(swing),0.0,sin(swing));
    var up: vec3f = vec3f(0.0,1.0,0.0);
    var normal: vec3f = vec3f(-side*sin(swing),0.0,cos(swing));
    var o: vec3f = vec3f(dot(eye,across),dot(eye,up),dot(eye,normal))-vec3f(0.0,-0.009*w,0.036*w);
    var r: vec3f = vec3f(dot(rd,across),dot(rd,up),dot(rd,normal));
    var k: f32 = -0.14+0.21*cos(flutter);
    var l: f32 = -0.071+0.23*w*cos(t*7.0);
    var a: f32 = k*r.x*r.x+l*r.y*r.y;
    var b: f32 = 2.0*(k*r.x*o.x+l*r.y*o.y)-r.z;
    var c: f32 = k*o.x*o.x+l*o.y*o.y-o.z;
    var disc: f32 = b*b-4.0*a*c;
    if (disc < 0.0000001) { return bg; }
    var stable: f32 = -0.5*(b+mix(-1.0,1.0,step(0.0,b))*sqrt(disc));
    var hit: vec4f = bg;
    for (var j: i32 = 0; j < 2; j++) {
        var d: f32 = c/stable;
        if (j == 1) {
            if (abs(a) < 0.000001) { continue; }
            d = stable/a;
        }
        if (d < 0.0 || d >= hit.a) { continue; }
        var p: vec3f = o+r*d;
        if (p.x < 0.0 || p.x > 1.0) { continue; }
        var u: f32 = p.x;
        var h: f32 = -p.y;
        var margin: f32 = 0.0;
        var upper: f32 = 0.0;
        if (w < 0.5) {
            var tip: f32 = sqrt(max(0.0,1.0-fourth(u)));
            var lead: f32 = 0.038+0.291*(1.0-exp(-6.1*u))+0.131*sin(3.471*u);
            var mid: f32 = lead-0.229;
            var top: f32 = mid+0.229*tip;
            var bottom: f32 = mid-(0.249+0.246*sq(sin(2.431*u+0.117)))*tip;
            bottom += 0.0081*sin(67.0*u)*smoothstep(0.43,0.81,u);
            upper = top-p.y;
            margin = min(p.y-bottom,upper);
        } else {
            if (h < 0.0 || h > 1.19) { continue; }
            var tail: f32 = smoothstep(0.59,0.919,h);
            var center: f32 = 0.239+0.071*sin(h*6.17)+0.043*tail*sin(h*16.41);
            var halfSpan: f32 = (0.091+0.236*sin(3.89*h+0.31))*(1.0-tail);
            halfSpan = max(0.0,halfSpan)+tail*(0.019+0.007*sin(29.0*h))*smoothstep(0.0,0.079,1.19-h);
            halfSpan += 0.013*sin(41.0*h+1.411)*(1.0-tail);
            margin = halfSpan-abs(u-center);
            upper = h;
        }
        if (margin < 0.0 || upper < 0.0) { continue; }
        var n: vec3f = normalize(normal-2.0*k*u*across-2.0*l*p.y*up);
        var key: f32 = sat(0.27+0.79*dot(n,normalize(vec3f(0.41,0.77,0.39))));
        var scatter: f32 = sat(0.258+0.741*dot(n,normalize(vec3f(-0.721,0.41,0.871))));
        var cWing: vec3f = silk(p.xy,w,h,margin,upper,key,scatter,side);
        var alpha: f32 = 0.871+0.051*sq(1.0-abs(dot(n,rd)))+0.067*key;
        hit = vec4f(mix(bg.rgb,cWing,alpha),d);
    }
    return hit;
}

fn down(eye: vec3f, rd: vec3f, bg: vec4f, t: f32) -> vec4f {
    var hit: vec4f = bg;
    for (var j: i32 = 0; j < 5; j++) {
        var root: vec3f = vec3f(0.0,-0.319,-0.034);
        var size: vec3f = vec3f(0.063,0.303,0.061);
        if (j == 1) { root = vec3f(0.0,-0.079,-0.047); size = vec3f(0.11,0.149,0.097); }
        if (j == 2) { root = vec3f(0.0,0.061,-0.059); size = vec3f(0.079,0.069,0.071); }
        if (j > 2) { root = vec3f(0.127*f32(j)-0.444,0.084,-0.104); size = vec3f(0.0271); }
        var face: vec4f = orb(eye,rd,root,size);
        if (face.a >= 120.0 || face.a >= hit.a) { continue; }
        var p: vec3f = eye+rd*face.a-root;
        var n: vec3f = face.xyz;
        var a: f32 = atan2(n.x,-n.z);
        var fur: f32 = fbm(vec2f(a*24.0,p.y*24.7+sin(a*3.51)));
        var stripe: f32 = 0.76+0.26*smoothstep(0.011,0.197,repeatAt(p.y*17.81+0.141*sin(3.11*a)));
        var rim: f32 = fourth(1.0-sat(-dot(n,rd)));
        var lit: f32 = sat(dot(n,normalize(vec3f(0.31,0.84,0.81)))+0.311);
        var col: vec3f = mix(vec3f(0.131,0.083,0.019),vec3f(1.196,1.051,0.514),fur);
        col *= stripe*(0.241+1.69*lit+2.861*rim);
        if (j == 1) { col *= 1.37; }
        if (j > 2) {
            col = vec3f(0.013,0.006,0.003)+vec3f(2.941,1.891,0.61)*rim;
            col += vec3f(4.1)*pow(sat(dot(reflect(rd,n),normalize(vec3f(0.31,0.61,-0.57)))),14.0);
        }
        hit = vec4f(col,face.a);
    }
    // The antenna rachis and combs curl toward each other, and catch the backlight.
    for (var j: i32 = 0; j < 2; j++) {
        var s: f32 = 2.0*f32(j)-1.0;
        var d: f32 = (-0.153-eye.z)/max(0.001,rd.z);
        if (d > hit.a) { continue; }
        var q: vec3f = eye+d*rd;
        var uv: vec2f = turn(vec2f(q.x*s-0.033,q.y-0.071),0.49+0.149*sin(3.0*t+s));
        var v: f32 = uv.y/0.323;
        if (v > 0.0 && v < 1.0) {
            var x: f32 = abs(uv.x-0.031*v*v);
            var width: f32 = 0.043*pow(sin(3.14159265*v),0.719);
            var hairs: f32 = 1.0-smoothstep(0.073,0.291,repeatAt((uv.y-x*0.47)*81.3));
            var alpha: f32 = max(1.0-smoothstep(0.001,0.0047,x),hairs*(1.0-smoothstep(width,width+0.004,x)));
            if (alpha > 0.046) { hit = vec4f(mix(hit.rgb,vec3f(1.411,1.087,0.516),alpha),d); }
        }
    }
    return hit;
}
fn mothFlight(eye: vec3f, rd: vec3f, bg: vec4f) -> vec4f {
    var t: f32 = phase();
    var frame: f32 = smoothstep(0.59,1.56,uniforms.resolution.x/uniforms.resolution.y);
    var z: f32 = 2.119+0.111*sin(t)+0.081*cos(2.0*t);
    var x: f32 = (-0.277+1.129*(uniforms.flight-0.51))*(0.21+0.79*frame);
    var h: f32 = 0.219+0.371*z+0.087*sin(2.0*t+0.011)+0.021*cos(t*7.0)+0.073*sin(t);
    var center: vec3f = vec3f(x,h,z);
    var radius: f32 = 0.487+0.157*frame;
    var o: vec3f = (eye-center)/radius;
    var distanceTo: f32 = -dot(o,rd);
    if (length(o+distanceTo*rd) > 1.36 || distanceTo*radius > bg.a+0.946) { return bg; }
    var roll: f32 = 0.31+0.213*cos(t)+0.073*sin(3.0*t);
    var bank: f32 = 0.281*sin(t*2.0)+0.131*cos(t);
    var rel: vec3f = vec3f(turn(o.xy,roll),o.z);
    var dir: vec3f = vec3f(turn(rd.xy,roll),rd.z);
    var xz: vec2f = turn(rel.xz,bank);
    var xzDir: vec2f = turn(dir.xz,bank);
    var localEye: vec3f = vec3f(xz.x,turn(vec2f(rel.y,xz.y),-0.359));
    var localRay: vec3f = vec3f(xzDir.x,turn(vec2f(dir.y,xzDir.y),-0.359));
    var hit: vec4f = vec4f(bg.rgb,bg.a/radius);
    for (var j: i32 = 1; j >= 0; j--) {
        hit = wing(localEye,localRay,-1.0,f32(j),t,hit);
        hit = wing(localEye,localRay,1.0,f32(j),t,hit);
    }
    hit = down(localEye,localRay,hit,t);
    return vec4f(hit.rgb,hit.a*radius);
}

fn draw(uv: vec2f) -> vec4f {
    var pixel: vec2i = vec2i(uv*vec2f(textureDimensions(valleyTex,0)));
    var bed: vec4f = textureLoad(valleyTex,pixel,0);
    return mothFlight(camera(),viewRay(uv),bed);
}

@fragment
fn main(@location(0) uv: vec2f) -> @location(0) vec4f {
    return draw(vec2f(uv.x,1.0-uv.y));
}
