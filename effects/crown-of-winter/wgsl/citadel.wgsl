// SPDX-FileCopyrightText: 2026 Noise Factor LLC
// SPDX-License-Identifier: MIT

struct Uniforms {
    resolution: vec2f,
    time: f32,
    travel: f32,
    approach: f32,
    altitude: f32,
    curtain: f32,
    braid: f32,
    power: f32,
    beacon: f32,
    ripples: f32,
    wind: f32,
    snow: f32,
    focus: f32,
}
@group(0) @binding(0) var<uniform> uniforms: Uniforms;
@group(0) @binding(1) var mountainTex: texture_2d<f32>;
@group(0) @binding(2) var weatherTex: texture_2d<f32>;

fn phaseAngle() -> f32 {
    return 6.28318530718*fract(uniforms.time);
}

fn zoom() -> f32 {
    return mix(1.083,1.346,uniforms.approach);
}

fn projectView(pixel: vec2f) -> vec2f {
    var span: f32 = max(1.0,1.03*uniforms.resolution.y/uniforms.resolution.x);
    return (pixel-vec2f(0.5,0.211+0.052*uniforms.altitude)*uniforms.resolution)*span/uniforms.resolution.y;
}
fn hashCell(p: vec2f) -> f32 {
    var h: u32 = (u32(i32(p.x))*1597334677u) ^ (u32(i32(p.y))*3812015801u);
    h = (h ^ (h >> 16u))*2246822519u;
    h = (h ^ (h >> 13u))*3266489917u;
    return f32(h ^ (h >> 16u)) * 2.32830643654e-10;
}


fn field(p: vec2f) -> vec4f {
    var g: vec2f = fract(p)*512.0;
    var i: vec2i = vec2i(floor(g));
    var j: vec2i = (i+vec2i(1)) & vec2i(511);
    var f: vec2f = fract(g);
    return mix(mix(textureLoad(weatherTex,i,0),textureLoad(weatherTex,vec2i(j.x,i.y),0),f.x),
               mix(textureLoad(weatherTex,vec2i(i.x,j.y),0),textureLoad(weatherTex,j,0),f.x),f.y);
}

// Distance and half-span are in the same coordinates as the pixel footprint.
fn inlay(d: f32, radius: f32, pixel: f32) -> f32 {
    return (1.0-smoothstep(max(0.0,radius-pixel),radius+pixel,abs(d)))*min(1.0,1.6*radius/pixel);
}

// Keep the projected width inside the current tower cell. Only the central
// tower has room for external pinnacles and a full armillary sphere.
fn spire(q: vec2f, seed: f32, width: f32, height: f32, aa: f32, back: vec3f) -> vec3f {
    var x: f32 = q.x/width;
    var y: f32 = q.y/height;
    var dx: f32 = abs(x);
    var px: f32 = aa/width;
    var py: f32 = aa/height;
    var high: bool = height>0.30;
    var reach: f32 = 1.0-0.18*seed;
    if (high) { reach = 1.38; }
    if (dx>reach+px) { return back; }
    var eave: f32 = 0.556+0.118*seed;
    var bulb: f32 = smoothstep(0.16,0.81,fract(3.63*seed+0.25));
    var neck: f32 = 0.94-0.072*bulb;
    var enamel: f32 = smoothstep(0.34,0.76,fract(seed*6.129));
    if (high) {
        eave = 0.701;
        neck = 0.893;
        bulb = 1.0;
        enamel = 0.94;
    }
    var gallery: f32 = eave-0.164;
    var ph: f32 = phaseAngle();
    var amber: vec3f = vec3f(2.18,0.816,0.21)*uniforms.beacon;
    var brass: vec3f = vec3f(0.5,0.224,0.058);
    var ice: vec3f = vec3f(0.49,0.64,0.82);
    var r: f32 = 0.0;
    var blur: f32 = px;
    var col: vec3f = vec3f(0.0);
    var detail: f32 = smoothstep(0.036,0.13,height)*smoothstep(3.0,11.0,width/aa);

    if (y>=neck) {
        // Turned finial. The balls are round in world space, even on squat roofs.
        var z: f32 = (y-neck)*height/width;
        if (!high && dx>0.23+px) { return back; }
        var tip: f32 = (1.0-neck)*height/width;
        var size: f32 = min(1.0,tip*0.67);
        var bulbA: f32 = length(vec2f(x,z-0.24*size));
        var bulbB: f32 = length(vec2f(x,z-0.63*size));
        var d: f32 = min(bulbA-0.126*size,bulbB-0.078*size);
        r = 0.012+0.046*max(0.0,1.0-z/tip);
        r = max(r,dx-d);
        r = max(r,0.23*size-1.26*z);
        var radial: f32 = clamp(x/max(r,0.021),-1.0,1.0);
        col = brass*(0.17+1.02*smoothstep(-0.21,0.67,radial))+amber*0.067;
        col += vec3f(1.0,0.83,0.46)*inlay(radial-0.39,0.22,px/max(r,0.021));
        col += ice*0.91*inlay(x-0.048,0.028,px);
        col += amber*0.41*inlay(z-0.47*size,0.02,px);
        if (high) {
            // A fixed meridian and a tilted elliptical orbit share the needle.
            var axis: vec2f = vec2f(x,z-1.16);
            var orbit: f32 = 0.54*sin(ph);
            var tilt: vec2f = vec2f(cos(orbit),sin(orbit));
            var ellipse: vec2f = vec2f(dot(axis,tilt),dot(axis,vec2f(-tilt.y,tilt.x)));
            var hoop: f32 = 0.023-abs(length(axis)-0.325);
            var belt: f32 = 0.024-abs(length(ellipse*vec2f(0.35,1.0))-0.157);
            var band: f32 = max(hoop,min(belt,0.458-abs(ellipse.x)));
            if (band>r-dx) {
                r = dx+band;
                col = brass*(0.95+0.67*tilt.x)+amber*0.20;
                col += ice*0.79*inlay(ellipse.x-0.19,0.079,px);
            }
        }
        if (y>1.0) { r = min(r,(1.0-y)*height/width); }
    } else if (y>=eave) {
        var t: f32 = (y-eave)/(neck-eave);
        var s: f32 = 1.0-t;
        // Turn a cubic profile about the axis. Its derivative controls
        // the outline filter and how much snow can settle on the metal.
        var waist: f32 = mix(0.94,0.55,bulb);
        var swell: f32 = 4.72*bulb;
        if (high) { waist = 0.65; swell = 5.92; }
        var scale: f32 = min(1.0,reach);
        r = 0.073+scale*s*s*(waist+swell*t);
        var slope: f32 = scale*s*(s*swell-2.0*(waist+swell*t))*width/(height*(neck-eave));
        blur = px*sqrt(1.0+slope*slope);
        if (dx>r+blur) { return back; }
        // Cylindrical projection bunches the ribs near the rim. Broaden the
        // filter there and resolve the fine lattice only on wider cupolas.
        var u: f32 = clamp(x/r,-0.999,0.999);
        var face: f32 = sqrt(max(0.0,1.0-u*u));
        var twist: f32 = (seed-0.42)*2.9;
        var longitude: f32 = asin(u)*2.23+twist*t;
        var f: f32 = blur*2.23/(r*max(face,0.24));
        var ridge: f32 = abs(fract(longitude+0.5)-0.5);
        var fade: f32 = 1.0-smoothstep(0.13,0.49,f);
        var carved: f32 = cos(6.2831853*longitude)*fade;
        var flute: f32 = inlay(ridge,0.053,f);
        // A travelling specular line follows the normal of the embossed metal.
        var reflected: f32 = u-0.30-0.26*uniforms.travel+0.159*fade*sin(6.2831853*longitude);
        var sheen: f32 = exp(-28.0*reflected*reflected);
        var lum: f32 = 0.18+0.60*smoothstep(-0.56,0.59,u)+0.55*sheen;
        var frost: f32 = 0.21+0.79*smoothstep(-0.45,0.55,-slope);
        var metal: vec3f = mix(vec3f(0.032,0.165,0.21),vec3f(0.024,0.094,0.127),enamel);
        col = metal*lum*(0.86+0.46*carved);
        col += ice*lum*(0.12+0.66*sheen)*frost;
        col += vec3f(0.09,0.63,0.56)*uniforms.power*exp(-58.0*(u+0.84)*(u+0.84))*frost;
        col += ice*(0.09+0.35*frost)*inlay(face,0.27,0.17);
        // Interlaced gilt wire on the large domes, scalloped silver on the others.
        var course: f32 = t*6.0;
        var lattice: f32 = abs(fract(course)-0.5)-ridge;
        var weave: f32 = detail*inlay(lattice,0.035,f+py*6.0/(neck-eave));
        var scallop: f32 = fract(course*1.5+0.86*ridge*ridge);
        col *= 0.81+0.19*mix(scallop,1.0,max(enamel,1.0-fade));
        col += ice*frost*(1.0-enamel)*detail*inlay(scallop-0.78,0.054,f+py*9.0/(neck-eave));
        var trim: vec3f = mix(ice*0.79,brass+amber*0.062,enamel);
        col += trim*(flute*(0.16+0.56*lum)+weave*0.3*enamel);
        col += vec3f(1.21,1.05,0.72)*sheen*flute*frost;
        col += amber*(0.146*exp(-28.0*t)+0.036*flute);
        var grating: f32 = inlay(t-0.054-0.048*ridge,0.012,py/(neck-eave));
        col += (ice*0.72+brass*enamel)*grating;
        col += ice*0.46*inlay(t-0.022,0.009,py/(neck-eave));
    } else if (y>gallery) {
        // The open gallery above the balcony has a pointed central arch.
        var v: f32 = (y-gallery)/(eave-gallery);
        var pv: f32 = py/(eave-gallery);
        r = mix(0.61,0.53,bulb)*reach;
        var pier: f32 = r;
        var arch: f32 = max(dx-0.62*pier,(v-0.87)*0.97+0.79*dx*dx+0.29*dx);
        var opening: f32 = (1.0-smoothstep(-px,px,arch))*smoothstep(0.04,0.11,v);
        var rim: f32 = inlay(arch-0.054,0.026,px);
        var cap: f32 = smoothstep(0.81,0.945,v);
        r += (0.88*reach-r)*cap;
        r += 0.049*(1.0-smoothstep(0.03,0.14,v));
        col = vec3f(0.012,0.041,0.075)*(0.78+0.86*smoothstep(-0.10,0.08,x));
        var gleam: f32 = 0.46+0.29*smoothstep(-0.2,0.1,x)+0.41*sin(x*14.0);
        col += (brass*rim+ice*inlay(dx-pier*0.88,0.041,px))*gleam;
        col += brass*0.7*inlay(dx-pier*0.856-0.016*cos(v*54.0),0.019,px);
        col += amber*0.045*exp(-22.0*abs(arch));
        var teeth: f32 = 0.54+0.46*detail*cos(x*34.0);
        col += amber*(0.057+0.16*teeth)*inlay(v-0.893,0.027,pv);
        col += ice*inlay(1.0-v,0.032,pv)*(0.64+0.48*gleam);
        col += brass*(0.45+gleam)*inlay(0.94-v,0.014,pv);
        col *= 0.52+0.48*smoothstep(0.0,0.086,abs(v-0.833));
        var glass: vec3f = vec3f(0.0);
        var lamp: f32 = exp(-4.2*(dx+1.63*abs(v-0.34)));
        if (!high) {
            glass = back*0.34+amber*0.012;
            var frame: f32 = inlay(dx-0.29*pier,0.032,px);
            glass *= 1.0-0.76*frame;
            var pulse: f32 = (0.51+0.46*enamel)+0.13*cos(ph*2.0+seed*29.0);
            glass += amber*pulse*(0.38*lamp+0.07)*(1.0-0.85*frame);
            glass += amber*pulse*inlay(dx+0.41*abs(v-0.36),0.096,px)*smoothstep(0.2,0.8,detail);
            glass += brass*inlay(x,0.014,px);
            var screen: f32 = abs(fract(v*4.0)-0.5)-dx*1.29;
            glass += ice*0.39*detail*inlay(screen,0.029,1.29*px+4.0*pv);
        } else {
            // Fold two rotated squares into a pierced rose. Its brass plumb
            // weight traces a short pendulum arc from the lower point.
            var z: f32 = (v-0.57)*(eave-gallery)*height/width;
            var a: vec2f = abs(vec2f(x,z));
            var star: f32 = min(max(a.x,a.y),(a.x+a.y)*0.70710678);
            var ring: f32 = length(a);
            glass = back*0.80+amber*(0.012+0.26*lamp);
            glass += (brass+amber*0.19)*inlay(star-0.223,0.024,px);
            glass += (ice+brass)*0.48*inlay(ring-0.331,0.016,px);
            var spoke: f32 = min(min(a.x,a.y),abs(a.x-a.y)*0.70710678);
            var ray: f32 = inlay(spoke,0.017,px)*smoothstep(0.15,0.26,ring);
            glass += brass*ray*smoothstep(-0.35,-0.30,z);
            glass += ice*0.48*inlay(ring-0.141,0.013,px);
            glass += amber*0.67*inlay(ring,0.081,px);
            var angle: f32 = (0.046+0.064*uniforms.wind)*sin(ph*4.0);
            var pivot: vec2f = vec2f(x,z+0.32);
            var drop: f32 = dot(pivot,vec2f(sin(angle),-cos(angle)));
            var cord: f32 = dot(pivot,vec2f(cos(angle),sin(angle)));
            var chain: f32 = inlay(cord,0.017,px)*smoothstep(0.0,0.09,drop);
            chain *= 1.0-smoothstep(0.61,0.69,drop);
            glass += brass*chain;
            glass += amber*0.87*inlay(abs(cord)+0.51*abs(drop-0.57),0.10,px);
        }
        col = mix(col,glass,opening);
        if (high) {
            // Side pinnacles stand free of the drum.
            var needle: f32 = abs(dx-1.126);
            var fin: f32 = 0.006+0.123*(1.0-smoothstep(0.10,0.53,v));
            fin += 0.055*inlay(v-0.134,0.015,pv);
            var side: f32 = max(fin-needle,0.061-length(vec2f(needle,(v-0.51)*2.52)));
            // An ogee brace leaves a sliver of sky beneath each pinnacle.
            var curve: f32 = 1.126-0.43*smoothstep(0.16,0.85,v);
            var rib: f32 = 0.027-abs(dx-curve);
            side = max(min(side,(0.65-v)*1.4),rib);
            if (side>r-dx) {
                r = dx+side;
                col = brass*(0.23+0.76*gleam)+ice*inlay(needle,0.024,px);
                col += amber*0.18*inlay(v-0.13,0.02,pv);
            }
        }
    } else {
        // Recessed ogival windows, faceted piers and a stepped, corbelled balcony.
        var v: f32 = (gallery-y)*height/width;
        var shell: f32 = mix(0.81,0.604,smoothstep(0.0,gallery,y))*reach;
        var steps: f32 = 0.11*(1.0-smoothstep(0.41,0.49,v));
        steps += 0.17*(1.0-smoothstep(0.17,0.46,v));
        r = shell+reach*(steps+0.095*inlay(v-0.16,0.077,px));
        if (dx>r+px) { return back; }
        var u: f32 = x/shell;
        var facet: f32 = smoothstep(-0.13,0.0,u)+0.55*smoothstep(0.59,0.68,u);
        var stone: vec2f = field(q*vec2f(53.0,128.0)).rb;
        col = vec3f(0.024,0.038,0.067)*(0.54+facet)*(0.59+0.74*stone.x);
        var rows: f32 = max(1.0,floor(gallery*height/(width*1.21)+0.5));
        var row: f32 = (1.0-y/gallery)*rows;
        var cell: f32 = u*(2.5+smoothstep(0.075,0.086,height));
        var a: f32 = abs(fract(cell+0.5)-0.5);
        var b: f32 = fract(row);
        var windowD: f32 = max(a-0.295,max(0.158-b+0.74*a*a+0.49*a,b-0.78));
        var h: f32 = hashCell(vec2f(floor(cell+0.5)+seed*211.0+11.0,floor(row)));
        var light: f32 = (0.008+0.66*smoothstep(0.34,0.85,h))*(0.77+0.23*sin(h*49.0+ph*2.0));
        var pane: f32 = 1.0-smoothstep(-px*2.3,px*2.3,windowD);
        pane *= (0.79+0.38*stone.x)*(0.63+0.37*b);
        col *= 0.70+0.30*smoothstep(0.0,0.28,a);
        col += brass*0.38*detail*inlay(a-0.47,0.023,px*2.3);
        pane *= 1.0-detail*0.59*inlay(a,0.021,px*2.2);
        col += amber*light*pane*(1.0-0.7*detail*inlay(b-0.61,0.019,px));
        col += brass*0.48*detail*inlay(windowD-0.071,0.038,px*2.4);
        col += ice*(0.20+0.18*facet)*inlay(abs(u)-0.945,0.043,px);
        col += ice*(0.095+0.12*stone.x+0.15*facet)*inlay(b-0.91,0.027,px);
        if (v<0.74) {
            var scallop: f32 = abs(fract(x*3.6)-0.5);
            var corbel: f32 = v-0.35-0.49*scallop*scallop-0.16*scallop;
            var carved: vec3f = vec3f(0.025,0.055,0.084)*(0.62+facet);
            carved += brass*inlay(corbel,0.038,px);
            carved += amber*(0.058+0.20*scallop)*inlay(v-0.261,0.032,px);
            carved += ice*inlay(v-0.109,0.047,px)*(0.42+stone.y*0.43+facet*0.25);
            carved *= 0.55+0.45*smoothstep(0.03,0.20,abs(v-0.18));
            col = mix(col,carved,1.0-smoothstep(-px,px,corbel));
        }
    }
    var tip: f32 = length(q-vec2f(0.0,height));
    var cover: f32 = smoothstep(-blur,blur,r-dx);
    return mix(back,col,cover)+amber*0.78*exp(-tip*820.0);
}

// Intersect a rounded granite core with oblique fracture planes. The
// snow line follows their inclination and recedes at the wet undercut.
fn graniteBlock(p: vec2f, seed: f32, aa: f32) -> vec4f {
    var v: vec2f = vec2f(p.x+(0.44*seed-0.2)*p.y,p.y+(0.59*seed-0.25)*p.x);
    if (max(abs(v.x),abs(v.y))>1.16) { return vec4f(0.0); }
    var sc: vec2f = v+vec2f(seed*9.7,seed);
    var vent: vec3f = field(sc*vec2f(0.29,0.26)).rgb;
    var seam: vec3f = field(sc*vec2f(0.64,0.49)).rgb;
    var a: vec2f = v+0.21*(vent.rg-vec2f(0.5))+0.106*(seam.rg-vec2f(0.5));
    var core: f32 = 1.0-dot(a*a,a*a);
    var edge: f32 = max(-core*0.28,dot(abs(a),vec2f(0.81,0.66))-1.08);
    if (edge>=aa) { return vec4f(0.0); }
    var depth: f32 = sqrt(max(0.0,core));
    var n: vec3f = vec3f(2.0*a*a*a,depth);
    var front: vec3f = vec3f(0.97-1.91*seed,0.47-0.86*seed,1.0);
    var z: f32 = 0.72-dot(front.xy,a);
    if (z<depth) { depth = z; n = front; }
    var top: vec3f = vec3f(0.98*seed-0.48,1.0,0.52);
    z = (0.9-dot(top.xy,a))/top.z;
    if (z<depth) { depth = z; n = top; }
    var cut: vec3f = vec3f(sign(a.x),0.44*(seed-0.8),0.46);
    z = (0.95-dot(cut.xy,a))/cut.z;
    if (z<depth) { depth = z; n = cut; }
    edge = max(edge,-0.63*depth);
    n = normalize(n+vec3f(0.49*(vent.rg-vec2f(0.5)),0.001));
    var sunlight: f32 = smoothstep(-0.38,0.73,dot(n,vec3f(0.77,0.56,0.27)));
    var fracture: vec2f = field(sc*vec2f(1.26,0.95)+vec2f(0.047*depth)).rg;
    var mica: f32 = 0.058+0.56*seam.r+0.75*fracture.x+0.26*vent.g;
    var fissure: f32 = smoothstep(0.0,0.13,abs(fracture.y-0.5));
    var flake: f32 = smoothstep(0.64,0.83,0.74*fracture.x+0.31*seam.r);
    var shelf: f32 = smoothstep(0.298,0.56,n.y+0.9*a.y+0.62*(seam.g-0.5)+0.64*(fracture.x-0.5));
    shelf = max(shelf,smoothstep(0.53,0.79,a.y+0.18*(vent.g-0.5)));
    var rock: vec3f = mix(vec3f(0.009,0.016,0.026),vec3f(0.096,0.117,0.147),sunlight)*mica*(0.49+0.51*fissure);
    var coat: vec3f = mix(vec3f(0.084,0.149,0.237),vec3f(0.45,0.58,0.72),sunlight)*(0.67+0.34*vent.r+0.2*seam.r);
    var color: vec3f = mix(rock,coat,max(shelf,flake*0.6));
    color *= (0.44+0.56*smoothstep(-0.94,-0.38,a.y))*(0.62+0.38*smoothstep(0.0,0.42,depth));
    var snowLap: f32 = 1.0-smoothstep(-0.83,-0.29,a.y+0.36*(seam.r-0.5));
    color = mix(color,coat*0.82,snowLap);
    return vec4f(color,1.0-smoothstep(-aa,aa,edge));
}

// The same battered stone courses wrap the curved towers and the straight curtain.
fn coursing(uv: vec2f, side: f32, aa: f32) -> vec3f {
    var joint: vec2f = uv*vec2f(89.0,191.0);
    joint.x += 0.5*floor(joint.y);
    var gap: vec2f = abs(fract(joint)-vec2f(0.5));
    var lime: f32 = max(inlay(gap.y-0.47,0.064,aa*191.0),inlay(gap.x-0.46,0.039,aa*89.0));
    var lichen: f32 = hashCell(floor(joint)+vec2f(311.0));
    var flake: vec2f = field(uv*vec2f(15.3,24.1)).rb;
    var rock: vec3f = mix(vec3f(0.019,0.027,0.044),vec3f(0.14,0.18,0.21),side);
    return rock*(0.3+0.37*lichen+0.61*flake.r+0.33*flake.g)*(1.0-0.42*lime);
}

// The window head is the intersection of two displaced arches.
fn lancet(uv: vec2f, radius: f32, rise: f32) -> f32 {
    return max(-uv.y,length(vec2f(abs(uv.x)+0.62*radius,max(0.0,uv.y-rise)))-1.62*radius);
}

fn hall(p: vec2f, span: f32, aa: f32, salt: f32, back: vec3f) -> vec3f {
    var run: f32 = span*(1.46-0.265*(uniforms.travel-0.50));
    var foot: f32 = max(-span-p.x,p.x-span-run);
    if (foot>aa || p.y>1.52*span || p.y < -2.63*span) { return back; }
    var side: f32 = max(0.0,p.x-span)/run;
    var rake: f32 = 0.28*side*span;
    var rise: f32 = p.y-rake;
    var peak: f32 = 1.08*span;
    var top: f32 = peak+min(0.0,1.08*p.x)-1.08*max(0.0,p.x-run);
    top += 0.28*span*clamp(p.x/run,0.0,1.0);
    var dust: vec3f = field(p*vec2f(14.3,23.7)+vec2f(salt)).rgb;
    top += 0.003*(dust.g-0.5);
    var shell: f32 = max(foot,p.y-top);
    var fill: f32 = 1.0-smoothstep(-aa,aa,shell);
    if (fill<=0.0) { return back; }
    var gable: f32 = 1.08*(span-abs(p.x));
    var slope: f32 = min(1.0,max(0.0,side*320.0));
    var col: vec3f = coursing(vec2f(p.x,rise),0.117+0.41*slope,aa);
    var frost: vec3f = vec3f(0.55,0.68,0.83);
    var eave: f32 = max(gable,0.0);
    var below: f32 = eave-rise;
    if (below<0.003) {
        var rib: f32 = abs(fract((p.x+rise*0.93)*137.0)-0.5);
        var tile: f32 = abs(fract(rise*200.0)-0.5);
        var coat: f32 = smoothstep(0.49,0.69,dust.r+0.16*dust.g-0.43*max(0.0,0.14-rib));
        var slate: vec3f = vec3f(0.025,0.065,0.083)*(0.84+0.61*tile);
        col = mix(slate,frost,coat*(0.25+0.59*dust.r));
        col += frost*(0.34*inlay(rib,0.08,aa*142.0)+0.52*inlay(p.y-top,0.003,aa));
        col *= 0.21+0.79*smoothstep(-0.003,0.002,-below);
    } else {
        var bay: f32 = mix(3.0*(p.x+span)/(2.0*span),4.0*side,slope);
        var ix: f32 = floor(bay);
        var pitch: f32 = mix(0.666667*span,run*0.25,slope);
        var cx: f32 = (fract(bay)-0.5)*pitch;
        var rail: f32 = 0.96*span;
        var level: f32 = floor(-rise/rail);
        var sill: f32 = fract(-rise/rail);
        var wy: f32 = (0.88-sill)*rail;
        var pane: f32 = lancet(vec2f(cx,wy),0.195*pitch,0.295*rail);
        if (rise>0.0) {
            pane = length(p-vec2f(0.0,span*0.35))-0.115*span;
            cx = p.x;
            wy = rise-0.35*span;
        }
        var warm: f32 = hashCell(vec2f(ix+salt*14.0,level+14.0+slope*9.0));
        var light: f32 = (0.031+0.57*smoothstep(0.20,0.77,warm))*uniforms.beacon;
        light *= 0.87+0.13*sin(phaseAngle()*3.0+41.0*warm);
        var mullion: f32 = max(inlay(cx,0.00088,aa),inlay(wy-0.27*rail,0.00094,aa));
        var candle: vec3f = vec3f(1.64,0.68,0.19)*light;
        var glass: f32 = 1.0-smoothstep(-aa,aa,pane);
        col *= 0.29+0.71*smoothstep(0.0,0.0045,pane);
        col += candle*(0.096*exp(-max(0.0,pane)*145.0)+glass*(0.88-0.76*mullion)*(0.62+0.8*dust.b));
        col += vec3f(0.19,0.144,0.108)*inlay(pane-0.003,0.0011,aa);
        if (rise<0.0) {
            var pier: f32 = 0.5*pitch-abs(cx);
            col *= 0.53+0.47*smoothstep(0.0,0.004,pier);
            col += frost*(0.14*inlay(pier-0.002,0.0011,aa)+0.28*inlay(sill-0.96,0.035,aa/rail));
        }
        col *= 0.23+0.77*smoothstep(0.0,0.013,below);
        col += frost*0.44*inlay(below-0.003,0.0015,aa);
    }
    return mix(back,col,fill);
}

// Project the outer wall in front of the palace. The crown follows the
// round face of each projecting drum into the angled flanks of the wall.
fn rampart(uv: vec2f, aa: f32, back: vec3f) -> vec3f {
    var x: f32 = uv.x;
    var ax: f32 = abs(x);
    if (ax>0.322 || uv.y>0.225) { return back; }
    var flank: f32 = max(0.0,ax-0.163);
    var y: f32 = uv.y+0.127*flank+0.079*abs(x-0.032);
    var drift: f32 = smoothstep(0.17,0.31,ax);
    var snowLight: vec3f = vec3f(0.51,0.67,0.81);
    var flankLight: f32 = smoothstep(0.155,0.16,x);
    var col: vec3f = back;
    if (ax<0.281 && y<0.105) {
        var bay: f32 = x*28.0;
        var u: f32 = fract(bay)-0.5;
        var b: f32 = abs(u);
        var shadeEdge: f32 = min(abs(x-0.032),min(abs(x-0.189),abs(x+0.212)));
        var pillar: f32 = 0.087+max(0.0,0.086-y)*0.88;
        var merlon: f32 = smoothstep(0.18,0.29,abs(fract(x*102.0)-0.5));
        var parapet: f32 = 0.093+0.007*merlon;
        var seam: f32 = y-0.084+0.054*u*u;
        var buttress: f32 = 1.0-smoothstep(-aa*28.0,aa*28.0,b-pillar);
        var shade: f32 = (0.21+0.51*flankLight)*(0.58+0.42*smoothstep(0.0,0.2,b-pillar));
        shade += buttress*smoothstep(-0.082,0.068,u)*0.57;
        var stone: vec3f = coursing(vec2f(x,y),shade,aa);
        stone *= 0.63+0.37*smoothstep(-0.002,0.0,seam);
        stone += snowLight*(0.066*inlay(seam,0.00083,aa)+0.86*inlay(y-parapet,0.0017,aa)+0.35*inlay(y-0.09,0.001,aa));
        stone += snowLight*buttress*0.22*inlay(u-0.06,0.027,aa*28.0);
        stone *= 0.32+0.68*smoothstep(0.016,0.05,shadeEdge);
        var slit: f32 = max(abs(u)-0.057,abs(y-0.054)*14.8-0.108);
        stone *= 0.19+0.81*smoothstep(-0.032,0.038,slit);
        col = mix(back,stone,1.0-smoothstep(-aa,aa,y-parapet));
    }
    // Arch stones converge on the spring line of the water gate.
    var gate: vec2f = uv-vec2f(-0.115,0.0);
    if (abs(gate.x)<0.049 && gate.y<0.102) {
        var span: f32 = lancet(gate,0.013,0.034);
        var arch: vec2f = vec2f(abs(gate.x)+0.0279,max(0.0,gate.y-0.037));
        var cut: f32 = arch.y/max(0.001,length(arch));
        var course: f32 = cut*8.7+min(0.0,gate.y-0.037)*143.0;
        var block: f32 = smoothstep(0.24,0.57,abs(fract(course)-0.5));
        var archShade: f32 = (0.28+0.55*smoothstep(-0.014,0.014,gate.x))*(1.0-0.54*block);
        var voussoir: vec3f = vec3f(0.15,0.169,0.2)*archShade;
        voussoir += snowLight*0.55*cut*inlay(span-0.012,0.0017,aa);
        var grille: f32 = inlay(fract(gate.x*176.0)-0.5,0.17,aa*176.0);
        var fire: f32 = exp(-64.0*length(gate-vec2f(-0.004,0.019)))*(1.0-0.83*grille);
        var door: vec3f = vec3f(0.008,0.009,0.016)+vec3f(0.95,0.29,0.061)*uniforms.beacon*fire;
        col = mix(col,mix(door,voussoir,smoothstep(-aa,aa,span)),1.0-smoothstep(0.008,0.011,span));
        col += vec3f(0.29,0.086,0.021)*exp(-54.0*length(gate-vec2f(0.0,0.016)))*uniforms.beacon;
    }
    var center: f32 = 0.032;
    if (x< -0.07) { center = -0.212; }
    if (x>0.127) { center = 0.189; }
    if (ax>0.248) { center = sign(x)*0.286; }
    var width: f32 = 0.031-0.011*drift;
    var offset: f32 = x-center;
    var radial: f32 = offset/width;
    var r: f32 = abs(radial);
    var front: f32 = sqrt(max(0.0,1.0-radial*radial));
    var depth: f32 = uv.y+0.006*front+0.105*abs(center);
    var taper: f32 = 0.78+0.21*smoothstep(0.0,0.13,0.114-depth);
    var eave: f32 = 0.133;
    if (center< -0.15) { eave = 0.119; }
    var sill: f32 = eave-0.016;
    var body: vec3f = coursing(vec2f(offset,depth),smoothstep(-0.5,0.74,radial)*0.79,aa);
    var profile: f32 = (r-taper)*width;
    var slitD: f32 = lancet(vec2f(offset,depth-0.061),0.0021,0.012);
    body *= 0.11+0.89*smoothstep(-aa,aa,slitD);
    var lip: f32 = 0.034+0.009*(1.0-front);
    body += snowLight*(0.28*inlay(depth-lip,0.0013,aa)+0.22*inlay(depth-eave+0.034,0.001,aa));
    body *= 0.46+0.54*smoothstep(0.0,0.005,abs(depth-lip+0.003));
    if (depth>sill-0.013) {
        profile = (r-0.95)*width;
        var arc: f32 = asin(clamp(radial,-1.0,1.0))*2.89;
        var loopX: f32 = abs(fract(arc+0.5)-0.5);
        var porch: f32 = max(loopX-0.32,abs(depth-sill-0.005)*106.0-0.48);
        body *= 0.23+0.77*smoothstep(-0.095,0.13,porch);
        body += vec3f(0.28,0.126,0.045)*uniforms.beacon*(1.0-smoothstep(-0.14,0.18,porch))*max(0.0,radial);
        body += snowLight*0.51*inlay(depth-sill+0.004,0.0015,aa);
    }
    if (depth>eave) {
        var peak: f32 = (depth-eave)/0.072;
        var cone: f32 = 1.04-1.71*peak+0.63*peak*peak;
        profile = max((r-cone)*width,depth-eave-0.074);
        var bevel: f32 = abs(fract(2.1*radial/max(0.045,cone))-0.5);
        body = mix(vec3f(0.005,0.017,0.024),vec3f(0.079,0.164,0.18),smoothstep(-0.34,0.63,radial+0.41*bevel));
        body += snowLight*(0.25+0.44*bevel)*exp(-65.0*(depth-eave));
    }
    body += snowLight*0.61*inlay(depth-eave,0.0017,aa);
    return mix(col,body,1.0-smoothstep(-aa,aa,profile));
}

fn draw(pixel: vec2f) -> vec4f {
    var p: vec2f = projectView(pixel);
    var lateral: f32 = min(1.0,uniforms.resolution.x/(1.14*uniforms.resolution.y));
    var q: vec2f = p/zoom()+vec2f((-0.003+0.233*(uniforms.travel-0.5))*lateral,0.0);
    var horizon: vec4f = textureLoad(mountainTex,vec2i(pixel),0);
    if (abs(q.x)>0.49 || q.y<0.0 || q.y>0.535) { return horizon; }
    var aa: f32 = 0.92/(uniforms.resolution.y*zoom());
    var footprint: f32 = 0.71*max(1.0,1.03*uniforms.resolution.y/uniforms.resolution.x)/(uniforms.resolution.y*zoom());
    var col: vec3f = horizon.rgb;
    var dist: f32 = horizon.a;
    var look: f32 = (uniforms.travel-0.5)*lateral;
    var ax: f32 = abs(q.x);
    var arch: f32 = max(0.0,1.0-ax*2.52);
    // High court and cloisters. Each layer projects in front of the one behind it.
    var court: vec2f = q-vec2f(0.037+0.04*look,0.112);
    if (court.y>=-0.091 && court.y<0.372 && abs(court.x)<0.3) {
        for (var i: i32 = 0; i<2; i++) {
            var k: f32 = f32(i);
            var stepX: f32 = 0.097-0.021*k;
            var u: f32 = (court.x+0.011*k*look)/stepX+0.5+0.38*k;
            var idx: f32 = floor(u);
            var cx: f32 = (idx-0.38*k)*stepX;
            var seed: f32 = hashCell(vec2f(idx+73.0,12.0+k));
            var height: f32 = 0.353-abs(cx)*(0.57+0.23*seed)+0.047*(seed-0.5)-0.134*k;
            if (i==0 && idx==0.0) { height = 0.353; }
            if (abs(cx)>0.201 || height<0.053 || court.y>height+0.005) { continue; }
            var width: f32 = stepX*(0.313+0.042*seed);
            var prev: vec3f = col;
            if (court.y<0.0) {
                var along: f32 = (fract(u)-0.5)*stepX;
                var side: f32 = smoothstep(-0.71,0.63,along/width);
                var pier: vec3f = coursing(vec2f(along,court.y),side*0.64,footprint);
                pier += vec3f(0.09,0.12,0.15)*inlay(court.y+0.004,0.0014,footprint);
                col = mix(col,pier,1.0-smoothstep(-footprint,footprint,abs(along)-0.84*width));
            } else {
                col = spire(vec2f((fract(u)-0.5)*stepX,court.y),seed,width,height,footprint,col);
            }
            if (dot(col-prev,col-prev)>0.000001) { dist = 17.0-0.3*k; }
        }
    }
    if (q.y<0.335 && ax<0.344) {
        var prev: vec3f = col;
        var gallery: vec2f = q-vec2f(0.155+0.011*look,0.126);
        col = hall(gallery,0.039,footprint,5.2,col);
        var upper: vec2f = q-vec2f(-0.012+0.017*look,0.245);
        col = hall(upper,0.046,footprint,2.14,col);
        var east: vec2f = q-vec2f(0.069+0.004*look,0.18);
        col = hall(east,0.043,footprint,4.52,col);
        var west: vec2f = q-vec2f(-0.125,0.174);
        col = hall(west,0.047,footprint,1.46,col);
        var chapel: vec2f = q-vec2f(-0.04-0.014*look,0.147);
        col = hall(chapel,0.037,footprint,8.19,col);
        col = rampart(q+vec2f(0.034*look,0.0),footprint,col);
        if (dot(col-prev,col-prev)>0.000001) { dist = 16.0; }
    }

    if (q.y < 0.184 * arch) {
        var cliff: vec3f = field(vec2f(0.84 * q.x, 0.0)).rgb;
        var cragProfile: f32 = field(vec2f(q.x * 4.5, 0.86)).r - 0.5;
        var h: f32 = arch * (0.041 + 0.084 * (cliff.r - 0.5) + 0.066 * cragProfile);
        h *= smoothstep(0.012,0.034,abs(q.x+0.115+0.034*look));
        if (q.y < h) {
            var rock: vec3f = field(q * vec2f(5.2, 2.4)).rgb;
            var micro: f32 = field(q * vec2f(18.0, 12.0)).r;
            var depthFromCrest: f32 = h - q.y;
            var snowCap: f32 = smoothstep(0.54, 0.84, rock.r + 0.35 * rock.g - 5.2 * depthFromCrest);
            var ledgeSnow: f32 = smoothstep(0.56, 0.78, rock.g + 0.25 * micro) * smoothstep(0.004, 0.032, q.y);
            var islandRock: vec3f = vec3f(0.014, 0.028, 0.056) * (0.55 + 0.85 * micro);
            var islandSnow: vec3f = vec3f(0.22, 0.315, 0.427) + vec3f(0.18, 0.09, 0.03) * uniforms.beacon * exp(-18.0 * depthFromCrest);
            col = mix(islandRock, islandSnow, clamp(snowCap + 0.55 * ledgeSnow, 0.0, 1.0));
            // Crisp dark shoreline undercut meeting the fjord water
            col *= (0.45 + 0.55 * smoothstep(0.0, 0.014, q.y));
            dist = 15.5;
        }
    }
    // Boulders are rooted at the waterline. The gate sill stays open
    // between the two abutments as the camera moves.
    if (ax<0.406 && q.y<0.084) {
        for (var j: i32 = 0; j<3; j++) {
            var k: f32 = f32(j);
            var pitch: f32 = 0.083-0.029*k;
            var u: f32 = (q.x+(0.042+k*0.006)*look)/pitch+0.29*k;
            var id: f32 = floor(u);
            var salt: f32 = hashCell(vec2f(179.0+id,7.0+k));
            var h: f32 = (0.052-0.0188*k)*(0.42+0.58*salt)*(0.26+0.74*arch);
            var v: vec2f = vec2f((fract(u)-0.5)*2.54,(q.y+0.18*h)/h);
            var rock: vec4f = graniteBlock(v,salt,footprint/h);
            var cover: f32 = rock.a*smoothstep(0.014,0.024,abs(q.x+0.115+0.034*look))*(1.0-smoothstep(0.303,0.402,ax));
            col = mix(col,rock.rgb,cover);
            if (cover>0.5) { dist = 15.1; }
        }
    }

    // Wind carries lanterns from the courtyards in a drifting spiral.
    // Sample only the altitude interval of the current fragment.
    if (uniforms.beacon>0.0 && q.x>-0.32 && q.x<0.40 && q.y>0.018 && q.y<0.455) {
        var ph: f32 = phaseAngle();
        for (var j: i32 = 0; j<3; j++) {
            var lane: f32 = f32(j);
            var row: f32 = (q.y-0.04)*38.0-16.0*fract(uniforms.time)-0.36*lane;
            for (var n: i32 = -1; n<=1; n++) {
                var id: f32 = floor(row)+f32(n);
                var wrapped: f32 = id-16.0*floor(id/16.0);
                var key: vec2f = vec2f(wrapped,lane+108.0);
                var h0: f32 = hashCell(key);
                var h1: f32 = hashCell(key+vec2f(51.0));
                var y: f32 = 0.04+(id+16.0*fract(uniforms.time)+0.36*lane+0.67*h0)/38.0;
                var theta: f32 = y*17.0+lane*2.16+0.95*h0+0.23*sin(2.0*ph+y*6.0);
                var x: f32 = (0.238-0.19*y)*cos(theta)+0.10*(h1-0.5)+0.37*uniforms.wind*y;
                var offset: vec2f = q-vec2f(x,y);
                if (abs(offset.x)>0.028) { continue; }
                var front: f32 = sin(theta);
                var fade: f32 = smoothstep(0.042,0.127,y)*(1.0-smoothstep(0.296,0.431,y));
                if (dist<18.0) { fade *= smoothstep(-0.1,0.38,front); }
                var rad: f32 = (0.0011+0.0014*h1)*(1.0+0.29*front);
                var flame: f32 = (0.76+0.24*sin(8.0*ph+71.0*h0))*uniforms.beacon*fade;
                var radius: f32 = length(offset*vec2f(1.0,0.73));
                var core: f32 = 1.0-smoothstep(rad-aa,rad+aa,radius);
                var heat: f32 = exp(-length(offset)/(rad*2.51));
                col += flame*(vec3f(2.51,1.06,0.21)*core+vec3f(0.55,0.17,0.028)*heat);
            }
        }
    }
    var apex: vec2f = abs(q-vec2f(0.037+0.04*look,0.465));
    var star: f32 = exp(-84.0*length(apex))+exp(-810.0*min(apex.x,apex.y)-48.0*max(apex.x,apex.y));
    col += vec3f(4.0,1.68,0.27)*uniforms.beacon*star*smoothstep(0.0,0.024,0.535-q.y);
    if (dist<18.0) {
        var fog: f32 = exp(-q.y*26.0);
        col += vec3f(0.009,0.016,0.027)*fog;
    }
    return vec4f(col,dist);
}

@fragment
fn main(@builtin(position) pos: vec4f) -> @location(0) vec4f { return draw(pos.xy); }
