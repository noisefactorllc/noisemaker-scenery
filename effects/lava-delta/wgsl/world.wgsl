// SPDX-FileCopyrightText: 2026 Noise Factor LLC
// SPDX-License-Identifier: MIT

struct Uniforms {
    resolution: vec2f,
    time: f32,
    travel: f32,
    approach: f32,
    altitude: f32,
    surf: f32,
    sheen: f32,
    twilight: f32,
    incandescence: f32,
    steam: f32,
    ejecta: f32,
}
@group(0) @binding(0) var<uniform> uniforms: Uniforms;
@group(0) @binding(1) var benchTex: texture_2d<f32>;
@group(0) @binding(2) var seaTex: texture_2d<f32>;
@group(0) @binding(3) var mistTex: texture_2d<f32>;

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

fn wave() -> f32 { return 6.28318530718*fract(uniforms.time); }
fn bell(x: f32) -> f32 { return exp(-x*x); }
fn cycle(s: f32) -> f32 { return 24.0*fract(s/24.0+0.5)-12.0; }
fn cp(q: f32) -> f32 { return 6.28318530718*fract(q/24.0); }
fn camera() -> vec3f {
    var t: f32 = wave();
    return vec3f(2.371+2.471*(uniforms.approach-0.5)+0.237*cos(2.0*t),3.117+1.611*uniforms.altitude,24.0*fract(uniforms.travel));
}
fn viewRay(uv: vec2f) -> vec3f {
    var t: f32 = wave();
    var tall: f32 = 1.0-smoothstep(0.61,1.51,uniforms.resolution.x/uniforms.resolution.y);
    var p: vec2f = (uv-vec2f(0.5))*uniforms.resolution/min(uniforms.resolution.y,1.217*uniforms.resolution.x);
    p = turn(p,0.0071*sin(t*2.0+1.61));
    var yz: vec2f = turn(vec2f(p.y,1.031-0.207*tall),0.237+0.107*tall+0.09*(uniforms.altitude-0.5)+0.051*sin(t));
    var xz: vec2f = turn(vec2f(p.x,yz.y),0.193+0.271*(uniforms.approach-0.5)+0.071*sin(2.0*t));
    return normalize(vec3f(xz.x,yz.x,xz.y));
}

fn tile(p: vec2f, count: vec2f) -> f32 {
    var l: vec2f = floor(p);
    var f: vec2f = fract(p);
    f *= f*(vec2f(3.0)-2.0*f);
    var a: vec2f = l-count*floor(l/count);
    var b: vec2f = a+vec2f(1.0);
    b -= count*floor(b/count);
    return mix(mix(hashCell(a),hashCell(vec2f(b.x,a.y)),f.x),
               mix(hashCell(vec2f(a.x,b.y)),hashCell(b),f.x),f.y);
}
fn weather(p: vec2f, size: f32) -> f32 {
    var k: vec2f = vec2f(size);
    var u: vec2f = p*(size/24.0);
    return tile(u,k)*0.549+tile(u*2.0,k*2.0)*0.271+tile(u*4.0,k*4.0)*0.131+tile(u*8.0,k*8.0)*0.049;
}

fn terrain(p: vec2f) -> vec4f {
    var xx: f32 = -9.571+abs(p.x+9.571);
    var q: vec2f = vec2f(clamp(xx*40.0+383.5,0.0,766.99),fract(p.y/24.0)*960.0-0.5);
    var w: vec2f = fract(q);
    var i: i32 = (i32(floor(q.x))+768)%768;
    var j: i32 = (i+1)%768;
    var a: i32 = (i32(floor(q.y))+960)%960;
    var b: i32 = (a+1)%960;
    var u: vec4f = mix(textureLoad(benchTex,vec2i(i,a),0),textureLoad(benchTex,vec2i(j,a),0),w.x);
    var v: vec4f = mix(textureLoad(benchTex,vec2i(i,b),0),textureLoad(benchTex,vec2i(j,b),0),w.x);
    return mix(u,v,w.y);
}

fn ocean(p: vec2f) -> vec4f {
    var q: vec2f = vec2f(fract(p.x/24.0)*640.0-0.5,fract(p.y/24.0)*640.0-0.5);
    var w: vec2f = fract(q);
    var i: i32 = (i32(floor(q.x))+640)%640;
    var j: i32 = (i+1)%640;
    var a: i32 = (i32(floor(q.y))+640)%640;
    var b: i32 = (a+1)%640;
    var u: vec4f = mix(textureLoad(seaTex,vec2i(i,a),0),textureLoad(seaTex,vec2i(j,a),0),w.x);
    var v: vec4f = mix(textureLoad(seaTex,vec2i(i,b),0),textureLoad(seaTex,vec2i(j,b),0),w.x);
    return mix(u,v,w.y);
}

fn height(p: vec2f) -> f32 {
    var y: f32 = -1.0;
    if (p.x < 6.0) { y = terrain(p).x; }
    if (y > 1.37 || p.x < -1.7) { return y; }
    return max(y,ocean(p).x);
}
fn trace(eye: vec3f, ray: vec3f) -> f32 {
    if (ray.y>0.031) { return 211.0; }
    var d: f32 = 0.117;
    var previous: f32 = d;
    for (var i: i32 = 0; i < 109; i++) {
        var p: vec3f = eye+d*ray;
        if ((p.y > 4.17 && ray.y > 0.0) || d > 37.1) { break; }
        var diff: f32 = p.y-height(p.xz);
        if (diff < 0.0) {
            for (var k: i32 = 0; k < 7; k++) {
                var m: f32 = 0.5*(previous+d);
                var q: vec3f = eye+m*ray;
                if (q.y < height(q.xz)) { d = m; } else { previous = m; }
            }
            return d;
        }
        previous = d;
        d += clamp(diff*0.241,0.019+0.0031*d,1.31+0.037*d);
    }
    return 211.0;
}
fn evening(ray: vec3f) -> vec3f {
    var p: vec2f = ray.xy/max(ray.z,0.23);
    var t: f32 = wave();
    var c: vec2f = vec2f(p.x*0.411,p.y)*4.11+vec2f(0.14*cos(t),0.11*sin(t));
    var cloud: f32 = fbm(c*1.391+vec2f(17.0,7.0));
    var veil: f32 = fbm(c*5.71+vec2f(9.0*cloud));
    var cover: f32 = smoothstep(0.29,0.57,cloud*0.731+veil*0.29);
    var gap: f32 = 0.001+0.029*smoothstep(0.19,0.77,cloud);
    var ribbon: f32 = bell((ray.y-0.007)*33.71);
    var west: vec3f = vec3f(2.11,0.113,0.013)*ribbon*(0.31+0.911*uniforms.twilight);
    var sky: vec3f = vec3f(0.023,0.111,0.351)*(0.617+1.09*uniforms.twilight);
    var vapor: vec3f = mix(vec3f(0.151,0.063,0.077),vec3f(0.003,0.009,0.057),smoothstep(0.33,0.61,cloud));
    vapor += vec3f(0.023,0.089,0.264)*sq(veil);
    var col: vec3f = mix(sky*(1.0-0.87*ribbon)+west,vapor,cover*smoothstep(gap-0.019,gap+0.017,ray.y));
    var q: vec2f = p-vec2f(0.211,0.117);
    var disc: f32 = 1.0-smoothstep(0.011,0.013,length(q));
    var moon: f32 = disc*smoothstep(0.011,0.0127,length(q+vec2f(0.003,-0.0031)));
    col += (vec3f(1.971,2.47,3.711)*moon+vec3f(0.057,0.081,0.19)*bell(length(q)*39.31))*(1.0-0.87*cover);
    var coast: f32 = 0.27*max(-p.x-0.11,0.0)*(0.311+0.53*fbm(vec2f(p.x*7.717,0.317)));
    var smoke: f32 = smoothstep(0.0,0.003,coast-p.y);
    var g: f32 = fbm(vec2f(9.13*p.x,3.1+47.17*p.y));
    var headland: vec3f = vec3f(0.021,0.017,0.043)+vec3f(1.217,0.091,0.003)*bell((p.y-coast*0.53-0.011*(g-0.51))*171.11)*smoothstep(0.23,0.71,g)*veil;
    var streak: f32 = fbm(vec2f(p.x*31.3,7.31+p.y*41.11));
    var slit: f32 = bell((p.y-coast*0.27-0.009*streak)*281.0);
    headland += vec3f(0.059,0.067,0.113)*g;
    headland += vec3f(1.371,0.157,0.017)*slit*smoothstep(0.39,0.691,streak);
    col += vec3f(0.077,0.141,0.331)*sq(streak)*smoothstep(0.061,0.17,p.y)*veil;
    col *= 0.59+0.717*g;
    return mix(col,headland,smoke);
}
fn lava(heat: f32) -> vec3f {
    var h: f32 = heat*(0.477+0.877*uniforms.incandescence);
    return vec3f(5.117*sq(h)+1.411*h,0.511*h*h*h+0.319*sq(h),0.041*sq(sq(h)));
}
fn basalt(p: vec3f, ray: vec3f, field: vec4f, d: f32) -> vec3f {
    var s: vec2f = p.xz;
    var e: f32 = 0.021+0.00131*d;
    var shift: vec2f = vec2f(e,0.0);
    var a: vec4f = terrain(s+shift);
    var b: vec4f = terrain(s-shift);
    var c: vec4f = terrain(s+shift.yx);
    var g: vec4f = terrain(s-shift.yx);
    var n: vec3f = normalize(vec3f(b.x-a.x,2.0*e,g.x-c.x));
    var aug: f32 = cp(s.y);
    var grain: f32 = tile(s*71.0,vec2f(1704.0));
    var rough: f32 = weather(s,191.0);
    var solid: f32 = smoothstep(0.041,0.27,field.y);
    var r: vec3f = reflect(ray,n);
    var fres: f32 = 0.051+0.711*pow(1.0-sat(dot(n,-ray)),3.711);
    var anis: f32 = bell((r.x-0.21)*1.71)*bell((r.y-0.331)*6.11);
    var moon: f32 = pow(sat(dot(r,normalize(vec3f(0.51,0.37,1.0)))),131.1);
    var pin: f32 = pow(sat(dot(r,normalize(vec3f(-0.51,0.671,1.0)))),51.0);
    var ao: f32 = smoothstep(-0.147,0.041,field.x-0.25*(a.x+b.x+c.x+g.x));
    var cool: vec3f = vec3f(0.071,0.133,0.293);
    var rock: vec3f = vec3f(0.004,0.007,0.011)*(0.41+0.47*rough+0.491*grain);
    rock += cool*(0.071+fres)*smoothstep(-0.171,0.491,r.y)*uniforms.sheen;
    rock += uniforms.sheen*(vec3f(0.047,0.111,0.311)*anis+vec3f(2.611,3.371,5.11)*(moon+0.131*pin))*(0.331+0.711*grain);
    var fire: f32 = 0.25*(a.y+b.y+c.y+g.y);
    var bounce: vec3f = lava(fire)*0.139+vec3f(0.419,0.037,0.011)*(0.41+0.71*n.y)*terrain(s+vec2f(0.117,0.161)).y;
    var h: f32 = field.y*(0.841+0.317*grain+0.141*rough);
    var q: vec2f = vec2f(p.x+p.y*0.37,abs(cycle(p.z))+p.y*0.81);
    var pebble: f32 = fbm(q*29.71);
    var steep: f32 = 1.0-smoothstep(0.021,0.711,n.y);
    var exposed: f32 = 1.0-smoothstep(0.21,0.791,field.y);
    var micro: f32 = tile(s*(1145.0/24.0),vec2f(1145.0));
    var crack: f32 = bell(11.0*(pebble-0.49));
    var grainy: f32 = sat(0.27+0.83*pebble+0.219*micro);
    rock *= 0.13+1.311*grainy;
    rock += vec3f(0.077,0.113,0.19)*crack*sq(rough)*uniforms.sheen;
    rock += vec3f(0.031,0.041,0.081)*steep*pebble*pebble;
    var crust: f32 = sat(1.0-1.67*smoothstep(0.59,0.91,pebble+0.191*exposed));
    h *= mix(0.391,1.0,crust);
    var face: vec2f = vec2f(p.x*7.71+sin(aug)*13.71,p.y+2.0*fract(uniforms.time));
    var thread: f32 = tile(face*vec2f(3.0,2.0),vec2f(91.0,4.0));
    var rim: f32 = smoothstep(0.07,0.51,field.w)*steep;
    h += (0.39*thread-0.081)*rim;
    bounce += vec3f(0.471,0.061,0.003)*rim*sq(rough);
    rock += vec3f(0.071,0.101,0.157)*uniforms.sheen*sq(rough)*bell(r.y*5.37);
    h = max(0.0,h);
    h += 0.317*bell((field.y-0.511)*10.3)*pow(grainy,3.71);
    return rock*ao*(1.0-0.871*solid)+lava(h)+bounce;
}
fn water(p: vec3f, ray: vec3f, field: vec4f, depth: f32) -> vec3f {
    var s: vec2f = p.xz;
    var h: vec4f = ocean(s);
    var e: f32 = 0.016+0.0017*depth;
    var v: vec2f = vec2f(e,0.0);
    var x: f32 = ocean(s-v).x-ocean(s+v).x;
    var y: f32 = ocean(s-v.yx).x-ocean(s+v.yx).x;
    var n: vec3f = normalize(vec3f(x,2.0*e,y));
    var r: vec3f = reflect(ray,n);
    var fres: f32 = 0.017+0.911*pow(1.0-sat(dot(n,-ray)),3.17);
    var crest: f32 = smoothstep(0.0,0.411,p.y);
    var body: vec3f = mix(vec3f(0.001,0.009,0.031),vec3f(0.003,0.113,0.149),crest);
    var light: f32 = bell((r.y-0.147)*7.17);
    var sky: vec3f = vec3f(0.013,0.037,0.099)+vec3f(0.331,0.411,0.611)*light;
    sky += vec3f(0.419,0.101,0.049)*bell(21.0*r.y)*uniforms.twilight;
    var col: vec3f = mix(body,sky,fres);
    var dist: f32 = max(-field.z,0.0);
    var wake: f32 = bell(0.791*dist);
    var foam: f32 = smoothstep(0.531,0.91,0.671*h.w+h.z*0.49+0.57*wake+0.311*(tile(s*73.0,vec2f(1752.0))-0.5));
    var milk: vec3f = vec3f(0.279,0.417,0.671)*(0.19+0.91*h.z);
    col = mix(col,milk,foam);
    var reflection: f32 = smoothstep(0.11,0.731,-r.x)*bell(dist*0.411);
    var contact: f32 = sq(sat(1.0-dist*0.33));
    var shore: f32 = min(abs(cycle(p.z-3.19)),abs(cycle(p.z-15.51)));
    shore = min(shore,min(abs(cycle(p.z-5.89)),abs(cycle(p.z-18.11))));
    var ripple: f32 = tile(11.0*s+vec2f(0.71*sin(wave()),0.511*cos(wave())),vec2f(264.0));
    var fire: f32 = bell(0.711*shore)*contact;
    col += vec3f(1.871,0.329,0.059)*fire*sat(0.13+foam+0.61*reflection)*uniforms.incandescence;
    col += vec3f(0.079,0.121,0.217)*sq(ripple)*sq(h.z);
    col += vec3f(0.151,0.311,0.571)*smoothstep(0.37,0.79,h.z)*foam;
    var froth: f32 = smoothstep(0.531,0.731,ripple)*smoothstep(0.541,0.711,h.z+0.19*h.w);
    col += vec3f(0.39,0.51,0.711)*froth*(0.217+0.731*wake);
    col += vec3f(0.91,0.127,0.041)*(reflection+0.17*wake)*field.w;
    return col;
}

fn clouds(p: vec2f) -> vec4f {
    var uv: vec2f = fract(p)*512.0;
    var a: vec2i = vec2i(floor(uv));
    var b: vec2i = (a+vec2i(1))%vec2i(512);
    var x: vec4f = textureLoad(mistTex,a,0);
    var y: vec4f = textureLoad(mistTex,vec2i(b.x,a.y),0);
    var z: vec4f = textureLoad(mistTex,vec2i(a.x,b.y),0);
    var w: vec4f = textureLoad(mistTex,b,0);
    var f: vec2f = fract(uv);
    return mix(mix(x,y,f.x),mix(z,w,f.x),f.y);
}
fn impact(id: f32) -> vec2f {
    if (id < 0.5) { return vec2f(0.77,3.19); }
    if (id < 1.5) { return vec2f(3.671,5.89); }
    if (id < 2.5) { return vec2f(0.411,15.51); }
    return vec2f(3.511,18.11);
}
fn plumes(eye: vec3f, ray: vec3f, src: vec4f) -> vec3f {
    var t: f32 = wave();
    var light: vec3f = src.rgb;
    if (ray.y>0.691 || uniforms.steam<0.001) { return light; }
    // Rotate the traversal as each vent moves behind the camera. Its
    // farther copy must keep its position in the compositing order.
    var wrapped: i32 = 4;
    for (var k: i32 = 0; k < 4; k++) {
        wrapped -= i32(floor((impact(f32(k)).y-eye.z+6.0)/24.0));
    }
    for (var i: i32 = 0; i < 8; i++) {
        var id: f32 = f32((wrapped+3-i%4)%4);
        var origin: vec2f = impact(id);
        var z: f32 = 24.0*fract((origin.y-eye.z+6.0)/24.0)-6.0+24.0*(1.0-floor(f32(i)*0.25));
        var center: f32 = z/max(0.11,ray.z);
        if (center+5.0 < 0.0 || center-6.0 > src.a || center > 29.0) { continue; }
        var start: vec3f = vec3f(eye.x-origin.x,eye.y,-z);
        var variance: f32 = 0.19*sin(id*3.31+2.0*t);
        var height: f32 = 3.71+variance+2.311*fract(id*0.5);
        var opacity: f32 = 1.0-smoothstep(14.0,28.1,center);
        if (abs(start.x+ray.x*center)>7.73) { continue; }
        for (var j: i32 = 0; j < 11; j++) {
            var k: f32 = f32(j);
            var d: f32 = center+(5.0-k)*0.473;
            if (d>src.a || d<0.11) { continue; }
            var p: vec3f = start+ray*d;
            if (p.y < -0.41 || p.y > height) { continue; }
            var lift: f32 = sat(p.y/height);
            var wind: f32 = -0.27*p.y+0.237*sin(p.y*2.1-t+id)*lift;
            var x: f32 = p.x-wind;
            var radius: f32 = 0.841+0.911*lift;
            var dist: f32 = length(vec2f(x,p.z*0.91))/radius;
            if (dist>1.73) { continue; }
            var uv: vec2f = vec2f(x*0.141+p.z*0.047+id*0.397,p.y*0.123+p.z*0.061-fract(uniforms.time));
            var q: vec4f = clouds(uv+vec2f(0.031*sin(1.17*p.y+id-t),0.0));
            var density: f32 = 0.19*q.x+0.511*q.z+0.311*q.w;
            var falloff: f32 = (1.0-smoothstep(0.21,1.0,lift))*smoothstep(-0.41,0.331,p.y);
            var puff: f32 = smoothstep(0.271,0.571,density-0.311*sq(dist)+0.131*falloff);
            var a: f32 = puff*falloff*opacity*uniforms.steam*0.813*smoothstep(2.171,6.931,center);
            a *= smoothstep(0.0,0.481,src.a-d)*smoothstep(0.17,2.1,d);
            var edge: f32 = bell(9.71*(density-0.511));
            var gray: vec3f = vec3f(0.191,0.231,0.379)*(0.137+0.91*q.y+0.317*edge);
            var hot: f32 = exp(-lift*3.131-0.61*dist)*(0.43+0.69*q.w);
            var glow: vec3f = vec3f(5.111,0.937,0.21)*hot*uniforms.incandescence;
            light = mix(light,gray+glow,a);
        }
    }
    return light;
}
fn draw(uv: vec2f) -> vec4f {
    var eye: vec3f = camera();
    var ray: vec3f = viewRay(uv);
    var d: f32 = trace(eye,ray);
    var col: vec3f = vec3f(0.0);
    if (d > 99.0) {
        col = evening(ray);
        if (ray.y < 0.001) {
            var seaColor: vec3f = mix(vec3f(0.007,0.021,0.071),vec3f(0.019,0.019,0.063),0.61*sat(-ray.x));
            col = mix(seaColor,col,smoothstep(-0.001,0.001,ray.y));
        }
    } else {
        var p: vec3f = eye+d*ray;
        var a: vec4f = terrain(p.xz);
        if (p.x < 6.0 && a.x>=ocean(p.xz).x) {
            col = basalt(p,ray,a,d);
        } else {
            col = water(p,ray,a,d);
        }
        var fog: vec3f = vec3f(0.031,0.041,0.093);
        col = mix(col,fog,1.0-exp(-0.019*max(0.0,d-3.71)));

    }
    if (ray.y < -0.0001 && d > 12.0) {
        var dist: f32 = eye.y/max(0.007,-ray.y);
        var point: vec2f = eye.xz+ray.xz*dist;
        var t: f32 = wave();
        var shear: f32 = tile(vec2f(point.x*0.67,point.y*0.5),vec2f(12.0));
        var flicker: f32 = sin(0.891*point.x+cp(point.y)*11.0+3.0*t+2.37*shear);
        var swell: f32 = sin(1.731*point.x+cp(point.y)*4.0+2.0*t+1.19*flicker);
        var glitter: f32 = 0.291+0.711*tile(vec2f(0.73*point.x,point.y*3.0),vec2f(72.0));
        var light: f32 = sq(sat(0.27+0.531*swell+0.21*flicker))*glitter;
        var waterline: vec3f = vec3f(0.011,0.039,0.099)+vec3f(0.131,0.211,0.39)*light;
        waterline += vec3f(0.231,0.023,0.007)*bell(0.711*max(point.x-3.17,0.0))*sq(light);
        waterline = mix(waterline,vec3f(0.019,0.041,0.091),smoothstep(37.0,131.0,dist));
        var mainland: f32 = 1.0-smoothstep(-0.341,1.91,point.x);
        waterline = mix(waterline,vec3f(0.041,0.037,0.093),mainland*0.817);
        var a: f32 = smoothstep(14.0,34.0,d)*smoothstep(0.0,0.003,-ray.y);
        col = mix(col,waterline,a);
    }
    var visible: f32 = mix(d,211.0,smoothstep(32.0,37.0,d));
    return vec4f(plumes(eye,ray,vec4f(col,visible)),visible);
}

@fragment
fn main(@location(0) uv: vec2f) -> @location(0) vec4f {
    return draw(vec2f(uv.x,1.0-uv.y));
}
