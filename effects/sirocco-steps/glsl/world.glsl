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
uniform float veil;
uniform float sunlight;
uniform float ripples;
uniform float wind;
uniform float motes;
uniform float focus;
uniform highp sampler2D stoneTex;
uniform highp sampler2D wavesTex;
in vec2 v_texCoord;
out vec4 fragColor;

float hashCell(vec2 p) {
    uint h = (uint(int(p.x))*1597334677u) ^ (uint(int(p.y))*3812015801u);
    h = (h ^ (h >> 16u))*2246822519u;
    h = (h ^ (h >> 13u))*3266489917u;
    return float(h ^ (h >> 16u)) * 2.32830643654e-10;
}

float noise2(vec2 p) {
    vec2 i = floor(p);
    vec2 f = fract(p);
    f = f*f*(vec2(3.0)-2.0*f);
    return mix(mix(hashCell(i),hashCell(i+vec2(1.0,0.0)),f.x),
               mix(hashCell(i+vec2(0.0,1.0)),hashCell(i+vec2(1.0)),f.x),f.y);
}

float fbm(vec2 q) {
    vec2 p = q;
    float a = 0.51;
    float v = 0.0;
    for (int i = 0; i < 6; i++) {
        v += a*noise2(p);
        p = vec2(1.63*p.x-1.25*p.y,1.25*p.x+1.63*p.y)+vec2(8.31,3.17);
        a *= 0.5;
    }
    return v;
}

float sat(float a) { return clamp(a,0.0,1.0); }
float sq(float a) { return a*a; }
vec2 turn(vec2 p, float a) {
    return p*cos(a)+vec2(-p.y,p.x)*sin(a);
}

vec3 camera() {
    float t = fract(time)*6.28318531;
    return vec3(4.517+0.637*(travel-0.5)+0.081*cos(t*2.0),1.311+0.491*altitude+0.055*cos(t*3.0),3.1+10.3*approach+0.39*sin(t));
}

vec3 viewRay(vec2 uv) {
    float t = fract(time)*6.28318531;
    vec2 film = (uv-vec2(0.5))*resolution/min(resolution.y,resolution.x*1.33);
    film = turn(film,0.013*sin(t+1.1));
    vec2 yz = turn(vec2(film.y,0.967),-0.071-0.049*(altitude-0.5));
    vec2 xz = turn(vec2(film.x,yz.y),0.232-0.057*(travel-0.5));
    return normalize(vec3(xz.x,yz.x,xz.y));
}

float arch(vec2 p, float r) {
    vec2 v = vec2(abs(p.x)+0.51*r,max(0.0,p.y));
    return length(v)-1.51*r;
}

vec4 stoneAt(vec2 uv) {
    // Interpolate the periodic stone field explicitly for both texture backends.
    vec2 texel = fract(uv)*512.0-vec2(0.5);
    ivec2 c = ivec2(floor(texel));
    vec2 f = fract(texel);
    ivec2 p = ivec2(fract((vec2(c)+vec2(0.5))/512.0)*512.0);
    ivec2 h = ivec2(fract((vec2(c)+vec2(1.5))/512.0)*512.0);
    vec4 a = mix(texelFetch(stoneTex,p,0),texelFetch(stoneTex,ivec2(h.x,p.y),0),f.x);
    vec4 b = mix(texelFetch(stoneTex,ivec2(p.x,h.y),0),texelFetch(stoneTex,h,0),f.x);
    return mix(a,b,f.y);
}

float triangle(float a) { return abs(fract(a)-0.5); }
float stepHeight(float z, float bank) {
    return 0.189+3.84*bank+0.32*floor(24.0*triangle((z+4.4*bank)/8.8)+0.5);
}

// A pointed vault is the intersection of two round shoulders above
// parallel jambs. Exit the first shoulder or strike the recessed wall.
float reveal(vec2 p, vec2 v, float r, float depth) {
    float endT = min(depth,(r-p.x)/max(0.00001,v.x));
    if (p.y+endT*v.y<=0.0) { return endT; }
    float a = max(0.000001,dot(v,v));
    for (int i = 0; i<2; i++) {
        vec2 s = p+vec2((float(i)-0.5)*1.02*r,0.0);
        float b = dot(s,v);
        float c = dot(s,s)-sq(1.51*r);
        float disc = b*b-a*c;
        float hit = (sqrt(max(0.0,disc))-b)/a;
        if (hit>=0.0 && p.y+hit*v.y>=0.0) { endT = min(endT,hit); }
    }
    return max(0.0,endT);
}

// Ray distance, face, rounded edge, local cavity light.
// Walk the treads inside the short interval bounded by each gallery wall.
vec4 masonry(vec3 ro, vec3 rd, float farT) {
    float capT = min(farT,(48.0-ro.z)/rd.z);
    float side = (2.0*step(0.0,rd.x)-1.0);
    float dx = max(0.0001,abs(rd.x));
    vec3 inv = vec3(1.0)/max(abs(rd),vec3(0.0001));
    for (int k = 0; k < 3; k++) {
        float bank = float(k);
        float width = mix(1.27,0.437,step(0.0,side));
        float inner = mix(5.91,8.407,step(0.0,side))+width*bank;
        float lo = (inner-side*ro.x)/dx;
        float hi = min(capT,lo+width/dx);
        if (lo >= capT) { break; }
        vec3 q = ro+rd*lo;
        float base = 0.189+3.84*bank;
        if (q.y > base+3.86 && rd.y >= 0.0) { continue; }
        float start = lo;
        float stride = 8.8/24.0;
        float index = floor((q.z+4.4*bank)/stride+0.5);

        if (q.y < base+0.05 && k > 0) {
            // Alcoves belonging to the tier just below this gallery.
            float center = (fract((q.z+4.4*bank)/8.8+0.5)-0.5)*8.8;
            float recess = arch(vec2(center,q.y-base+1.44),0.74);
            if (recess < 0.0) {
                float inside = reveal(vec2(center,q.y-base+1.44),rd.zy,0.74,0.93*inv.x);
                if (lo+inside >= capT) { break; }
                return vec4(lo+inside,4.0,-recess,0.071+0.39*exp(-3.0*inside));
            }
            return vec4(lo,1.0,min(abs(recess),abs(q.y-base)),0.71);
        }
        for (int i = 0; i < 134; i++) {
            if (start >= hi) { break; }
            float height = stepHeight(index*stride-4.4*bank,bank);
            float nextZ = (index+0.5)*stride-4.4*bank;
            float nextT = min(hi,(nextZ-ro.z)*inv.z);
            float y = ro.y+rd.y*start;
            if (y <= height) {
                vec3 pos = ro+rd*start;
                float edge = min(height-y,0.5*stride-abs(pos.z+4.4*bank-index*stride));
                float depth = abs(pos.x)-inner;
                float occlusion = 0.58+0.42*smoothstep(0.0,0.62,width-depth);
                if (i > 0) {
                    return vec4(start,3.0,min(height-y,depth),occlusion);
                }
                float opening = 8.8*(fract((pos.z+4.4*bank)/8.8+0.5)-0.5);
                float arcade = arch(vec2(opening,pos.y-base-1.41),0.96);
                if (arcade < 0.0 && pos.y < height-0.21) {
                    float recess = reveal(vec2(opening,pos.y-base-1.41),rd.zy,0.96,1.13*inv.x);
                    if (start+recess>=capT) { break; }
                    return vec4(start+recess,4.0,abs(arcade),0.05+0.45*exp(-3.7*recess));
                }
                return vec4(start,1.0,min(min(height-y,abs(arcade)),edge+0.21),occlusion);
            }
            if (rd.y < -0.0001) {
                float topT = (ro.y-height)*inv.y;
                if (topT >= start && topT < nextT) {
                    vec3 pos = ro+rd*topT;
                    float zEdge = stride*0.5-abs(pos.z+4.4*bank-index*stride);
                    float depth = abs(pos.x)-inner;
                    float ao = smoothstep(0.0,0.32,width-depth);
                    return vec4(topT,2.0,min(zEdge,depth),0.44+0.56*ao);
                }
            }
            index += 1.0;
            start = nextT;
        }
    }
    for (int j = 0; j < 3; j++) {
        float layer = float(j);
        float dist = (9.72+layer*0.51-side*ro.x)/dx;
        if (dist >= capT) { break; }
        vec3 p = ro+rd*dist;
        float z = p.z/5.13+0.5;
        float x = (fract(z)-0.5)*5.13;
        float top = 15.37+0.81*step(0.61,fract(z*5.0))+2.97*hashCell(vec2(floor(z),side));
        float arc = arch(vec2(x,p.y-14.03),1.66-0.14*layer);
        if (p.y < top && (p.y < 11.63 || arc > 0.0)) {
            return vec4(dist,5.0,min(abs(arc),top-p.y),1.0-0.17*layer);
        }
    }
    // A stepped reveal, a deep vaulted throat, and an opening to the dunes.
    for (int i = 0; i < 6; i++) {
        float j = float(i);
        float z = 48.0+0.38*j+0.14*j*j;
        float d = (z-ro.z)*inv.z;
        if (d <= 0.0) { continue; }
        if (d >= farT) { break; }
        vec3 p = ro+rd*d;
        float outer = abs(p.x);
        float cap = 20.81+0.97*step(0.41+0.39*hashCell(vec2(floor(p.x*0.93),j+0.317)),fract(p.x*0.93))+0.53*noise2(p.xz)+0.42*hashCell(vec2(floor(p.x*0.93),j));
        if (outer > 7.29) { cap -= 2.38; }
        if (outer > 10.51) { cap += 3.51; }
        float w = 4.64-0.281*min(3.0,j);
        float opening = arch(vec2(p.x,p.y-9.36+0.38*min(j,3.0)),w);
        if (p.y < cap && opening > 0.0) { return vec4(d,6.0,min(opening,cap-p.y),0.17+0.83*exp(-0.71*j)); }
    }
    return vec4(farT,0.0,0.0,1.0);
}

vec4 quay(vec3 ro, vec3 rd, float farT) {
    vec4 closest = vec4(farT,0.0,0.0,1.0);
    if (rd.y > 0.081 && ro.y > 1.26) { return closest; }
    float side = (2.0*step(0.0,rd.x)-1.0);
    float distanceX = max(0.0001,abs(rd.x));
    vec3 lateral = vec3(side*ro.x,ro.y,ro.z);
    vec3 forward = vec3(distanceX,rd.y,rd.z);
    vec3 inverseDir = (2.0*step(vec3(0.0),forward)-vec3(1.0))/max(abs(forward),vec3(0.0000001));
    for (int j = 0; j < 4; j++) {
        float tier = float(j);
        if (side>0.0 && j>0) { break; }
        float baseX = 5.033+0.315*tier;
        float rise = 0.177+tier*0.227;
        float lo = max(0.0,(baseX-0.067-lateral.x)/distanceX);
        if (rd.y < -0.001) { lo = max(lo,(ro.y-rise-0.043)/(-rd.y)); }
        if (lo > closest.x || ro.z+rd.z*lo > 48.0) { continue; }
        float span = 1.13+0.12*tier;
        float z0 = floor((ro.z+rd.z*lo+0.29*tier)/span);
        for (int i = 0; i < 46; i++) {
            float id = z0+float(i);
            float z = (id+0.5)*span-0.29*tier;
            if (z>48.0 || z-0.5*span>ro.z+rd.z*min(closest.x,(baseX+1.06-lateral.x)/distanceX)) { break; }
            float r = hashCell(vec2(id,11.0*tier+side));
            float chip = hashCell(vec2(id+7.0,5.0*tier));
            float top = rise+0.069*(r-0.5);
            if (tier > 0.5 && triangle((z+3.46)/8.8) < 0.23) { continue; }
            vec3 low = vec3(baseX-0.059*chip,-0.31,z-0.5*span+0.006);
            float width = 0.38;
            if (j == 0) { width = 1.06; }
            vec3 high = vec3(baseX+width,top,z+0.5*span-0.002);
            vec3 nearP = min((low-lateral)*inverseDir,(high-lateral)*inverseDir);
            vec3 farP = max((low-lateral)*inverseDir,(high-lateral)*inverseDir);
            float d = max(nearP.x,max(nearP.y,nearP.z));
            float endT = min(farP.x,min(farP.y,farP.z));
            if (d < 0.0001 || d >= min(endT,closest.x)) { continue; }
            vec3 pos = lateral+d*forward;
            float wx = pos.x-low.x;
            float wy = top-pos.y;
            float wz = min(pos.z-low.z,high.z-pos.z);
            float rough = noise2((pos.xz+vec2(pos.y))*19.53);
            float cut = 0.007+0.047*sq(rough)+0.018*chip;
            float erosion = max(0.0,cut-min(wx+wy,min(wz+wx,wz+wy)));
            float dt = erosion / max(0.32,distanceX-rd.y);
            if (d+dt >= endT) { continue; }
            float face = 7.0;
            float rim = min(wy,wz);
            if (nearP.y == d) { face = 8.0; rim = min(wx,wz); }
            if (nearP.z == d) { face = 9.0; rim = min(wx,wy); }
            closest = vec4(d+dt,face,max(0.0,rim-cut*0.63),0.69+0.31*chip);
        }
    }
    return closest;
}

// Clip the tread against the worn arris and the broken end grain.
// A second facet bevels the lip nearest the water.
vec2 chamfer(vec2 clipT, float d, float rate) {
    vec2 span = clipT;
    if (rate>0.000001) { span.x = max(span.x,-d/rate); }
    else if (rate< -0.000001) { span.y = min(span.y,-d/rate); }
    else if (d<0.0) { span.y = -1.0; }
    return span;
}

vec4 stairs(vec3 ro, vec3 rd, float farT) {
    vec4 best = vec4(farT,0.0,0.0,1.0);
    if (rd.x<0.0001) { return best; }
    vec3 inv = (2.0*step(vec3(0.0),rd)-vec3(1.0))/max(abs(rd),vec3(0.0000001));
    for (int i = 0; i<3; i++) {
        float rank = float(i);
        float wall = 5.617+0.917*rank;
        float level = 0.567+0.381*rank;
        float start = (wall-0.041-ro.x)*inv.x;
        if (start>=best.x || ro.z+start*rd.z>47.9) { break; }
        if (rd.y< -0.00001) { start = max(start,(level+0.051-ro.y)*inv.y); }
        else if (ro.y+start*rd.y>level+0.051) { continue; }
        float len = 1.793+0.181*rank;
        float offset = 0.831*rank;
        float k = floor((ro.z+rd.z*start+offset)/len);
        for (int j = 0; j<29; j++) {
            float index = k+float(j);
            float z = index*len-offset;
            if (z>47.89 || z>ro.z+rd.z*min(best.x,(wall+1.021-ro.x)*inv.x)) { break; }
            float s = hashCell(vec2(index,rank+0.41));
            float h = hashCell(vec2(rank,index+1.71));
            vec3 low = vec3(wall+0.081*(s-0.5),-0.19,z+0.007);
            vec3 top = vec3(wall+1.021,level+0.097*(h-0.5),min(z+len-0.003,48.0));
            vec3 a = (low-ro)*inv;
            vec3 b = (top-ro)*inv;
            vec3 first = min(a,b);
            vec3 last = max(a,b);
            float nearT = max(first.x,max(first.y,first.z));
            float endT = min(last.x,min(last.y,last.z));
            if (nearT>=min(best.x,endT) || endT<=0.0) { continue; }
            vec3 foot = ro+rd*nearT;
            vec2 beds = vec2(foot.z+17.0*rank,0.21*foot.x+foot.y);
            float grit = noise2(18.1*beds);
            float damage = noise2(3.631*beds+vec2(0.731*grit));
            float chip = 0.021+0.121*sq(sq(damage))+0.017*grit+0.019*s;
            vec2 span = vec2(nearT,endT);
            span = chamfer(span,ro.x-low.x+top.y-ro.y-chip,rd.x-rd.y);
            span = chamfer(span,ro.x-low.x+0.41*(top.y-ro.y)-chip*0.673,rd.x-0.41*rd.y);
            span = chamfer(span,ro.x-low.x+ro.z-low.z-0.57*chip,rd.x+rd.z);
            span = chamfer(span,ro.x-low.x+top.z-ro.z-0.57*chip,rd.x-rd.z);
            span = chamfer(span,top.y-ro.y+ro.z-low.z-0.71*chip,rd.z-rd.y);
            span = chamfer(span,top.y-ro.y+top.z-ro.z-0.71*chip,-rd.z-rd.y);
            if (span.x<=0.0 || span.x>=min(best.x,span.y)) { continue; }
            vec3 p = ro+rd*span.x;
            float edge = min(p.z-low.z,top.z-p.z);
            float face = 7.0;
            float rim = min(top.y-p.y,edge);
            if (nearT==first.y) { face = 8.0; rim = min(p.x-low.x,edge); }
            if (nearT==first.z) { face = 9.0; rim = min(top.y-p.y,p.x-low.x); }
            if (span.x>nearT+0.00001) { face = 10.0; rim = 0.014*grit; }
            best = vec4(span.x,face,max(0.0,rim-0.71*chip),0.617+0.39*h);
            break;
        }
    }
    return best;
}

vec4 trace(vec3 ro, vec3 rd, float farT) {
    if (ro.z > 54.0) { return vec4(farT,0.0,0.0,1.0); }
    vec4 hit = masonry(ro,rd,farT);
    vec4 lip = quay(ro,rd,hit.x);
    if (lip.x < hit.x) { hit = lip; }
    vec4 stair = stairs(ro,rd,hit.x);
    if (stair.x < hit.x) { return stair; }
    return hit;
}

float filigree(vec2 q) {
    vec2 p = abs(fract(q)-vec2(0.5));
    float star = min(abs(max(p.x,p.y)-0.34),abs((p.x+p.y)*0.7071-0.34));
    float dotwork = abs(length(p)-0.186);
    return 1.0-smoothstep(0.006,0.061,min(star,dotwork));
}

vec3 chiseledStepwellStone(vec3 p, vec3 n, vec4 cut, vec4 grain, float pointing, float carving, float lip, float wet, float lit, float occlusion, float ao, float broad) {
    vec3 honeyGold = vec3(1.16, 0.72, 0.30);
    vec3 burntSienna = vec3(0.46, 0.19, 0.065);
    vec3 stone = mix(burntSienna, honeyGold, sat(0.24 + 0.68 * cut.x + 0.14 * broad));
    stone *= (0.42 + 0.52 * cut.g + 0.44 * grain.g) * (0.26 + 0.74 * pointing);
    stone *= (1.0 - 0.68 * carving + 0.64 * lip) * (1.0 - 0.46 * wet);
    vec3 coolShadowAmb = mix(vec3(0.11, 0.14, 0.21), vec3(0.52, 0.29, 0.13), 0.26 + 0.34 * broad);
    vec3 emeraldWaterBounce = vec3(0.04, 0.26, 0.22) * exp(-0.55 * max(0.0, p.y)) * (0.65 + 0.35 * sat(-n.y + 0.4));
    vec3 directSun = vec3(5.85, 2.95, 0.92) * lit * occlusion * ao;
    float shadowAO = 0.12 + 0.88 * smoothstep(0.0, 1.12, ao);
    vec3 col = stone * ((coolShadowAmb + emeraldWaterBounce) * shadowAO + directSun);
    col += vec3(1.15, 0.74, 0.30) * (0.22 + 0.65 * wet) * sq(grain.z) * ao * (0.4 + 0.6 * lit);
    return col;
}
vec3 backlitSilkBanner(float id, float u, float v, float fold, float thread, float side) {
    vec3 deepCrimson = vec3(0.311, 0.001, 0.0031);
    vec3 saffronSilk = vec3(0.631, 0.009, 0.002);
    vec3 dye = mix(deepCrimson, saffronSilk, smoothstep(0.25, 0.88, id));
    float clothFold = sat(0.45 + 0.55 * cos(fold) + 0.22 * cos(2.8 * fold));
    float weave = 0.72 + 0.38 * noise2(vec2(52.0 * u, 144.0 * v));
    float sunSide = 0.36 + 0.84 * step(side, 0.0);
    vec3 col = dye * (0.16 + 1.65 * sq(clothFold)) * weave * sunSide;
    col += vec3(0.613, 0.037, 0.002) * pow(1.0 - clothFold, 1.8) * sunSide * 0.42;
    col += vec3(0.79, 0.213, 0.019) * sq(thread) * sq(v) * sunSide * 0.68;
    return col;
}

// Quartz sand and iron run through the riser and tread continuously.
vec3 coping(vec3 p, vec3 rd, float face, float rim, float exposed, float dist) {
    vec2 q = vec2(0.97*p.z+0.31*p.y-0.17*p.x,0.91*p.x+0.97*p.y+0.379*p.z);
    float along = dot(p,vec3(0.137,0.73,0.113));
    vec4 block = stoneAt(0.157*q+vec2(0.43*exposed));
    vec4 grit = stoneAt(0.37*q+vec2(0.031*block.g));
    float facing = abs(rd.x);
    if (face==8.0) { facing = abs(rd.y); }
    float cone = dist/(max(0.069,facing)*min(resolution.y,resolution.x*1.33));
    float keep = 1.0-smoothstep(0.0057,0.041,cone);
    grit = mix(vec4(0.511,0.517,0.5,0.051),grit,0.231+0.769*keep);
    block = mix(vec4(0.511,0.517,0.5,0.051),block,0.571+0.429*keep);
    float pore = smoothstep(0.27,0.451,grit.g-0.073*block.a+0.053*block.z);
    float broken = 1.0-0.31*grit.a-0.51*block.a;
    float beds = noise2(vec2(1.43*p.z,along*51.0+0.93*block.y));
    float damage = sat(0.79*block.x+0.47*block.g+0.117*beds-0.31);
    vec3 stone = mix(vec3(0.233,0.078,0.031),vec3(0.931,0.49,0.197),damage);
    float wet = 1.0-smoothstep(0.147,0.331,p.y+0.12*(block.x-0.5));
    float upward = 0.0;
    if (face==8.0) { upward = 1.0; }
    if (face==10.0) { upward = 0.417; }
    float n = sat(upward+0.43*(block.z-0.5)+0.431*(grit.y-0.5));
    float slope = 0.279+1.179*n;
    float shade = smoothstep(0.0,0.237,fract((p.y-0.133)/0.381));
    float ao = mix(0.31+0.69*shade,1.0,upward);
    float lip = exp(-16.71*rim);
    float grain = 0.811+0.317*grit.z;
    vec3 col = stone*(0.49+0.63*pore)*(0.471+0.81*block.g)*grain*broken;
    col *= ao*exposed*(0.197+0.719*slope+0.117*lip)*(1.0-0.47*wet);
    float toe = step(0.11,p.y)*step(p.y,0.23);
    float glint = pow(sat(grit.y+0.21*block.z),7.0)*smoothstep(0.117,0.491,grit.x);
    col += vec3(1.731,0.981,0.431)*glint*(0.217*lip+0.471*wet+0.317*n);
    col += vec3(0.051,0.083,0.091)*wet*sq(1.0-abs(rd.y))*(0.35+0.53*glint+0.11*toe);
    float weathering = noise2(q*1.19+vec2(0.37*block.y));
    float cutEdge = smoothstep(0.019,0.137,abs(weathering-0.51+0.097*grit.g));
    col *= 0.651+0.237*cutEdge+0.217*weathering;
    col += vec3(0.971,0.531,0.231)*slope*lip*sq(0.17+block.x);
    return col;
}

vec3 carved(vec3 p, vec3 rd, vec4 hit, float t) {
    float m = hit.y;
    if (m>6.0) { return coping(p,rd,m,hit.z,hit.w,hit.x); }
    if (m==4.0) {
        vec4 rock = stoneAt(vec2(p.z+p.x*0.71,p.y-p.x*0.37)*0.251);
        float shade = smoothstep(0.0,0.69,hit.z);
        float edge = exp(-11.0*hit.z);
        float daylight = 0.191+0.83*hit.w+0.49*rock.y-0.137*rock.w;
        return mix(vec3(0.173,0.053,0.009),vec3(0.057,0.017,0.011),shade)*daylight*(0.611+0.17*edge);
    }
    vec3 n = vec3(-(2.0*step(0.0,p.x)-1.0),0.0,0.0);
    vec2 q = p.zy;
    if (m == 2.0) { q = p.xz; n = vec3(0.0,1.0,0.0); }
    if (m == 3.0 || m == 6.0) { q = p.xy; n = vec3(0.0,0.0,-1.0); }

    float bank = floor((abs(p.x)-5.87)/1.27);
    if (p.x>0.0) { bank = floor((p.x-8.377)/0.437); }
    float side = (2.0*step(0.0,p.x)-1.0);
    float footprint = hit.x/(max(0.16,abs(dot(n,rd)))*resolution.y);
    vec2 brick = q*vec2(1.61,3.125);
    brick.x += 0.47*floor(brick.y)+0.11*bank;
    vec2 cell = floor(brick);
    float id = hashCell(cell);
    vec4 cut = stoneAt(0.116*q+vec2(0.64*id));
    float fade = smoothstep(0.004,0.059,footprint);
    vec4 grainTap = stoneAt(0.37*q+vec2(cut.g*0.009));
    grainTap = mix(grainTap,vec4(0.51,0.51,0.50,0.031),0.71*fade);
    cut = mix(cut,vec4(0.49,0.51,0.50,0.031),0.54*smoothstep(0.016,0.15,footprint));
    vec2 bevel = (vec2(0.5)-abs(fract(brick)-vec2(0.5)))*vec2(0.621,0.32);
    float crack = min(bevel.x,bevel.y)+0.029*(cut.g-0.5);
    float edge = min(crack,hit.z+0.046*(grainTap.x-0.61));
    float blur = min(0.041,footprint*0.57);
    float pointing = smoothstep(-0.004-blur,0.018+blur,edge);
    pointing = mix(pointing,0.91,0.44*fade);
    float wet = 1.0-smoothstep(0.19,0.58,p.y-0.11*cut.g);
    float chipped = 1.0-smoothstep(0.007,0.036,hit.z+0.041*(grainTap.y-0.49));
    float broad = stoneAt(q*0.032).x;
    float carving = 0.0;
    float lip = 0.0;
    float ao = hit.w;
    if (m == 6.0) {
        float ring = arch(vec2(p.x,p.y-9.36),4.64);
        float border = min(6.86-abs(p.x),19.99-p.y);
        float channel = min(ring,border);
        vec2 cellUV = vec2(1.071*q.x,0.891*q.y)+vec2(0.5,0.13);
        vec2 frame = abs(fract(cellUV)-vec2(0.5));
        float groove = max(frame.x,frame.y)+0.071*(cut.y-0.5);
        float rosette = filigree(cellUV);
        float panel = smoothstep(0.19,0.39,channel);
        carving = panel*(0.67*rosette+0.237*smoothstep(0.33,0.49,groove));
        lip = 0.737*exp(-33.0*abs(groove-0.417))*panel+0.913*exp(-19.0*abs(channel-0.14));
        if (border < -0.09) { lip = 0.0; carving = 0.0; }
    }
    if (m == 1.0 || m == 5.0) {
        float rise = p.y-0.189-3.84*bank;
        float band = abs(fract((p.y-0.16)/3.84+0.5)-0.5);
        float arc = arch(vec2(8.8*(fract((p.z+4.4*bank)/8.8+0.5)-0.5),rise-1.41),0.96);
        if (m == 5.0) { arc = arch(vec2(5.13*(fract(p.z/5.13+0.5)-0.5),p.y-14.03),1.66); }
        lip = 0.86*exp(-54.0*abs(band-0.061))+exp(-24.0*abs(arc-0.079));
        float belt = max(1.0-smoothstep(0.035,0.069,band),1.0-smoothstep(0.27,0.34,abs(arc)));
        carving = belt*filigree(q*3.15);
    }
    float warmth = 0.19+0.71*cut.x+0.13*id;
    vec3 limestone = mix(vec3(0.41,0.18,0.061),vec3(1.01,0.67,0.34),warmth);
    limestone *= (0.37+0.56*cut.g+0.47*grainTap.g+0.31*id)*(0.36+0.64*pointing);
    limestone *= (1.0-0.44*cut.a)*(1.0-0.23*grainTap.a)*(1.0-0.62*carving+0.51*lip);
    limestone *= 1.0-0.48*wet;
    float pore = smoothstep(0.22,0.43,grainTap.g+0.12*cut.b);
    limestone *= 0.27+0.73*pore;
    vec3 light = normalize(vec3(0.793,0.601,0.771));
    float scatter = 0.42*(cut.y-0.5)+0.31*(grainTap.z-0.5);
    vec3 normal = normalize(n+vec3(scatter,0.49*chipped+0.47*(grainTap.g-0.47),-0.47*(cut.b-0.5)));
    float lit = sat(dot(normal,light));
    float occlusion = 1.0;
    if (p.x < -5.0 && p.z < 47.0) {
        float d = (9.72-p.x)/light.x;
        vec3 projected = p+light*d;
        float opening = arch(vec2(5.13*(fract(projected.z/5.13+0.5)-0.5),projected.y-14.03),1.72);
        occlusion = max(smoothstep(17.21,17.86,projected.y),1.0-smoothstep(-0.035,0.28,opening));
        occlusion *= 1.0-smoothstep(43.0,51.0,projected.z);
        occlusion = 0.057+1.19*occlusion;
    }
    if (p.x > 0.0 && p.z < 47.0) {
        occlusion = 0.08+0.79*smoothstep(10.9,14.8,p.y);
    }
    if (m == 6.0) { lit = 0.034+0.11*chipped+0.057*lip; }
    vec3 ambient = mix(vec3(0.122,0.174,0.247),vec3(0.71,0.41,0.186),0.18+0.29*broad);
    ambient += vec3(0.021,0.13,0.116)*exp(-0.63*p.y)*(0.56+0.44*sin(p.z*6.11+3.0*t));
    float tread = 0.0;
    if (m == 1.0 && bank >= 0.0) {
        float head = stepHeight(p.z,bank)-p.y;
        tread = 1.0-smoothstep(0.41,0.47,head);
        float gap = abs(0.49-head);
        limestone *= 0.43+0.57*smoothstep(0.013,0.064,gap);
        limestone *= 0.77+0.27*tread;
        occlusion *= 0.081+0.91*smoothstep(0.37,1.39,head)+0.84*tread;
    }
    if (m == 2.0) {
        occlusion = mix(0.47,0.87,step(p.x,0.0));
        limestone += vec3(0.074,0.017,0.004)*wet;
    }
    if (m == 6.0) {
        float radius = arch(vec2(p.x,p.y-9.36),4.64);
        float frame = min(6.86-abs(p.x),19.99-p.y);
        float ring = min(radius,frame);
        float edgeLight = exp(-sq((ring-0.31)*15.0));
        limestone *= (0.731+0.69*id)*(0.619+0.711*cut.g);
        limestone *= 1.0-0.851*carving+0.71*lip;
        limestone += vec3(1.17,0.617,0.171)*edgeLight;
    }
    if (m == 1.0 && p.x > 0.0) {
        float inlay = abs(fract((p.y+0.14)/3.84)-0.5);
        float motif = filigree(q*2.91);
        float band = 1.0-smoothstep(0.051,0.064,inlay);
        float strip = 1.0-smoothstep(0.002,0.006,abs(inlay-0.073));
        limestone *= 1.0-0.54*band*motif+0.98*strip;
        limestone += vec3(0.03,0.021,0.017)*strip;
    }
    float shadow = 0.116+0.884*smoothstep(0.0,1.16,ao);
    vec3 color = limestone*(ambient*shadow+vec3(5.49,2.63,0.83)*lit*occlusion*ao);
    color += vec3(0.91,0.57,0.21)*(0.18+wet)*sq(chipped)*sq(grainTap.z)*ao;
    color *= (0.73+0.41*grainTap.z)*(0.71+0.61*broad);
    vec3 pores = chiseledStepwellStone(p,normal,cut,grainTap,pointing,carving,lip,wet,lit,occlusion,ao,broad);
    float mass = smoothstep(0.0,0.16,hit.z+0.031*(grainTap.b-0.5));
    float grain = (cut.b-0.5)+0.57*(grainTap.z-0.5);
    float pit = sq(cut.a)+0.61*grainTap.a;
    float guide = 0.81+0.41*id-0.37*pit;
    color = mix(color,pores*guide,0.41*(1.0));
    float crumb = 1.0-smoothstep(0.017,0.081,hit.z+0.057*(grainTap.y-0.61));
    float wall = step(m,5.1);
    if (m==6.0) {
        float frame = arch(vec2(p.x,p.y-9.36),4.64);
        float miter = smoothstep(0.031,0.417,abs(frame))*smoothstep(0.0,0.83,lip);
        color *= 0.57+0.63*pointing+0.271*carving;
        color += vec3(0.371,0.191,0.053)*miter*cut.y*ao;
    }
    float tip = smoothstep(0.267,0.631,n.y+chipped*0.913);
    color += vec3(0.871,0.39,0.097)*wall*tip*ao*mix(0.37,1.0,step(p.x,0.0))*(0.223+0.619*crumb+0.37*grain);
    color *= (0.69+0.43*mass)*(0.861+0.54*grain*(1.0-0.59*fade));
    return max(vec3(0.00001),color);
}

vec3 sun() { return normalize(vec3(-0.076,0.189+0.068*sunlight,1.0)); }
vec3 desert(vec3 eye, vec3 ray, float t) {
    float r = length(ray-sun());
    vec2 q = ray.xy/ray.z;
    vec3 sky = mix(vec3(4.11,2.17,0.78),vec3(0.97,0.53,0.27),smoothstep(0.13,0.81,q.y));
    sky += vec3(1.81,1.14,0.76)*exp(-4.1*r);
    sky += vec3(4.67,4.63,3.18)*exp(-73.0*max(0.0,r-0.017));
    if (q.y < 0.18) {
        for (int j = 0; j < 5; j++) {
            float k = float(j);
            float x = eye.x+q.x*(186.0-27.0*k-eye.z);
            float y = 0.116-0.020*k+0.013*sin(x*0.19+4.74*k)+0.009*cos(0.43*x);
            if (q.y < y) {
                sky = mix(vec3(3.33,1.54,0.41),vec3(0.47,0.16,0.031),k*0.21);
                sky *= 0.71+0.41*sat(0.6+0.41*sin(x*0.19)+0.21*cos(0.43*x));
            }
        }
        for (int j = 0; j < 5; j++) {
            float k = float(j);
            float seed = hashCell(vec2(k,8.32));
            float x = -6.3+k*2.91+1.26*seed;
            float z = 62.0+k*1.01;
            vec2 uv = eye.xy+q*(z-eye.z)-vec2(x,2.61);
            float h = 2.19+2.41*seed;
            float dx = uv.x+0.071*uv.y*uv.y/h;
            float leaf = 0.0;
            if (abs(dx) < 0.091 && uv.y < h && uv.y > -0.43) { leaf = 1.0; }
            vec2 p = vec2(uv.x+0.071*h,uv.y-h);
            for (int i = 0; i < 11; i++) {
                vec2 f = turn(p,-float(i)*0.36-0.19*k+0.056*sin(2.0*t+k+float(i)));
                float y = f.y+0.53*f.x*f.x;
                if (f.x > 0.0 && f.x < 0.91+0.32*seed && abs(y) < 0.056+0.23*sin(f.x*2.5)*noise2(f*31.0)) { leaf = 1.0; }
            }
            sky = mix(sky,vec3(0.45,0.18,0.053),leaf);
        }
    }
    if (q.y > 0.31) {
        for (int i = 0; i < 6; i++) {
            float fi = float(i);
            float a = hashCell(vec2(61.0,fi));
            vec2 v = q-vec2(-0.41+0.034*fi+0.24*cos(t),0.423+0.047*a+0.038*sin(t+fi*0.43));
            v.x += 0.016*a;
            float chord = abs(v.x)/0.0061;
            if (chord < 1.0) {
                float wing = 0.0019*sin(chord*3.11)+0.0041*sin(7.0*t+fi*0.39)*chord;
                sky *= 0.001+0.999*smoothstep(0.00096,0.0024,abs(v.y-wing));
            }
        }
    }
    return sky;
}

vec3 haze(vec3 eye, vec3 ray, float d, vec3 col, float t) {
    float pulse = fbm(vec2(8.1*ray.x,17.4*ray.y)+vec2(1.11*sin(t),0.67*cos(t)));
    float spray = exp(-7.4*abs(ray.y))*pulse;
    float flare = exp(-7.91*length(ray-sun()));
    float amount = (0.17+veil)*(0.0017+0.031*spray*spray+0.0023*flare)*d;
    vec3 warm = vec3(1.81,0.71,0.15)*(0.31+0.36*pulse+0.91*flare);
    vec3 color = mix(col,warm,1.0-exp(-amount));
    color += vec3(1.17,0.47,0.11)*sq(flare)*smoothstep(0.3,16.0,d)*(0.11+0.31*veil);
    // Project the sight line onto the left gallery. Intersect the
    // projected ray with sunlit openings before integrating dust.
    vec2 fromEye = vec2(eye.z+0.671*(eye.x+9.72),eye.y+0.903*(eye.x+9.72));
    vec2 delta = vec2(ray.z+0.671*ray.x,ray.y+0.903*ray.x);
    vec2 slope = delta*vec2(0.843,0.593);
    float inv = 1.0/max(0.000001,dot(slope,slope));
    float shafts = 0.0;
    for (int j = 0; j<5; j++) {
        float k = float(j);
        vec2 center = vec2(5.13*(4.0+k),14.03);
        vec2 offset = (fromEye-center)*vec2(0.843,0.593);
        float mid = -dot(offset,slope)*inv;
        vec2 across = offset+mid*slope;
        float radius = 0.513-dot(across,across);
        if (radius<=0.0) { continue; }
        float halfT = sqrt(inv*radius);
        float start = max(0.0,mid-halfT);
        float endT = min(d,mid+halfT);
        if (start>=endT) { continue; }
        vec3 p = eye+0.5*(start+endT)*ray;
        float density = noise2(p.xz*0.49+p.y*vec2(0.41,0.23)+vec2(sin(t),cos(t)));
        float air = exp(-0.083*abs(p.x+3.71))*smoothstep(0.43,2.79,p.y);
        float top = 1.0-smoothstep(6.7,9.61,p.y);
        float gate = (1.0-smoothstep(0.13,0.841,ray.y))*smoothstep(0.0,2.31,d-endT+0.11);
        air *= top*gate;
        float light = sat(0.69+0.61*sin(k*1.731+0.571));
        shafts += (endT-start)*radius*light*air*(0.331+sq(density));
    }
    color += vec3(1.93,0.83,0.219)*shafts*(0.23+veil)*0.141;
    float mist = smoothstep(10.0,37.0,d)*(0.19+0.793*pulse);
    color += vec3(1.32,0.57,0.133)*veil*mist*exp(-sq((ray.y-0.019)*19.47));
    return color;
}

// Each cloth is parameterized by distance from its header and by drop.
// Follow the wind-displaced sheet along the eye ray before testing the hem.
vec4 linen(vec3 ro, vec3 rd, float farT, float t) {
    vec4 result = vec4(0.0,0.0,0.0,farT);
    if (rd.y <= 0.0) { return result; }
    for (int i = 0; i < 10; i++) {
        float k = floor(float(i)*0.5);
        float side = 1.0-4.0*fract(float(i)*0.5);
        float z = 18.91+6.711*k+1.97*side;
        if (k>3.5 || (side>0.0 && k<1.5)) { continue; }
        float dist = (z-ro.z)/rd.z;
        if (dist < 0.0 || dist > result.w+1.06) { continue; }
        float id = hashCell(vec2(k,side));
        float width = 2.019+1.611*id;
        vec3 header = ro+rd*dist;
        if (side*header.x < -1.0 || header.y < 1.0 || header.y > 18.0) { continue; }
        float end = 9.91-side*header.x;
        float bar = abs(header.y-13.97);
        if (end > -0.13 && end < width+0.42 && bar < 0.059 && dist < result.a) {
            result = vec4(vec3(0.117,0.043,0.004)*(0.41+1.91*step(0.0,header.y-13.97)),dist);
        }
        if (length(vec2(end-width-0.41,bar)) < 0.122 && dist < result.a) {
            result = vec4(0.41,0.17,0.013,dist);
        }
        float amp = wind*(0.54+0.46*id);
        float u = 0.0;
        float v = 0.0;
        float fold = 0.0;
        for (int j = 0; j < 4; j++) {
            vec3 p = ro+rd*dist;
            v = (13.97-p.y)/(7.38+2.11*id);
            float stream = amp*(0.61*sin(6.41*v-2.0*t+id*8.0)+0.51*sin(8.14*v-t+k));
            u = (9.71-side*p.x-v*(1.91+1.141*stream))/width;
            fold = u*(5.31+4.71*id)+2.71*stream+1.19*sin(v*7.4+u*3.1+k-2.0*t)+0.41*cos(6.11*v+t+id);
            float wave = v*amp*(1.41+0.72*sin(6.14*v+u*0.81-t+k));
            dist = (z+smoothstep(0.0,0.23,v)*(0.109*sin(fold)+0.026*sin(2.91*fold))+wave-ro.z)/rd.z;
        }
        if (u < 0.0 || u > 1.0 || v < -0.006 || v > 1.13 || dist > result.w) { continue; }
        float thread = noise2(vec2(u*121.0,id));
        float hem = 0.599+0.151*u+0.113*sin(1.04*k+u*1.73)+0.051*thread+0.029*sin(21.0*u);
        if (v > hem || (thread < 0.071 && v > hem-0.083)) { continue; }
        vec3 col = backlitSilkBanner(id,u,v,fold,thread,side);
        float braid = 1.0-smoothstep(0.002,0.009,abs(min(u,1.0-u)-0.031));
        float tassel = smoothstep(0.49,0.73,v+0.08*thread);
        col *= 0.17+0.53*smoothstep(0.0,0.39,v);
        col += vec3(0.51,0.159,0.019)*(0.071+0.81*thread)*(braid+0.57*tassel);
        if (v < 0.012) { col = vec3(0.12,0.033,0.003); }
        result = vec4(col,dist);
    }
    return result;
}

vec4 waterAt(vec2 uv) {
    vec2 texel = fract(uv*0.125)*512.0-vec2(0.5);
    ivec2 c = ivec2(floor(texel));
    vec2 f = fract(texel);
    ivec2 p = ivec2(fract((vec2(c)+vec2(0.5))/512.0)*512.0);
    ivec2 h = ivec2(fract((vec2(c)+vec2(1.5))/512.0)*512.0);
    vec4 a = mix(texelFetch(wavesTex,p,0),texelFetch(wavesTex,ivec2(h.x,p.y),0),f.x);
    vec4 b = mix(texelFetch(wavesTex,ivec2(p.x,h.y),0),texelFetch(wavesTex,h,0),f.x);
    return mix(a,b,f.y);
}

// Track the displaced surface along the camera ray. Reduce the
// displacement at grazing angles where an entire wave fits a pixel.
float waterDepth(vec3 ro, vec3 rd) {
    if (rd.y>=-0.001) { return 110.0; }
    float dist = (0.01-ro.y)/rd.y;
    float power = smoothstep(0.083,0.247,-rd.y);
    if (power==0.0) { return dist; }
    for (int j = 0; j<4; j++) {
        float wave = waterAt(ro.xz+rd.xz*dist).x;
        dist = (0.01+power*wave-ro.y)/rd.y;
    }
    return dist;
}

vec3 emeraldPool(vec3 pos, vec3 rd, vec3 n, vec3 lightRefl, vec3 bounce, float a, float b) {
    vec3 below = refract(rd, n, 0.75);
    vec2 bed = pos.xz + below.xz * (1.75 / max(0.18, abs(below.y)));
    float silt = stoneAt(0.151*bed).g;
        vec2 refracted = bed+vec2(0.157*a,0.131*b);
    vec4 atBed = waterAt(refracted);
    vec2 origin = refracted-0.607*atBed.yz;
    vec4 folds = waterAt(origin);
    float causticNet = 0.49*atBed.w+0.71*folds.w;
    float causticCore = sq(causticNet);
    float nearMask = 1.0-smoothstep(3.71,9.17,length(pos-camera()));
    nearMask *= (1.0-smoothstep(3.21,5.1,abs(bed.x)))*(0.37+0.63*sunlight);
    vec3 emeraldBody = mix(vec3(0.001, 0.043, 0.051), vec3(0.001, 0.211, 0.151), sat(0.28 + 1.45 * sq(silt)));
    vec3 goldenCaustic = vec3(0.111, 2.71, 0.73) * causticNet + vec3(0.79, 2.11, 0.27) * causticCore;
    vec3 pool = emeraldBody + goldenCaustic * (0.37 + 0.719 * silt) * nearMask;
    float fres = mix(0.021, 0.83, pow(1.0 - sat(-dot(rd, n)), 5.71));
    vec3 water = mix(pool, lightRefl, fres);
    float sunSpec = exp(-72.0 * length(bounce - sun()));
    float sunRibbon = exp(-sq((bounce.x + 0.06) * 14.0)) * exp(-abs(bounce.y - 0.16) * 9.0);
    return water + vec3(5.4, 3.1, 0.92) * sunSpec + vec3(1.45, 0.88, 0.32) * sunRibbon * 0.45;
}

vec3 basin(vec3 pos, vec3 rd, float t) {
    vec2 flow = vec2(sin(t),cos(t));
    vec2 x = pos.xz*vec2(3.91,9.71);
    float a = noise2(x+flow*1.29);
    float b = noise2(1.21*x-flow*2.4+vec2(0.79*a));
    float wave = 0.16*sin(36.0*pos.z+3.1*a+4.0*t)+0.63*b+0.21*a;
    vec2 slopes = waterAt(pos.xz).yz;
    float gloss = 1.0-0.59*smoothstep(6.0,31.0,length(pos-camera()));
    vec3 n = normalize(vec3(-slopes.x+0.039*(a-0.5)*ripples,1.0,-slopes.y+(wave-0.44)*0.141*ripples)*vec3(gloss,1.0,gloss));
    vec3 bounce = reflect(rd,n);
    bounce = normalize(vec3(bounce.x,max(0.004,bounce.y),max(0.021,bounce.z)));
    vec3 ro = pos+vec3(0.0,0.002,0.0);
    vec4 h = trace(ro,bounce,109.0);
    vec3 light = vec3(0.0);
    if (h.y > 0.5) { light = carved(ro+bounce*h.x,bounce,h,t); }
    else { light = desert(ro,bounce,t); }
    vec4 reflectedCloth = linen(ro,bounce,h.x,t);
    if (reflectedCloth.a < h.x) { light = reflectedCloth.rgb; h.x = reflectedCloth.a; }
    light = haze(ro,bounce,min(h.x,46.0),light,t);
    return emeraldPool(pos,rd,n,light,bounce,a,b);
}
vec4 draw(vec2 uv) {
    float t = 6.28318530718*fract(time);
    vec3 eye = camera();
    vec3 rd = viewRay(uv);
    float waterT = waterDepth(eye,rd);
    vec4 h = trace(eye,rd,min(109.0,waterT));
    vec3 p = eye+rd*h.x;
    vec3 color = vec3(0.0);
    if (h.y > 0.5) { color = carved(p,rd,h,t); }
    else if (waterT < 109.0 && p.z < 54.0) {
        // Resolve glints over the footprint of each water pixel. Sample each
        // reflected ray at its own intersection, without accumulating old frames.
        for (int i = 0; i < 3; i++) {
            vec2 tap = turn(vec2(0.36,0.097),2.0943951*float(i));
            vec3 ray = viewRay(uv+tap/resolution);
            float d = waterDepth(eye,ray);
            color += basin(eye+ray*d,ray,t)/3.0;
        }
        if (p.z > 46.0) {
            float shore = smoothstep(46.0,54.0,p.z);
            color = mix(color,desert(eye,rd,t),shore);
            h.x = mix(h.x,109.0,shore);
        }
    }
    else { color = desert(eye,rd,t); }
    vec4 cloth = linen(eye,rd,h.x,t);
    if (cloth.a < h.x) { color = cloth.rgb; h.x = cloth.a; }
    color = haze(eye,rd,min(h.x,47.0),color,t);
    return vec4(color,h.x);
}

void main() { fragColor = draw(v_texCoord); }
