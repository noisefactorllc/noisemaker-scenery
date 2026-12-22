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
uniform highp sampler2D planetTex;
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


// Relay transits in front of the rings. Foreshorten each articulated
// collector as it turns edge-on. Light the rims nearest the primary.
vec3 relay(vec3 behind, vec2 p, float phase, float aa, vec2 sun) {
    vec2 uv = spin(p,-0.28-0.21*cos(phase*2.0));
    if (abs(uv.x) > 1.41 || abs(uv.y) > 0.73) { return behind; }
    vec2 normLight = spin(sun,-0.28-0.21*cos(phase*2.0));
    float sx = abs(uv.x);
    float sy = abs(uv.y);
    vec3 body = vec3(0.0027,0.0056,0.012);
    vec3 solarWhite = vec3(2.5,1.68,0.78);
    vec3 col = behind;
    float spine = max(sx-1.04,sy-0.018);
    float truss = max(abs(uv.x+0.08)-0.49,sy-0.047);
    float cabin = max(abs(uv.x+0.07)-0.304,sy-0.094+0.024*sin(61.0*uv.x));
    float dish = abs(length((uv-vec2(-0.54,0.0))*vec2(2.9,1.0))-0.328)-0.032;
    // Braced feed arms inside the collector and a pair of gold radiators
    // on the shaded bus hold the silhouette at an edge-on panel angle.
    float braces = max(abs(sy*0.90-uv.x-0.865)-0.009,abs(uv.x+0.70)-0.17);
    float radiator = max(abs(uv.x+0.251)-0.071,sy-0.141);
    float axis = min(min(spine,dish),min(truss,cabin));
    axis = min(axis,min(braces,radiator));
    float spec = pow(max(0.0,1.0-abs(uv.y-0.05)*32.0),3.0);
    vec3 tint = body+vec3(0.12,0.26,0.49)*spec;
    tint += solarWhite*exp(-60.0*abs(axis))*smoothstep(-0.08,0.13,uv.y);
    float facing = smoothstep(-0.08,0.09,dot(uv,normLight));
    tint += (vec3(0.079,0.195,0.31)+solarWhite*0.19*facing)*exp(-sy*16.0);
    tint += solarWhite*0.34*exp(-44.0*abs(radiator));
    col = mix(col,tint,1.0-smoothstep(-aa,aa,axis));
    float rot = 0.3+phase*2.0;
    float span = 0.1+0.51*abs(sin(rot));
    float crossbar = max(abs(uv.x-0.224)-0.0135,sy-span);
    float panel = max(abs(uv.x-0.22)-0.329,abs(sy-0.59*span)-0.342*span);
    // Filter the transverse electrodes as the collector foreshortens.
    float cell = (uv.x+0.109)*6.08;
    float fold = abs(fract(cell)-0.5);
    float row = abs(fract((sy/span-0.248)*8.77)-0.5);
    float ribs = smoothstep(0.378,0.486,fold);
    ribs = max(ribs,mix(0.13,smoothstep(0.384,0.488,row),smoothstep(13.0,23.0,span/aa)));
    float glint = pow(max(0.0,cos(rot-0.36-0.059*floor(cell))),64.0);
    float interference = cos(26.0*uv.x-2.0*rot+5.0*sy);
    vec3 plate = mix(vec3(0.007,0.024,0.051),vec3(0.038,0.12,0.27),0.5+0.43*interference);
    float reflectance = 0.17+0.63*pow(1.0-abs(sin(rot)),3.0);
    float busShadow = smoothstep(0.0,0.38,sy/span+0.29*normLight.y*mix(-1.0,1.0,step(0.0,uv.y))-0.15);
    vec3 foil = mix(plate*(0.19+0.81*busShadow)+solarWhite*glint*reflectance,body,ribs);
    float trace = abs(fract((uv.x+0.109)*18.24)-0.5);
    foil += vec3(0.13,0.34,0.63)*smoothstep(0.44,0.5,trace)*(1.0-smoothstep(0.017,0.042,aa))*busShadow;
    foil += (0.12+0.4*glint)*solarWhite*exp(-84.0*abs(panel))*smoothstep(-0.2,0.14,dot(uv,normLight));
    col = mix(col,foil,1.0-smoothstep(-aa,aa,min(crossbar,panel)));
    float hot = length(uv-vec2(1.038,0.0));
    float cold = length(uv+vec2(1.038,0.0));
    float lamp = 0.6+11.0*pow(max(0.0,cos(phase*11.0)),16.0);
    col += lamp*vec3(0.05,0.55,1.0)*exp(-44.0*hot);
    col += vec3(3.7,0.35,0.023)*exp(-38.0*cold);
    return col;
}

// An orbital layer advances by a full repeat in one period. Each stone
// keeps a persistent identity, angular velocity, inclination and albedo.
vec4 chip(vec2 q, float id, vec2 lightDir, float phase, float aa) {
    float turn = phase*(1.0+floor(3.0*id))+id*142.0;
    vec2 v = spin(q,turn);
    v.y *= 1.23+0.55*id;
    vec2 l = spin(lightDir,turn);
    float r = length(v);
    vec2 dir = v/max(r,0.0001);
    float chips = 1.0-smoothstep(0.045,0.21,aa);
    float edge = 0.71+0.28*noise2(dir*3.1+vec2(id*21.0))+0.089*mix(0.5,noise2(dir*12.0),chips);
    float d = r/edge;
    if (d>1.0+aa) { return vec4(0.0); }
    // Intersect the rough ellipsoid with chipped crystal faces. Rotate
    // their planes about a second axis to reveal fresh facets in flight.
    float z = sqrt(max(0.0,1.0-d*d));
    vec3 n = vec3(v/edge,z);
    vec3 facet = n;
    float exposed = 0.0;
    if (aa<0.41) {
        float tumble = phase*(1.0+floor(2.0*id))+31.1*id;
        vec2 a = vec2(cos(tumble),sin(tumble));
        float lower = -z;
        float cap = z;
        float rimCut = d;
        for (int j = 0; j<11; j++) {
            float k = float(j);
            float h = hashCell(vec2(floor(777.0*id),k));
            float bearing = k*2.39996+0.57*h;
            float slope = (0.5+k)/5.5-1.0;
            vec2 cut = vec2(cos(bearing),sin(bearing))*sqrt(max(0.0,1.0-slope*slope));
            vec3 plane = vec3(cut.x,a.x*cut.y-a.y*slope,a.y*cut.y+a.x*slope);
            float boundary = 0.669+0.277*h+0.071*(edge-0.911);
            float gap = boundary-dot(v/edge,plane.xy);
            float height = gap/max(0.0001,abs(plane.z));
            if (plane.z>=0.0 && height<cap) {
                cap = height;
                facet = plane;
            }
            if (plane.z<0.0) { lower = max(lower,-height); }
            rimCut = max(rimCut,1.0-gap-abs(plane.z)*z);
        }
        float taper = 1.0-smoothstep(0.14,0.41,aa);
        exposed = smoothstep(0.0,0.17,z-cap)*taper;
        d = mix(d,max(rimCut,1.0+(lower-cap)*0.37),taper);
        n = normalize(mix(n,facet,exposed)+vec3(0.000001));
        z = mix(z,cap,taper);
    }
    if (d>1.0+aa) { return vec4(0.0); }
    vec2 uv = v/edge*4.2+vec2(z*1.7+id*33.0,0.0);
    // Filter subpixel relief toward the mean instead of letting tiny
    // ice chips flicker between full daylight and deep shadow.
    float medium = 0.53*(1.0-smoothstep(0.036,0.145,aa));
    float fine = 0.33*(1.0-smoothstep(0.012,0.056,aa));
    float ambient = 0.5*(0.86-medium-fine);
    float surface = noise2(uv)+medium*noise2(uv*2.73)+fine*noise2(uv*7.2)+ambient;
    // A shifted sample follows the projected sun direction across the
    // chipped silhouette, carving facets into the grazing crescent.
    vec2 upslope = uv+0.21*l;
    float ramp = noise2(upslope)+medium*noise2(upslope*2.73)+fine*noise2(upslope*7.2)+ambient;
    float face = dot(n,normalize(vec3(l,-0.46)))+1.56*(surface-ramp)+0.36*(surface-1.0);
    float crescent = smoothstep(-0.07-0.26*aa,0.52+0.41*aa,face);
    vec3 fill = vec3(0.033,0.079,0.18)*(0.28+0.73*max(0.0,-dot(l,n.xy)));
    vec3 alb = mix(vec3(0.66,0.84,1.0),vec3(0.86,0.52,0.27),id);
    vec3 radiance = alb*(fill+vec3(1.29,0.93,0.63)*crescent)*(surface*surface);
    // The frozen crust transmits the sun on thin ridges. Exposed rock
    // occludes the glancing light when a taller spur lies up-sun.
    float ridge = noise2(uv+0.54*l);
    float cavity = smoothstep(0.02,0.43,ridge-surface+0.18);
    float iceCap = smoothstep(0.73,1.32,surface)*smoothstep(-0.56,0.42,n.y+0.61-id);
    float spec = pow(max(0.0,1.0-abs(face-0.46)),9.0);
    radiance *= 1.0-0.63*cavity*chips;
    radiance += mix(vec3(1.37,1.44,1.49),vec3(1.23,1.41,1.64),smoothstep(0.051,0.17,aa))*iceCap*chips*(0.11*crescent+0.73*spec);
    float rim = max(0.0,dot(dir,l))*smoothstep(0.77,1.0,d);
    radiance += vec3(2.18,1.14,0.61)*rim*(0.51+0.51*surface);
    float grain = noise2(uv*5.17+vec2(2.17*surface));
    float ore = smoothstep(0.49,0.83,id*0.41+0.61*noise2(uv*0.731)+0.21*grain);
    float salt = smoothstep(0.27,0.77,0.77*surface-0.31*ore);
    float split = exp(-43.0*abs(grain-0.49))*chips;
    float glint = pow(max(0.0,dot(facet,normalize(vec3(l,0.63)))),47.0);
    float bounce = smoothstep(-0.23,0.73,-dot(n.xy,l));
    vec3 iron = vec3(1.21,0.327,0.066)*(0.21+1.09*crescent);
    vec3 frozen = vec3(0.87,0.99,1.21)*(0.14+0.57*crescent);
    radiance *= mix(vec3(1.0),vec3(0.671,0.493,0.431),ore*chips);
    radiance += (0.19+0.81*exposed)*(0.31+0.69*grain)*mix(frozen*salt,iron,ore)*chips;
    radiance += vec3(0.029,0.069,0.141)*bounce*(0.21+0.77*salt)*(0.33+0.67*exposed);
    vec3 solarTint = mix(vec3(1.0),vec3(1.11,1.023,0.91),1.0-smoothstep(0.051,0.17,aa));
    radiance += solarTint*vec3(2.61,2.81,3.13)*glint*exposed*(0.33+0.67*salt);
    radiance *= 1.0-0.49*split;
    return vec4(radiance,1.0-smoothstep(1.0-aa,1.0+aa,d));
}

vec4 draw(vec2 pixel) {
    vec3 color = texelFetch(planetTex,ivec2(pixel),0).rgb;
    float cycle = fract(time);
    float phase = cycle*6.28318530718;
    float px = max(1.0,1.19*resolution.y/resolution.x)/resolution.y;
    vec2 uv = (pixel-0.5*resolution)*px;
    float tilt = 0.16+0.26*bank;
    vec2 source = vec2(-0.12+0.43*(travel-0.5),0.04+0.046*sin(2.0*phase));
    vec2 sun = source+spin(vec2((0.306+0.174*approach)*(0.9+0.23*eclipse),0.0),tilt+0.29+0.17*sin(phase));
    vec2 lightDir = (sun-uv)/max(length(sun-uv),0.001);
    vec2 plane = spin(uv-source,-tilt);
    vec2 relayPos = vec2(0.42*cos(phase+0.7),-0.235+0.05*sin(2.0*phase));
    float radius = 0.054+0.036*approach;
    color = relay(color,(plane-relayPos)/radius,phase,px/radius,spin(lightDir,-tilt));
    for (int i = 0; i < 12; i++) {
        float k = float(i);
        float depth = (k+1.0)/12.0;
        float pitch = 0.038+0.36*depth*depth*depth;
        float width = 0.095+0.21*depth;
        float period = ceil(2.37/pitch)+floor(3.0*depth);
        vec2 coords = plane/pitch;
        coords += vec2(period*cycle+3.0*travel+0.61*sin(phase+k),0.49*cos(phase+2.4*k)+k*7.7);
        vec2 cell = floor(coords);
        vec2 key = vec2(cell.x-period*floor(cell.x/period),cell.y+119.0*k);
        float id = hashCell(key);
        float lat = abs(plane.y+0.087+0.159*inclination+0.096*depth);
        float band = exp(-lat*lat/(width*width));
        float chance = (0.074+0.84*band)*debris;
        if (id > chance+0.08) { continue; }
        float alpha = smoothstep(-0.08,0.08,chance-id)*smoothstep(0.0,0.18,debris);
        float seed = hashCell(key+vec2(34.0,71.0));
        float jitter = hashCell(key+vec2(7.0,81.0));
        float size = 0.017+0.16*pow(jitter,3.1);
        vec2 offset = vec2(hashCell(key+vec2(53.0,5.0)),hashCell(key+vec2(78.0,51.0)))-vec2(0.5);
        vec2 center = vec2(0.5)+(0.77-1.9*size)*offset;
        center += 0.041*vec2(cos(phase+id*65.0),sin(phase+seed*41.0));
        vec2 delta = fract(coords)-center;
        float blur = (px*0.66+0.008*depth*abs(focus-depth))/pitch;
        float dist = length(delta);
        if (dist > size*1.32+2.0*blur) { continue; }
        // Classify the particle by its physical radius. A focus pull
        // can spread its light, but cannot turn a solid rock into a spark.
        if (size*pitch < 0.0036+0.003*depth || seed > 0.84) {
            // Circular, energy-conserving defocus on independent ice motes.
            float spread = size*size+blur*blur;
            float flare = exp(-2.8*dist*dist/spread)*size*size/spread;
            float sparkle = 0.11+2.7*pow(max(0.0,sin(phase*4.0+seed*167.0)),7.0);
            vec3 tint = mix(vec3(0.33,0.78,1.0),vec3(1.0,0.55,0.28),seed);
            color += tint*flare*alpha*sparkle;
        } else {
            // Use a rotated footprint only for resolved solids. Average
            // premultiplied radiance so sunlight stays inside the silhouette.
            float resolved = smoothstep(0.013,0.051,size*pitch);
            float w = min(0.83,max(0.57*px/(size*pitch),blur/size*(1.0-0.59*resolved)));
            vec2 axis = vec2(0.42,0.17)*w;
            vec2 other = vec2(-axis.y,axis.x);
            vec2 q = delta/size;
            vec4 a = chip(q+axis,seed,lightDir,phase,w);
            vec4 b = chip(q-axis,seed,lightDir,phase,w);
            vec4 c = chip(q+other,seed,lightDir,phase,w);
            vec4 e = chip(q-other,seed,lightDir,phase,w);
            float area = (a.a+b.a+c.a+e.a)*0.25;
            vec3 reflected = (a.rgb*a.a+b.rgb*b.a+c.rgb*c.a+e.rgb*e.a)*0.25;
            color = color*(1.0-alpha*area)+alpha*reflected;
        }
    }
    return vec4(color,1.0);
}

void main() { fragColor = draw(gl_FragCoord.xy); }
