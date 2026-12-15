#version 300 es
// SPDX-FileCopyrightText: 2026 Noise Factor LLC
// SPDX-License-Identifier: MIT

precision highp float;
precision highp int;
uniform vec2 resolution;
uniform float time;
uniform float travel;
uniform float approach;
uniform float inclination;
uniform float bank;
uniform float eclipse;
uniform float shear;
uniform float ice;
uniform float debris;
uniform float focus;
uniform float corona;
uniform float halo;
uniform highp sampler2D flowTex;
out vec4 fragColor;

float hashCell(vec2 p) {
    uint h = (uint(int(p.x))*1597334677u) ^ (uint(int(p.y))*3812015801u);
    h = (h ^ (h >> 16u))*2246822519u;
    h = (h ^ (h >> 13u))*3266489917u;
    return float(h ^ (h >> 16u))*2.32830643654e-10;
}

vec2 spin(vec2 p, float a) {
    return vec2(cos(a)*p.x-sin(a)*p.y,sin(a)*p.x+cos(a)*p.y);
}

float noise2(vec2 p) {
    vec2 i = floor(p);
    vec2 f = fract(p);
    f = f*f*(vec2(3.0)-2.0*f);
    return mix(mix(hashCell(i),hashCell(i+vec2(1.0,0.0)),f.x),
               mix(hashCell(i+vec2(0.0,1.0)),hashCell(i+vec2(1.0)),f.x),f.y);
}


float turbulence(vec2 start) {
    vec2 p = start;
    float f = 0.0;
    float gain = 0.53;
    for (int i = 0; i < 6; i++) {
        f += gain*noise2(p);
        p = vec2(1.61*p.x-1.27*p.y,1.27*p.x+1.61*p.y)+vec2(16.7,35.8);
        gain *= 0.5;
    }
    return f;
}

// A luminous cloud of cold stars crosses the sun's line of sight.
vec3 starfield(vec2 p, float aa, float phase) {
    vec2 sky = spin(p,-0.61)*vec2(1.9,4.7);
    float drift = turbulence(sky);
    float nebula = turbulence(sky*1.74+2.2*vec2(drift,1.6*drift));
    float lane = exp(-1.3*abs(sky.y+0.94-1.8*drift));
    vec3 col = vec3(0.004,0.006,0.014)+vec3(0.08,0.164,0.33)*lane*pow(nebula,2.6);
    col += vec3(0.23,0.095,0.16)*pow(drift,4.5)*(0.3+lane);
    for (int i = 0; i < 3; i++) {
        float k = float(i);
        float freq = 13.0*pow(3.1,k);
        vec2 g = p*freq;
        vec2 cell = floor(g);
        float h = hashCell(cell);
        vec2 v = fract(g)-vec2(0.18)-0.64*vec2(hashCell(cell+vec2(12.0,31.0)),hashCell(cell+vec2(17.0,44.0)));
        float r = length(v)/(freq*(0.00036+0.44*aa+0.0004*(2.0-k)));
        float br = pow(h,7.0)*(0.86+0.14*cos(3.0*phase+42.0*h));
        vec3 tint = mix(vec3(0.46,0.77,1.0),vec3(1.0,0.62,0.36),hashCell(cell+vec2(77.0)));
        col += tint*br*(exp(-r*r)+0.047*exp(-0.65*r))*5.5/(1.0+4.0*k);
    }
    return col;
}


vec4 cell(ivec2 pos) {
    return texelFetch(flowTex,pos & ivec2(511,127),0);
}

vec2 velocity(vec2 p) {
    ivec2 q = ivec2(floor(p));
    vec2 f = fract(p);
    return mix(mix(cell(q).xy,cell(q+ivec2(1,0)).xy,f.x),
               mix(cell(q+ivec2(0,1)).xy,cell(q+ivec2(1,1)).xy,f.x),f.y);
}

float gap(float r, float position, float width, float aa) {
    return smoothstep(width,width+aa,abs(r-position));
}

// The same divisions determine extinction both on the projected ice
// and on rays traced from the moving cloud tops back toward the sun.
float divisions(float r, float width) {
    float veil = smoothstep(1.13,1.42,r)*(1.0-smoothstep(2.36,2.49,r));
    return veil*gap(r,1.77,0.068,width)*gap(r,2.14,0.019,width)*gap(r,1.508,0.009,width);
}

// Magnetic curtains fold around a tilted dipole. Trace the visible
// hemisphere in magnetic coordinates to keep the footpoints on the globe.
vec3 curtains(vec3 n, vec3 axis, float phase, float light) {
    vec3 pole = normalize(axis+vec3(0.115*cos(phase),0.0,0.115*sin(phase)));
    float lat = dot(n,pole);
    if (lat < 0.61 || lat > 0.995 || light > 0.45) { return vec3(0.0); }
    vec3 radial = n-lat*pole;
    vec2 band = vec2(radial.x,radial.z)/max(0.04,length(radial));
    vec2 arc = spin(band,phase);
    float kink = noise2(arc*6.0+vec2(0.6*cos(phase*3.0),0.83*sin(phase)));
    float drape = noise2(arc*26.0+vec2(kink*1.7));
    float width = 0.012+0.013*kink;
    float h = lat-0.785-0.086*kink-0.015*drape;
    float rays = 0.21+0.69*drape+1.39*pow(noise2(arc*71.0),3.0);
    float curtain = exp(-abs(h)/width)*rays*(1.0-smoothstep(0.1,0.45,light));
    vec3 plasma = mix(vec3(0.066,0.84,0.61),vec3(0.16,0.095,0.67),smoothstep(0.0,0.054,h));
    return plasma*curtain*(0.31+0.41*kink)*smoothstep(0.06,0.31,n.z);
}

// Condensation grows in the cool upper deck. Its shorter advection
// time separates fast cloud tops from the deep stream underneath.
float water(vec2 parcel) {
    vec2 p = parcel*vec2(5.4,15.5);
    vec2 wind = vec2(noise2(p+vec2(6.13,2.1)),noise2(p-vec2(1.4,7.1)));
    vec2 uv = p+1.42*(wind-vec2(0.5));
    float billow = turbulence(uv);
    // Erode the borders of the cell into lobes carried by the upper wind.
    vec2 billows = uv*5.8+vec2(1.8*billow,wind.y);
    float folds = abs(2.0*noise2(billows)-1.0);
    float curls = abs(2.0*noise2(2.37*billows+vec2(folds))-1.0);
    return smoothstep(0.32,0.82,billow+0.22*(0.33-folds)+0.109*(0.34-curls));
}

// A warm, persistent storm trapped between the zonal jets. Transport its
// outer folds with the projected wind, leaving the quiet core coherent.
vec3 cyclone(vec3 deck, vec2 chart, vec2 current, float phase, float sun, float occlusion, float veil) {
    vec2 q = (chart+vec2(0.063,-0.402))*vec2(3.16,5.49);
    float radius2 = dot(q,q);
    if (radius2>2.56) { return deck; }
    // Material at the core turns as a solid body. Outside the eyewall
    // the projected jet stretches the spiral into breaking cloud streets.
    vec2 wrack = current*smoothstep(0.013,0.52,radius2);
    vec2 gust = vec2(sin(phase),cos(phase));
    float bow = noise2(q*3.1+gust+1.4*wrack);
    vec2 wind = q+0.20*wrack+vec2(0.13,-0.16)*(bow-0.5);
    float winding = (3.51+1.74*shear)/(0.68+dot(wind,wind));
    vec2 curl = spin(wind,winding+phase);
    float eddy = noise2(curl*4.1+wrack*2.4);
    float distanceToEye = length(wind)+0.15*(eddy-0.5);
    float storm = 1.0-smoothstep(0.47,1.40,distanceToEye);
    storm *= 1.0-smoothstep(1.85,2.56,radius2);
    // Unequal coils wind down into the eyewall. Shadow the inward-facing
    // sides and keep some translucent blue cloud above the copper deck.
    vec2 filament = curl+0.33*wrack+vec2(0.11,0.18)*(eddy-0.5);
    float billow = turbulence(filament*vec2(2.46,4.18)+vec2(12.8,7.5));
    float vapor = noise2(filament*vec2(6.5,11.3)+vec2(billow));
    float crests = smoothstep(0.30,0.74,billow+0.18*(vapor-0.5));
    float wall = exp(-11.0*abs(distanceToEye-0.29));
    float umbra = smoothstep(0.095,0.245,distanceToEye);
    vec3 rust = mix(vec3(0.063,0.008,0.013),vec3(0.76,0.17,0.048),crests);
    vec3 cap = mix(vec3(1.02,0.46,0.164),vec3(1.36,0.94,0.68),vapor);
    vec3 clouds = mix(rust,cap,0.73*wall+0.26*crests);
    float anvil = smoothstep(0.41,0.82,bow+0.42*(vapor-0.5));
    clouds = mix(clouds,vec3(0.52,0.49,0.47),anvil*0.66*crests);
    clouds *= 0.73+0.47*eddy;
    float ridge = smoothstep(-0.12,0.33,q.x+0.46*q.y);
    clouds *= (0.29+0.64*sun+0.19*ridge)*(1.0-0.68*occlusion);
    clouds += vec3(0.18,0.45,0.77)*smoothstep(0.68,0.90,billow)*ridge;
    // The wall rises above the deck. Pick out sunward curls along each coil.
    vec2 grain = filament*vec2(21.0,29.0)+vec2(2.4*vapor,3.71*billow);
    float ridges = 1.0-abs(noise2(grain)*2.0-1.0);
    float rime = noise2(2.11*grain+vec2(0.91*ridges));
    float foam = smoothstep(0.45,0.93,ridges*0.54+0.46*rime);
    float windward = clamp(0.5+(wind.x+0.42*wind.y)*0.46/max(distanceToEye,0.04),0.0,1.0);
    float plume = (0.22+0.78*windward)*(0.49+sun)*(1.0-occlusion);
    clouds *= 0.63+0.49*ridges+0.34*rime;
    clouds += vec3(1.12,0.67,0.4)*plume*foam*(0.44*crests+0.78*wall);
    clouds += vec3(0.62,0.39,0.18)*wall*windward*(1.0-occlusion)*(0.35+foam);
    clouds = mix(vec3(0.004,0.004,0.018),clouds,umbra);
    return mix(deck,clouds,storm*(0.92-0.24*veil));
}

// Recover sub-texel filaments at the final pixel by following the projected
// wind upstream. Only the cloud coordinates move. Ring shadows remain fixed.
vec3 atmosphere(vec3 n, vec3 axis, vec3 solar, float phase) {
    float lat = dot(n,axis);
    float x = n.x/(0.57+0.43*sqrt(max(0.001,1.0-lat*lat)))+0.41*cos(phase);
    float polar = 1.0-smoothstep(0.54,0.96,abs(lat));
    vec2 pos = vec2(255.5+77.0*x,63.5+53.0*lat);
    vec2 path = pos;
    vec2 young = pos;
    for (int i = 0;i<9;i++) {
        vec2 stepV = velocity(path);
        path -= 0.88*velocity(path-0.44*stepV);
        if (i==2) { young = path; }
    }
    // A shorter travel time for high cloud keeps the zonal belts legible.
    vec2 jet = mix(young,path,vec2(0.76,0.41+0.30*polar));
    vec2 parcel = (jet-vec2(255.5,63.5))/vec2(77.0,53.0);
    parcel.y = mix(lat,parcel.y,0.17+0.83*polar);
    vec2 vortex = vec2(parcel.x+0.063,1.77*(parcel.y-0.402));
    float swirl = exp(-11.5*dot(vortex,vortex));
    vec2 uv = spin(vortex,(4.5+3.1*shear)*swirl)*vec2(2.1,6.1);
    vec2 eddy = (path-young)*vec2(0.034,0.069);
    float wave = turbulence(uv+eddy+vec2(0.11*sin(phase),0.084*cos(phase)));
    vec2 warp = uv+vec2(1.12,0.58)*(wave-0.5);
    float stripe = warp.y+0.19*turbulence(warp*vec2(4.7,2.8));
    float whorl = turbulence(warp*vec2(3.2,6.4)+1.57*eddy);
    float shade = 0.51+0.24*sin(4.8*stripe)+0.17*sin(14.6*stripe)+0.08*sin(47.0*stripe)+0.93*(whorl-0.5);
    vec3 paint = mix(vec3(0.038,0.085,0.21),vec3(0.32,0.67,0.89),smoothstep(0.12,0.76,shade));
    paint = mix(paint,vec3(1.0,0.78,0.49),smoothstep(0.53,1.0,shade));
    paint += swirl*vec3(1.31,0.21,0.047)*whorl;
    paint += vec3(0.25,0.048,0.02)*smoothstep(0.59,0.78,wave);
    float web = turbulence(12.0*warp+vec2(whorl*2.6));
    paint *= 0.65+0.91*web;
    paint += vec3(0.064,0.18,0.28)*smoothstep(0.63,0.88,web)*min(1.0,length(eddy)*3.0);
    float diffuse = dot(n,solar);
    float limb = max(0.0,1.0-n.z);
    float day = smoothstep(-0.08,0.36,diffuse);
    vec3 light = vec3(0.037,0.095,0.184)*(0.43+0.8*limb)+vec3(1.75,1.18,0.92)*day*(0.24+max(0.0,diffuse));
    float sunlight = dot(axis,solar);
    float grazing = abs(sunlight);
    float ringShadow = -lat*sunlight/max(0.0009,sunlight*sunlight);
    float intercept = length(n+solar*ringShadow);
    float opacity = divisions(intercept,0.026)*smoothstep(0.0,0.11,ringShadow);
    float depth = 0.12+0.31*noise2(vec2(intercept*16.0,3.7));
    float occlusion = (1.0-exp(-opacity*depth/(0.08+grazing)))*smoothstep(0.03,0.11,grazing);
    light *= vec3(1.0)-occlusion*vec3(0.86,0.78,0.62);
    // The compact upper parcel follows the numerical flow. Keep the
    // coordinates in the same projected chart as the deep pigments.
    vec2 cloud = (young-vec2(255.5,63.5))/vec2(77.0,53.0);
    cloud.x += 0.16*sin(7.0*cloud.y+phase);
    float top = water(cloud);
    // Solve the intersection with a higher spherical shell toward the
    // light. Only condensed water in that path shades the lower deck.
    float elevation = max(0.0,diffuse);
    float t = sqrt(elevation*elevation+0.013)-elevation;
    vec3 rise = (n+solar*t)*0.99356-n;
    vec2 projection = vec2(rise.x/(0.57+0.43*sqrt(max(0.001,1.0-lat*lat))),dot(rise,axis));
    // Trace from the deep deck to the cloud ceiling. Shear the shadow
    // through the same zonal displacement as the visible billows.
    projection.x += 0.16*(sin(7.0*(cloud.y+projection.y)+phase)-sin(7.0*cloud.y+phase));
    float nearby = water(cloud+projection*0.26);
    float middle = water(cloud+projection*0.58);
    float ceiling = water(cloud+projection);
    float column = 0.38*nearby+0.42*middle+0.20*ceiling;
    float cover = 1.0-exp(-column*(1.47+2.45*(1.0-elevation)));
    float slope = clamp((top-nearby)*2.8+(nearby-middle)*0.76,-0.83,1.0);
    float veil = (0.23+0.77*polar)*(0.34+0.66*smoothstep(0.22,0.72,wave));
    float skylight = smoothstep(-0.34,0.13,diffuse);
    float silver = max(0.0,slope)*smoothstep(0.04,0.65,top);
    vec3 upper = mix(vec3(0.21,0.47,0.86),vec3(1.0,0.92,0.74),day);
    vec3 lower = paint*(0.56+0.87*whorl)*(1.0-0.86*veil*cover*(0.45+0.55*day));
    vec3 color = lower*light;
    color = cyclone(color,vec2(x,lat),eddy,phase,day,occlusion,top*veil);
    float canopy = veil*top*(0.38+0.48*skylight);
    vec3 litVapor = upper*light*(0.64+0.37*top+0.77*slope);
    color = mix(color,litVapor,canopy);
    color += veil*silver*mix(vec3(0.17,0.41,0.72),vec3(1.19,0.87,0.57),day)
          *(0.054+skylight*0.42+0.25*day)*(1.0-0.85*occlusion);
    // Near the equator, light from the lit inner ring reaches the dark
    // hemisphere. Keep the return strongest on the high cirrus.
    float equator = 1.0-smoothstep(0.04,0.61,abs(lat));
    color += vec3(0.041,0.085,0.151)*equator*(1.0-day)*(0.33+ice)*(0.33*paint+vec3(top*veil));
    // Oblique rays cross more air. Preserve deep blue on the unlit limb
    // and scatter warm light above the evening terminator.
    // Seen through the tangent column, the upper haze loses contrast
    // before the denser cloud deck disappears over the limb.
    vec3 airMass = vec3(0.39,0.64,1.08)*limb*limb;
    vec3 scatter = vec3(1.0)-exp(-airMass);
    vec3 haze = mix(vec3(0.021,0.099,0.31),vec3(1.24,1.07,0.86),day);
    color = mix(color,haze,scatter*0.53);
    float twilight = exp(-7.6*abs(diffuse));
    color += vec3(0.018,0.11,0.24)*pow(limb,3.0);
    float longPath = exp(-12.0*abs(diffuse-0.08));
    color *= exp(-vec3(0.15,0.45,0.89)*longPath*(1.0-canopy));
    color += vec3(0.026,0.053,0.097)*twilight*(0.25+0.72*whorl);
    color += vec3(0.38,0.12,0.033)*longPath*(1.0-occlusion)*(0.11+canopy+silver*veil);
    color += vec3(0.26,0.097,0.035)*day*limb*limb*(1.0-occlusion);
    // Buried storm light leaks through breaks in the cloud cover.
    vec2 storm = cloud*vec2(3.6,8.0);
    vec2 parcelID = floor(storm);
    float birth = hashCell(parcelID);
    float strikeTime = phase*4.0+41.0*birth;
    float pulse = pow(max(0.0,cos(strikeTime)),39.0);
    pulse += 0.67*pow(max(0.0,cos(strikeTime-0.53)),98.0);
    vec2 center = fract(storm)-vec2(0.5);
    float charge = pulse*exp(-29.0*dot(center,center))*(1.0-day)*(1.0-top*0.81);
    float stormLight = smoothstep(0.61,0.89,birth)*charge;
    // A wider, attenuated return from the cloud base surrounds the fork.
    float backlight = exp(-13.0*dot(center,center))*pulse*(1.0-day)*smoothstep(0.68,0.94,birth);
    backlight *= 1.0-smoothstep(0.37,0.49,max(abs(center.x),abs(center.y)));
    color += vec3(0.056,0.16,0.39)*backlight*(0.42+top)*(1.0-0.53*cover);
    if (stormLight>0.001) {
        // Trace pale, forked glimmers through the turbulent veil.
        float bend = center.x+0.93*center.y+0.18*(whorl-0.5);
        float fork = min(abs(bend),abs(bend-1.73*max(0.0,center.y)));
        float spark = exp(-24.0*fork)*smoothstep(0.35,0.70,web);
        color += vec3(0.15,0.34,0.66)*stormLight*(0.82+6.6*spark);
    }
    return color+curtains(n,axis,phase,diffuse);
}

// A small shepherd in the central division folds a wake around the
// two edges at different angular speeds. It casts a long shadow at equinox.
vec3 rings(vec3 color, vec2 p, float tilt, vec3 solar, vec3 shepherd, float aa) {
    vec2 plane = vec2(p.x,p.y/tilt);
    float r = length(plane);
    if (r < 1.12 || r > 2.87 || (p.y > 0.0 && length(p) < 1.0)) { return color; }
    vec3 patchPos = vec3(p.x,p.y,-plane.y*sqrt(1.0-tilt*tilt));
    float umbra = length(patchPos+solar*max(0.0,-dot(patchPos,solar)));
    float shadow = smoothstep(0.94,1.04,umbra);
    float penumbra = exp(-22.0*abs(umbra-1.016));
    float width = aa*(0.78+abs(plane.y)/(r*tilt));
    vec2 radial = plane/r;
    vec2 toMoon = vec2(shepherd.x,shepherd.y/tilt)/1.77;
    float along = dot(radial,vec2(-toMoon.y,toMoon.x));
    float gapDistance = abs(r-1.77);
    float envelope = smoothstep(0.48,0.98,dot(radial,toMoon))*exp(-5.3*abs(along)-9.2*gapDistance);
    float ridge = sin(37.0*along+64.0*(r-1.77));
    float fold = envelope*(0.054*ridge+0.13*along);
    float orbit = r+fold;
    float coarse = noise2(vec2(orbit*16.0,3.7));
    float braid = noise2(vec2(orbit*84.0,4.6));
    float fine = noise2(vec2(orbit*258.0,11.3));
    // A pixel spans several fine divisions on the foreshortened axis.
    fine = mix(fine,0.5,smoothstep(0.0031,0.009,width));
    braid = mix(braid,0.5,smoothstep(0.010,0.024,width));
    float ripple = sin(orbit*670.0+coarse*17.0)*(1.0-smoothstep(0.002,0.006,width));
    float density = clamp(0.06+0.41*coarse+0.32*braid+0.24*fine+0.16*ripple,0.0,1.0);
    float veil = divisions(orbit,width);
    float caustic = exp(-abs(abs(orbit-1.77)-0.081)*87.0);
    veil += caustic*(0.23+0.71*envelope);
    veil += 0.5*exp(-abs(r-2.565)*76.0)+0.2*exp(-abs(r-2.73)*29.0);
    veil += 0.57*exp(-abs(r-1.768)*138.0);
    vec3 delta = patchPos-shepherd;
    float occult = length(delta+solar*max(0.0,-dot(delta,solar)));
    float pen = 0.009+0.019*length(delta);
    float lit = smoothstep(0.057-pen,0.057+pen,occult);
    lit = mix(lit,1.0,smoothstep(1.4,2.0,length(delta)));
    shadow *= lit;
    // Small radial waves comb the gap edges into arcs of compressed ice.
    float ridgePhase = 247.0*gapDistance+3.0*ridge;
    float waves = cos(ridgePhase)*exp(-7.0*gapDistance);
    density *= 1.0+0.36*waves*(1.0-smoothstep(0.005,0.019,width));
    // Two streams of magnetically lifted dust rotate through the rings.
    // Cartesian coordinates keep the spoke field continuous at the azimuth seam.
    vec2 sweep = spin(radial,6.28318530718*fract(time));
    float streak = noise2(42.0*sweep+vec2(2.81*orbit,3.21*orbit));
    float needles = noise2(138.0*sweep+vec2(4.67*orbit));
    float spokes = smoothstep(0.53,0.88,0.76*streak+0.24*needles);
    spokes *= smoothstep(1.33,1.68,r)*(1.0-smoothstep(1.82,2.11,r));
    spokes *= 1.0-smoothstep(0.007,0.027,width);
    density *= 1.0-0.25*spokes*shadow;
    // Interleaved ice streams orbit on opposite sides of the resonances.
    // Filter the compressed axis so bright clumps survive camera banking.
    vec2 drift = spin(sweep,6.28318530718*fract(time));
    float chain = mix(noise2(sweep*48.0+vec2(196.0*orbit)),noise2(drift*29.0+vec2(orbit*165.0)),smoothstep(1.76,1.8,r));
    float resolve = 1.0-smoothstep(0.004,0.019,width);
    density *= 1.0+resolve*0.69*(chain-0.5);
    float grain = noise2(sweep*88.0+vec2(240.0*orbit));
    vec3 tint = mix(vec3(0.23,0.51,0.78),vec3(1.0,0.71,0.47),smoothstep(0.22,0.78,coarse));
    vec3 iceLight = vec3(0.008,0.018,0.038)+vec3(1.84,1.51,1.14)*shadow*(0.51+0.32*p.x/r);
    iceLight += vec3(0.079,0.14,0.26)*shadow+vec3(0.41,0.13,0.032)*penumbra;
    float forward = pow(max(0.0,dot(radial,normalize(solar.xy))),8.0);
    float glints = smoothstep(0.77,1.0,grain)*resolve;
    iceLight += vec3(1.54,1.24,0.94)*shadow*glints*(0.41+2.1*forward+caustic);
    iceLight += vec3(0.064,0.14,0.32)*(1.0-shadow)*(1.0-smoothstep(1.18,1.86,r));
    iceLight += vec3(0.31,0.14,0.048)*shadow*forward*exp(-2.84*density);
    iceLight += vec3(0.03,0.076,0.16)*spokes*(1.0-shadow);
    // Increased path through the thin ice sheet at grazing angles.
    float tau = max(0.0,veil*density)*(0.31+0.63*ice);
    float extinction = 1.0-exp(-tau/(0.093+tilt));
    iceLight += shadow*vec3(0.83,0.62,0.29)*caustic*(0.42+3.9*envelope);
    return mix(color,tint*iceLight*(0.26+1.46*density),extinction);
}

vec3 moon(vec3 sky, vec2 q, float size, vec3 sun, float aa) {
    vec2 xy = q/size;
    float r = length(xy);
    if (r > 1.1) { return sky; }
    vec3 n = vec3(xy,sqrt(max(0.0,1.0-r*r)));
    vec2 s = n.xy*4.9+vec2(1.0,0.3)*n.z;
    float crater = turbulence(s);
    float relief = crater-turbulence(s+sun.xy*0.16);
    // A depression's far wall catches the sun while its near wall faces
    // inward. Reverse that slope on the raised ejecta lip.
    float cells = 2.6+smoothstep(0.08,0.21,size);
    vec2 tile = (xy+0.26*n.z*vec2(1.0,0.6))*cells;
    vec2 index = floor(tile);
    float seed = hashCell(index+vec2(24.0,17.0));
    vec2 off = fract(tile)-vec2(0.5)-0.22*(vec2(seed,hashCell(index))-vec2(0.5));
    float bowl = length(off)/(0.084+0.207*seed);
    float footprint = aa*cells/size;
    float lip = 1.0-smoothstep(0.78,1.18+0.21*footprint,bowl);
    float floorLight = 1.0-smoothstep(0.38,0.91,bowl);
    float scarp = smoothstep(0.23,0.74,bowl)*lip;
    float rim = (1.0-lip)*(1.0-smoothstep(1.02,1.29,bowl));
    float attenuation = 1.0-smoothstep(0.055,0.23,footprint);
    float slope = dot(off,sun.xy)/max(length(off),0.002);
    relief += 0.57*attenuation*slope*(rim-scarp);
    crater *= 1.0+attenuation*(0.26*rim-0.21*floorLight);
    float beam = max(dot(n,sun)+0.94*relief,0.0);
    vec3 color = (vec3(0.023,0.058,0.097)+vec3(2.3,1.57,0.93)*beam)*(0.2+crater*crater);
    color += vec3(0.11,0.27,0.38)*exp(-56.0*abs(1.0-r));
    return mix(sky,color,1.0-smoothstep(1.0-aa/size,1.0+aa/size,r));
}

vec4 draw(vec2 pixel) {
    float phase = fract(time)*6.28318530718;
    float px = max(1.0,1.19*resolution.y/resolution.x)/resolution.y;
    vec2 uv = (pixel-0.5*resolution)*px;
    vec2 center = vec2(-0.12+0.43*(travel-0.5),0.04+0.046*sin(2.0*phase));
    float size = 0.306+0.174*approach;
    float roll = 0.16+0.26*bank;
    float tilt = 0.142+0.162*inclination;
    vec2 p = spin((uv-center)/size,-roll);
    float radius = length(p);
    float aa = px/size;
    vec3 axis = vec3(0.0,sqrt(1.0-tilt*tilt),tilt);
    vec2 direction = spin(vec2(1.0,0.0),0.29+0.17*sin(phase));
    vec3 solar = normalize(vec3(direction,-0.47));
    vec2 source = direction*(0.90+0.23*eclipse);
    vec2 flare = p-source;
    float d = length(flare);
    float shine = (0.34+1.55*corona)*smoothstep(0.95,1.044,length(source));
    float reveal = smoothstep(0.907,1.022,length(source));
    float scatter = exp(-5.1*d);
    vec3 color = vec3(0.0);
    if (radius > 1.0-aa) {
        color = starfield(uv-0.19*center,px,phase);
        color = moon(color,p-vec2(1.45+0.53*sin(phase),0.61+0.18*cos(phase)),0.096,solar,aa);
        color = moon(color,p-vec2(-1.53+0.52*cos(phase),0.45+0.09*sin(phase)),0.22,solar,aa);
        color += vec3(1.0,0.56,0.25)*shine*(0.036/(0.003+d*d)+22.0*exp(-520.0*d));
        // Radial filaments surround the eclipsed photosphere.
        vec2 radial = flare/max(0.0001,d);
        float rays = turbulence(radial*12.0+vec2(cos(phase),sin(phase))*0.55);
        float core = exp(-44.0*max(0.0,d-0.049));
        color += vec3(1.0,0.61,0.22)*(18.0*core*shine+1.17*scatter);
        color += vec3(1.0,0.52,0.13)*exp(-4.6*d)*pow(rays,4.7)*(2.2+12.0*reveal);
        color += vec3(0.69,0.22,0.062)*exp(-1.78*d)*pow(rays,9.0)*1.8;
    }
    if (radius < 1.0+aa) {
        vec3 n = vec3(p,sqrt(max(0.0,1.0-dot(p,p))));
        vec3 surface = atmosphere(n,axis,solar,phase);
        color = mix(color,surface,1.0-smoothstep(1.0-aa,1.0+aa,radius));
    }
    float grazing = max(0.0,dot(p/max(0.001,radius),direction));
    float rim = abs(1.0-radius);
    float altitude = max(0.0,radius-1.0);
    float tangent = exp(-54.0*altitude)*smoothstep(0.986,1.002,radius);
    vec3 scatterDepth = vec3(0.32,0.77,1.59)*tangent;
    color *= exp(-scatterDepth);
    color += vec3(0.09,0.47,1.0)*(vec3(1.0)-exp(-scatterDepth))*(0.11+0.94*grazing);
    color += vec3(0.22,0.63,1.0)*exp(-rim*192.0)*(0.079+1.01*grazing);
    color += vec3(3.1,1.2,0.53)*exp(-rim*33.0)*scatter*(1.52+shine);
    vec2 orbit = 1.77*spin(vec2(1.0,0.0),2.0*phase-0.97);
    vec3 shepherd = vec3(orbit.x,orbit.y*tilt,-orbit.y*axis.y);
    color = rings(color,p,tilt,solar,shepherd,aa);
    if (shepherd.z > 0.0 || radius > 1.0-aa) {
        float umbra = length(shepherd+solar*max(0.0,-dot(shepherd,solar)));
        vec3 lightDir = solar*mix(0.19,1.0,smoothstep(0.92,1.08,umbra));
        vec3 satellite = moon(color,p-shepherd.xy,0.057,lightDir,aa);
        float exposed = max(smoothstep(1.0-aa,1.0+aa,radius),smoothstep(-0.1,0.0,shepherd.z));
        color = mix(color,satellite,exposed);
    }
    color = moon(color,p-vec2(0.75*cos(phase),0.58*sin(phase)-0.28),0.077,solar,aa);
    vec2 lens = spin(flare,roll);
    color += vec3(0.97,0.46,0.26)*shine*(0.32*exp(-196.0*abs(lens.y)-1.42*abs(lens.x))+0.58*exp(-d*13.1));
    return vec4(color,1.0);
}

void main() { fragColor = draw(gl_FragCoord.xy); }
