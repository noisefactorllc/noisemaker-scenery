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
uniform float motes;
uniform float focus;
uniform float breath;
uniform float curl;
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

float spine(float z) {
    return 1.831*sin(0.291*z)+0.093*z+8.691*smoothstep(13.0,29.0,z);
}
float scaleAt(float z) {
    return 1.0-0.842*smoothstep(11.0,27.0,z);
}
float crest(float z) {
    return 0.251*sin(z*0.631)+0.049*z+1.137*smoothstep(16.0,22.0,z)-1.31*smoothstep(22.0,26.3,z);
}

// Endpoints of a continuous horn, with short avulsed ribs to starboard.
vec4 joint(float z, float side, float seed, float u, float row) {
    float sweep = 1.797+0.41*seed;
    float reach = 2.37+0.291*seed+0.23*sin(row+breath*2.4);
    float lengthScale = 0.859+0.109*seed+0.059*sin(row*4.311);
    if (side>0.0) { lengthScale = mix(0.069+0.211*seed,0.691,smoothstep(0.621,0.929,seed)*smoothstep(0.0,2.0,row)); }
    float v = u*lengthScale;
    float angle = v*sweep+0.43*curl*v*v-0.53;
    float span = 1.591+reach*(cos(angle)-0.862);
    float y = crest(z)+0.221+0.947*reach*(0.498+sin(angle));
    float r = (0.161+0.113*seed)*pow(max(0.0,1.0-v),0.831)+0.259*exp(-v*13.3);
    r *= mix(1.0,0.31,smoothstep(0.71,1.0,u));
    r *= 0.923+0.109*noise2(vec2(v*11.3,row));
    if (side>0.0) { r *= (0.517+0.301*seed);
        span += (0.297*seed-0.471)*smoothstep(0.19,1.0,u);
        y -= 0.341*seed*u*u; }
    float flex = 0.081*sin(8.9*v+row);
    float size = scaleAt(z);
    return vec4(spine(z)+side*(span+flex)*size,mix(crest(z),y,size),z+(0.58*v+0.137*seed)*size,max(0.009,r*size));
}

vec4 draw(vec2 pixel) {
    float idx = floor(pixel.y);
    float row = floor(idx/26.0);
    float left = 18.0-3.0*step(5.0,row);
    float j = idx-26.0*row;
    float g = row*2.0;
    float steps = left-4.0;
    if (j>=left) {
        g += 1.0;
        j -= left;
        steps = 22.0-left;
    }
    float seed = hashCell(vec2(g,17.0));
    float side = 4.0*fract(g*0.5)-1.0;
    float z = 2.569+row*1.663+0.213*sin(1.92*row);
    vec4 a = joint(z,side,seed,j/steps,row);
    vec4 b = joint(z,side,seed,(j+1.0)/steps,row);
    if (j==steps) {
        a = vec4(spine(z)+side*0.511*scaleAt(z),crest(z)+0.073*scaleAt(z),z,0.196*scaleAt(z));
        b = joint(z,side,seed,0.0,row);
    }
    if (j>steps) {
        float r = hashCell(vec2(g,j));
        float u = (2.0+2.0*(j-steps-1.0))/9.0;
        if (side>0.0) { u = 0.543+0.287*r+0.043*(j-steps-1.0); }
        a = joint(z,side,seed,u,row);
        vec4 k = joint(z,side,seed,u+0.083,row);
        vec3 da = normalize(k.xyz-a.xyz);
        float hook = (0.139+r*0.429)*scaleAt(z);
        vec3 delta = da*(hook*0.813)+vec3(-side*(0.113+0.231*r),0.077,hook*(1.461*r-0.737));
        if (side<0.0) { delta = vec3(-0.39*hook,-0.97*hook,hook*0.73); }
        b = vec4(a.xyz+delta,0.009);
        a.w *= 0.481;
        if (side>0.0) {
            float shard = hashCell(vec2(g*7.11,j));
            vec3 splinter = da*(0.217+0.379*shard);
            splinter += vec3(-0.13*shard+0.042*r,0.249*(seed-0.471),0.151*(j-steps-2.0));
            b = vec4(a.xyz+splinter*scaleAt(z),0.009+0.017*r);
        }
    }
    // The distant end lifts clear of the clouds. Give it an underside,
    // with vertebrae that narrow and overlap as the path turns away.
    if (j==steps+3.0 && side>0.0 && row>=5.0) {
        float end = 2.569+(row+1.0)*1.663+0.213*sin(1.92*(row+1.0));
        a = vec4(spine(z),crest(z)-0.237*scaleAt(z),z,0.363*scaleAt(z));
        b = vec4(spine(end),crest(end)-0.183*scaleAt(end),end,0.291*scaleAt(end));
    }
    if (j==steps+3.0 && side<0.0 && row>6.0) {
        float mid = z+0.84;
        a = vec4(spine(mid),crest(mid),mid,0.361*scaleAt(mid));
        b = joint(mid,side,seed,0.37,row);
    }
    float len = max(0.00001,length(b.xyz-a.xyz));
    vec3 axis = (b.xyz-a.xyz)/len;
    b.w = clamp(b.w,a.w-0.78*len,a.w+0.78*len);
    if (pixel.x<1.0) { return a; }
    if (pixel.x<2.0) { return b; }
    // The sign reserves a shared endcap for its adjacent segment.
    if (pixel.x<3.0) {
        float signedLength = len;
        if (j==steps || (j<steps-1.0 && (a.w-b.w)<0.77998*len)) { signedLength = -len; }
        return vec4(axis,signedLength);
    }
    // Carry arc length across the joins for fiber-aligned striations.
    float arc = 0.0;
    if (j<steps) {
        for (int h = 0; h<14; h++) {
            if (float(h)>=j) { break; }
            vec4 l = joint(z,side,seed,float(h)/steps,row);
            vec4 r = joint(z,side,seed,(float(h)+1.0)/steps,row);
            arc += length(l.xyz-r.xyz);
        }
    }
    return vec4((a.w-b.w)/len,seed,arc,step(steps,j));
}

void main() { fragColor = draw(gl_FragCoord.xy); }
