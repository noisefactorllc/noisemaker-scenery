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
    return mix(0.92,1.16,uniforms.approach);
}

fn projectView(pixel: vec2f) -> vec2f {
    var span: f32 = max(1.0,1.03*uniforms.resolution.y/uniforms.resolution.x);
    return (pixel-vec2f(0.5,0.277+0.055*uniforms.altitude)*uniforms.resolution)*span/uniforms.resolution.y;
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
    var eave: f32 = 0.49+0.15*seed;
    var bulb: f32 = smoothstep(0.16,0.81,fract(3.63*seed+0.25));
    var neck: f32 = 0.94-0.072*bulb;
    var enamel: f32 = smoothstep(0.34,0.76,fract(seed*6.129));
    if (high) {
        eave = 0.624;
        neck = 0.868;
        bulb = 1.0;
        enamel = 0.94;
    }
    var gallery: f32 = eave-0.164;
    var ph: f32 = phaseAngle();
    var amber: vec3f = vec3f(4.7,1.36,0.24)*uniforms.beacon;
    var brass: vec3f = vec3f(0.5,0.224,0.058);
    var ice: vec3f = vec3f(0.31,0.65,0.85);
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
        col += trim*(flute*(0.45+lum)+weave*0.73*enamel);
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
        col = vec3f(0.012,0.033,0.078)*(0.54+facet)*(0.59+0.74*stone.x);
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

fn draw(pixel: vec2f) -> vec4f {
    var p: vec2f = projectView(pixel);
    var lateral: f32 = min(1.0,uniforms.resolution.x/(1.14*uniforms.resolution.y));
    var q: vec2f = p/zoom()+vec2f((0.142+0.426*(uniforms.travel-0.5))*lateral,0.0);
    var horizon: vec4f = textureLoad(mountainTex,vec2i(pixel),0);
    if (abs(q.x)>0.49 || q.y<0.0 || q.y>0.46) { return horizon; }
    var aa: f32 = 0.92/uniforms.resolution.y;
    var footprint: f32 = 0.71*max(1.0,1.03*uniforms.resolution.y/uniforms.resolution.x)/(uniforms.resolution.y*zoom());
    var col: vec3f = horizon.rgb;
    var dist: f32 = horizon.a;
    var ax: f32 = abs(q.x);
    var arch: f32 = max(0.0,1.0-ax*2.52);
    // The bounded weather field puts the entire rock face below this line.
    if (q.y<0.174*arch) {
        var cliff: vec3f = field(vec2f(0.84*q.x,0.0)).rgb;
        var h: f32 = arch*(0.089+0.143*(cliff.r-0.5)+0.019*(field(vec2f(q.x*4.5,0.86)).r-0.5));
        if (q.y<h) {
            var rock: vec3f = field(q*vec2f(4.4,1.7)).rgb;
            var sill: f32 = smoothstep(0.48,0.84,rock.r+0.4*rock.b-4.2*(h-q.y));
            col = vec3f(0.0019,0.005,0.021)+vec3f(0.043,0.14,0.19)*sill;
            dist = 17.5;
        }
    }
    // The curtain walls, then the cloisters, then a much taller central tower.
    for (var i: i32 = 0; i<4; i++) {
        // Successive rows end lower. Stop before evaluating any finer cells.
        var k: f32 = f32(i);
        if (i>0 && q.y>0.336-0.059*k) { break; }
        var stepX: f32 = 0.068-0.016*k;
        var u: f32 = q.x/stepX+0.5+0.43*k;
        var idx: f32 = floor(u);
        var cx: f32 = (idx-0.43*k)*stepX;
        var mound: f32 = max(0.0,1.0-abs(cx)*(3.4-0.14*k));
        var baseY: f32 = mound*(0.057-0.016*k);
        if (mound<=0.0 || q.y<baseY || q.y>0.52*mound+0.005) { continue; }
        var seed: f32 = hashCell(vec2f(idx+73.0,12.0+k));
        var height: f32 = (0.08+0.193*seed)*mound*(1.0-0.16*k);
        if (height<0.022) { continue; }
        // Stagger the lanterns of the high court above the nearer roofs.
        if (i==0) {
            height += mound*(0.151-0.034*sin(idx*1.83));
            if (idx==0.0) { height = 0.353; }
        }
        if (q.y>baseY+height+0.005) { continue; }
        var prev: vec3f = col;
        col = spire(vec2f(q.x-cx,q.y-baseY),seed,stepX*(0.32+0.17*seed),height,footprint,col);
        if (dot(col-prev,col-prev)>0.000001) { dist = 17.0-k*0.3; }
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
                col += flame*(vec3f(4.45,1.58,0.24)*core+vec3f(0.82,0.18,0.028)*heat);
            }
        }
    }
    var apex: vec2f = abs(q-vec2f(0.0,0.410));
    var star: f32 = exp(-84.0*length(apex))+exp(-810.0*min(apex.x,apex.y)-48.0*max(apex.x,apex.y));
    col += vec3f(4.0,1.68,0.27)*uniforms.beacon*star*smoothstep(0.0,0.024,0.46-q.y);
    if (dist<18.0) {
        var fog: f32 = exp(-q.y*26.0);
        col += vec3f(0.019,0.055,0.109)*fog;
    }
    return vec4f(col,dist);
}

@fragment
fn main(@builtin(position) pos: vec4f) -> @location(0) vec4f { return draw(pos.xy); }
