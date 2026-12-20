// SPDX-FileCopyrightText: 2026 Noise Factor LLC
// SPDX-License-Identifier: MIT

struct Uniforms {
    resolution: vec2f,
    time: f32,
    travel: f32,
    approach: f32,
    altitude: f32,
    neon: f32,
    traffic: f32,
    rain: f32,
    focus: f32,
}
@group(0) @binding(0) var<uniform> uniforms: Uniforms;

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

fn box(p: vec2f, h: vec2f) -> f32 {
    var q: vec2f = abs(p)-h;
    return min(max(q.x,q.y),0.0)+length(max(q,vec2f(0.0)));
}

fn lineDist(p: vec2f, a: vec2f, b: vec2f) -> f32 {
    var v: vec2f = b-a;
    return length(p-a-v*sat(dot(p-a,v)/max(1e-9,dot(v,v))));
}

fn ink(d: f32, aa: f32) -> f32 {
    return 1.0-smoothstep(-aa,aa,d);
}

fn glow(r: f32, s: f32) -> f32 {
    return 1.0/(1.0+sq(r/s));
}

fn scaleView() -> f32 {
    return max(1.0/uniforms.resolution.y,1.12/uniforms.resolution.x);
}

fn view(pixel: vec2f) -> vec2f {
    return (pixel-0.5*uniforms.resolution)*scaleView();
}

fn horizon() -> f32 {
    return 0.066+0.083*(uniforms.altitude-0.5);
}
fn mile() -> f32 {
    var t: f32 = 6.2831853*fract(uniforms.time);
    // Surge out of the apex. The final mark lines up with the starting grid.
    return 90.0*fract(uniforms.time)+1.13*(uniforms.approach-0.5)+0.98*sin(4.0*t+0.72)+0.36*sin(7.0*t-1.31);
}
fn bend(t: f32) -> f32 {
    return 0.366*sin(2.0*t+0.36)+0.143*sin(3.0*t-1.12)+0.054*sin(5.0*t+1.76);
}
fn leftRacer(t: f32) -> f32 {
    return 2.57+2.11*sin(2.0*t+0.37)+0.164*sin(4.0*t);
}
fn rightRacer(t: f32) -> f32 {
    return 2.44+1.93*cos(3.0*t+1.19)+0.136*sin(5.0*t);
}
fn racingLine(t: f32) -> f32 {
    var line: f32 = 0.116*sin(2.0*t+1.12)+0.031*sin(5.0*t-0.78);
    var spaceL: f32 = smoothstep(2.57,4.42,leftRacer(t));
    var spaceR: f32 = smoothstep(2.57,4.21,rightRacer(t));
    return line+0.277*(spaceR-spaceL);
}
fn avenue(t: f32) -> f32 {
    // Ease out of the slipstream to see down the flank of the leader.
    var peek: f32 = (0.165*sin(t-0.31)+0.086*sin(2.0*t+0.61)+0.145*pow(max(0.0,sin(t-0.27)),4.0))*smoothstep(0.39,1.55,uniforms.resolution.x/uniforms.resolution.y);
    return 0.79*racingLine(t-0.087)+0.101*(uniforms.travel-0.5)-peek;
}
fn bank(t: f32) -> f32 {
    return 0.163*bend(t-0.072)+0.014*sin(5.0*t);
}
fn sight(t: f32) -> f32 {
    return 0.349*bend(t+0.096);
}
// The projected centre converges to the next straight. Inverting it in
// reciprocal depth gives the first intersection with either track edge.
fn centre(z: f32, turn: f32) -> f32 {
    return turn*z/(3.2+z);
}
fn intercept(rayX: f32, offset: f32, turn: f32) -> f32 {
    var side: f32 = sign(offset);
    var d: f32 = abs(offset);
    var v: f32 = side*rayX-d/3.2;
    var disc: f32 = v*v+1.25*d*side*(rayX-turn);
    if (disc<0.0) { return 96.0; }
    return min(96.0,2.0*d/max(0.001,v+sqrt(disc)));
}
fn signHue(h: f32) -> vec3f {
    return mix(vec3f(0.004,1.34,3.52),vec3f(3.35,0.002,0.704),smoothstep(0.33,0.58,h));
}

// Intersect the receding facades in street coordinates. Windows, roofs and
// sign housings share an address even when the camera passes the corner.
fn draw(pixel: vec2f) -> vec4f {
    var t: f32 = 6.2831853*fract(uniforms.time);
    var turn: f32 = bend(t);
    var camera: f32 = avenue(t);
    var look: f32 = sight(t);
    var p: vec2f = spin(view(pixel),bank(t))-vec2f(0.0,horizon());
    var rayX: f32 = p.x+look;
    var c: vec3f = vec3f(0.002,0.005,0.014);
    if (p.y < -0.06) { return vec4f(c,1.0); }
    var aa: f32 = scaleView();
    var m: f32 = mile();
    var bearing: f32 = 0.137*cos(2.0*t+0.36)+0.028*cos(3.0*t-1.12)-0.42*look;
    // Backlit squall over the expressway. Keep it in the same HDR surface
    // as the architecture so the wet road and the cars see the same storm.
    var stormUV: vec2f = (p+vec2f(look,0.0))*vec2f(4.7,13.4)+0.31*unit(t);
    var sky: f32 = fbm(stormUV+vec2f(0.73*noise2(stormUV*1.9)));
    var anvil: f32 = fbm(stormUV*2.8+unit(t+0.76)*0.28+vec2f(0.84*sky));
    var shelf: f32 = smoothstep(0.34,0.79,0.61*sky+0.51*anvil)*smoothstep(0.036,0.29,p.y);
    var fog: vec3f = mix(vec3f(0.067,0.005,0.196),vec3f(0.487,0.012,0.168),0.44+0.38*sin(p.x*9.0+0.6*sin(t)));
    c += fog*(0.51+1.08*sky)*exp(-3.9*p.y);
    c = mix(c,vec3f(0.012,0.007,0.068)+vec3f(0.12,0.019,0.184)*anvil,shelf);
    c += vec3f(0.396,0.007,0.083)*(4.0*shelf*(1.0-shelf))*anvil;
    // The colour ramp follows the solar disc. The slots widen towards
    // the horizon and taper to a continuous crown above the skyline.
    var solar: vec2f = p-vec2f(0.79*bearing+0.052,0.157+0.008*sin(t));
    var sunR: f32 = 0.124;
    var radial: f32 = length(solar);
    var disc: f32 = ink(radial-sunR,aa);
    var lat: f32 = 0.5+0.5*solar.y/sunR;
    var lineY: f32 = 12.0*lat;
    var gap: f32 = 0.336*(1.0-smoothstep(0.09,0.81,lat));
    var slice: f32 = mix(ink(gap-abs(fract(lineY)-0.5),aa*42.0),1.0,smoothstep(0.73,0.85,lat));
    var sun: vec3f = mix(vec3f(1.74,0.004,0.32),vec3f(2.31,0.225,0.009),smoothstep(0.21,0.59,lat));
    sun = mix(sun,vec3f(2.55,0.58,0.067),smoothstep(0.56,0.98,lat));
    var halo: f32 = exp(-10.6*max(0.0,radial-sunR));
    c += vec3f(0.29,0.004,0.082)*halo*(0.31+0.72*sky);
    c += vec3f(0.36,0.053,0.009)*glow(radial-sunR,0.017)*sat(lat);
    // The low sun is brightest at its centre. A thin layer of moving
    // cirrus filters the disc more strongly near the horizon.
    var highCloud: f32 = fbm(p*vec2f(5.8,56.0)+unit(t+0.97)*0.69+vec2f(0.57*sky));
    var optical: f32 = smoothstep(0.34,0.86,highCloud)*(1.0-smoothstep(0.02,0.96,lat));
    var limb: f32 = sqrt(sat(1.0-sq(radial/sunR)));
    c += sun*disc*slice*(0.59+0.43*limb+0.41*sky)*exp(-1.61*optical);
    c += vec3f(0.27,0.063,0.037)*optical*halo*(0.23+sky);
    // Distant stepped towers with revolving beacons.
    for (var j: i32 = 0; j<4; j++) {
        var l: f32 = f32(j);
        var u: f32 = (p.x-0.79*bearing+0.032*l*uniforms.travel)*(32.0-2.0*l)+4.1*l;
        var id: f32 = floor(u);
        var r: f32 = hashCell(vec2f(id,l));
        var h: f32 = (0.027+(0.092+0.255*smoothstep(0.068,0.19,abs(id+0.5-4.1*l)/(32.0-2.0*l)))*r*r)*(1.0-0.226*l);
        var q: vec2f = vec2f(fract(u)-0.5,p.y-h);
        var d: f32 = max(abs(q.x)-0.42,q.y);
        var cap: f32 = 0.021*r;
        var stack: f32 = max(abs(q.x+0.1)-0.16,q.y-cap);
        d = min(d,stack);
        d = min(d,max(abs(q.x)-0.23,q.y-0.011));
        d = min(d,max(abs(q.x)*0.13-0.001,q.y-0.023));
        var win: vec2f = vec2f(u*8.0,p.y*(136.0-20.0*l));
        var light: f32 = hashCell(floor(win)+vec2f(l));
        var stripe: f32 = ink(abs(fract(win.y)-0.5)-0.21,0.12);
        var wall: vec3f = vec3f(0.005,0.006,0.024)+fog*(0.28-0.079*l);
        var interiorLight: vec3f = mix(signHue(r),vec3f(1.08,0.64,0.38),0.83*step(0.71,hashCell(vec2f(id,floor(win.y*0.24)))));
        var paneWidth: f32 = min(0.48,aa*136.0);
        var mullion: f32 = ink(abs(fract(win.x)-0.5)-0.36,paneWidth);
        wall += stripe*mullion*(0.018+0.71*smoothstep(0.53,1.0,light))*interiorLight*step(q.y,0.0);
        wall += signHue(1.0-r)*0.13*ink(abs(abs(q.x)-0.37)-0.016,0.01);
        c = mix(c,wall,ink(d,aa));
        c += vec3f(1.6,0.019,0.04)*glow(length(vec2f(q.x*0.045,q.y-0.023)),0.00112)*sq(sin(t*5.0+50.0*r));
    }
    // Layers of exhaust haze separate the last towers from the road.
    var veil: f32 = glow(p.y-0.018,0.046)*glow(p.x,0.21);
    c += vec3f(0.64,0.006,0.124)*veil*(0.13+0.41*sky)*exp(-17.0*max(0.0,p.y));
    for (var j: i32 = 0; j<3; j++) {
        var l: f32 = 2.0-f32(j);
        var plane: f32 = 1.26+0.52*l;
        var left: f32 = intercept(rayX,-plane-camera,turn);
        var right: f32 = intercept(rayX,plane-camera,turn);
        var z: f32 = min(left,right);
        var side: f32 = 2.0*step(right,left)-1.0;
        if (z>29.0) { continue; }
        var u: f32 = (z+m)*0.5+3.4*l;
        var id: f32 = floor(u);
        var r: f32 = hashCell(vec2f(floor(9.0*fract(id/9.0)+0.1),side*(l+1.0)));
        var q: vec2f = vec2f(fract(u),p.y*z);
        var a: f32 = aa*z;
        // Break the corridor into clusters with gaps to the rear skyline.
        var h: f32 = 0.66+3.65*r;
        h *= 0.34+0.66*smoothstep(0.09,0.54,r+0.12*l);
        h *= 1.0-0.89*smoothstep(2.46+1.4*l,8.1+1.6*l,z);
        var mask: f32 = ink(max(abs(q.x-0.5)-0.475,q.y-h),a)*(1.0-smoothstep(11.0,29.0,z));
        var hue: vec3f = signHue(r);
        var front: vec3f = vec3f(0.004,0.0009,0.014)+vec3f(0.024,0.003,0.061)*noise2(q*vec2f(30.0,4.0));
        // Floor slabs, cladding and lit offices have separate frequencies.
        var windows: vec2f = q*vec2f(17.0,10.0);
        var lit: f32 = hashCell(floor(windows)+vec2f(floor(r*98.0)));
        var pane: vec2f = abs(fract(windows)-vec2f(0.5));
        var shine: f32 = ink(max(pane.x-0.39,pane.y-0.27),min(0.31,a*9.0));
        var tier: f32 = hashCell(vec2f(floor(windows.y),floor(93.0*r)));
        var office: vec3f = mix(vec3f(1.26,0.027,0.32),vec3f(0.24,0.287,1.46),step(0.47,tier));
        var tenancy: f32 = hashCell(vec2f(floor(windows.y*0.37),floor(33.0*r)));
        office = mix(office,vec3f(1.49,0.82,0.36),0.94*step(0.68,tenancy));
        // Project beyond each pane into the nearest wall, ceiling or
        // back of the office. The visible wall changes around the bend.
        var roomLight: f32 = sq(sat((lit-0.41)*2.1))*tier;
        var parallax: f32 = 1.0-smoothstep(0.005,0.017,a);
        var interior: f32 = 0.54;
        if (shine>0.0 && parallax>0.0 && q.y>0.32 && roomLight>0.001) {
            var room: vec2f = fract(windows)-vec2f(0.5);
            var tangent: f32 = turn*(1.0-sq(3.2/(3.2+z)));
            var sightline: vec3f = vec3f(8.5,10.0*p.y,7.3*max(0.03,side*(rayX-tangent)));
            var endWall: vec3f = vec3f(0.46-room.x,0.34-room.y,0.61+0.26*lit)/sightline;
            var stop: f32 = min(endWall.x,min(endWall.y,endWall.z));
            var point: vec3f = vec3f(room,0.0)+sightline*stop;
            var cornice: f32 = glow(point.y-0.268,0.036+3.0*a);
            var ceiling: f32 = smoothstep(0.29,0.34,point.y);
            var strip: f32 = glow(point.z-0.17-0.43*tier,0.045+4.0*a);
            var shade: f32 = smoothstep(-0.29,0.11,point.y)*exp(-2.6*point.z);
            var falloff: f32 = 0.071+0.53*shade+cornice*0.94+ceiling*(0.22+strip*2.4);
            interior = mix(interior,falloff,parallax);
        }
        front += office*shine*(0.007+roomLight*interior*1.41)*step(0.32,q.y);
        // Grazing glass reflects the opposite bank of signs.
        var incident: f32 = sat(1.0-abs(rayX-centre(z,turn)));
        var echo: f32 = glow(q.y-0.19-0.14*r-0.073*sin(3.14*q.x),0.023);
        front += signHue(0.5-0.48*side)*sq(incident)*shine*(0.009+0.19*echo)*(0.18+uniforms.rain);
        front *= 0.76+0.24*step(0.026,abs(fract(51.0*q.x)-0.5));
        var floorLamp: f32 = max(abs(q.y-0.233),0.017*abs(fract(q.x*6.0)-0.5));
        front += hue*(0.04+0.42*uniforms.neon)*glow(floorLamp,0.006);
        front += hue*0.11*glow(abs(q.x-0.08),0.011);
        // Light pools under the awnings break up the long, low walls.
        var bay: f32 = abs(fract(q.x*8.0)-0.5);
        var slat: f32 = glow(q.y-0.173,0.005)*ink(bay-0.33,3.2*a);
        var wash: f32 = glow(q.y-0.143,0.056)*glow(bay,0.26);
        front += mix(hue,vec3f(0.91,0.67,0.54),0.41)*(0.15+uniforms.neon)*(0.31*slat+0.07*wash);
        front *= 1.0-0.67*glow(bay-0.45,0.049)*ink(q.y-0.278,a);
        var outline: f32 = min(abs(abs(q.x-0.5)-0.464),0.55*abs(q.y-h+0.021));
        front += hue*(0.087+uniforms.neon*0.41)*glow(outline,0.004);
        var conduit: f32 = min(abs(q.y-0.288),abs(q.y-0.316));
        front += hue*(0.08+0.66*uniforms.neon)*glow(conduit,0.0045);
        // Recessed luminous louvers and curved signal traces behind wet glass.
        var v: vec2f = q-vec2f(0.21+0.51*r,0.394+0.71*r);
        var size: vec2f = vec2f(0.04+0.122*(1.0-r),0.186+0.51*r);
        var d: f32 = box(v,size);
        if (d<0.095) {
            var power: f32 = (0.22+uniforms.neon)*(0.93+0.07*sin(7.0*t+57.0*r));
            var uv: vec2f = v/size;
            front = mix(front,vec3f(0.002,0.004,0.008),ink(d-0.011,a));
            var phase: f32 = length(vec2f(uv.x-0.67,1.91*uv.y+0.18*sin(t*2.0+11.0*r)));
            var halo: f32 = abs(fract(phase*3.26)-0.5);
            var louver: f32 = abs(fract(8.0*uv.y+0.59*abs(uv.x))-0.5);
            var figure: f32 = mix(halo,louver,step(0.46,r));
            var shineLine: f32 = ink(figure-0.073,a*14.0)*ink(d+0.017,a);
            var metal: f32 = step(0.037,abs(fract(81.0*q.y)-0.5));
            hue = mix(hue,vec3f(2.84,0.103,0.027),step(0.817,r));
            front += hue*power*(0.24*glow(d,0.005)+0.048*glow(d,0.04)+shineLine*metal);
            front += vec3f(0.069,0.054,0.117)*shineLine;
        }
        var neonBar: f32 = max(abs(q.x-0.89),abs(q.y-0.86)-0.51);
        front += hue*uniforms.neon*glow(neonBar,0.005)*step(0.37,r);
        var shaft: f32 = noise2(vec2f((p.x+0.09*p.y)*57.0,p.y*2.1)+unit(t+side)*0.42);
        front += (fog+vec3f(0.091,0.035,0.169)*shaft*uniforms.rain)*(1.0-exp(-0.066*z))*0.52;
        c = mix(c,front,mask);
    }
    // An elevated guideway with a steel web, insulators and tension wires.
    if (p.y>0.024) {
        var atDeck: f32 = 0.93/p.y;
        var span: f32 = floor((atDeck+m)/6.0+0.5);
        var depth: f32 = 6.0*span-m;
        var g: vec2f = vec2f((rayX-centre(depth,turn))*depth+camera,p.y*depth-0.93);
        var aaDeck: f32 = aa*max(0.6,depth);
        var beam: f32 = min(abs(abs(g.y)-0.093)-0.016,abs(g.y+0.058)-0.007);
        var brace: f32 = max(abs(abs(fract(g.x*4.2)-0.5)-abs(g.y*4.8))-0.057,abs(g.y)-0.091);
        var girder: f32 = max(min(beam,brace),abs(g.x)-1.49);
        var fade: f32 = smoothstep(0.55,1.1,depth)*(1.0-smoothstep(8.0,21.0,depth));
        var rail: f32 = abs(abs(g.x)-0.81);
        girder = min(girder,max(rail-0.054,abs(g.y+0.061)-0.119));
        var iron: vec3f = vec3f(0.003,0.006,0.012)+0.058*signHue(0.5+g.x)*glow(girder,0.006);
        c = mix(c,iron,ink(girder,aaDeck)*fade);
        var emitter: f32 = box(vec2f(abs(g.x)-0.584,g.y+0.121),vec2f(0.106,0.009));
        c += vec3f(2.21,0.035,0.551)*fade*(glow(emitter,0.012)+0.16*glow(emitter,0.065));
        var shaft: f32 = max(0.0,-g.y-0.122);
        var beamFog: f32 = glow(abs(g.x)-0.584,0.079+0.31*shaft)*exp(-4.17*shaft);
        c += vec3f(0.53,0.068,0.19)*uniforms.rain*beamFog*smoothstep(0.0,0.063,shaft)*fade;
        // A chequered timing gantry once per lap. The other spans cue the bend.
        var finish: f32 = 1.0-step(0.5,abs(span-15.0*floor((span+7.0)/15.0)));
        var panel: f32 = box(g,vec2f(0.738,0.088));
        var squares: vec2f = floor((g+vec2f(0.735,0.088))*22.72727);
        var checker: f32 = step(0.5,fract(0.5*(squares.x+squares.y)));
        var board: vec3f = vec3f(0.006,0.001,0.012)+vec3f(1.58,1.32,1.24)*checker;
        var lampUV: vec2f = vec2f(fract(g.x*4.0+0.5)-0.5,g.y*4.0);
        var cue: f32 = (2.0*step(0.0,turn)-1.0)*lampUV.x;
        var arrow: f32 = max(abs(cue+0.79*abs(lampUV.y)-0.11)-0.051,abs(lampUV.y)-0.237);
        var direction: f32 = ink(arrow,4.0*aaDeck)*smoothstep(0.06,0.22,abs(turn));
        var signal: vec3f = vec3f(0.016,0.001,0.039)+vec3f(2.76,0.19,0.012)*direction;
        var lampMask: f32 = ink(abs(g.x)-0.358,aaDeck)*smoothstep(0.05,0.25,abs(turn));
        var cover: f32 = mix(lampMask,1.0,finish)*ink(panel,aaDeck)*fade;
        c = mix(c,mix(signal,board,finish),cover);
        c += vec3f(0.16,1.05,1.51)*glow(panel,0.008)*fade*finish;
        var track: f32 = abs(abs(rayX-centre(1.22/p.y,turn)+camera*p.y/1.22)-p.y*0.517);
        var lines: f32 = abs(track-0.024*p.y)-0.001;
        c = mix(c,vec3f(0.006,0.012,0.029),ink(lines,aa)*0.93*smoothstep(0.028,0.102,p.y));
    }
    // Suspended luminaires pass down both sides of the expressway.
    for (var i: i32 = 0; i<10; i++) {
        var z: f32 = 2.0*f32(10-i)-2.0*fract(0.5*m);
        var across: f32 = (rayX-centre(z,turn))*z+camera;
        if (z<0.48 || abs(across)>1.61 || p.y*z>1.68) { continue; }
        var q: vec2f = vec2f(abs(across),p.y*z);
        var a: f32 = aa*z;
        var pole: f32 = min(lineDist(q,vec2f(0.94,-0.18),vec2f(0.94,0.78)),lineDist(q,vec2f(0.94,0.78),vec2f(0.61,0.93)));
        c = mix(c,vec3f(0.009,0.016,0.038),ink(pole-0.015,a));
        var v: vec2f = q-vec2f(0.626,0.926);
        c += mix(vec3f(0.012,0.38,0.98),vec3f(0.89,0.018,0.72),smoothstep(-0.31,0.31,across))*smoothstep(0.48,0.88,z)*(1.0-smoothstep(18.0,20.0,z))*(glow(length(v),0.041)+6.8*glow(length(v*vec2f(0.32,1.0)),0.009)+0.72*glow(length(v*vec2f(0.029,1.0)),0.006)+0.12*glow(length(v),0.18));
    }
    return vec4f(c,1.0);
}

@fragment
fn main(@builtin(position) pos: vec4f) -> @location(0) vec4f { return draw(pos.xy); }
