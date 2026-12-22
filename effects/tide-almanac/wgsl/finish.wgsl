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
    heave: f32,
    wash: f32,
}
@group(0) @binding(0) var<uniform> uniforms: Uniforms;
@group(0) @binding(1) var worldTex: texture_2d<f32>;
@group(0) @binding(2) var maskTex: texture_2d<f32>;
@group(0) @binding(3) var arcTex: texture_2d<f32>;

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

fn phaseAngle() -> f32 { return fract(uniforms.time)*6.28318530718; }
fn bell(a: f32) -> f32 { return exp(-a*a); }

fn camera() -> vec3f {
    var t: f32 = phaseAngle();
    return vec3f(1.61*(uniforms.travel-0.05)+0.107*sin(t),2.271+0.681*(uniforms.altitude-0.37)+0.051*sin(3.0*t),2.371*(uniforms.approach-0.5));
}
fn viewRay(uv: vec2f) -> vec3f {
    var t: f32 = phaseAngle();
    var portrait: f32 = 1.0-smoothstep(0.619,1.481,uniforms.resolution.x/uniforms.resolution.y);
    var film: vec2f = (uv-vec2f(0.5))*uniforms.resolution/min(uniforms.resolution.y,uniforms.resolution.x*1.19);
    film = turn(film,0.0091*sin(2.0*t));
    var yz: vec2f = turn(vec2f(film.y,0.951-0.211*portrait),0.0491-0.031*(uniforms.altitude-0.371)+0.011*sin(t));
    var xz: vec2f = turn(vec2f(film.x,yz.y),0.143*(uniforms.travel-0.05)+0.037*sin(t)-0.043*portrait);
    return normalize(vec3f(xz.x,yz.x,xz.y));
}
// Integrate spherical, backlit droplets only up to the visible
// surface. The screen footprint is circular even in portrait.
fn spindrift(eye: vec3f, ray: vec3f, depth: f32) -> vec3f {
    var slope: vec2f = ray.xy/max(ray.z,0.001);
    var at: vec2f = (slope+vec2f(2.0,1.5))*48.0;
    var words: vec4f = vec4f(1048575.0);
    if (at.x>=0.0 && at.x<192.0 && at.y>=0.0 && at.y<144.0) {
        words = textureLoad(maskTex,vec2i(at),0);
    }
    var lit: f32 = 0.0;
    var warm: f32 = 0.0;
    var fog: f32 = 0.0;
    var pixel: f32 = 0.691/min(uniforms.resolution.y,uniforms.resolution.x*1.19);
    for (var i: i32 = 0; i<4; i++) {
        var word: u32 = u32(words[i]);
        for (var j: i32 = 0; j<20; j++) {
            if (word==0u) { break; }
            var bit: u32 = word & (~word+1u);
            word = word & (word-1u);
            var strand: i32 = 20*i+i32(bitcast<u32>(f32(bit))>>23u)-127;
            for (var k: i32 = 0; k<32; k++) {
                var drop: vec4f = textureLoad(arcTex,vec2i(k,strand),0);
                if (drop.w<=0.00001) { continue; }
                var delta: vec3f = drop.xyz-eye;
                var d: f32 = dot(ray,delta);
                var diff: vec3f = delta-d*ray;
                var radius: f32 = drop.w;
                if (d>depth+radius) { continue; }
                var r2: f32 = dot(diff,diff);
                var blur: f32 = 0.0021*abs(d-7.0*uniforms.focus-1.811);
                var spread: f32 = pixel*d+blur;
                var width: f32 = radius+spread;
                if (r2>sq(width)) { continue; }
                var r: f32 = sqrt(r2);
                var cover: f32 = (1.0-smoothstep(radius-spread,width,r))*sat(1.37*radius/max(spread,0.0001));
                cover *= smoothstep(-radius,radius,depth-d);
                var light: f32 = sat(0.219+0.217*drop.x+0.191*drop.y);
                lit += cover*(0.461+light+0.611*bell((r/width-0.53)*5.91));
                fog += cover*0.81;
                warm += cover*0.81*light;
            }
        }
    }
    return vec3f(lit,fog,warm);
}
// Thin films collect along shared boundaries as perforations spread.
fn joint(p: vec2f) -> f32 {
    var key: vec2f = floor(p);
    var a: f32 = 7.0;
    var b: f32 = 7.0;
    for (var i: i32 = 0; i<9; i++) {
        var id: vec2f = key+vec2f(f32(i%3)-1.0,f32(i/3)-1.0);
        var q: vec2f = p-id-vec2f(0.13)-0.74*vec2f(hashCell(id),hashCell(id+vec2f(11.0,21.0)));
        var d: f32 = dot(q,q);
        b = min(b,max(a,d));
        a = min(a,d);
    }
    return sqrt(b)-sqrt(a);
}
// Invert the flight on inclined fans of ejecta. Adjacent launch
// velocities share a membrane until gravity stretches it apart.
fn lace(eye: vec3f, ray: vec3f, depth: f32) -> vec3f {
    var result: vec3f = vec3f(0.0);
    for (var i: i32 = 0; i<3; i++) {
        var layer: f32 = f32(i);
        var eventTime: f32 = 3.0*fract(uniforms.time)+0.211-0.023*layer;
        var age: f32 = fract(eventTime)*2.091;
        var key: f32 = floor(eventTime)-3.0*floor(eventTime/3.0);
        var open: f32 = smoothstep(0.029,0.157,age)*(1.0-smoothstep(0.61,0.919,age));
        if (open<0.001) { continue; }
        var axis: vec3f = vec3f(0.117*(1.0-layer),0.173*(layer-1.31),1.0);
        var root: vec3f = vec3f(0.139+0.061*layer,0.471,5.21+0.37*layer);
        var rate: f32 = dot(ray,axis);
        if (rate<=0.071) { continue; }
        var d: f32 = (dot(root-eye,axis)-0.379*age)/rate;
        if (d>depth || d<=0.0) { continue; }
        var p: vec3f = eye+d*ray;
        var lift: vec2f = vec2f(0.37*age,9.41*age*age);
        var v: vec2f = (p.xy-root.xy+lift)/max(0.011,age);
        var outline: f32 = length(v*vec2f(0.277,0.129));
        if (p.y<0.0 || outline>=1.79 || v.y<0.071) { continue; }
        var u: f32 = v.x-0.117*v.y*sin(2.371*key+3.11*layer);
        var fingers: f32 = bell((u+0.711)*6.31)+0.729*bell((u-1.331)*7.1);
        outline -= 0.201*fingers*smoothstep(3.91,7.19,v.y);
        var uv: vec2f = v*vec2f(3.311,2.91)+vec2f(17.13*layer+13.0*key);
        var f: f32 = fbm(uv*0.619);
        var jitter: f32 = noise2(uv*3.31+vec2f(f));
        var body: f32 = 1.0-smoothstep(0.419,1.073,outline+0.737*(f-0.539));
        var lip: f32 = smoothstep(0.0,0.391,p.y)*smoothstep(0.0,0.071,depth-d);
        var bent: vec2f = uv+vec2f(1.71*f+0.327*jitter,0.891*noise2(uv+vec2f(f))+0.137*jitter);
        bent += vec2f(noise2(bent*3.731),noise2(bent*4.17+vec2f(11.37)))*0.231;
        var web: f32 = joint(bent);
        var thickness: f32 = 0.039+0.093*body*body+0.141*sq(jitter);
        var aa: f32 = min(0.21,2.211*d/(uniforms.resolution.y*age));
        var thread: f32 = 1.0-smoothstep(thickness-aa,thickness+aa,web);
        var torn: f32 = smoothstep(0.119,0.471,0.71*f+0.619*jitter-age*0.573);
        torn *= smoothstep(0.197,0.611,jitter+0.371*body);
        var finger: f32 = smoothstep(5.0,7.1,v.y);
        torn = mix(torn,0.811+0.189*jitter,finger*0.671);
        thread = mix(thread,1.0,smoothstep(0.31,0.91,body)*(1.0-smoothstep(0.21,1.13,p.y)));
        var alpha: f32 = open*pow(body,0.731)*lip*torn*thread*1.391;
        var backlight: f32 = sat(0.291+0.51*jitter+0.37*p.x);
        result += vec3f(alpha*(0.79+1.19*backlight),alpha,alpha*backlight*(0.671+0.329*finger));
    }
    return result;
}
// Drift of atomised seawater around the breaking crest.
fn saltFog(eye: vec3f, ray: vec3f, depth: f32) -> vec3f {
    var t: f32 = phaseAngle();
    var cycle: f32 = fract(3.0*fract(uniforms.time)+0.197);
    var burst: f32 = smoothstep(0.0,0.159,cycle)*(1.0-smoothstep(0.271,0.739,cycle));
    if (burst<0.0001) { return vec3f(0.0); }
    var high: f32 = 0.37+1.03*smoothstep(0.011,0.263,cycle);
    var stepSize: f32 = 0.217/max(0.19,ray.z);
    var p: vec3f = eye+ray*((3.99-eye.z)/max(0.19,ray.z));
    if (abs(p.x)>4.91 || p.y>4.19 || p.y< -0.91) { return vec3f(0.0); }
    var sum: f32 = 0.0;
    var direct: f32 = 0.0;
    for (var i: i32 = 0; i<17; i++) {
        var q: vec3f = p+ray*(f32(i)*stepSize);
        var d: f32 = dot(q-eye,ray);
        if (d>depth+0.117) { break; }
        var h: f32 = max(-0.471,q.y-0.37-0.57*cycle);
        var x: f32 = q.x-0.331+0.19*h;
        var z: f32 = q.z-5.91+1.17*cycle;
        var lobe: f32 = sq(x/(0.571+0.211*h))+sq(z/(0.63+0.191*h))+sq(h/high);
        var base: f32 = sq(0.63*x)+sq(0.99*z)+sq(h*1.731);
        var reach: f32 = min(lobe,base);
        var body: f32 = bell(0.887*reach)*smoothstep(0.117,0.571,q.y)*(1.0-smoothstep(1.31,2.53,h));
        if (body<0.011) { continue; }
        var uv: vec2f = vec2f(2.41*x+1.19*z,1.93*h-1.61*z)+vec2f(0.71*cycle+0.49*cos(t),-3.73*cycle+0.49*sin(t));
        var w: f32 = noise2(uv);
        var grit: f32 = noise2(uv*5.19+vec2f(2.91*w));
        var flecks: f32 = noise2(uv*vec2f(19.17,12.31)+vec2f(grit));
        var density: f32 = smoothstep(0.37,0.73,w*0.469+grit*0.301+flecks*0.23)*body;
        var m: f32 = density*smoothstep(-0.117,0.117,depth-d)*stepSize;
        sum += m;
        direct += m*(0.53+0.731*grit+0.091*x);
    }
    var a: f32 = 1.0-exp(-sum*(3.719*burst)*(0.53+uniforms.veil));
    return vec3f(a,direct/max(0.001,sum),burst);
}
fn expose(c: vec3f) -> vec3f {
    var light: vec3f = max(c,vec3f(0.0));
    var peak: f32 = max(light.r,max(light.g,light.b));
    var y: f32 = dot(light,vec3f(0.24,0.68,0.08));
    var hot: f32 = smoothstep(1.2,6.0,y);
    var x: vec3f = mix(light,vec3f(y),0.26*hot);
    var film: vec3f = x*(x+vec3f(0.046))/(x*(x+vec3f(0.25))+vec3f(0.32));
    var colorGain: vec3f = light*((peak+0.065)/(peak*(peak+0.29)+0.28));
    return sqrt(mix(film,colorGain,0.22-0.17*hot));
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
        light += vec3f(0.88024,1.74,1.74)*(exp(-r)+0.058*exp(-0.14*r))*fade*shine/(1.0+blur*82.0);
    }
    return light*uniforms.motes*0.13;
}

fn draw(uv: vec2f) -> vec4f {
    var pixel: vec2i = vec2i(uv*vec2f(textureDimensions(worldTex,0)));
    var sampleColor: vec4f = textureLoad(worldTex,pixel,0);
    var radiance: vec3f = sampleColor.rgb+scatter(camera(),viewRay(uv),sampleColor.a,6.28318530718*fract(uniforms.time));
    var ray: vec3f = viewRay(uv);
    var mist: vec3f = saltFog(camera(),ray,sampleColor.a);
    var spray: vec3f = spindrift(camera(),ray,sampleColor.a)+lace(camera(),ray,sampleColor.a);
    radiance = mix(radiance,vec3f(0.761,1.037,1.43)*mist.y,mist.x);
    var cover: f32 = 1.0-exp(-spray.y*(0.39+0.711*uniforms.motes));
    var sunlit: vec3f = mix(vec3f(0.719,1.053,1.551),vec3f(1.451,1.281,1.171),smoothstep(0.417,1.0,spray.z/max(0.001,spray.y)));
    radiance = mix(radiance,sunlit*(0.211+0.517*spray.x/max(spray.y,0.001)),cover*(1.0-0.197*mist.x));
    var halo: vec3f = vec3f(0.0);
    var hi: vec2i = vec2i(textureDimensions(worldTex,0))-vec2i(1);
    for (var i: i32 = 0; i < 8; i++) {
        var a: f32 = f32(i)*2.39996;
        var delta: vec2f = vec2f(cos(a),sin(a))*(0.96+0.14*f32(i*i))*uniforms.resolution.y/720.0;
        var spill: vec3f = textureLoad(worldTex,clamp(pixel+vec2i(round(delta)),vec2i(0),hi),0).rgb;
        halo += max(spill-vec3f(0.54),vec3f(0.0));
    }
    radiance += halo*0.033;
    var grain: f32 = (hashCell(vec2f(pixel))-0.5)*0.007;
    return vec4f(clamp(expose(radiance)+vec3f(grain),vec3f(0.0),vec3f(1.0)),1.0);
}

@fragment
fn main(@location(0) uv: vec2f) -> @location(0) vec4f {
    return draw(vec2f(uv.x,1.0-uv.y));
}
