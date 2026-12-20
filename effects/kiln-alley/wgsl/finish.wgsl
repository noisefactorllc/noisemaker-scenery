// SPDX-FileCopyrightText: 2026 Noise Factor LLC
// SPDX-License-Identifier: MIT

struct Uniforms {
    resolution: vec2f,
    time: f32,
    travel: f32,
    approach: f32,
    altitude: f32,
    heat: f32,
    glaze: f32,
    focus: f32,
    motes: f32,
}
@group(0) @binding(0) var<uniform> uniforms: Uniforms;
@group(0) @binding(1) var worldTex: texture_2d<f32>;
@group(0) @binding(2) var clayTex: texture_2d<f32>;
@group(0) @binding(3) var latheTex: texture_2d<f32>;
@group(0) @binding(4) var sieveTex: texture_2d<f32>;
@group(0) @binding(5) var woodTex: texture_2d<f32>;
@group(0) @binding(6) var binsTex: texture_2d<f32>;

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


fn sat(a: f32) -> f32 { return clamp(a,0.0,1.0); }
fn sq(a: f32) -> f32 { return a*a; }
fn turn(p: vec2f, a: f32) -> vec2f {
    return p*cos(a)+vec2f(-p.y,p.x)*sin(a);
}

fn expose(c: vec3f) -> vec3f {
    var light: vec3f = max(c,vec3f(0.0));
    var peak: f32 = max(light.r,max(light.g,light.b));
    var y: f32 = dot(light,vec3f(0.24,0.68,0.08));
    var hot: f32 = smoothstep(1.2,6.0,y);
    var x: vec3f = mix(light,vec3f(y),0.26*hot);
    var film: vec3f = x*(x+vec3f(0.046))/(x*(x+vec3f(0.25))+vec3f(0.32));
    var colorGain: vec3f = light*((peak+0.065)/(peak*(peak+0.29)+0.28));
    var outputRGB: vec3f = sqrt(mix(film,colorGain,0.22-0.17*hot));
    // Leave room for the bloom and vibrance passes above the hot coals.
    var peakOutput: f32 = max(outputRGB.x,max(outputRGB.y,outputRGB.z));
    var shoulder: f32 = max(0.0,peakOutput-0.77);
    return outputRGB*((0.77+shoulder/(1.0+3.1*shoulder))/max(0.77,peakOutput));
}

fn turnTime() -> f32 { return fract(uniforms.time)*6.28318530718; }
fn bell(x: f32) -> f32 { return exp(-x*x); }
fn gradeY(z: f32) -> f32 { return 0.117*z; }
fn camera() -> vec3f {
    var t: f32 = turnTime();
    var z: f32 = -0.107+1.317*(uniforms.approach-0.5)+0.113*sin(2.0*t);
    return vec3f(0.517+0.651*(uniforms.travel-0.5),1.117+0.411*(uniforms.altitude-0.5)+gradeY(z),z);
}
fn viewRay(uv: vec2f) -> vec3f {
    var t: f32 = turnTime();
    var narrow: f32 = 1.0-smoothstep(0.69,1.41,uniforms.resolution.x/uniforms.resolution.y);
    var lens: vec2f = (uv-vec2f(0.5))*uniforms.resolution/min(uniforms.resolution.y,uniforms.resolution.x*1.397);
    var yz: vec2f = turn(vec2f(lens.y,1.071-0.33*narrow),-0.091+0.021*cos(2.0*t));
    var xz: vec2f = turn(vec2f(lens.x,yz.y),0.157+0.059*sin(t)+0.022*narrow);
    return normalize(vec3f(xz.x,yz.x,max(0.003,xz.y)));
}
fn kilnID(z: f32) -> f32 { return clamp(floor((z-3.931)/3.371+0.5),0.0,4.0); }
fn mouth(k: f32) -> vec3f {
    var z: f32 = 3.931+3.371*k;
    return vec3f(-1.861,gradeY(z)+0.971,z);
}
fn flameTint() -> vec3f { return vec3f(1.0,0.211,0.017); }
fn glow(k: f32) -> f32 {
    var t: f32 = turnTime();
    var f: f32 = 0.131*sin(t*8.0+k*2.71)+0.071*cos(t*13.0-k*1.71)+0.037*sin(t*19.0+k*9.17);
    return (0.51+1.19*uniforms.heat+f)*(0.471+0.27*cos(3.511*k)+0.27*bell(k*9.1));
}

// World-aligned sheets, each with its own wind phase and focus distance.
fn scatter(eye: vec3f, ray: vec3f, depth: f32, t: f32) -> vec3f {
    var light: vec3f = vec3f(0.0);
    for (var k: i32 = 0; k < 7; k++) {
        var z: f32 = f32(k)*2.45+1.5;
        var dist: f32 = (z-eye.z)/max(0.05,ray.z);
        if (dist <= 0.25 || dist >= depth) { continue; }
        var p: vec2f = eye.xy+ray.xy*dist;
        var span: f32 = 0.56+0.04*z;
        var flow: vec2f = (p-(vec2f(1.3*sin(t+z),0.56*cos(t*2.0+z))))/span+vec2f(z*17.0);
        var cell: vec2f = floor(flow);
        var id: f32 = hashCell(cell);
        var shift: vec2f = vec2f(id,hashCell(cell+vec2f(3.0,27.0)));
        var delta: vec2f = fract(flow)-vec2f(0.5)-(shift-vec2f(0.5))*0.65;
        delta += vec2f(sin(t*2.0+id*42.0),cos(t+id*75.0))*0.078;
        var blur: f32 = 0.0024*abs(dist-6.0*uniforms.focus-1.2);
        var rad: f32 = (0.0027+0.004*id+blur+dist*0.00074)/span;
        var r: f32 = dot(delta,delta)/sq(rad);
        var shine: f32 = sq(sq(0.5+0.5*sin(3.0*t+id*73.0)));
        var fade: f32 = smoothstep(0.25,1.35,dist)*smoothstep(0.0,0.44,depth-dist);
        light += vec3f(3.71,0.729,0.049)*(exp(-r)+0.058*exp(-0.14*r))*fade*shine/(1.0+blur*82.0);
    }
    return light*uniforms.motes;
}


fn clayAt(q: vec2f) -> vec4f {
    var st: vec2f = abs(fract(q/9.0)*2.0-vec2f(1.0));
    return textureLoad(clayTex,vec2i(st*959.99),0);
}
fn fireSpread(z: f32, k: f32) -> f32 {
    var offset: f32 = z-mouth(k).z;
    if (k==0.0 && offset<0.0) { return 1.0; }
    if (k==4.0 && offset>0.0) { return 1.0; }
    return 1.0-smoothstep(1.171,1.6855,abs(offset));
}
fn flameLight(p: vec3f, n: vec3f, ray: vec3f, albedo: vec3f, wet: f32) -> vec3f {
    var k: f32 = kilnID(p.z);
    var source: vec3f = mouth(k);
    var delta: vec3f = source-p;
    var dist: f32 = dot(delta,delta);
    var lightDir: vec3f = delta*inverseSqrt(max(dist,0.00001));
    var r: vec3f = reflect(ray,n);
    var align: f32 = sat(dot(lightDir,r));
    var spread: f32 = fireSpread(p.z,k);
    var power: f32 = glow(k)*1.971*spread/(0.79+dist);
    var sky: vec3f = vec3f(0.381,0.471,0.617)*(0.31+0.61*sat(0.47+0.53*n.y));
    var ambient: f32 = 0.41+0.591*smoothstep(0.13,1.71,1.591-p.x);
    var c: vec3f = albedo*sky*ambient;
    c += flameTint()*power*(albedo*(0.53+1.51*sat(dot(n,lightDir)))+vec3f(wet*pow(align,17.0)*1.71));
    c += vec3f(0.211,0.237,0.279)*ambient*wet*pow(sat(dot(r,normalize(vec3f(0.041,0.491,1.0)))),11.71);
    return c;
}

// Analytic truncated cones joined by a continuous normal profile.
fn thrown(eye: vec3f, ray: vec3f, hit: vec4f) -> vec4f {
    var uv: vec2f = ray.xy/(abs(ray.xy)+vec2f(ray.z));
    var tile: vec2i = clamp(vec2i((uv+vec2f(1.0))*vec2f(64.0,46.0)),vec2i(0),vec2i(127,91));
    var words: vec4f = textureLoad(sieveTex,tile,0);
    var depth: f32 = hit.w;
    var id: i32 = -1;
    var normal: vec3f = vec3f(0.0);
    var localP: vec3f = vec3f(0.0);
    var key: vec4f = vec4f(0.0);
    var inside: f32 = 0.0;
    for (var lane: i32 = 0; lane<4; lane++) {
        var bits: u32 = u32(words[lane]);
        for (var j: i32 = 0; j<20; j++) {
            if (bits==0u) { break; }
            var k: i32 = 20*lane+i32(bitcast<u32>(f32(bits & (~bits+1u)))>>23u)-127;
            bits = bits & (bits-1u);
            var pos: vec4f = textureLoad(latheTex,vec2i(0,k),0);
            var param: vec4f = textureLoad(latheTex,vec2i(1,k),0);
            var o: vec3f = eye-pos.xyz;
            if (o.z+depth*ray.z< -1.11*pos.w) { continue; }
            var inv: f32 = 1.0/max(0.000001,dot(ray.xz,ray.xz));
            var closest: f32 = -dot(o.xz,ray.xz)*inv;
            var center: vec2f = o.xz+closest*ray.xz;
            var disc: f32 = sq(pos.w*1.07)-dot(center,center);
            if (disc<0.0) { continue; }
            var y: f32 = o.y+closest*ray.y;
            var dy: f32 = abs(ray.y)*sqrt(disc*inv);
            if (y+dy<0.0 || y-dy>param.x*1.01) { continue; }
            var a: vec4f = textureLoad(latheTex,vec2i(2,k),0);
            for (var i: i32 = 0; i<18; i++) {
                var b: vec4f = textureLoad(latheTex,vec2i(i+3,k),0);
                if (y+dy>=min(a.y,b.y) && y-dy<=max(a.y,b.y)) {
                    var dr: f32 = b.x-a.x;
                    var stepY: f32 = b.y-a.y;
                    var radius: f32 = a.x*stepY+dr*(y-a.y);
                    var speed: f32 = dr*ray.y;
                    var A: f32 = sq(stepY)/inv-speed*speed;
                    var B: f32 = -radius*speed;
                    var C: f32 = dot(center,center)*sq(stepY)-radius*radius;
                    var H: f32 = B*B-A*C;
                    if (H>0.0 && abs(A)>0.000000000001) {
                        var root: f32 = sqrt(H);
                        for (var s: i32 = 0; s<2; s++) {
                            var d: f32 = closest+(-B+root*(2.0*f32(s)-1.0))/A;
                            var u: f32 = (o.y+ray.y*d-a.y)/stepY;
                            if (d<depth && d>0.0 && u>=0.0 && u<=1.0) {
                                depth = d;
                                localP = o+ray*d;
                                var radial: vec2f = normalize(localP.xz);
                                var n: vec2f = normalize(mix(a.zw,b.zw,u));
                                normal = vec3f(n.x*radial.x,n.y,n.x*radial.y);
                                key = param;
                                id = k;
                                inside = step(14.5,f32(i));
                            }
                        }
                    }
                }
                a = b;
            }
            if (ray.y< -0.00001) {
                var floorT: f32 = (param.x*0.21-o.y)/ray.y;
                if (floorT>0.0 && floorT<depth && length(o.xz+floorT*ray.xz)<a.x) {
                    id = k;
                    depth = floorT;
                    localP = o+ray*depth;
                    key = param;
                    inside = 1.0;
                    normal = vec3f(0.0,1.0,0.0);
                }
            }
        }
    }
    if (id<0) { return hit; }
    var p: vec3f = eye+depth*ray;
    var u: f32 = localP.y/key.x;
    var ring: vec2f = localP.xz*inverseSqrt(max(0.00000001,dot(localP.xz,localP.xz)));
    var m: vec4f = clayAt(localP.xy+vec2f(localP.z,f32(id)));
    var s: vec4f = clayAt((localP.xy+localP.zy*vec2f(0.531,-0.631))*3.39);
    var stripe: f32 = noise2(ring*19.17+vec2f(1.31,key.z*7.37));
    var salt: f32 = u+0.131*stripe+0.513*pow(sat(stripe),3.0)+0.071*m.y+0.213*noise2(ring*6.91+vec2f(7.11));
    var drip: f32 = smoothstep(0.931,0.981,salt);
    var ridge: f32 = sin(localP.y*117.11+1.31*m.x+key.z);
    var tangent: vec3f = vec3f(-ring.y,0.0,ring.x);
    var n: vec3f = normalize(normal+vec3f(0.0,0.041*ridge,0.0)+tangent*(0.181*(m.x-0.5)+0.121*drip*(stripe-0.5)+0.091*bell((salt-0.957)*37.11))+0.091*(s.xyz-vec3f(0.5)));
    var clayColor: vec3f = mix(vec3f(0.317,0.111,0.049),vec3f(0.591,0.37,0.17),key.z);
    if (id==6) { clayColor = vec3f(0.081,0.069,0.059); }
    if (id==0) { clayColor = vec3f(0.311,0.021,0.013); }
    if (id==1) { clayColor = vec3f(0.133,0.177,0.067); }
    if (id==2) { clayColor = vec3f(0.019,0.219,0.183); }
    if (key.y==1.0) { clayColor = vec3f(0.51,0.611,0.49); }
    var albedo: vec3f = mix(clayColor,clayColor*0.41+vec3f(0.217,0.211,0.157),drip*uniforms.glaze);
    albedo *= (0.811+1.331*m.x)*(1.0-0.47*m.w);
    var c: vec3f = flameLight(p,n,ray,albedo,0.0);
    var r: vec3f = reflect(ray,n);
    var fresnel: f32 = 0.211+0.789*pow(sat(1.0+dot(ray,n)),5.0);
    var smoothness: f32 = 0.21+0.79*uniforms.glaze;
    var glazeRim: f32 = bell((salt-0.951)*83.7);
    c += vec3f(0.771,0.371,0.131)*glazeRim*smoothness*(0.117+s.y*s.y)*sat(0.591+n.y);
    var sky: vec3f = vec3f(0.431,0.713,0.97)*smoothstep(0.29,0.351,r.y)*smoothstep(-0.73,-0.311,r.z);
    sky += vec3f(1.39,1.791,2.11)*bell((r.y-0.57)*71.1)*smoothstep(-0.591,0.21,r.z);
    sky += vec3f(0.211,0.319,0.491)*smoothstep(0.13,0.71,-r.z)*smoothstep(-0.317,-0.141,r.y);
    sky *= (0.53+0.471*smoothstep(0.27,0.39,fract(4.71*r.z+1.93*r.x)))*(0.317+1.311*m.y);
    var lamp: vec3f = mouth(0.0)-p;
    var dir: vec3f = normalize(lamp);
    var dotL: f32 = sat(dot(r,dir));
    var high: f32 = pow(dotL,139.0)*smoothstep(-0.27,0.14,r.y+0.19*s.y);
    var reflection: vec3f = flameTint()*glow(0.0)*(31.71*high+1.71*pow(dotL,9.0));
    reflection *= (0.71+0.639*sin(turnTime()*4.0+r.y*19.711+7.371*s.x))*(0.51+0.891*s.y);
    var occlusion: f32 = (0.411+0.589*smoothstep(0.0,0.291,u))*(1.0-0.91*inside);
    if (key.y==1.0) { c += clayColor*0.139; sky *= 0.211; }
    c += (sky+reflection)*fresnel*smoothness*(0.67+0.53*drip);
    return vec4f(c*occlusion,depth);
}

fn canopy(ray: vec3f, bg: vec4f) -> vec4f {
    if (ray.z <= 0.0) { return bg; }
    var q: vec2f = ray.xy/(abs(ray.xy)+vec2f(ray.z));
    var cell: vec2i = clamp(vec2i(floor((q+vec2f(1.0))*vec2f(28.0,23.0))),vec2i(0),vec2i(55,45));
    var nearest: f32 = bg.a;
    var normal: vec3f = vec3f(0.0,1.0,0.0);
    var point: vec3f = vec3f(0.0);
    var tangent: vec3f = vec3f(0.0);
    var seed: f32 = 0.0;
    var radial: f32 = 0.0;
    var kind: i32 = -1;
    for (var i: i32 = 0; i < 12; i++) {
        var words: vec4f = textureLoad(binsTex,cell+vec2i(56*i,0),0);
        if (dot(vec4f(1.0),words)<0.5) { continue; }
        for (var lane: i32 = 0; lane < 4; lane++) {
            var bits: u32 = u32(words[lane]);
            for (var j: i32 = 0; j < 20; j++) {
                if (bits == 0u) { break; }
                var k: i32 = 20*lane+i32(bitcast<u32>(f32(bits & (~bits+1u)))>>23u)-127;
                bits = bits & (bits-1u);
                var a: vec4f = textureLoad(woodTex,vec2i(k,2*i),0);
                var b: vec4f = textureLoad(woodTex,vec2i(k,2*i+1),0);
                var tip: f32 = b.w;

                var axis: vec3f = b.xyz-a.xyz;
                var proj: vec3f = axis-ray*dot(ray,axis);
                var s: f32 = sat(-dot(proj,a.xyz)/max(0.000001,dot(proj,proj)));
                var c: vec3f = a.xyz+s*axis;
                var d: f32 = dot(ray,c);
                var w: f32 = mix(a.w,tip,s);
                var delta: vec3f = ray*d-c;
                var h: f32 = w*w-dot(delta,delta);
                if (h>0.0 && d-w < nearest && d > 0.1) {
                    var hit: f32 = d-sqrt(h);
                    if (hit < nearest) {

                        var p: vec3f = camera()+ray*hit;
                        var leaf: bool = (i>=3 && i<11 && k>=2 && (k-2)%13!=0) || (i==11);
                        if (leaf) {
                            var detail: vec4f = clayAt((p.xy+p.z*vec2f(0.513,0.327))*3.711);
                            if (detail.y+0.311*detail.w+0.191*h/(w*w)<0.591) { continue; }
                        }
                        nearest = hit;
                        normal = normalize(ray*hit-c);
                        point = p;
                        tangent = normalize(axis);
                        seed = hashCell(vec2f(f32(i),f32(k)));
                        radial = length(c-ray*d)/w;
                        kind = 0;
                        if (i==0 && k<24) { kind = 1; }
                        if (i==0 && k>=24) { kind = 2; }
                        if (i==2) { kind = 3; }
                        if (leaf) { kind = 4; }
                    }
                }
            }
        }
    }
    if (kind<0) { return bg; }

    var s: vec4f = clayAt(point.xy*2.01+point.zx);
    var base: vec3f = vec3f(0.071,0.031,0.019);
    if (kind==1) {
        var n: vec3f = normalize(normal+0.043*(s.xyz-vec3f(0.5)));
        var r: vec3f = reflect(ray,n);
        var c: vec3f = flameLight(point,n,ray,vec3f(0.173,0.18,0.079),0.39);
        c += vec3f(0.291,0.391,0.519)*smoothstep(0.291,0.511,r.y)*smoothstep(-0.57,-0.279,r.z);
        c += flameTint()*3.71*glow(0.0)*pow(sat(dot(r,normalize(mouth(0.0)-point))),79.0);
        return vec4f(c*(0.291+0.711*s.x+0.531*s.z),nearest);
    }
    if (kind==2) {
        base = vec3f(0.193,0.091,0.041);
        var tip: f32 = smoothstep(0.291,0.571,dot(tangent,normal));
        base += vec3f(0.571,0.411,0.231)*tip*(0.89+0.19*sin(radial*51.3+7.11*s.x));
    }
    if (kind==3) { base = vec3f(0.197,0.159,0.133);
        var mist: f32 = 1.0-exp(-0.0131*max(nearest-7.137,0.0));
        return vec4f(mix(base*(0.11+0.41*s.x),vec3f(0.591,0.661,0.731),mist),nearest);
     }
    if (kind==4) {
        var leaf: vec3f = mix(vec3f(0.093,0.007,0.003),vec3f(1.817,0.119,0.017),seed*seed);
        return vec4f(leaf*(0.31+0.791*s.y+0.31*normal.y+0.17*s.z),nearest);
    }
    return vec4f(flameLight(point,normal,ray,base,0.039)*(0.211+0.731*s.y+0.331*s.z),nearest);
}
fn draw(uv: vec2f) -> vec4f {
    var pixel: vec2i = vec2i(uv*vec2f(textureDimensions(worldTex,0)));
    var sampleColor: vec4f = textureLoad(worldTex,pixel,0);
    var coc: f32 = min(1.391,abs(sampleColor.w-0.871-6.91*uniforms.focus)*0.163);
    if (coc>0.311) {
        var span: vec2i = vec2i(textureDimensions(worldTex,0));
        var lim: vec2i = span-vec2i(1);
        var detail: vec3f = vec3f(0.0);
        for (var i: i32 = 0; i<4; i++) {
            var a: f32 = 1.57079633*f32(i)+0.291;
            var dir: vec2f = vec2f(cos(a),sin(a));
            var loc: vec2i = clamp(vec2i(floor(vec2f(pixel)+vec2f(0.5)+dir*coc)),vec2i(0),lim);
            detail += textureLoad(worldTex,loc,0).rgb;
        }
        sampleColor = vec4f(mix(sampleColor.rgb,0.25*detail,0.471*smoothstep(0.311,1.459,coc)),sampleColor.w);
    }
    sampleColor = thrown(camera(),viewRay(uv),sampleColor);
    sampleColor = canopy(viewRay(uv),sampleColor);
    var radiance: vec3f = sampleColor.rgb+scatter(camera(),viewRay(uv),sampleColor.a,6.28318530718*fract(uniforms.time));
    var grain: f32 = (hashCell(vec2f(pixel))-0.5)*0.007;
    return vec4f(clamp(expose(radiance)+vec3f(grain),vec3f(0.0),vec3f(1.0)),1.0);
}

@fragment
fn main(@location(0) uv: vec2f) -> @location(0) vec4f {
    return draw(vec2f(uv.x,1.0-uv.y));
}
