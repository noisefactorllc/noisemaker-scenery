// SPDX-FileCopyrightText: 2026 Noise Factor LLC
// SPDX-License-Identifier: MIT

struct Uniforms {
    resolution: vec2f,
    time: f32,
    travel: f32,
    approach: f32,
    altitude: f32,
    sunset: f32,
    storm: f32,
    curl: f32,
    ferrous: f32,
    sway: f32,
    charge: f32,
    buoyancy: f32,
}
@group(0) @binding(0) var<uniform> uniforms: Uniforms;
@group(0) @binding(1) var skyTex: texture_2d<f32>;
@group(0) @binding(2) var sandTex: texture_2d<f32>;
@group(0) @binding(3) var seedTex: texture_2d<f32>;
@group(0) @binding(4) var maskTex: texture_2d<f32>;
@group(0) @binding(5) var peakTex: texture_2d<f32>;
@group(0) @binding(6) var tuftTex: texture_2d<f32>;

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

fn sweep() -> f32 { return 6.28318530718*fract(uniforms.time); }
fn bell(d: f32) -> f32 { return exp(-d*d); }

fn origin() -> f32 { return 42.0*fract(uniforms.travel); }
fn camera() -> vec3f {
    var t: f32 = sweep();
    return vec3f(1.471*(uniforms.approach-0.5)+0.419*cos(t),0.917+1.171*uniforms.altitude+0.117*sin(2.0*t),origin());
}
fn viewRay(uv: vec2f) -> vec3f {
    var t: f32 = sweep();
    var tall: f32 = 1.0-smoothstep(0.731,1.491,uniforms.resolution.x/uniforms.resolution.y);
    var p: vec2f = (uv-vec2f(0.5))*uniforms.resolution/min(uniforms.resolution.y,1.23*uniforms.resolution.x);
    p = turn(p,0.017*sin(t));
    var yz: vec2f = turn(vec2f(p.y,1.03-0.291*tall),-0.011-0.057*sin(t*2.0)-0.109*tall);
    var xz: vec2f = turn(vec2f(p.x,yz.y),0.071*cos(t+1.1)+0.041*sin(2.0*t));
    return normalize(vec3f(xz.x,yz.x,xz.y));
}
fn west() -> vec3f { return normalize(vec3f(0.279,0.039,1.0)); }

fn tile(p: vec2f, size: f32) -> f32 {
    var l: vec2f = floor(p);
    var f: vec2f = fract(p);
    f *= f*(vec2f(3.0)-2.0*f);
    var a: vec2f = l-floor(l/size)*size;
    var b: vec2f = a+vec2f(1.0);
    b -= floor(b/size)*size;
    return mix(mix(hashCell(a),hashCell(vec2f(b.x,a.y)),f.x),
               mix(hashCell(vec2f(a.x,b.y)),hashCell(b),f.x),f.y);
}
fn mineral(p: vec2f, size: f32) -> f32 {
    var v: vec2f = vec2f(p*size/42.0);
    return 0.53*tile(v,size)+0.27*tile(v*2.0,size*2.0)+0.139*tile(v*4.0,size*4.0)+0.061*tile(v*8.0,size*8.0);
}

fn relief(p: vec2f) -> vec4f {
    var q: vec2f = fract(p/42.0+vec2f(0.5,0.0))*768.0-vec2f(0.5);
    var f: vec2f = fract(q);
    var a: vec2i = (vec2i(floor(q))+vec2i(768))%vec2i(768);
    var b: vec2i = (a+vec2i(1))%vec2i(768);
    return mix(mix(textureLoad(sandTex,a,0),textureLoad(sandTex,vec2i(b.x,a.y),0),f.x),
               mix(textureLoad(sandTex,vec2i(a.x,b.y),0),textureLoad(sandTex,b,0),f.x),f.y);
}

fn sky(d: vec3f) -> vec3f {
    var theta: f32 = 0.0;
    if (dot(d.xz,d.xz)>0.00000001) { theta = atan2(d.x,d.z); }
    var h: f32 = (2.0*step(0.0,d.y)-1.0)*(sqrt(0.271*0.271+2.916*abs(d.y))-0.271)/1.458;
    var p: vec2f = vec2f(864.0*((2.0*step(0.0,theta)-1.0)*(sqrt(1.183*1.183+7.8343706*abs(theta))-1.183)/3.9171853+1.0)-0.5,clamp(256.0*(h+1.0)-0.5,0.0,510.99));
    var f: vec2f = fract(p);
    var u: i32 = (i32(floor(p.x))+1728)%1728;
    var v: i32 = (u+1)%1728;
    var j: i32 = i32(floor(p.y));
    var top: vec3f = mix(textureLoad(skyTex,vec2i(u,j),0).rgb,textureLoad(skyTex,vec2i(v,j),0).rgb,f.x);
    var low: vec3f = mix(textureLoad(skyTex,vec2i(u,j+1),0).rgb,textureLoad(skyTex,vec2i(v,j+1),0).rgb,f.x);
    return mix(top,low,f.y);
}

// Skip empty tiles. Within a cell the height along the ray is quadratic
// because the same bilinear floor is used for contact and shading.
fn duneHit(eye: vec3f, ray: vec3f, limit: f32) -> f32 {
    var gridOrigin: vec2f = eye.xz/0.0546875+vec2f(383.5,-0.5);
    var velocity: vec2f = ray.xz/0.0546875;
    var dir: vec2f = step(vec2f(0.0),velocity);
    var inv: vec2f = (dir*2.0-vec2f(1.0))/max(abs(velocity),vec2f(0.0000001));
    var span: f32 = min(29.1,limit);
    // The dune octaves sum to one or less. Even at a crest, the
    // relief plus needle bed cannot reach above this plane.
    var a: f32 = 0.0;
    if (eye.y>1.023) {
        if (ray.y>=0.0) { return 111.0; }
        a = (1.023-eye.y)/ray.y;
    }
    var checkTo: f32 = 0.0;
    for (var k: i32 = 0; k<798; k++) {
        if (a>=span) { break; }
        var h: f32 = eye.y+ray.y*a;
        if (ray.y>0.0 && h>1.023) { break; }
        var g: vec2f = gridOrigin+velocity*(a+0.000026);
        if (a>=checkTo-0.000001) {
            var tile: vec2f = floor(g*0.125);
            var boundary: vec2f = ((tile+dir)*8.0-gridOrigin)*inv;
            checkTo = min(span,min(boundary.x,boundary.y));
            var ceiling: f32 = textureLoad(peakTex,(vec2i(tile)+vec2i(192))%vec2i(96),0).x;
            if (min(h,eye.y+ray.y*checkTo)>ceiling) {
                a = max(a+0.00001,checkTo);
                continue;
            }
        }
        var cell: vec2f = floor(g);
        var next: vec2f = (cell+dir-gridOrigin)*inv;
        var b: f32 = min(span,min(next.x,next.y));
        var i: vec2i = (vec2i(cell)+vec2i(1536))%vec2i(768);
        var j: vec2i = (i+vec2i(1))%vec2i(768);
        var h00: f32 = textureLoad(sandTex,i,0).x;
        var h10: f32 = textureLoad(sandTex,vec2i(j.x,i.y),0).x;
        var h01: f32 = textureLoad(sandTex,vec2i(i.x,j.y),0).x;
        var h11: f32 = textureLoad(sandTex,j,0).x;
        if (min(h,eye.y+ray.y*b)<=max(max(h00,h10),max(h01,h11))) {
            var uv: vec2f = gridOrigin+velocity*a-cell;
            var sl: vec2f = vec2f(h10-h00,h01-h00);
            var twist: f32 = h00-h10-h01+h11;
            var c: f32 = h-h00-dot(uv,sl)-twist*uv.x*uv.y;
            if (c<=0.0) { return a; }
            var m: f32 = ray.y-dot(velocity,sl)-twist*dot(uv,velocity.yx);
            var q: f32 = -twist*velocity.x*velocity.y;
            var disc: f32 = m*m-4.0*q*c;
            if (disc>=0.0) {
                var denom: f32 = sqrt(disc)-m;
                if (denom>0.0000001) {
                    var root: f32 = a+2.0*c/denom;
                    if (root<=b) { return root; }
                }
            }
        }
        a = max(a+0.00001,b);
    }
    return 111.0;
}
fn groundNormal(p: vec2f, eps: f32) -> vec3f {
    var e: vec2f = vec2f(eps,0.0);
    var dx: f32 = relief(p-e).x-relief(p+e).x;
    var dz: f32 = relief(p-e.yx).x-relief(p+e.yx).x;
    return normalize(vec3f(dx,2.0*eps,dz));
}
fn iron(p: vec3f, ray: vec3f, data: vec4f, d: f32, blur: f32) -> vec3f {
    var footprint: f32 = min(0.119,d/(min(uniforms.resolution.x,uniforms.resolution.y)*max(0.17,-ray.y)));
    var scatter: f32 = smoothstep(0.007,0.083,footprint);
    var broad: f32 = max(scatter,blur);
    var n: vec3f = groundNormal(p.xz,0.047+0.067*broad);
    var r: vec3f = reflect(ray,n);
    var fres: f32 = pow(sat(1.0+dot(ray,n)),2.8);
    var dust: f32 = tile(p.xz*41.0,1722.0);
    var grain: f32 = tile(p.xz*83.0,3486.0);
    var mica: f32 = pow(sat((dust+grain)*0.544),13.0);
    var foil: f32 = mix(grain,0.51,broad);
    var flake: f32 = mix(dust,0.53,broad);
    var rock: vec3f = vec3f(0.022,0.016,0.031)*(0.39+0.73*flake);
    var light: vec3f = sky(r);
    var broadLight: vec3f = vec3f(0.193,0.157,0.267)*(0.17+0.471*smoothstep(-0.29,0.29,r.y));
    broadLight += vec3f(0.68,0.253,0.111)*bell(length(r-west())*4.71);
    light = mix(light/(vec3f(1.0)+0.57*light),broadLight,0.71);
    var color: vec3f = rock+light*(0.113+0.937*fres)*(0.27+0.66*foil);
    color += vec3f(3.14,2.63,3.63)*mica*(0.089+1.567*smoothstep(0.27,0.877,data.y))*(1.0-0.981*broad)*(0.23+0.77*fres);
    var scud: f32 = mineral(p.xz*vec2f(1.0,3.0)+vec2f(42.0*fract(uniforms.time),0.097*sin(sweep())),13.0);
    var wind: f32 = 0.11+0.89*sq(scud);
    var crest: f32 = smoothstep(0.011,0.77,data.y);
    color += vec3f(0.34,0.249,0.319)*wind*crest*(0.23+0.97*fres);
    color += vec3f(2.131,0.113,0.031)*uniforms.charge*sq(data.a)*(0.009+1.31*sq(sq(dust))*sq(grain));
    return color;
}
// A crust of magnetic needles grows around exposed grains on each crest.
// Contain each cluster inside its cell so hidden roots need no depth bias.
fn bristles(eye: vec3f, ray: vec3f, bg: vec4f) -> vec4f {
    if (ray.y>0.19) { return bg; }
    var offset: vec2f = (eye.xz/0.0546875+vec2f(383.5,-0.5))*0.125;
    var velocity: vec2f = ray.xz/0.4375;
    var dir: vec2f = step(vec2f(0.0),velocity);
    var inv: vec2f = (dir*2.0-vec2f(1.0))/max(abs(velocity),vec2f(0.0000001));
    var depth: f32 = bg.a;
    var a: f32 = 0.0;
    if (eye.y>1.541) {
        if (ray.y>=0.0) { return bg; }
        a = (1.541-eye.y)/ray.y;
    }
    var c: vec3f = bg.rgb;
    for (var i: i32 = 0; i<52; i++) {
        if (a>=min(depth,14.71)) { break; }
        var cell: vec2f = floor(offset+(a+0.000019)*velocity);
        var farEdge: vec2f = (cell+dir-offset)*inv;
        var b: f32 = min(farEdge.x,farEdge.y);
        var index: vec2i = (vec2i(cell)+vec2i(192))%vec2i(96);
        var tuftCell: vec4f = textureLoad(peakTex,index,0);
        var low: f32 = eye.y+min(a*ray.y,b*ray.y);
        a = max(a+0.00001,b);
        if (tuftCell.y<0.049 || low>tuftCell.x+0.51) { continue; }
        var ij: vec2f = vec2f(index);
        var strength: f32 = smoothstep(0.049,0.43,tuftCell.y)*(0.31+0.69*uniforms.ferrous);
        var amp: f32 = (0.151+0.351*strength);
        if (low>tuftCell.x+amp) { continue; }
        var corner: vec2f = 0.4375*(cell-offset);
        for (var j: i32 = 0; j<23; j++) {
            var addr: vec2i = vec2i(index.x*23+j,index.y);
            var footData: vec4f = textureLoad(tuftTex,addr,0);
            var tipData: vec4f = textureLoad(tuftTex,addr+vec2i(0,96),0);
            var edge: vec3f = tipData.xyz;
            var anchor: vec3f = footData.xyz+vec3f(corner.x,-eye.y,corner.y);
            var across: vec3f = edge-ray*dot(ray,edge);
            var u: f32 = sat(-dot(anchor,across)/max(0.0000001,dot(across,across)));
            var p: vec3f = anchor+edge*u;
            var d: f32 = dot(ray,p);
            if (d<=0.01 || d>=depth) { continue; }
            var px: f32 = d/min(uniforms.resolution.y,uniforms.resolution.x);
            var foot: vec3f = p-d*ray;
            var side: f32 = length(foot);
            var z: f32 = tipData.w;
            var rad: f32 = (0.013+0.014*z)*(0.071+0.941*sq(1.0-u));
            if (side>rad+px) { continue; }
            var alpha: f32 = sat(0.5+(rad-side)/px)*sat(2.0*rad/px);
            alpha *= smoothstep(0.049,0.13,tuftCell.y)*(1.0-smoothstep(9.31,14.71,d));
            var n: vec3f = cross(ray,edge);
            var x: f32 = dot(foot,n)/max(0.0000001,length(n)*rad);
            var h: f32 = footData.w;
            var w: f32 = hashCell(ij+vec2f(-f32(j),131.0));
            // Broaden the steel reflection as the taper falls below pixel
            // width. Preserve its integrated light and the tip coverage.
            var ratio: f32 = px/max(0.00001,rad);
            var roll: f32 = sqrt(1.0+5.41*ratio*ratio);
            var focused: f32 = bell((x-0.49+0.14*w)*5.71/roll)/roll;
            var flash: f32 = mix(focused,0.151,smoothstep(0.71,1.71,ratio));
            var steel: vec3f = vec3f(0.031,0.021,0.043)*(0.39+z)+vec3f(0.781,0.711,0.87)*flash*(0.41+0.97*h);
            steel += vec3f(2.171,0.843,0.331)*sq(u)*pow(z,9.0);
            c = mix(c,steel,alpha);
            if (alpha>0.57) { depth = d; }
        }
    }
    return vec4f(c,depth);
}
fn distantLight(ray: vec3f) -> vec3f {
    var ridge: vec3f = sky(ray);
    var basin: f32 = 1.0-smoothstep(-0.131,-0.069,ray.y);
    var haze: f32 = 0.21*bell((ray.y+0.039)*19.31);
    return mix(ridge,vec3f(0.301,0.147,0.241),sat(0.397*basin+0.39*haze));
}
fn horizon(eye: vec3f, ray: vec3f) -> vec4f {
    var d: f32 = duneHit(eye,ray,29.1);
    var distant: vec3f = distantLight(ray);
    var c: vec3f = distant;
    if (d<30.0) {
        var p: vec3f = eye+ray*d;
        var data: vec4f = relief(p.xz);
        var grain: f32 = tile(p.xz*53.0,2226.0);
        c = iron(p,ray,data,d,0.0);
        var spot: vec3f = vec3f(0.0);
        for (var k: i32 = 0; k<8; k++) {
            var seed: vec4f = textureLoad(seedTex,vec2i(k,0),0);
            var prop: vec4f = textureLoad(seedTex,vec2i(k,1),0);
            var sep: vec2f = (p.xz-eye.xz-seed.xz)/seed.w;
            var power: f32 = dot(sep-vec2f(0.9,0.0),sep-vec2f(0.9,0.0));
            var spark: f32 = sq(data.a)*sq(grain)*0.39;
            var flash: f32 = 0.391+0.61*sq(cos(2.0*sweep()+prop.w*27.31));
            spot += vec3f(2.13,0.109,0.027)*exp(-1.91*power)*flash*(0.019+spark)*prop.x;
        }
        c += spot*uniforms.charge;

        var veil: f32 = 0.133+0.89*mineral(p.xz+vec2f(42.0*fract(uniforms.time),0.371*cos(sweep())),13.0);
        c = mix(c,vec3f(0.477,0.283,0.371),smoothstep(8.93,23.39,d)*veil);
        c = mix(c,distant,smoothstep(16.0,29.0,d));
    }
    return bristles(eye,ray,vec4f(c,d));
}
fn localFrame(p: vec3f, tilt: f32) -> vec3f {
    return vec3f(turn(p.xy,tilt),p.z);
}
// Axial ribs and the narrow swept calyx use a single continuous profile.
fn profile(p: vec3f, spin: f32) -> vec2f {
    var y: f32 = p.y;
    var crest: f32 = smoothstep(0.39,1.13,y);
    var neck: f32 = crest*sqrt(crest);
    var q: vec2f = p.xz-vec2f((0.331+0.331*uniforms.curl)*neck-0.131*crest,0.19*neck);
    var u: f32 = sat((y+1.061)/2.191);
    var bearing: f32 = 0.0;
    if (dot(q,q)>0.00000001) { bearing = atan2(q.x,q.y); }
    var phase: f32 = 10.0*bearing+spin-(2.117+2.74*uniforms.curl)*y-0.31*sin(y*3.31+0.17*cos(spin));
    var groove: f32 = 0.5+0.5*cos(phase);
    var r: f32 = pow(max(0.0,sin(3.14159265*u)),1.131)*(1.079-0.163*y);
    var calyx: f32 = smoothstep(0.67,1.051,y)*(1.0-smoothstep(1.089,1.13,y));
    r += 0.047*calyx;
    var lobe: f32 = r*(1.015-0.107*sq(sq(groove))-0.056*groove);
    var shell: f32 = length(q)-lobe;
    return vec2f(max(shell,max(y-1.13,-1.061-y)),groove);
}

fn chrome(p: vec3f, ray: vec3f, prop: vec4f, size: f32, d: f32) -> vec3f {
    var e: f32 = min(0.032, 0.00145 * d / size);
    var h: vec3f = vec3f(e, 0.0, 0.0);
    var n: vec3f = normalize(vec3f(
        profile(p + h, prop.y).x - profile(p - h, prop.y).x,
        profile(p + h.yxz, prop.y).x - profile(p - h.yxz, prop.y).x,
        profile(p + h.yzx, prop.y).x - profile(p - h.yzx, prop.y).x
    ) + vec3f(0.000001));
    n = localFrame(n, -prop.z);

    var ndv: f32 = sat(dot(n, -ray));
    var rim: f32 = 1.0 - ndv;
    var fres: f32 = 0.26 + 0.74 * pow(rim, 3.2);
    var r: vec3f = reflect(ray, n);
    var brush: f32 = fbm(vec2f(17.1*p.x+14.31*p.z,31.17*p.y+12.31*p.x));
    var patina: f32 = 0.051*(brush-0.5)*(1.0-smoothstep(5.0,31.0,d));
    r = normalize(r+vec3f(0.67*patina,patina+0.089*ndv+0.039*(brush-0.5),-0.37*patina));

    var seam: f32 = profile(p, prop.y).y;

    var cleft: f32 = smoothstep(0.68, 0.99, seam);
    var lobeAO: f32 = 1.0 - 0.751 * cleft;

    var envSky: vec3f = sky(r);
    var refl: vec3f = envSky*vec3f(3.17,3.31,3.71);
    var cloudHighlight: f32 = pow(sat(envSky.b*0.75+envSky.r*0.45),1.45);
    // The weathered coat reflects a wider arc than polished metal. Split
    // the reflection with the real silhouette from the panorama.
    var scuff: f32 = noise2(p.xy*vec2f(31.37,17.7)+vec2f(17.1*p.z,31.7*p.z));
    var distortion: f32 = 0.153*(brush-0.5)+0.037*(scuff-0.5);
    var coatRay: vec3f = normalize(vec3f(r.x,0.461*r.y+distortion+0.031,r.z));
    var lacquer: vec3f = sky(coatRay);
    var hills: f32 = smoothstep(0.091,0.517,lacquer.r+0.121*scuff-0.037);
    var horizonRibbon: f32 = bell((coatRay.y-0.061)*10.41)*hills;
    var coat: f32 = bell((r.y-0.047)*4.017);
    refl = mix(refl,3.21*lacquer,0.81*coat);
    refl *= mix(vec3f(1.0),vec3f(1.0,0.831,0.293),horizonRibbon);
    refl += vec3f(2.17,0.483,0.057)*horizonRibbon*(0.31+uniforms.sunset)*(0.439+1.191*scuff);
    var start: vec3f = camera()+ray*d;
    var path: f32 = duneHit(start,r,18.0);
    if (path<19.0) {
        var hit: vec3f = start+r*path;
        var data: vec4f = relief(hit.xz);
        var bounce: vec3f = iron(hit,r,data,path,0.791);
        refl = mix(bounce*1.531,refl,smoothstep(11.7,18.0,path));
    }
    var lightwell: f32 = smoothstep(0.11,0.33,r.y)*smoothstep(0.067,0.43,envSky.b);
    refl += vec3f(0.439,0.421,0.581)*lightwell;
    var eyeSpec: f32 = pow(sat(dot(r,normalize(vec3f(-0.38,0.58,0.72)))),48.0);
    var sunSpec: f32 = pow(sat(dot(r,west())),91.0);
    refl += vec3f(1.71,1.41,2.77)*eyeSpec*uniforms.storm;
    refl += vec3f(3.85,1.95,0.78)*sunSpec*uniforms.sunset;
    var silverF0: vec3f = mix(vec3f(0.88, 0.91, 0.974), vec3f(0.98, 0.96, 1.04), fres);
    var chromeCol: vec3f = refl * silverF0 * (0.59 + 0.67 * fres) * lobeAO;

    chromeCol += vec3f(0.78, 0.74, 0.98) * pow(rim, 3.6) * (0.45 + 0.65 * cloudHighlight);

    var seamLine: f32 = bell((seam - 0.74) * 61.0);
    var sparkField: f32 = fbm(p.xy * vec2f(88.0, 38.0) + vec2f(6.4 * p.z));
    var rubyNode: f32 = pow(sat(sparkField + 0.14), 10.5);
    var lowerBelly: f32 = smoothstep(0.18, 0.92, -p.y);
    var voltage: f32 = uniforms.charge * (0.49 + 0.23 * sin(sweep() * 3.0 + prop.w * 31.0));
    var rubyEmber: vec3f = vec3f(4.6, 0.14, 0.12);
    chromeCol += rubyEmber * voltage * lowerBelly * (seamLine * 0.75 + 0.031 * cleft + 1.761 * rubyNode);

    chromeCol += vec3f(5.2, 1.45, 1.65) * voltage * lowerBelly * pow(sat(sparkField + 0.10), 16.0);

    var occluded: f32 = smoothstep(0.79,0.993,seam)*(1.0-smoothstep(0.61,1.073,abs(p.y)));
    return chromeCol*(1.0-0.891*occluded)+rubyEmber*voltage*0.601*occluded*rubyNode;
}

fn orchard(ray: vec3f, bg: vec4f) -> vec4f {
    if (ray.z <= 0.0) { return bg; }
    var q: vec2f = ray.xy/(abs(ray.xy)+vec2f(ray.z));
    var uv: vec2i = clamp(vec2i(floor((q+vec2f(1.0))*vec2f(48.0,32.0))),vec2i(0),vec2i(95,63));
    var words: vec4f = textureLoad(maskTex,uv,0);
    var depth: f32 = bg.a;
    var pick: vec4f = vec4f(0.0);
    var point: vec3f = vec3f(0.0);
    var radius: f32 = 1.0;
    for (var i: i32 = 0; i<4; i++) {
        var bits: u32 = u32(words[i]);
        for (var j: i32 = 0; j<20; j++) {
            if (bits==0u) { break; }
            var k: i32 = i*20+i32(bitcast<u32>(f32(bits & (~bits+1u)))>>23u)-127;
            bits = bits & (bits-1u);
            var pod: vec4f = textureLoad(seedTex,vec2i(k,0),0);
            var dist: f32 = dot(ray,pod.xyz);
            if (dist<0.0 || dist-1.57*pod.w>depth) { continue; }
            var v: vec3f = (ray*dist-pod.xyz)/pod.w;
            var sqr: f32 = 2.31-dot(v,v);
            if (sqr<=0.0) { continue; }
            var prop: vec4f = textureLoad(seedTex,vec2i(k,1),0);
            if (prop.x<0.001) { continue; }
            var start: vec3f = localFrame(v,prop.z);
            var dir: vec3f = localFrame(ray,prop.z);
            var low: f32 = -sqrt(sqr);
            var high: f32 = min(-low,(depth-dist)/pod.w);
            var t: f32 = low;
            var bias: f32 = min(0.021,0.0011+0.00019*dist/pod.w);
            for (var s: i32 = 0; s<54; s++) {
                if (t>high) { break; }
                var f: f32 = profile(start+t*dir,prop.y).x;
                if (f < bias) {
                    for (var b: i32 = 0; b<4; b++) {
                        var m: f32 = 0.5*(low+t);
                        if (profile(start+m*dir,prop.y).x<bias) { t=m; } else { low=m; }
                    }
                    depth = dist+t*pod.w;
                    point = start+dir*t;
                    radius = pod.w;
                    pick = prop;
                    break;
                }
                low = t;
                t += max(0.0027,f*0.358);
            }
        }
    }
    if (pick.x<=0.0) { return bg; }
    var c: vec3f = chrome(point,ray,pick,radius,depth);
    var fog: f32 = 1.0-exp(-0.0271*max(0.0,depth-6.1));
    c = mix(c,vec3f(0.331,0.171,0.291),fog);
    return vec4f(c,depth);
}
fn draw(uv: vec2f) -> vec4f {
    var ray: vec3f = viewRay(uv);
    var bg: vec4f = horizon(camera(),ray);
    return orchard(ray,bg);
}

@fragment
fn main(@location(0) uv: vec2f) -> @location(0) vec4f {
    return draw(vec2f(uv.x,1.0-uv.y));
}
