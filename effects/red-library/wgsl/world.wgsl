// SPDX-FileCopyrightText: 2026 Noise Factor LLC
// SPDX-License-Identifier: MIT

struct Uniforms {
    resolution: vec2f,
    time: f32,
    travel: f32,
    approach: f32,
    altitude: f32,
    orbit: f32,
    polish: f32,
    lamps: f32,
    veil: f32,
    motes: f32,
    focus: f32,
}
@group(0) @binding(0) var<uniform> uniforms: Uniforms;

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
    return vec3f(0.31*(uniforms.travel-0.5),0.44*(uniforms.altitude-0.5),-5.54+0.21*(uniforms.approach-0.5));
}
fn viewRay(uv: vec2f) -> vec3f {
    var film: vec2f = (uv-vec2f(0.5))*uniforms.resolution/min(uniforms.resolution.y,uniforms.resolution.x*1.31);
    film = turn(film,0.041*(uniforms.travel-0.5));
    var yz: vec2f = turn(vec2f(film.y,0.785),0.557-0.046*(uniforms.altitude-0.5));
    var xz: vec2f = turn(vec2f(film.x,yz.y),0.177*(uniforms.travel-0.5));
    return normalize(vec3f(xz.x,yz.x,xz.y));
}

fn azimuth(p: vec2f) -> f32 { return atan2(p.y,p.x)*0.159154943+0.25; }
fn spiral() -> f32 { return -fract(uniforms.time)+0.007*(uniforms.travel-0.5); }
fn squareWave(x: f32) -> f32 { return abs(fract(x)-0.5); }
fn cylinder(eye: vec3f, ray: vec3f, radius: f32) -> vec2f {
    var a: f32 = max(0.0001,dot(ray.xz,ray.xz));
    var b: f32 = dot(eye.xz,ray.xz);
    var c: f32 = dot(eye.xz,eye.xz)-radius*radius;
    var det: f32 = b*b-a*c;
    if (det <= 0.0) { return vec2f(199.0); }
    var root: f32 = sqrt(det);
    return (vec2f(-b)+vec2f(-root,root))/a;
}

fn lightLevel(p: vec3f) -> f32 {
    return 0.71+0.29*sin(6.28318531*spiral()+0.61*p.y+0.49*p.x);
}
fn brass(p: vec3f, n: vec3f, ray: vec3f, patina: f32) -> vec3f {
    var reflection: vec3f = reflect(ray,n);
    var glint: f32 = pow(sat(dot(reflection,normalize(vec3f(-0.61,0.77,0.321)))),19.0);
    var strip: f32 = 1.0-smoothstep(0.0,0.081,abs(reflection.y-0.56));
    var rim: f32 = sq(1.0-sat(-dot(ray,n)));
    var hot: f32 = 0.11+0.87*sat(n.y*0.86-0.56*n.x);
    var lamp: f32 = pow(sat(dot(reflection,normalize(vec3f(0.2,-2.11,0.0)-p))),18.0);
    var wear: f32 = 0.39+0.91*patina;
    var gold: vec3f = mix(vec3f(0.18,0.033,0.009),vec3f(0.91,0.42,0.093),patina);
    var col: vec3f = gold*wear*(0.33*hot+0.34*rim+0.014+0.036*lightLevel(p));
    col += vec3f(1.81,0.94,0.316)*wear*(0.39*strip+2.91*glint+1.41*lamp);
    return col*(0.43+1.12*uniforms.polish);
}

// Radial coordinates repeat once per revolution, as the viewer drops two floors.
fn course(p: vec3f) -> f32 {
    return (p.y+1.91)/3.27+2.0*spiral();
}

fn stacks(p: vec3f, rd: vec3f) -> vec3f {
    var bearing: f32 = azimuth(p.xz)+spiral();
    var shelf: f32 = course(p);
    var y: f32 = fract(shelf);
    var id: f32 = floor(2.0*fract(shelf*0.5));
    var slot: f32 = bearing*22.0;
    var x: f32 = fract(slot)-0.5;
    var row: f32 = floor(8.0*y);

    var patina: f32 = 0.17+0.71*noise2(vec2f(119.0*x,146.0*y));
    var rib: f32 = abs(x);
    var inward: vec3f = normalize(vec3f(-p.x,0.0,-p.z));
    var tangent: vec3f = vec3f(-inward.z,0.0,inward.x);
    var lampX: f32 = (0.5-rib)*2.47;
    var lampY: f32 = (y-0.61)*3.27;
    var d: f32 = length(vec2f(lampX,lampY));
    var shine: f32 = 0.11+1.37*uniforms.lamps/(0.31+5.41*d*d);
    var wine: vec3f = vec3f(0.182,0.004,0.002);
    var gilded: vec3f = vec3f(1.06,0.61,0.161);
    var back: f32 = smoothstep(0.05,0.31,y)*smoothstep(0.0,0.091,0.5-abs(x));
    var col: vec3f = wine;
    if (rib < 0.421) {
        var salt: f32 = hashCell(vec2f(floor(22.0*fract(bearing)),id+row));
        var dy: f32 = fract(y*8.0);
        var u: f32 = (x+0.5)*(23.0+floor(7.9*salt))+0.46*salt;
        var key: f32 = floor(u)+101.0*row;
        var a: f32 = hashCell(vec2f(key,42.0*floor(22.0*fract(bearing))+id));
        var b: f32 = hashCell(vec2f(key,18.0+row));
        var height: f32 = 0.61+0.31*b;
        var h: f32 = dy/height;
        var w: f32 = abs(fract(u+0.24*(a-0.46)*dy)-0.5);
        var spine: f32 = 0.16+0.88*sqrt(sat(1.0-4.21*sq(w)));
        var leather: vec3f = mix(vec3f(0.031,0.004,0.003),vec3f(0.58,0.014,0.005),a);
        if (a < 0.073) { leather = vec3f(0.014,0.105,0.096); }
        leather = mix(leather,vec3f(0.42,0.12,0.021),step(0.91,b));
        var bands: f32 = smoothstep(0.39,0.468,squareWave(h*3.0+0.48));
        var foil: f32 = smoothstep(0.29,0.45,squareWave(13.0*h+6.14*a))*step(0.56,h)*step(h,0.81)*step(w,0.31);
        var stamp: f32 = 1.0-smoothstep(0.041,0.109,abs(length(vec2f(w,(h-0.33)*3.1))-0.19));
        leather += gilded*(0.39*bands+0.38*foil+0.39*stamp)*(0.19+1.11*patina)*(0.24+a);
        col = leather*spine*back*(0.19+0.93*patina);
        if (dy > height || w > 0.479) { col = wine*0.061; }
        if (dy < 0.091) {
            col = wine*(0.29+0.79*patina)+gilded*exp(-76.0*abs(dy-0.063));
        }
        col *= 0.63+0.39*smoothstep(0.021,0.23,dy);
        col *= 0.79+1.29*shine;
    } else {
        var groove: f32 = sin(219.91149*x);
        var fluting: f32 = sat(0.39+0.57*groove);
        col = wine*(0.21+0.47*patina+1.69*fluting);
        col += vec3f(0.27,0.023,0.021)*sq(fluting)*shine;
        var trim: f32 = min(abs(0.435-rib),squareWave(y+0.51));
        if (trim < 0.007 || y < 0.069 || y > 0.91) {
            var normal: vec3f = normalize(inward+0.76*tangent*groove+vec3f(0.0,sin(248.0*y),0.0));
            col = brass(p,normal,rd,patina)*2.41;
        }
    }
    col += vec3f(1.7,0.46,0.062)*uniforms.lamps*(0.86*exp(-6.61*d)+0.081*exp(-1.21*d));
    return col;
}

fn sconce(p: vec3f, rd: vec3f, h: f32, x: f32) -> vec3f {
    var r: f32 = length(vec2f(x,h));
    var shade: f32 = sqrt(sat(1.0-sq(r/0.186)));
    var col: vec3f = vec3f(6.9,2.36,0.581)*(0.24+0.77*shade)*(0.26+uniforms.lamps);
    var bezel: f32 = min(abs(h+0.041),abs(x-0.114*shade));
    if (bezel < 0.012 || abs(h) > 0.156 || r > 0.162) {
        col = vec3f(0.79,0.26,0.051)*(0.043+0.26*shade+0.26*sq(cos(147.0*h)));
    }
    return col;
}

fn baluster(u: f32, y: f32) -> f32 {
    var x: f32 = (fract(u)-0.5)*0.59;
    var d: f32 = length(vec2f(x,y));
    var angle: f32 = azimuth(vec2f(x,y+0.000001));
    var wheel: f32 = min(abs(d-0.213)-0.012,abs(d-0.169)-0.006);
    var radial: f32 = max(d-0.208,squareWave(angle*10.0)*d*0.71-0.006);
    var rail: f32 = min(0.294-abs(x)-0.021,abs(abs(y)-0.274)-0.029);
    var brace: f32 = min(rail,min(wheel,min(radial,d-0.041)));
    return min(brace,abs(y-0.343)-0.041);
}

fn archive(eye: vec3f, rd: vec3f) -> vec4f {
    var t: f32 = cylinder(eye,rd,8.67).y;
    var p: vec3f = eye+rd*t;
    var color: vec3f = stacks(p,rd);
    var s: f32 = cylinder(eye,rd,8.32).y;
    var lamp: vec3f = eye+rd*s;
    var lampX: f32 = squareWave((azimuth(lamp.xz)+spiral())*22.0+0.5)*2.382;
    var lampY: f32 = (fract(course(lamp))-0.61)*3.27;
    if (length(vec2f(lampX,lampY)) < 0.186 || (abs(lampY) < 0.24 && lampX < 0.044)) {
        color = sconce(lamp,rd,lampY,lampX);
        t = s;
    }
    var glare: f32 = length(vec2f(lampX,lampY));
    color += vec3f(1.41,0.34,0.032)*uniforms.lamps*(0.081/(0.012+glare*glare)+0.14*exp(-1.8*glare));
    var rimT: f32 = cylinder(eye,rd,6.62).y;
    var rim: vec3f = eye+rd*rimT;
    var edge: f32 = course(rim);
    var gate: f32 = fract(edge);
    var a: f32 = azimuth(rim.xz)+spiral();
    var u: f32 = a*72.0;
    var y: f32 = gate*3.27-0.42;
    var bar: f32 = baluster(u,y);
    var noise: f32 = 0.21+0.59*noise2(vec2f(5.0*fract(u),36.0*y));
    var n: vec3f = normalize(vec3f(-rim.x,sin(y*41.0)*6.1,-rim.z));
    var brasswork: vec3f = brass(rim,n,rd,noise);
    if (gate < 0.027 || gate > 0.916) {
        return vec4f(brasswork*(0.21+0.53*sq(sin(131.0*gate))),rimT);
    }
    if (bar < 0.0 && y < 0.41) {
        return vec4f(brasswork*(0.69+0.42*sin(u*6.28318531)),rimT);
    }
    var floorY: f32 = (floor(edge)-2.0*spiral())*3.27-1.91;
    var floorT: f32 = (rim.y-floorY)/max(0.0001,-rd.y)+rimT;
    if (floorT < t && rd.y < 0.0) {
        var q: vec3f = eye+rd*floorT;
        var radius: f32 = length(q.xz);
        var v: f32 = azimuth(q.xz)+spiral();
        var grain: f32 = noise2(vec2f(fract(v)*331.0,radius*68.21));
        var inlay: f32 = exp(-87.0*abs(radius-6.91))+exp(-87.0*abs(radius-8.01));
        color = vec3f(0.161,0.033,0.009)*(0.13+0.26*grain)+vec3f(0.81,0.29,0.063)*inlay;
        color += vec3f(1.81,0.47,0.079)*uniforms.lamps*exp(-22.0*squareWave(v*22.0+0.5))*grain;
        t = floorT;
    }
    return vec4f(color,t);
}

fn stairsAngle(p: vec3f) -> f32 {
    return azimuth(p.xz)+0.007*(uniforms.travel-0.5);
}
fn pitchHeight(p: vec3f) -> f32 {
    return 13.08*(fract((p.y+1.91)/13.08+stairsAngle(p)+0.5)-0.5);
}

fn sphereHit(eye: vec3f, ray: vec3f, center: vec3f, radius: f32) -> vec4f {
    var q: vec3f = eye-center;
    var b: f32 = dot(q,ray);
    var h: vec3f = q-b*ray;
    var delta: f32 = radius*radius-dot(h,h);
    if (delta <= 0.0 || b >= 0.0) { return vec4f(0.0,0.0,0.0,199.0); }
    var f: f32 = sqrt(delta);
    return vec4f((h-f*ray)/radius,-b-f);
}


fn patinated(p: vec3f, n: vec3f, rd: vec3f, uv: vec2f) -> vec3f {
    var mottling: f32 = noise2(uv*35.0);
    var pits: f32 = noise2(uv*329.0);
    var grain: f32 = noise2(uv*vec2f(46.0,147.0));
    var grime: f32 = sat(0.31*mottling+0.49*pits+0.34*grain-0.027);
    var bent: vec3f = normalize(n+vec3f(0.19*pits-0.095,0.13*mottling-0.065,0.11*grain-0.055));
    var r: vec3f = reflect(rd,bent);
    var y: f32 = sat(0.47+0.53*r.y);
    var a: f32 = azimuth(r.xz)+spiral();
    var c: f32 = squareWave(22.0*a);
    var lamp: f32 = exp(-5.4*c-12.0*abs(y-0.67));
    var window: f32 = pow(sat(dot(r,normalize(vec3f(-0.39,0.93,0.24)))),11.0);
    var sheen: vec3f = brass(p,bent,rd,grime);
    var light: vec3f = vec3f(1.0,0.49,0.173)*(0.052+lamp*3.6+0.11*y+window*2.7);
    return (sheen*0.51+light*(0.12+0.49*grime))*(0.41+0.62*grime);
}

// The newel heads echo the etched meridians of the brass model overhead.
fn finial(p: vec3f, n: vec3f, rd: vec3f) -> vec3f {
    var a: f32 = azimuth(n.xz);
    var uv: vec2f = vec2f(2.0*a,asin(clamp(n.y,-1.0,1.0))*0.31830989);
    var meridian: f32 = squareWave(a*16.0);
    var circle: f32 = squareWave(uv.y*9.0+0.5);
    var ecliptic: f32 = squareWave(dot(n,vec3f(0.21,0.64,-0.37))*5.0);
    var line: f32 = min(circle,min(meridian,ecliptic));
    var gold: f32 = 1.0-smoothstep(0.012,0.059,line);
    var equator: f32 = 1.0-smoothstep(0.002,0.019,abs(abs(n.y)-0.062));
    var col: vec3f = patinated(p,n,rd,uv*0.46);
    return col*(0.59+0.91*gold+1.29*equator)+vec3f(0.39,0.19,0.048)*(0.46*gold+equator);
}

// The helix and the camera share a screw motion. Cut a horizontal tread
// at each rise and use the radial planes for the risers between treads.
fn steps(eye: vec3f, rd: vec3f, behind: vec4f) -> vec4f {
    var hit: vec4f = behind;
    var inside: vec2f = cylinder(eye,rd,3.88);
    var last: f32 = min(cylinder(eye,rd,6.65).y,hit.a);
    var dy: f32 = 0.068125;
    var clocking: f32 = 0.007*(uniforms.travel-0.5);
    if (rd.y < -0.001) {
        var tick: f32 = floor((eye.y+5.51)/dy);
        var stride: f32 = -dy/rd.y;
        var dist: f32 = (eye.y+5.51-dy*tick)/(-rd.y);
        for (var i: i32 = 0; i < 128; i++) {
            if (dist > last) { break; }
            if (dist > inside.x && dist < inside.y) {
                var skip: f32 = ceil((inside.y-dist)/stride);
                dist += skip*stride;
                tick -= skip;
                if (dist > last) { break; }
            }
            var p: vec3f = eye+rd*dist;
            var angle: f32 = -stairsAngle(p);
            var v: f32 = 96.0*(fract(angle+tick/96.0+0.5)-0.5);
            var radius: f32 = length(p.xz);
            if (abs(v) <= 0.5 && radius >= 3.88 && radius <= 6.65) {
                var u: f32 = radius-3.88;
                var rim: f32 = min(u,2.77-u);
                var dentil: f32 = squareWave(14.0*u);
                var metal: f32 = noise2(vec2f(37.0*u,11.0*v+tick));
                var lattice: f32 = abs(length(vec2f(dentil,v*3.8))-0.41);
                var swirl: f32 = min(lattice,abs(0.23-abs(v+0.11*sin(u*32.64))));
                var hot: vec3f = brass(p,vec3f(0.0,1.0,0.0),rd,metal);
                hot /= vec3f(1.0)+hot*1.41;
                var col: vec3f = vec3f(0.051,0.019,0.014)*(0.58+1.13*metal);
                col += hot*(0.38*(1.0-smoothstep(0.03,0.105,swirl))+0.63*smoothstep(0.38,0.47,abs(v)));
                if (rim < 0.086) { col += hot*0.51; }
                col += vec3f(0.17,0.047,0.012)*metal*sq(sin(6.283185*angle*11.0+69.11504*fract(uniforms.time)));
                hit = vec4f(col*(0.26+0.74*smoothstep(0.0,0.19,rim)),dist);
                break;
            }
            if (abs(v) < 6.0) {
                var edge: vec2f = turn(vec2f(0.0,-1.0),6.28318531*((tick-0.5)/96.0-clocking));
                var right: vec2f = vec2f(-edge.y,edge.x);
                var denom: f32 = dot(rd.xz,right);
                if (abs(denom) > 0.00001) {
                    var t: f32 = -dot(eye.xz,right)/denom;
                    var q: vec3f = eye+rd*t;
                    var r: f32 = dot(q.xz,edge);
                    if (t >= dist && t < min(dist+stride,last) && r > 3.88 && r < 6.65) {
                        var lathe: f32 = sq(sin(104.0*r));
                        hit = vec4f(vec3f(0.069,0.024,0.009)*(0.23+lathe),t);
                        break;
                    }
                }
            }
            dist += stride;
            tick -= 1.0;
        }
    }
    for (var j: i32 = 0; j < 3; j++) {
        var radius: f32 = 3.88+0.051*(f32(j)-1.0);
        var roots: vec2f = cylinder(eye,rd,radius);
        for (var i: i32 = 0; i < 2; i++) {
            var t: f32 = roots[i];
            if (t < 0.0 || t > hit.a) { continue; }
            var p: vec3f = eye+t*rd;
            var v: f32 = 6.54*(fract((p.y+5.51)/6.54-stairsAngle(p)+0.5)-0.5);
            var u: f32 = -stairsAngle(p)*48.0;
            var dist: f32 = baluster(u,(v-0.47)*0.81);
            var cap: f32 = abs(v-0.935);
            if (cap > 0.081 && (j != 1 || v > 0.87 || (dist > 0.0 && v > 0.104) || v < -0.23)) { continue; }
            var d: f32 = 0.18+0.63*noise2(vec2f(8.0*u,39.0*v));
            var n: vec3f = normalize(vec3f(p.x,53.0*(v-0.935),p.z));
            if (cap > 0.081) {
                n = normalize(vec3f(p.x+4.1*sin(19.0*u),sin(v*23.0)*5.2,p.z));
            }
            if (dot(n,rd) > 0.0) { n = -n; }
            var metal: vec3f = brass(p,n,rd,d);
            var rim: f32 = 0.46+0.44*sq(sin(106.0*v));
            if (v > -0.18 && v < 0.014) { rim = 0.067; }
            hit = vec4f(metal*rim,t);
        }
    }
    // A second rail hugs the edge of the stair beside the galleries.
    var outer: f32 = cylinder(eye,rd,6.51).y;
    if (outer < hit.a) {
        var p: vec3f = eye+outer*rd;
        var v: f32 = 6.54*(fract((p.y+5.51)/6.54-stairsAngle(p)+0.5)-0.5);
        var u: f32 = stairsAngle(p)*72.0;
        var d: f32 = baluster(u,(v-0.49)*0.84);
        if ((d < 0.0 && v <= 0.87) || abs(v-0.92) < 0.048 || abs(v) < 0.103) {
            var n: vec3f = normalize(vec3f(-p.x,4.9*sin(41.0*v),-p.z));
            var gilt: vec3f = brass(p,n,rd,0.26+0.39*noise2(vec2f(6.0*u,v*41.0)));
            hit = vec4f(gilt*(0.34+0.41*sq(sin(72.0*v))),outer);
        }
    }
    var chainR: f32 = cylinder(eye,rd,6.39).y;
    if (chainR < hit.a) {
        var p: vec3f = eye+chainR*rd;
        var v: f32 = 6.54*(fract((p.y+5.51)/6.54-stairsAngle(p)+0.5)-0.5);
        var x: f32 = 1.67*squareWave(stairsAngle(p)*24.0+0.5);
        var d: f32 = length(vec2f(x,v-1.48));
        if (d < 0.144 || (x < 0.023 && v > 0.89 && v < 1.56)) {
            var lit: vec3f = vec3f(0.116,0.043,0.013);
            if (d < 0.125 && abs(v-1.48) < 0.103) {
                lit += vec3f(5.7,2.08,0.42)*uniforms.lamps;
            }
            hit = vec4f(lit,chainR);
        }
        var shine: f32 = uniforms.lamps*0.031/(0.019+d*d);
        hit = vec4f(hit.rgb+vec3f(1.06,0.32,0.061)*shine,hit.a);
    }
    // Solid boss at the top of every fourth post, repeated on deeper turns.
    for (var j: i32 = 0; j < 12; j++) {
        var a: f32 = f32(j)/12.0-0.029;
        var q: vec2f = turn(vec2f(0.0,-3.88),6.28318531*(a-clocking));
        var t: f32 = dot(q-eye.xz,rd.xz)/max(0.0001,dot(rd.xz,rd.xz));
        if (t < 0.0 || t > hit.a+0.36) { continue; }
        var top: f32 = -4.376+6.54*a;
        top += 6.54*floor((eye.y+rd.y*t-top)/6.54+0.5);
        var center: vec3f = vec3f(q.x,top,q.y);
        var h: vec4f = sphereHit(eye,rd,center,0.129);
        if (h.a < hit.a) {
            var p: vec3f = eye+rd*h.a;
            hit = vec4f(finial(p,h.xyz,rd),h.a);
        }
        var base: vec4f = sphereHit(eye,rd,center-vec3f(0.0,0.138,0.0),0.102);
        if (base.a < hit.a) {
            var rib: f32 = sin(base.y*19.0);
            var n: vec3f = normalize(base.xyz+vec3f(0.0,0.37*rib,0.0));
            hit = vec4f(brass(eye+base.a*rd,n,rd,0.65)*(0.79+0.66*rib),base.a);
        }
    }

    // The near rail has a horizontal lip wide enough to catch a moving reflection.
    if (rd.y < -0.001) {
        var dist: f32 = (-0.894-eye.y)/rd.y;
        for (var k: i32 = 0; k < 5; k++) {
            var pos: vec3f = eye+dist*rd;
            var r2: f32 = max(dot(pos.xz,pos.xz),0.01);
            var tangent: f32 = rd.y+2.08175*(pos.x*rd.z-pos.z*rd.x)/r2;
            if (abs(tangent) < 0.001) { break; }
            dist -= (pos.y+0.894+13.08*stairsAngle(pos))/tangent;
        }
        var p: vec3f = eye+dist*rd;
        var u: f32 = stairsAngle(p);
        var v: f32 = length(p.xz)-5.09;
        if (u > -0.095 && u < 0.046 && dist > 0.0 && dist < hit.a && abs(v) <= 0.073 && abs(pitchHeight(p)-1.016) < 0.007) {
            var n: vec3f = normalize(vec3f(-0.411*p.z,5.09,0.411*p.x)+vec3f(p.x,0.0,p.z)*sin(61.0*v)*0.16);
            var bronze: vec3f = patinated(p,n,rd,vec2f(u*34.0,v));
            var trim: f32 = 1.0-smoothstep(0.002,0.005,abs(abs(v)-0.058));
            hit = vec4f(bronze+vec3f(0.46,0.21,0.093)*trim,dist);
        }
    }
    for (var j: i32 = 0; j < 3; j++) {
        var radius: f32 = 5.09+0.067*(f32(j)-1.0);
        var roots: vec2f = cylinder(eye,rd,radius);
        for (var i: i32 = 0; i < 2; i++) {
            var t: f32 = roots[i];
            if (t < 0.0 || t > hit.a) { continue; }
            var p: vec3f = eye+t*rd;
            if (stairsAngle(p) > 0.046 || stairsAngle(p) < -0.095) { continue; }
            var v: f32 = pitchHeight(p);
            var u: f32 = stairsAngle(p)*48.0;
            var dist: f32 = baluster(u,(v-0.47)*0.81);
            var cap: f32 = abs(v-0.935);
            if (cap > 0.081 && (j != 1 || v > 0.87 || (dist > 0.0 && v > 0.104) || v < -0.23)) { continue; }
            var d: f32 = noise2(vec2f(21.0*u,105.0*v));
            var n: vec3f = normalize(vec3f(p.x,53.0*(v-0.935),p.z));
            if (cap > 0.081) {
                n = normalize(vec3f(p.x+4.1*sin(19.0*u),sin(v*23.0)*5.2,p.z));
            }
            if (dot(n,rd) > 0.0) { n = -n; }
            var metal: vec3f = brass(p,n,rd,d);
            var rim: f32 = 0.26+0.34*sq(sin(106.0*v));
            if (cap < 0.081) {
                metal = patinated(p,n,rd,vec2f(u*0.74,v));
                rim = 0.51+0.36*sq(sin(106.0*v));
            }
            if (v > -0.18 && v < 0.014) { rim = 0.067; }
            hit = vec4f(metal*rim,t);
        }
    }
    for (var j: i32 = 0; j < 2; j++) {
        var a: f32 = f32(j)/16.0-0.022;
        var q: vec2f = turn(vec2f(0.0,-5.09),6.28318531*(a-clocking));
        var t: f32 = dot(q-eye.xz,rd.xz)/max(0.0001,dot(rd.xz,rd.xz));
        if (t < 0.0 || t > hit.a+0.36) { continue; }
        var top: f32 = -0.776-13.08*a;
        top += 13.08*floor((eye.y+rd.y*t-top)/13.08+0.5);
        var center: vec3f = vec3f(q.x,top,q.y);
        var h: vec4f = sphereHit(eye,rd,center,0.129);
        if (h.a < hit.a) {
            var p: vec3f = eye+rd*h.a;
            hit = vec4f(finial(p,h.xyz,rd),h.a);
        }
        var base: vec4f = sphereHit(eye,rd,center-vec3f(0.0,0.138,0.0),0.102);
        if (base.a < hit.a) {
            var rib: f32 = sin(base.y*19.0);
            var n: vec3f = normalize(base.xyz+vec3f(0.0,0.37*rib,0.0));
            hit = vec4f(brass(eye+base.a*rd,n,rd,0.65)*(0.79+0.66*rib),base.a);
        }
    }
    return hit;
}

// Intersect the axial caps and the inside and outside faces of a band.
// Return the visible face normal and its distance along the eye ray.
fn bandHit(q: vec3f, rd: vec3f, axis: vec3f, radius: f32, halfWidth: f32, thickness: f32, limit: f32) -> vec4f {
    var a: f32 = dot(q,axis);
    var b: f32 = dot(rd,axis);
    var u: vec3f = q-axis*a;
    var v: vec3f = rd-axis*b;
    var den: f32 = dot(v,v);
    var hit: vec4f = vec4f(0.0,0.0,0.0,limit);
    if (abs(b) > 0.00001) {
        var t: f32 = (-a-sign(b)*halfWidth)/b;
        if (t > 0.0 && t < hit.a && abs(length(q+rd*t-axis*(a+t*b))-radius) < thickness) {
            hit = vec4f(-axis*sign(b),t);
        }
    }
    if (den > 0.00001) {
        var center: f32 = -dot(u,v)/den;
        var delta: vec3f = u+v*center;
        var d: f32 = dot(delta,delta);
        for (var i: i32 = 0; i < 2; i++) {
            var side: f32 = 1.0-2.0*f32(i);
            var r: f32 = radius+side*thickness;
            if (r*r > d) {
                var t: f32 = center-side*sqrt((r*r-d)/den);
                if (t > 0.0 && t < hit.a && abs(a+t*b) < halfWidth) {
                    hit = vec4f((u+t*v)*(side/r),t);
                }
            }
        }
    }
    return hit;
}

fn orreryHit(eye: vec3f, rd: vec3f, behind: vec4f, origin: vec3f, scale: f32, t: f32) -> vec4f {
    var q: vec3f = (eye-origin)/scale;
    var reach: f32 = dot(-q,rd);
    var offset: vec3f = q+reach*rd;
    if (reach < 0.0 || dot(offset,offset) > 6.36 || (reach-2.53)*scale > behind.a) { return behind; }
    var hit: vec4f = vec4f(behind.rgb,behind.a/scale);
    var sun: vec4f = sphereHit(q,rd,vec3f(0.0),0.508);
    var gold: vec3f = vec3f(1.0,0.472,0.132);
    if (sun.a < hit.a) {
        var n: vec3f = sun.xyz;
        var u: f32 = azimuth(n.xz);
        var line: f32 = min(squareWave(u*16.0+0.5),squareWave(n.y*5.0+0.5));
        var hot: f32 = noise2(vec2f(27.0*cos(u*6.28318531+t)+n.y*7.1,34.0*n.y+17.0*sin(u*6.28318531+t)));
        var plasma: vec3f = gold*(0.58+2.48*hot+1.54*sat(-dot(rd,n)))*(0.53+uniforms.lamps);
        plasma *= 0.011+0.989*smoothstep(0.014,0.057,line);
        hit = vec4f(plasma,sun.a);
    }
    var phase: f32 = t+uniforms.orbit*0.76;
    var ink: f32 = 0.0;
    var cut: f32 = 0.0;
    var polishKey: f32 = 0.0;
    var normal: vec3f = vec3f(0.0);
    for (var j: i32 = 0; j < 10; j++) {
        if (j > 4 && scale < 0.85) { break; }
        var i: f32 = f32(j);
        var theta: f32 = phase+2.113*i;
        var lean: f32 = 0.68+1.12*sin(theta+i);
        var ring: f32 = 2.04-0.141*i;
        var width: f32 = 0.037+0.013*sin(i*4.2);
        if (j == 0) { lean = -0.069+0.15*(uniforms.orbit-0.5); width = 0.161; }
        if (j == 1) { lean = 1.5707963; width = 0.049; }
        if (j == 2) { lean = 0.851; width = 0.091; }
        var axis: vec3f = vec3f(cos(theta)*sin(lean),cos(lean),sin(theta)*sin(lean));
        var tangent: vec3f = vec3f(-sin(theta),0.0,cos(theta));
        var bitangent: vec3f = cross(tangent,axis);
        var h: vec4f = bandHit(q,rd,axis,ring,width,0.019,hit.a);
        if (h.a < hit.a) {
            var pos: vec3f = q+rd*h.a;
            var u: f32 = azimuth(vec2f(dot(pos,bitangent),dot(pos,tangent)));
            var v: f32 = dot(pos,axis)/width;
            var tooth: f32 = squareWave(u*153.0)*0.71;
            var edge: f32 = abs(v);
            var line: f32 = abs(edge-0.776);
            var disc: f32 = floor(20.0*fract(u));
            var stamp: vec2f = vec2f((fract(u*20.0)-0.5)*2.24,v);
            var crest: f32 = length(stamp);
            var lunar: f32 = min(0.47-crest,length(stamp+vec2f(0.36*sin(disc*1.5707963),0.0))-0.379);
            var filigree: f32 = min(abs(crest-0.59),abs(v-0.47*cos(6.28318531*60.0*u)));
            ink = 0.0;
            cut = 0.0;
            if (edge > 0.73 && tooth < 0.128) { cut = 0.66; }
            if (line < 0.046 || edge > 0.94) { ink = 0.71; }
            if (j == 0 || j == 2) {
                if (lunar > 0.0 || filigree < 0.039) { ink = 1.0; } else if (edge < 0.72) { cut = 0.75; }
            }
            polishKey = noise2(vec2f(224.0*u,7.0*v));
            normal = normalize(h.xyz+axis*0.094*sin(11.0*v));
            hit = vec4f(vec3f(0.0),h.a);
        }
        if (j < 5) {
            var a: f32 = 0.497+i*0.367;
            var pos: vec3f = (tangent*cos(a)+bitangent*sin(a))*ring;
            var planet: vec4f = sphereHit(q,rd,pos,0.121-0.015*i);
            if (planet.a < hit.a) {
                normal = planet.xyz;
                cut = 0.3;
                ink = 0.41;
                polishKey = 0.23+0.72*sq(sin(13.0*planet.y));
                hit = vec4f(vec3f(0.0),planet.a);
            }
        }
    }
    if (dot(normal,normal) > 0.5) {
        var p: vec3f = q+rd*hit.a;
        var facing: vec3f = normalize(-p);
        var lit: f32 = sat(dot(facing,normal));
        var rim: f32 = sq(1.0-sat(-dot(rd,normal)));
        var metal: vec3f = brass(p+vec3f(0.0,-2.11,0.0),normal,rd,0.16+0.71*polishKey);
        metal += gold*(0.031+0.35*lit+0.053*rim)*(0.45+0.68*polishKey);
        hit = vec4f(metal*(1.29-cut)+gold*ink*(0.41+0.86*lit),hit.a);
    }
    return vec4f(hit.rgb,hit.a*scale);
}

fn mobile(eye: vec3f, rd: vec3f, before: vec4f, anchor: vec3f, size: f32, t: f32) -> vec4f {
    var hit: vec4f = orreryHit(eye,rd,before,anchor,size,t);
    var q: vec3f = (eye-anchor)/size;
    var wire: f32 = cylinder(q,rd,0.021).x;
    if (wire > 0.0 && wire*size < hit.a) {
        var p: vec3f = q+rd*wire;
        if (p.y >= -2.31) {
            var joint: f32 = sq(sin(51.0*p.y));
            hit = vec4f(vec3f(0.41,0.18,0.051)*(0.14+0.78*joint),wire*size);
        }
    }
    if (abs(q.x*rd.z-q.z*rd.x) < 0.19) {
        for (var k: i32 = 0; k < 10; k++) {
            var signY: f32 = 2.0*step(5.0,f32(k))-1.0;
            var f: f32 = fract(0.2*f32(k));
            var pos: vec3f = vec3f(0.0,signY*(1.81+f*0.65),0.0);
            var h: vec4f = sphereHit(q,rd,pos,0.062+0.058*sq(cos(f*7.91)));
            if (h.a*size < hit.a) {
                hit = vec4f(brass(q+rd*h.a,h.xyz,rd,0.71),h.a*size);
            }
        }
    }
    return hit;
}

fn draw(uv: vec2f) -> vec4f {
    var t: f32 = 6.28318531*fract(uniforms.time);
    var rd: vec3f = viewRay(uv);
    var eye: vec3f = camera();
    var hit: vec4f = steps(eye,rd,archive(eye,rd));
    var anchor: vec3f = vec3f(-0.158,-2.09+0.102*cos(t),0.17);
    hit = mobile(eye,rd,hit,anchor,0.966,t);
    hit = mobile(eye,rd,hit,vec3f(-1.68,-6.84+0.46*sin(t),0.79),0.41,t+1.21);
    hit = mobile(eye,rd,hit,vec3f(0.77,-9.86,1.41),0.36,t+4.71);
    hit = mobile(eye,rd,hit,vec3f(0.0,-16.33,2.62),0.67,t-1.37);
    var p: vec3f = eye+rd*hit.a;
    // Integrate through the air column. Keep gallery lamps visible in the haze.
    var smoke: f32 = 1.0-exp(-0.021*uniforms.veil*hit.a*(0.42+0.83*smoothstep(7.0,43.0,-p.y)));
    var mist: vec3f = vec3f(0.21,0.081,0.043)+vec3f(0.97,0.351,0.102)*smoothstep(9.0,64.0,-p.y);
    var col: vec3f = mix(hit.rgb,mist,smoke);
    var offset: vec3f = anchor-eye;
    var along: f32 = min(hit.a,dot(offset,rd));
    var distanceSun: f32 = length(offset-rd*along);
    col += vec3f(0.98,0.41,0.113)*exp(-1.9*distanceSun)*uniforms.lamps;
    var shafts: f32 = 0.0;
    for (var i: i32 = 0; i < 9; i++) {
        var dist: f32 = (f32(i)+0.5)*min(13.0,hit.a)/9.0;
        var a: vec3f = eye+dist*rd;
        var b: vec2f = vec2f(a.x+0.43*a.y+3.59,a.z+1.46+0.097*a.y);
        var shadow: f32 = noise2(b*vec2f(3.6,0.91)+vec2f(0.0,sin(t)));
        var ray: f32 = sq(shadow)*exp(-0.49*dot(b,b));
        shafts += ray;
    }
    col += vec3f(1.14,0.65,0.28)*shafts*uniforms.veil*min(13.0,hit.a)*0.105;
    return vec4f(col*vec3f(1.08,0.945,0.97),hit.a);
}

@fragment
fn main(@location(0) uv: vec2f) -> @location(0) vec4f {
    return draw(vec2f(uv.x,1.0-uv.y));
}
