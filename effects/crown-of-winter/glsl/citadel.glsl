#version 300 es
// SPDX-FileCopyrightText: 2026 Noise Factor LLC
// SPDX-License-Identifier: MIT

precision highp float;
precision highp int;
uniform vec2 resolution;
uniform float time;
uniform float travel;
uniform float approach;
uniform float altitude;
uniform float curtain;
uniform float braid;
uniform float power;
uniform float beacon;
uniform float ripples;
uniform float wind;
uniform float snow;
uniform float focus;
uniform highp sampler2D mountainTex;
uniform highp sampler2D weatherTex;
out vec4 fragColor;

float phaseAngle() {
    return 6.28318530718*fract(time);
}

float zoom() {
    return mix(0.92,1.16,approach);
}

vec2 projectView(vec2 pixel) {
    float span = max(1.0,1.03*resolution.y/resolution.x);
    return (pixel-vec2(0.5,0.277+0.055*altitude)*resolution)*span/resolution.y;
}
float hashCell(vec2 p) {
    uint h = (uint(int(p.x))*1597334677u) ^ (uint(int(p.y))*3812015801u);
    h = (h ^ (h >> 16u))*2246822519u;
    h = (h ^ (h >> 13u))*3266489917u;
    return float(h ^ (h >> 16u)) * 2.32830643654e-10;
}


vec4 field(vec2 p) {
    vec2 g = fract(p)*512.0;
    ivec2 i = ivec2(floor(g));
    ivec2 j = (i+ivec2(1)) & ivec2(511);
    vec2 f = fract(g);
    return mix(mix(texelFetch(weatherTex,i,0),texelFetch(weatherTex,ivec2(j.x,i.y),0),f.x),
               mix(texelFetch(weatherTex,ivec2(i.x,j.y),0),texelFetch(weatherTex,j,0),f.x),f.y);
}

// Distance and half-span are in the same coordinates as the pixel footprint.
float inlay(float d, float radius, float pixel) {
    return (1.0-smoothstep(max(0.0,radius-pixel),radius+pixel,abs(d)))*min(1.0,1.6*radius/pixel);
}

// Keep the projected width inside the current tower cell. Only the central
// tower has room for external pinnacles and a full armillary sphere.
vec3 spire(vec2 q, float seed, float width, float height, float aa, vec3 back) {
    float x = q.x/width;
    float y = q.y/height;
    float dx = abs(x);
    float px = aa/width;
    float py = aa/height;
    bool high = height>0.30;
    float reach = 1.0-0.18*seed;
    if (high) { reach = 1.38; }
    if (dx>reach+px) { return back; }
    float eave = 0.49+0.15*seed;
    float bulb = smoothstep(0.16,0.81,fract(3.63*seed+0.25));
    float neck = 0.94-0.072*bulb;
    float enamel = smoothstep(0.34,0.76,fract(seed*6.129));
    if (high) {
        eave = 0.624;
        neck = 0.868;
        bulb = 1.0;
        enamel = 0.94;
    }
    float gallery = eave-0.164;
    float ph = phaseAngle();
    vec3 amber = vec3(4.7,1.36,0.24)*beacon;
    vec3 brass = vec3(0.5,0.224,0.058);
    vec3 ice = vec3(0.31,0.65,0.85);
    float r = 0.0;
    float blur = px;
    vec3 col = vec3(0.0);
    float detail = smoothstep(0.036,0.13,height)*smoothstep(3.0,11.0,width/aa);

    if (y>=neck) {
        // Turned finial. The balls are round in world space, even on squat roofs.
        float z = (y-neck)*height/width;
        if (!high && dx>0.23+px) { return back; }
        float tip = (1.0-neck)*height/width;
        float size = min(1.0,tip*0.67);
        float bulbA = length(vec2(x,z-0.24*size));
        float bulbB = length(vec2(x,z-0.63*size));
        float d = min(bulbA-0.126*size,bulbB-0.078*size);
        r = 0.012+0.046*max(0.0,1.0-z/tip);
        r = max(r,dx-d);
        r = max(r,0.23*size-1.26*z);
        float radial = clamp(x/max(r,0.021),-1.0,1.0);
        col = brass*(0.17+1.02*smoothstep(-0.21,0.67,radial))+amber*0.067;
        col += vec3(1.0,0.83,0.46)*inlay(radial-0.39,0.22,px/max(r,0.021));
        col += ice*0.91*inlay(x-0.048,0.028,px);
        col += amber*0.41*inlay(z-0.47*size,0.02,px);
        if (high) {
            // A fixed meridian and a tilted elliptical orbit share the needle.
            vec2 axis = vec2(x,z-1.16);
            float orbit = 0.54*sin(ph);
            vec2 tilt = vec2(cos(orbit),sin(orbit));
            vec2 ellipse = vec2(dot(axis,tilt),dot(axis,vec2(-tilt.y,tilt.x)));
            float hoop = 0.023-abs(length(axis)-0.325);
            float belt = 0.024-abs(length(ellipse*vec2(0.35,1.0))-0.157);
            float band = max(hoop,min(belt,0.458-abs(ellipse.x)));
            if (band>r-dx) {
                r = dx+band;
                col = brass*(0.95+0.67*tilt.x)+amber*0.20;
                col += ice*0.79*inlay(ellipse.x-0.19,0.079,px);
            }
        }
        if (y>1.0) { r = min(r,(1.0-y)*height/width); }
    } else if (y>=eave) {
        float t = (y-eave)/(neck-eave);
        float s = 1.0-t;
        // Turn a cubic profile about the axis. Its derivative controls
        // the outline filter and how much snow can settle on the metal.
        float waist = mix(0.94,0.55,bulb);
        float swell = 4.72*bulb;
        if (high) { waist = 0.65; swell = 5.92; }
        float scale = min(1.0,reach);
        r = 0.073+scale*s*s*(waist+swell*t);
        float slope = scale*s*(s*swell-2.0*(waist+swell*t))*width/(height*(neck-eave));
        blur = px*sqrt(1.0+slope*slope);
        if (dx>r+blur) { return back; }
        // Cylindrical projection bunches the ribs near the rim. Broaden the
        // filter there and resolve the fine lattice only on wider cupolas.
        float u = clamp(x/r,-0.999,0.999);
        float face = sqrt(max(0.0,1.0-u*u));
        float twist = (seed-0.42)*2.9;
        float longitude = asin(u)*2.23+twist*t;
        float f = blur*2.23/(r*max(face,0.24));
        float ridge = abs(fract(longitude+0.5)-0.5);
        float fade = 1.0-smoothstep(0.13,0.49,f);
        float carved = cos(6.2831853*longitude)*fade;
        float flute = inlay(ridge,0.053,f);
        // A travelling specular line follows the normal of the embossed metal.
        float reflected = u-0.30-0.26*travel+0.159*fade*sin(6.2831853*longitude);
        float sheen = exp(-28.0*reflected*reflected);
        float lum = 0.18+0.60*smoothstep(-0.56,0.59,u)+0.55*sheen;
        float frost = 0.21+0.79*smoothstep(-0.45,0.55,-slope);
        vec3 metal = mix(vec3(0.032,0.165,0.21),vec3(0.024,0.094,0.127),enamel);
        col = metal*lum*(0.86+0.46*carved);
        col += ice*lum*(0.12+0.66*sheen)*frost;
        col += vec3(0.09,0.63,0.56)*power*exp(-58.0*(u+0.84)*(u+0.84))*frost;
        col += ice*(0.09+0.35*frost)*inlay(face,0.27,0.17);
        // Interlaced gilt wire on the large domes, scalloped silver on the others.
        float course = t*6.0;
        float lattice = abs(fract(course)-0.5)-ridge;
        float weave = detail*inlay(lattice,0.035,f+py*6.0/(neck-eave));
        float scallop = fract(course*1.5+0.86*ridge*ridge);
        col *= 0.81+0.19*mix(scallop,1.0,max(enamel,1.0-fade));
        col += ice*frost*(1.0-enamel)*detail*inlay(scallop-0.78,0.054,f+py*9.0/(neck-eave));
        vec3 trim = mix(ice*0.79,brass+amber*0.062,enamel);
        col += trim*(flute*(0.45+lum)+weave*0.73*enamel);
        col += vec3(1.21,1.05,0.72)*sheen*flute*frost;
        col += amber*(0.146*exp(-28.0*t)+0.036*flute);
        float grating = inlay(t-0.054-0.048*ridge,0.012,py/(neck-eave));
        col += (ice*0.72+brass*enamel)*grating;
        col += ice*0.46*inlay(t-0.022,0.009,py/(neck-eave));
    } else if (y>gallery) {
        // The open gallery above the balcony has a pointed central arch.
        float v = (y-gallery)/(eave-gallery);
        float pv = py/(eave-gallery);
        r = mix(0.61,0.53,bulb)*reach;
        float pier = r;
        float arch = max(dx-0.62*pier,(v-0.87)*0.97+0.79*dx*dx+0.29*dx);
        float opening = (1.0-smoothstep(-px,px,arch))*smoothstep(0.04,0.11,v);
        float rim = inlay(arch-0.054,0.026,px);
        float cap = smoothstep(0.81,0.945,v);
        r += (0.88*reach-r)*cap;
        r += 0.049*(1.0-smoothstep(0.03,0.14,v));
        col = vec3(0.012,0.041,0.075)*(0.78+0.86*smoothstep(-0.10,0.08,x));
        float gleam = 0.46+0.29*smoothstep(-0.2,0.1,x)+0.41*sin(x*14.0);
        col += (brass*rim+ice*inlay(dx-pier*0.88,0.041,px))*gleam;
        col += brass*0.7*inlay(dx-pier*0.856-0.016*cos(v*54.0),0.019,px);
        col += amber*0.045*exp(-22.0*abs(arch));
        float teeth = 0.54+0.46*detail*cos(x*34.0);
        col += amber*(0.057+0.16*teeth)*inlay(v-0.893,0.027,pv);
        col += ice*inlay(1.0-v,0.032,pv)*(0.64+0.48*gleam);
        col += brass*(0.45+gleam)*inlay(0.94-v,0.014,pv);
        col *= 0.52+0.48*smoothstep(0.0,0.086,abs(v-0.833));
        vec3 glass = vec3(0.0);
        float lamp = exp(-4.2*(dx+1.63*abs(v-0.34)));
        if (!high) {
            glass = back*0.34+amber*0.012;
            float frame = inlay(dx-0.29*pier,0.032,px);
            glass *= 1.0-0.76*frame;
            float pulse = (0.51+0.46*enamel)+0.13*cos(ph*2.0+seed*29.0);
            glass += amber*pulse*(0.38*lamp+0.07)*(1.0-0.85*frame);
            glass += amber*pulse*inlay(dx+0.41*abs(v-0.36),0.096,px)*smoothstep(0.2,0.8,detail);
            glass += brass*inlay(x,0.014,px);
            float screen = abs(fract(v*4.0)-0.5)-dx*1.29;
            glass += ice*0.39*detail*inlay(screen,0.029,1.29*px+4.0*pv);
        } else {
            // Fold two rotated squares into a pierced rose. Its brass plumb
            // weight traces a short pendulum arc from the lower point.
            float z = (v-0.57)*(eave-gallery)*height/width;
            vec2 a = abs(vec2(x,z));
            float star = min(max(a.x,a.y),(a.x+a.y)*0.70710678);
            float ring = length(a);
            glass = back*0.80+amber*(0.012+0.26*lamp);
            glass += (brass+amber*0.19)*inlay(star-0.223,0.024,px);
            glass += (ice+brass)*0.48*inlay(ring-0.331,0.016,px);
            float spoke = min(min(a.x,a.y),abs(a.x-a.y)*0.70710678);
            float ray = inlay(spoke,0.017,px)*smoothstep(0.15,0.26,ring);
            glass += brass*ray*smoothstep(-0.35,-0.30,z);
            glass += ice*0.48*inlay(ring-0.141,0.013,px);
            glass += amber*0.67*inlay(ring,0.081,px);
            float angle = (0.046+0.064*wind)*sin(ph*4.0);
            vec2 pivot = vec2(x,z+0.32);
            float drop = dot(pivot,vec2(sin(angle),-cos(angle)));
            float cord = dot(pivot,vec2(cos(angle),sin(angle)));
            float chain = inlay(cord,0.017,px)*smoothstep(0.0,0.09,drop);
            chain *= 1.0-smoothstep(0.61,0.69,drop);
            glass += brass*chain;
            glass += amber*0.87*inlay(abs(cord)+0.51*abs(drop-0.57),0.10,px);
        }
        col = mix(col,glass,opening);
        if (high) {
            // Side pinnacles stand free of the drum.
            float needle = abs(dx-1.126);
            float fin = 0.006+0.123*(1.0-smoothstep(0.10,0.53,v));
            fin += 0.055*inlay(v-0.134,0.015,pv);
            float side = max(fin-needle,0.061-length(vec2(needle,(v-0.51)*2.52)));
            // An ogee brace leaves a sliver of sky beneath each pinnacle.
            float curve = 1.126-0.43*smoothstep(0.16,0.85,v);
            float rib = 0.027-abs(dx-curve);
            side = max(min(side,(0.65-v)*1.4),rib);
            if (side>r-dx) {
                r = dx+side;
                col = brass*(0.23+0.76*gleam)+ice*inlay(needle,0.024,px);
                col += amber*0.18*inlay(v-0.13,0.02,pv);
            }
        }
    } else {
        // Recessed ogival windows, faceted piers and a stepped, corbelled balcony.
        float v = (gallery-y)*height/width;
        float shell = mix(0.81,0.604,smoothstep(0.0,gallery,y))*reach;
        float steps = 0.11*(1.0-smoothstep(0.41,0.49,v));
        steps += 0.17*(1.0-smoothstep(0.17,0.46,v));
        r = shell+reach*(steps+0.095*inlay(v-0.16,0.077,px));
        if (dx>r+px) { return back; }
        float u = x/shell;
        float facet = smoothstep(-0.13,0.0,u)+0.55*smoothstep(0.59,0.68,u);
        vec2 stone = field(q*vec2(53.0,128.0)).rb;
        col = vec3(0.012,0.033,0.078)*(0.54+facet)*(0.59+0.74*stone.x);
        float rows = max(1.0,floor(gallery*height/(width*1.21)+0.5));
        float row = (1.0-y/gallery)*rows;
        float cell = u*(2.5+smoothstep(0.075,0.086,height));
        float a = abs(fract(cell+0.5)-0.5);
        float b = fract(row);
        float windowD = max(a-0.295,max(0.158-b+0.74*a*a+0.49*a,b-0.78));
        float h = hashCell(vec2(floor(cell+0.5)+seed*211.0+11.0,floor(row)));
        float light = (0.008+0.66*smoothstep(0.34,0.85,h))*(0.77+0.23*sin(h*49.0+ph*2.0));
        float pane = 1.0-smoothstep(-px*2.3,px*2.3,windowD);
        pane *= (0.79+0.38*stone.x)*(0.63+0.37*b);
        col *= 0.70+0.30*smoothstep(0.0,0.28,a);
        col += brass*0.38*detail*inlay(a-0.47,0.023,px*2.3);
        pane *= 1.0-detail*0.59*inlay(a,0.021,px*2.2);
        col += amber*light*pane*(1.0-0.7*detail*inlay(b-0.61,0.019,px));
        col += brass*0.48*detail*inlay(windowD-0.071,0.038,px*2.4);
        col += ice*(0.20+0.18*facet)*inlay(abs(u)-0.945,0.043,px);
        col += ice*(0.095+0.12*stone.x+0.15*facet)*inlay(b-0.91,0.027,px);
        if (v<0.74) {
            float scallop = abs(fract(x*3.6)-0.5);
            float corbel = v-0.35-0.49*scallop*scallop-0.16*scallop;
            vec3 carved = vec3(0.025,0.055,0.084)*(0.62+facet);
            carved += brass*inlay(corbel,0.038,px);
            carved += amber*(0.058+0.20*scallop)*inlay(v-0.261,0.032,px);
            carved += ice*inlay(v-0.109,0.047,px)*(0.42+stone.y*0.43+facet*0.25);
            carved *= 0.55+0.45*smoothstep(0.03,0.20,abs(v-0.18));
            col = mix(col,carved,1.0-smoothstep(-px,px,corbel));
        }
    }
    float tip = length(q-vec2(0.0,height));
    float cover = smoothstep(-blur,blur,r-dx);
    return mix(back,col,cover)+amber*0.78*exp(-tip*820.0);
}

vec4 draw(vec2 pixel) {
    vec2 p = projectView(pixel);
    float lateral = min(1.0,resolution.x/(1.14*resolution.y));
    vec2 q = p/zoom()+vec2((0.142+0.426*(travel-0.5))*lateral,0.0);
    vec4 horizon = texelFetch(mountainTex,ivec2(pixel),0);
    if (abs(q.x)>0.49 || q.y<0.0 || q.y>0.46) { return horizon; }
    float aa = 0.92/resolution.y;
    float footprint = 0.71*max(1.0,1.03*resolution.y/resolution.x)/(resolution.y*zoom());
    vec3 col = horizon.rgb;
    float dist = horizon.a;
    float ax = abs(q.x);
    float arch = max(0.0,1.0-ax*2.52);
    // The bounded weather field puts the entire rock face below this line.
    if (q.y<0.174*arch) {
        vec3 cliff = field(vec2(0.84*q.x,0.0)).rgb;
        float h = arch*(0.089+0.143*(cliff.r-0.5)+0.019*(field(vec2(q.x*4.5,0.86)).r-0.5));
        if (q.y<h) {
            vec3 rock = field(q*vec2(4.4,1.7)).rgb;
            float sill = smoothstep(0.48,0.84,rock.r+0.4*rock.b-4.2*(h-q.y));
            col = vec3(0.0019,0.005,0.021)+vec3(0.043,0.14,0.19)*sill;
            dist = 17.5;
        }
    }
    // The curtain walls, then the cloisters, then a much taller central tower.
    for (int i = 0; i<4; i++) {
        // Successive rows end lower. Stop before evaluating any finer cells.
        float k = float(i);
        if (i>0 && q.y>0.336-0.059*k) { break; }
        float stepX = 0.068-0.016*k;
        float u = q.x/stepX+0.5+0.43*k;
        float idx = floor(u);
        float cx = (idx-0.43*k)*stepX;
        float mound = max(0.0,1.0-abs(cx)*(3.4-0.14*k));
        float baseY = mound*(0.057-0.016*k);
        if (mound<=0.0 || q.y<baseY || q.y>0.52*mound+0.005) { continue; }
        float seed = hashCell(vec2(idx+73.0,12.0+k));
        float height = (0.08+0.193*seed)*mound*(1.0-0.16*k);
        if (height<0.022) { continue; }
        // Stagger the lanterns of the high court above the nearer roofs.
        if (i==0) {
            height += mound*(0.151-0.034*sin(idx*1.83));
            if (idx==0.0) { height = 0.353; }
        }
        if (q.y>baseY+height+0.005) { continue; }
        vec3 prev = col;
        col = spire(vec2(q.x-cx,q.y-baseY),seed,stepX*(0.32+0.17*seed),height,footprint,col);
        if (dot(col-prev,col-prev)>0.000001) { dist = 17.0-k*0.3; }
    }
    // Wind carries lanterns from the courtyards in a drifting spiral.
    // Sample only the altitude interval of the current fragment.
    if (beacon>0.0 && q.x>-0.32 && q.x<0.40 && q.y>0.018 && q.y<0.455) {
        float ph = phaseAngle();
        for (int j = 0; j<3; j++) {
            float lane = float(j);
            float row = (q.y-0.04)*38.0-16.0*fract(time)-0.36*lane;
            for (int n = -1; n<=1; n++) {
                float id = floor(row)+float(n);
                float wrapped = id-16.0*floor(id/16.0);
                vec2 key = vec2(wrapped,lane+108.0);
                float h0 = hashCell(key);
                float h1 = hashCell(key+vec2(51.0));
                float y = 0.04+(id+16.0*fract(time)+0.36*lane+0.67*h0)/38.0;
                float theta = y*17.0+lane*2.16+0.95*h0+0.23*sin(2.0*ph+y*6.0);
                float x = (0.238-0.19*y)*cos(theta)+0.10*(h1-0.5)+0.37*wind*y;
                vec2 offset = q-vec2(x,y);
                if (abs(offset.x)>0.028) { continue; }
                float front = sin(theta);
                float fade = smoothstep(0.042,0.127,y)*(1.0-smoothstep(0.296,0.431,y));
                if (dist<18.0) { fade *= smoothstep(-0.1,0.38,front); }
                float rad = (0.0011+0.0014*h1)*(1.0+0.29*front);
                float flame = (0.76+0.24*sin(8.0*ph+71.0*h0))*beacon*fade;
                float radius = length(offset*vec2(1.0,0.73));
                float core = 1.0-smoothstep(rad-aa,rad+aa,radius);
                float heat = exp(-length(offset)/(rad*2.51));
                col += flame*(vec3(4.45,1.58,0.24)*core+vec3(0.82,0.18,0.028)*heat);
            }
        }
    }
    vec2 apex = abs(q-vec2(0.0,0.410));
    float star = exp(-84.0*length(apex))+exp(-810.0*min(apex.x,apex.y)-48.0*max(apex.x,apex.y));
    col += vec3(4.0,1.68,0.27)*beacon*star*smoothstep(0.0,0.024,0.46-q.y);
    if (dist<18.0) {
        float fog = exp(-q.y*26.0);
        col += vec3(0.019,0.055,0.109)*fog;
    }
    return vec4(col,dist);
}

void main() { fragColor = draw(gl_FragCoord.xy); }
