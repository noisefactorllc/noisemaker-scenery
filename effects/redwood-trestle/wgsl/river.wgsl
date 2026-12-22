// SPDX-FileCopyrightText: 2026 Noise Factor LLC
// SPDX-License-Identifier: MIT

struct Uniforms {
    resolution: vec2f,
    time: f32,
    travel: f32,
    drift: f32,
    altitude: f32,
    sunbeams: f32,
    mist: f32,
    foliage: f32,
    water: f32,
    warmth: f32,
}
@group(0) @binding(0) var<uniform> uniforms: Uniforms;
@group(0) @binding(1) var landTex: texture_2d<f32>;
@group(0) @binding(2) var peakTex: texture_2d<f32>;
@group(0) @binding(3) var rangeTex: texture_2d<f32>;

const TAU: f32 = 6.28318530718;
const PERIOD_Z: f32 = 24.0;

fn sat(x: f32) -> f32 { return clamp(x, 0.0, 1.0); }

// Gently meandering coastal redwood ravine creek centerline.
fn creekCenterX(pzLin: f32) -> f32 {
    var a: f32 = pzLin * (TAU / PERIOD_Z);
    return 0.72 * sin(a) - 0.28 * cos(2.0 * a + 0.6);
}

// Skip empty tiles. Within a cell the height along the ray is quadratic
// because the same bilinear floor is used for contact and shading.
fn terrain(eye: vec3f, ray: vec3f, limit: f32, layer: i32) -> f32 {
    var gridOrigin: vec2f = eye.xz*32.0+vec2f(255.5,-0.5);
    var velocity: vec2f = ray.xz*32.0;
    var dir: vec2f = step(vec2f(0.0),velocity);
    var inv: vec2f = (dir*2.0-vec2f(1.0))/max(abs(velocity),vec2f(0.0000001));
    if (gridOrigin.x<0.001 || gridOrigin.x>510.999) { return 180.0; }
    var span: f32 = min(limit,(mix(0.001,510.999,dir.x)-gridOrigin.x)*inv.x);
    var a: f32 = 0.0;
    var slope: vec2f = ray.xy/max(0.00001,ray.z);
    var tileId: vec2i = vec2i(floor(slope*vec2f(120.0,128.0)+vec2f(192.0,128.0)));
    if (ray.z>0.0 && tileId.x>=0 && tileId.x<384 && tileId.y>=0 && tileId.y<256) {
        var startAt: vec4f = textureLoad(rangeTex,vec2i(tileId.x,tileId.y/4),0);
        a = max(0.0,startAt[tileId.y%4]/ray.z-0.00012);
    }
    if (layer==1 && eye.y>0.014) {
        if (ray.y>=0.0) { return 180.0; }
        a = max(a,(0.014-eye.y)/ray.y);
    }
    var coarseTo: f32 = 0.0;
    var checkTo: f32 = 0.0;
    for (var k: i32 = 0; k<1650; k++) {
        if (a>=span) { break; }
        var h: f32 = eye.y+ray.y*a;
        if (ray.y>0.0 && h>7.71) { break; }
        var g: vec2f = gridOrigin+velocity*(a+0.000026);
        if (a>=checkTo-0.000001) {
            if (a>=coarseTo-0.000001) {
                var block: vec2f = floor(g*0.03125);
                var edge: vec2f = ((block+dir)*32.0-gridOrigin)*inv;
                coarseTo = min(span,min(edge.x,edge.y));
                var upper: f32 = textureLoad(peakTex,vec2i(i32(block.x)*4,(i32(block.y)+96)%24*4),0)[layer+2];
                if (min(h,eye.y+ray.y*coarseTo)>upper) {
                    a = max(a+0.00001,coarseTo);
                    continue;
                }
            }
            var tile: vec2f = floor(g*0.125);
            var boundary: vec2f = ((tile+dir)*8.0-gridOrigin)*inv;
            checkTo = min(span,min(boundary.x,boundary.y));
            var ceiling: f32 = textureLoad(peakTex,vec2i(i32(tile.x),(i32(tile.y)+384)%96),0)[layer];
            if (min(h,eye.y+ray.y*checkTo)>ceiling) {
                a = max(a+0.00001,checkTo);
                continue;
            }
        }
        var cell: vec2f = floor(g);
        var next: vec2f = (cell+dir-gridOrigin)*inv;
        var b: f32 = min(span,min(next.x,next.y));
        var i: vec2i = vec2i(i32(cell.x),(i32(cell.y)+3072)%768);
        var j: vec2i = vec2i(i.x+1,(i.y+1)%768);
        var h00: f32 = textureLoad(landTex,i,0)[layer];
        var h10: f32 = textureLoad(landTex,vec2i(j.x,i.y),0)[layer];
        var h01: f32 = textureLoad(landTex,vec2i(i.x,j.y),0)[layer];
        var h11: f32 = textureLoad(landTex,j,0)[layer];
        if (min(h,eye.y+ray.y*b)<=max(max(h00,h10),max(h01,h11))) {
            var uv: vec2f = gridOrigin+velocity*a-cell;
            var sl: vec2f = vec2f(h10-h00,h01-h00);
            var twist: f32 = h00-h10-h01+h11;
            var c: f32 = h-h00-dot(uv,sl)-twist*uv.x*uv.y;
            if (c<=0.0) { return a; }
            var m: f32 = ray.y-dot(velocity,sl)-twist*dot(uv,velocity.yx);
            var q: f32 = -twist*velocity.x*velocity.y;
            var disc: f32 = m*m-4.0*q*c;
            if (disc>=0.0) {
                var denom: f32 = sqrt(disc)-m;
                if (denom>0.0000001) {
                    var root: f32 = a+2.0*c/denom;
                    if (root<=b) { return root; }
                }
            }
        }
        a = max(a+0.00001,b);
    }
    return 180.0;
}

// Project the same crown openings onto the understory and onto the
// suspended droplets. Follow the light path rather than the view plane.

// Fixed tree lines beyond the ravine. Reproject the same canopy from
// the water hit so its reflected crowns track the moving viewpoint.

// Square timbers, through-bolted sway braces and low stone footings.

// A single stem position for bark and crown, including the deck clearing.

// Trace towering furrowed coastal redwood trunks flanking the ravine.

// Sample both layers on the same footprint for the wet contact line.

// Solve the rib curvature in the local frond frame. Invert the oblique
// leaflet pitch so the mask and venation track the very same pinna.

fn camera() -> vec3f {
    var t: f32 = TAU*fract(uniforms.time);
    var zScroll: f32 = fract(uniforms.travel)*PERIOD_Z;
    var swayX: f32 = (sat(uniforms.drift)-0.5)*1.45+0.14*sin(t);
    var altY: f32 = 1.27+(sat(uniforms.altitude)-0.5)*0.75+0.04*cos(2.0*t);
    return vec3f(creekCenterX(zScroll)+swayX,altY,zScroll);
}
fn draw(uv: vec2f) -> vec4f {
    var res: vec2f = max(uniforms.resolution, vec2f(1.0));
    var film: vec2f = (uv - vec2f(0.5)) * res / min(res.y, res.x * 1.24);
    var t: f32 = fract(uniforms.time) * TAU;
    var zScroll: f32 = fract(uniforms.travel) * PERIOD_Z;

    var swayX: f32 = (sat(uniforms.drift) - 0.5) * 1.45 + 0.14 * sin(t);
    var eye: vec3f = camera();
    var lookAt: vec3f = vec3f(creekCenterX(zScroll + 14.0) + swayX * 0.25, 2.77 + (sat(uniforms.altitude) - 0.5) * 0.35, 16.0+zScroll);
    var fwd: vec3f = normalize(lookAt - eye);
    var right: vec3f = normalize(cross(vec3f(0.0, 1.0, 0.0), fwd));
    var up: vec3f = cross(fwd, right);
    var ray: vec3f = normalize(fwd * 1.084 + right * film.x + up * film.y);

    var sunDir: vec3f = normalize(vec3f(-0.34, 0.558, 0.79));

    // Below the lowest possible wave, the stream bed is only
    // visible to the refracted ray. Stop the primary there.
    var floorLimit: f32 = min(34.0,(eye.y+0.014)/max(-ray.y,0.00001));
    var ground: f32 = terrain(eye,ray,floorLimit,0);
    var lake: f32 = 180.0;
    if (eye.y+ray.y*min(34.0,ground)<0.024) { lake = terrain(eye,ray,min(34.0,ground),1); }
    return vec4f(ground,lake,0.0,0.0);
}

@fragment
fn main(@location(0) uv: vec2f) -> @location(0) vec4f {
    return draw(vec2f(uv.x,1.0-uv.y));
}
