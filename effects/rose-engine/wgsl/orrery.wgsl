// SPDX-FileCopyrightText: 2026 Noise Factor LLC
// SPDX-License-Identifier: MIT

struct Uniforms {
    resolution: vec2f,
    time: f32,
    travel: f32,
    approach: f32,
    altitude: f32,
    palette: f32,
    light: f32,
    inclination: f32,
    precession: f32,
    corona: f32,
    incense: f32,
    polish: f32,
    dust: f32,
}
@group(0) @binding(0) var<uniform> uniforms: Uniforms;
@group(0) @binding(1) var sceneTex: texture_2d<f32>;

fn hashCell(p: vec2f) -> f32 {
    var h: u32 = (u32(i32(p.x))*1597334677u) ^ (u32(i32(p.y))*3812015801u);
    h = (h ^ (h >> 16u))*2246822519u;
    h = (h ^ (h >> 13u))*3266489917u;
    return f32(h ^ (h >> 16u))*2.32830643654e-10;
}

fn noise2(p: vec2f) -> f32 {
    var i: vec2f = floor(p);
    var f: vec2f = fract(p);
    f = f*f*(vec2f(3.0)-2.0*f);
    return mix(mix(hashCell(i),hashCell(i+vec2f(1.0,0.0)),f.x),
               mix(hashCell(i+vec2f(0.0,1.0)),hashCell(i+vec2f(1.0)),f.x),f.y);
}

fn fbm(p: vec2f) -> f32 {
    var q: vec2f = p;
    var a: f32 = 0.52;
    var h: f32 = 0.0;
    for (var i: i32 = 0; i<5; i++) {
        h += a*noise2(q);
        q = vec2f(1.72*q.x-1.13*q.y,1.13*q.x+1.72*q.y)+vec2f(3.75);
        a *= 0.5;
    }
    return h;
}

fn sat(a: f32) -> f32 {
    return clamp(a,0.0,1.0);
}

fn sq(x: f32) -> f32 {
    return x*x;
}

fn unit(a: f32) -> vec2f {
    return vec2f(cos(a),sin(a));
}

fn spin(p: vec2f, a: f32) -> vec2f {
    var cs: vec2f = unit(a);
    return vec2f(dot(vec2f(cs.x,-cs.y),p),dot(cs.yx,p));
}

fn sector(a: f32, n: f32) -> f32 {
    return (fract(a*n*0.159154943+0.5)-0.5)*(6.2831853/n);
}

fn ink(d: f32, aa: f32) -> f32 {
    return 1.0-smoothstep(-aa,aa,d);
}

fn glow(r: f32, s: f32) -> f32 {
    return 1.0/(1.0+sq(r/s));
}

fn angleOf(p: vec2f) -> f32 {
    return atan2(p.y,p.x+1e-8);
}

fn scaleView() -> f32 {
    return max(1.0/uniforms.resolution.y,1.12/uniforms.resolution.x);
}

fn view(pixel: vec2f) -> vec2f {
    return (pixel-0.5*uniforms.resolution)*scaleView();
}

// The rose window is on the far wall. Turn the camera up slightly
// so the verticals converge as the eye moves down the aisle.
fn eyePoint() -> vec3f {
    return vec3f(0.35*(uniforms.travel-0.5),-0.087+0.134*(uniforms.altitude-0.5),1.0-0.96/(0.82+0.31*uniforms.approach));
}

fn pitch() -> vec2f {
    return unit(0.096+0.014*(uniforms.altitude-0.5));
}

fn nave(pixel: vec2f) -> vec2f {
    var s: vec2f = view(pixel);
    var cs: vec2f = pitch();
    var eye: vec3f = eyePoint();
    var ray: vec2f = vec2f(s.x,cs.x*s.y+0.96*cs.y)/max(0.08,0.96*cs.x-cs.y*s.y);
    return eye.xy+ray*(1.0-eye.z);
}

fn brass(s: f32) -> vec3f {
    var f: f32 = sat(s);
    return vec3f(0.013,0.007,0.004)+vec3f(0.41,0.198,0.061)*sq(f)+vec3f(1.75,1.1,0.49)*sq(sq(sq(f)));
}
// The carrier turns independently of the engraved scale. Its pinions
// roll on the scale's teeth. Compose the relative rotations in the
// carrier frame to keep the teeth in register as the axis precesses.
fn escapement(base: vec3f, v: vec2f, t: f32, a: f32) -> vec3f {
    var r: f32 = length(v);
    if (r<0.227 || r>0.343) { return base; }
    var theta: f32 = angleOf(v);
    var carrier: f32 = t+0.31*sin(2.0*t)+0.27*uniforms.precession;
    var along: f32 = sector(theta-carrier,8.0);
    var axis: f32 = theta-along;
    var hub: vec2f = 0.287*unit(axis);
    var p: vec2f = v-hub;
    var rho: f32 = length(p);
    var roll: f32 = axis+6.0*(axis+t)-0.19634954;
    var phi: f32 = angleOf(p)-roll;
    var engraving: f32 = 0.59+0.23*cos(3.0*theta+t)+0.13*sin(9.0*theta-2.0*t);
    var pitch: f32 = cos(96.0*(theta+t));
    var spur: f32 = max(0.24-r,r-0.246-0.0034*clamp(1.66*pitch,-1.0,1.0));
    var c: vec3f = mix(base,vec3f(0.003,0.002,0.001),ink(spur-0.0017,a));
    c = mix(c,brass(engraving+0.17*glow(spur,0.0016)),ink(spur,a));
    // Slender bows connect the jewel bearings. The links are open so
    // the moving patterns in the stained glass remain visible.
    var gap: f32 = abs(along);
    var bow: f32 = r-0.286+0.021*sin(8.0*gap);
    var link: f32 = max(abs(bow)-0.0021,gap-0.397);
    var rails: f32 = min(abs(r-0.333),abs(r-0.337));
    var pin: f32 = max(abs(r-0.308)-0.024,abs(gap-0.392699)*r-0.0018);
    var brace: f32 = min(link,min(rails-0.00104,pin));
    c = mix(c,vec3f(0.004,0.003,0.002),ink(brace-0.0016,a));
    c = mix(c,brass(0.061+engraving+0.16*sin(48.0*theta)),ink(brace,a));
    if (rho<0.055) {
        var tooth: f32 = clamp(1.71*cos(16.0*phi),-1.0,1.0);
        var edge: f32 = rho-0.0407-0.0034*tooth;
        var spoke: f32 = abs(sector(phi-0.39*rho/0.041,6.0))*rho;
        var lattice: f32 = min(spoke-0.00195,min(rho-0.011,0.0317-rho));
        var part: f32 = max(edge,lattice);
        var bright: f32 = 0.55+0.17*cos(phi*3.0)+0.18*cos(theta*4.0)+0.13*tooth;
        var polishLine: f32 = glow(part+0.00138,0.00089);
        c *= 1.0-0.78*ink(part-0.003,0.0027);
        c = mix(c,brass(bright+0.38*polishLine),ink(part,a));
        var chamfer: f32 = min(abs(rho-0.0347),abs(rho-0.0097));
        c = mix(c,brass(0.63+0.24*cos(angleOf(p)-t)),ink(chamfer-0.00092,a));
        var spec: f32 = glow(length(p-vec2f(-0.0021,0.0024)),0.00146);
        var ruby: vec3f = mix(vec3f(0.32,0.009,0.008),vec3f(0.006,0.214,0.291),0.5+0.5*cos(axis*4.0));
        c = mix(c,ruby+vec3f(1.9,1.6,1.33)*spec,ink(rho-0.006,a));
    }
    return c;
}

fn globe(p: vec2f, sunward: vec2f, r: f32, h: f32) -> vec3f {
    var u: vec2f = p/r;
    var n: vec3f = vec3f(u,sqrt(max(0.0,1.0-dot(u,u))));
    var l: vec3f = normalize(vec3f(sunward,0.11));
    var sun: f32 = dot(n,l);
    var edge: f32 = 1.0-n.z;
    var reflected: vec3f = 2.0*n.z*n-vec3f(0.0,0.0,1.0);
    var band: f32 = sin(reflected.y*18.0+h*4.0);
    var portal: f32 = glow(reflected.y-0.34,0.19)*sq(sin(6.0*reflected.x));
    var glint: f32 = sat(dot(l,reflected));
    var jewel: vec3f = vec3f(0.005,0.006,0.013)+vec3f(0.11,0.16,0.241)*portal;
    jewel += brass(sat(sun+0.04*band))*0.54+vec3f(1.71,1.25,0.79)*sq(sq(sq(glint)));
    jewel += vec3f(0.42,0.164,0.043)*sq(edge)*sat(sun+0.31);
    jewel += vec3f(0.23,0.117,0.04)*glow(abs(u.y)-0.27,0.041)*sat(0.54+sun);
    var t: f32 = 6.2831853*fract(uniforms.time);
    var equator: vec2f = spin(u,h*0.84+0.35*cos(2.0*t));
    var roll: f32 = 0.5+0.5*sin((h+3.0)*t+3.17*equator.x+8.7*equator.y);
    var enamel: vec3f = mix(vec3f(0.28,0.033,0.008),vec3f(0.015,0.142,0.226),0.5+0.5*cos(3.14*h));
    jewel += enamel*sat(0.49+sun)*(0.36+0.64*roll);
    jewel += vec3f(0.46,0.291,0.069)*glow(abs(equator.y)-0.381,0.043)*sat(sun+0.38);
    return jewel;
}
fn orrery(under: vec3f, v: vec2f, a: f32, t: f32) -> vec3f {
    var c: vec3f = under;
    var r: f32 = length(v);
    var theta: f32 = angleOf(v);
    var clock: f32 = theta+t;
    var major: f32 = r*abs(sector(clock,24.0));
    var minor: f32 = r*abs(sector(clock,144.0));
    var rim: f32 = min(abs(r-0.241),abs(r-0.222));
    var scaleBand: f32 = max(abs(r-0.2315)-0.009,0.0);
    var graduations: f32 = min(max(abs(r-0.231)-0.007,major-0.00131),max(abs(r-0.236)-0.003,minor-0.00068));
    var etched: f32 = abs(length(unit(sector(clock+0.1308997,24.0))*r-vec2f(0.23,0.0))-0.004);
    var engraved: f32 = 0.48+0.22*cos(3.0*theta)+0.16*sin(11.0*clock)+0.09*cos(59.0*clock);
    c = mix(c,brass(0.41*engraved),ink(scaleBand-0.002,a));
    c = mix(c,brass(0.24+engraved),ink(min(graduations,etched-0.00058),a));
    c = mix(c,brass(engraved+0.35*glow(rim,0.0012)),ink(rim-0.0023,a));
    c += vec3f(0.38,0.165,0.032)*glow(rim-0.00074,0.00044);
    var limb: f32 = r-0.061;
    var ray: f32 = theta-0.54+2.0*t;
    if (r<0.184) {
        var field: vec2f = unit(theta)*vec2f(21.0)+vec2f(r*33.0)*unit(2.0*t);
        var wisps: f32 = fbm(field);
        var coronaFalloff: f32 = exp(-abs(limb)*(41.0-16.0*uniforms.corona));
        c *= 1.0-0.91*glow(limb,0.064);
        c += vec3f(2.07,0.791,0.178)*sq(wisps)*(0.31+uniforms.corona)*coronaFalloff*ink(r-0.153,0.03);
        // Arching streams of plasma follow moving magnetic loops. Sweep
        // their footpoints along the black limb before the near orbits.
        var warp: f32 = 0.18*sin(theta*4.0+3.0*t)+0.16*sin(6.0*theta-2.0*t);
        var radius: f32 = 0.016+0.014*uniforms.corona;
        var phase: f32 = theta-2.0*t+warp;
        var local: vec2f = unit(sector(phase,7.0))*r;
        var circle: f32 = length((local-vec2f(0.057,0.0))*vec2f(0.65,1.26));
        var braid: f32 = circle-radius*(0.45+0.59*wisps);
        var prominence: f32 = glow(braid,0.00166)+0.71*glow(braid+0.006,0.0013);
        var rise: f32 = 0.51+0.49*cos(38.0*theta-8.0*t+11.0*warp);
        var flare: f32 = (0.13+uniforms.corona)*sq(wisps+0.23*rise)*ink(r-0.124,0.036);
        c += vec3f(2.76,0.63,0.061)*prominence*flare;
        c += vec3f(0.94,0.413,0.036)*sq(rise)*flare*glow(limb,0.029);

    }
    c = mix(c,vec3f(0.0004,0.0006,0.0014),ink(limb,a));
    var bead: f32 = glow(1.0-cos(ray),0.0032);
    var flaring: f32 = (0.09+bead)*(0.31+uniforms.corona);
    c += vec3f(2.74,1.21,0.347)*(0.64+0.37*cos(ray))*glow(limb,0.00154);
    c += vec3f(4.23,2.8,1.64)*flaring*glow(limb,0.0042);
    // Use the signed height of the projected orbit at each intersection.
    // The near half of a tilted rail can pass behind a closer planet.
    // A rim can cover a fraction of a pixel. Store premultiplied colour
    // and coverage together, including the outline around the brass.
    var layers: array<vec4f, 8>;
    var depths: array<f32, 8>;
    var hits: i32 = 0;
    var eclipse: f32 = ink(limb,a);
    for (var i: i32 = 0; i<4; i++) {
        var k: f32 = f32(i);
        var tilt: f32 = 0.22+0.45*uniforms.inclination+0.154*sin((2.0+k)*t+1.4*k);
        var axis: f32 = t+1.27*k+0.91*uniforms.precession+0.32*cos(2.0*t+1.36*k);
        var amplitude: f32 = sqrt(1.0-tilt*tilt);
        var u: vec2f = spin(v,-axis);
        var rad: f32 = 0.214-0.025*k;
        var plane: vec2f = vec2f(u.x,u.y/tilt);
        var len: f32 = length(plane);
        var d: f32 = (len-rad)*max(len,0.001)/max(0.001,length(vec2f(plane.x,plane.y/tilt)));
        var wire: f32 = min(abs(d)-0.0015,abs(d-0.0045)-0.00047);
        var z: f32 = plane.y*amplitude;
        if (wire<0.001+a) {
            var sheen: f32 = 0.44+0.23*cos(41.0*u.x+1.6*k)+0.17*sin(88.0*u.y+t);
            var notch: f32 = abs(sector(angleOf(plane)+t,32.0))*rad;
            sheen += 0.19*glow(notch,0.00141);
            var fill: f32 = ink(wire,a);
            var outline: f32 = ink(wire-0.001,a)*(1.0-fill);
            var metal: vec3f = brass(sheen+0.41*glow(d+0.00065,0.0009));
            var color: vec3f = vec3f(0.008,0.005,0.003)*outline+metal*fill;
            var visibility: f32 = 1.0-eclipse*step(z,0.0);
            layers[hits] = vec4f(color,outline+fill)*visibility;
            depths[hits] = z;
            hits++;
        }
        var phi: f32 = (k+2.0)*t+1.7*k+0.38*sin(3.0*t+1.3*k);
        var centreMoon: vec2f = spin(unit(phi)*vec2f(rad,rad*tilt),axis);
        var offset: vec2f = v-centreMoon;
        var radius: f32 = 0.013+0.0031*k;
        var depth: f32 = rad*sin(phi)*amplitude+sqrt(max(0.0,radius*radius-dot(offset,offset)));
        if (length(offset)<radius+a) {
            var opacity: f32 = ink(length(offset)-radius,a)*(1.0-eclipse*step(depth,0.0));
            var sphere: vec3f = globe(offset,-normalize(centreMoon),radius,k);
            layers[hits] = vec4f(sphere,1.0)*opacity;
            depths[hits] = depth;
            hits++;
        }
    }
    // Sort just the visible fragments, then composite from back to front.
    for (var j: i32 = 1; j<hits; j++) {
        var z: f32 = depths[j];
        var layer: vec4f = layers[j];
        var index: i32 = j;
        for (var m: i32 = j; m>0; m--) {
            if (depths[m-1]<=z) { break; }
            layers[m] = layers[m-1];
            depths[m] = depths[m-1];
            index = m-1;
        }
        depths[index] = z;
        layers[index] = layer;
    }
    for (var j: i32 = 0; j<hits; j++) {
        var layer: vec4f = layers[j];
        c = layer.rgb+(1.0-layer.a)*c;
    }
    var spot: vec2f = v-0.061*unit(0.54-2.0*t);
    c += vec3f(1.58,1.01,0.47)*uniforms.corona*glow(length(spot*vec2f(0.089,1.0)),0.0017)*ink(r-0.21,0.02);
    return c;
}
fn draw(pixel: vec2f) -> vec4f {
    var p: vec2f = nave(pixel);
    var v: vec2f = vec2f(p.x+0.157*(uniforms.travel-0.5),p.y);
    var a: f32 = scaleView();
    var t: f32 = 6.2831853*fract(uniforms.time);
    var c: vec3f = textureLoad(sceneTex,vec2i(pixel),0).rgb;
    // Integrate shafts along lines to the clerestory.
    var towardLight: vec2f = (vec2f(0.16*sin(t),0.33+0.061*cos(3.0*t))-p)*(0.84+0.29*uniforms.approach)/a;
    var shaft: vec3f = vec3f(0.0);
    var grain: f32 = hashCell(floor(pixel));
    for (var i: i32 = 0; i<15; i++) {
        var pos: vec2f = pixel+towardLight*((f32(i)+grain)*0.048);
        var b: vec2i = clamp(vec2i(pos),vec2i(0),vec2i(uniforms.resolution)-vec2i(1));
        shaft += textureLoad(sceneTex,b,0).rgb;
    }
    c += shaft*uniforms.incense*0.029;
    var scale: f32 = 0.87+0.016*sin(t)-0.037*uniforms.approach;
    var extent: f32 = 0.338*scale;
    var ceiling: f32 = nave(0.976*uniforms.resolution).y-extent;
    var wanted: f32 = 0.128-0.084*(uniforms.altitude-0.5)+0.021*sin(t*3.0);
    var top: f32 = 0.5*(wanted+ceiling-sqrt(sq(wanted-ceiling)+0.000196));
    var low: f32 = extent-0.201;
    var hub: f32 = 0.5*(top+low+sqrt(sq(top-low)+0.000121));
    v.y = p.y-hub;
    v.x += 0.026*sin(2.0*t+0.7);
    v /= scale;
    var chain: f32 = abs(abs(v.x)-0.156);
    if (v.y>0.292) {
        c = mix(c,brass(0.49+0.34*sin(v.y*610.0)),ink(abs(chain-0.00132)-0.00098,a));
    }
    if (length(v)<0.35) {
        c = escapement(c,v,t,a/scale);
        if (length(v)<0.259) { c = orrery(c,v,a/scale,t); }
    }
    return vec4f(c,1.0);
}

@fragment
fn main(@builtin(position) pos: vec4f) -> @location(0) vec4f { return draw(pos.xy); }
