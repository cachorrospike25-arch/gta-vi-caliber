// Signed distance grid of a mesh and a small XPBD cloth solver.
#include <math.h>
#include <stdlib.h>
#include <string.h>

typedef struct { float x, y, z; } V;

static inline V sub(V a, V b) { return (V){a.x - b.x, a.y - b.y, a.z - b.z}; }
static inline V add(V a, V b) { return (V){a.x + b.x, a.y + b.y, a.z + b.z}; }
static inline V mul(V a, float s) { return (V){a.x * s, a.y * s, a.z * s}; }
static inline float dot(V a, V b) { return a.x * b.x + a.y * b.y + a.z * b.z; }

// Closest point on a triangle; returns barycentrics in bary.
static V closest(V p, V a, V b, V c, float *bary) {
    V ab = sub(b, a), ac = sub(c, a), ap = sub(p, a);
    float d1 = dot(ab, ap), d2 = dot(ac, ap);
    if (d1 <= 0 && d2 <= 0) { bary[0] = 1; bary[1] = bary[2] = 0; return a; }
    V bp = sub(p, b);
    float d3 = dot(ab, bp), d4 = dot(ac, bp);
    if (d3 >= 0 && d4 <= d3) { bary[1] = 1; bary[0] = bary[2] = 0; return b; }
    float vc = d1 * d4 - d3 * d2;
    if (vc <= 0 && d1 >= 0 && d3 <= 0) {
        float v = d1 / (d1 - d3);
        bary[0] = 1 - v; bary[1] = v; bary[2] = 0;
        return add(a, mul(ab, v));
    }
    V cp = sub(p, c);
    float d5 = dot(ab, cp), d6 = dot(ac, cp);
    if (d6 >= 0 && d5 <= d6) { bary[2] = 1; bary[0] = bary[1] = 0; return c; }
    float vb = d5 * d2 - d1 * d6;
    if (vb <= 0 && d2 >= 0 && d6 <= 0) {
        float w = d2 / (d2 - d6);
        bary[0] = 1 - w; bary[1] = 0; bary[2] = w;
        return add(a, mul(ac, w));
    }
    float va = d3 * d6 - d5 * d4;
    if (va <= 0 && (d4 - d3) >= 0 && (d5 - d6) >= 0) {
        float w = (d4 - d3) / ((d4 - d3) + (d5 - d6));
        bary[0] = 0; bary[1] = 1 - w; bary[2] = w;
        return add(b, mul(sub(c, b), w));
    }
    float denominator = 1.0f / (va + vb + vc);
    float v = vb * denominator, w = vc * denominator;
    bary[0] = 1 - v - w; bary[1] = v; bary[2] = w;
    return add(a, add(mul(ab, v), mul(ac, w)));
}

// out: dims z*y*x floats, preset to +band. Sign from interpolated normals.
void sdf(const V *points, const V *normals, const int *triangles, int count, const float *origin,
         float h, const int *dims, float band, float *out) {
    int nx = dims[0], ny = dims[1], nz = dims[2];
    float *best = malloc(sizeof(float) * nx * ny * nz);
    for (long i = 0; i < (long)nx * ny * nz; i++) { best[i] = band; }
    for (int t = 0; t < count; t++) {
        int ia = triangles[t * 3], ib = triangles[t * 3 + 1], ic = triangles[t * 3 + 2];
        V a = points[ia], b = points[ib], c = points[ic];
        float lo[3] = {fminf(a.x, fminf(b.x, c.x)), fminf(a.y, fminf(b.y, c.y)), fminf(a.z, fminf(b.z, c.z))};
        float hi[3] = {fmaxf(a.x, fmaxf(b.x, c.x)), fmaxf(a.y, fmaxf(b.y, c.y)), fmaxf(a.z, fmaxf(b.z, c.z))};
        int from[3], to[3];
        for (int k = 0; k < 3; k++) {
            from[k] = (int)floorf((lo[k] - band - origin[k]) / h);
            to[k] = (int)ceilf((hi[k] + band - origin[k]) / h);
            if (from[k] < 0) from[k] = 0;
            if (to[k] >= dims[k]) to[k] = dims[k] - 1;
        }
        for (int z = from[2]; z <= to[2]; z++)
            for (int y = from[1]; y <= to[1]; y++)
                for (int x = from[0]; x <= to[0]; x++) {
                    V p = {origin[0] + x * h, origin[1] + y * h, origin[2] + z * h};
                    float bary[3];
                    V q = closest(p, a, b, c, bary);
                    V d = sub(p, q);
                    float distance = sqrtf(dot(d, d));
                    long cell = ((long)z * ny + y) * nx + x;
                    if (distance < best[cell]) {
                        best[cell] = distance;
                        V n = add(mul(normals[ia], bary[0]), add(mul(normals[ib], bary[1]), mul(normals[ic], bary[2])));
                        out[cell] = dot(d, n) < 0 ? -distance : distance;
                    }
                }
    }
    free(best);
}

static float sample(const float *grid, const float *origin, float h, const int *dims, V p) {
    float gx = (p.x - origin[0]) / h, gy = (p.y - origin[1]) / h, gz = (p.z - origin[2]) / h;
    if (gx < 0 || gy < 0 || gz < 0 || gx >= dims[0] - 1 || gy >= dims[1] - 1 || gz >= dims[2] - 1) return 1.0f;
    int x = (int)gx, y = (int)gy, z = (int)gz;
    float fx = gx - x, fy = gy - y, fz = gz - z;
    const float *g = grid + ((long)z * dims[1] + y) * dims[0] + x;
    long dy = dims[0], dz = (long)dims[0] * dims[1];
    float a = g[0] * (1 - fx) + g[1] * fx, b = g[dy] * (1 - fx) + g[dy + 1] * fx;
    float c = g[dz] * (1 - fx) + g[dz + 1] * fx, d = g[dz + dy] * (1 - fx) + g[dz + dy + 1] * fx;
    return (a * (1 - fy) + b * fy) * (1 - fz) + (c * (1 - fy) + d * fy) * fz;
}

static V gradient(const float *grid, const float *origin, float h, const int *dims, V p) {
    float e = h * 0.75f;
    V n = {
        sample(grid, origin, h, dims, (V){p.x + e, p.y, p.z}) - sample(grid, origin, h, dims, (V){p.x - e, p.y, p.z}),
        sample(grid, origin, h, dims, (V){p.x, p.y + e, p.z}) - sample(grid, origin, h, dims, (V){p.x, p.y - e, p.z}),
        sample(grid, origin, h, dims, (V){p.x, p.y, p.z + e}) - sample(grid, origin, h, dims, (V){p.x, p.y, p.z - e})};
    float length = sqrtf(dot(n, n));
    return length > 1e-9f ? mul(n, 1.0f / length) : (V){0, 0, 0};
}

void sample_many(const float *grid, const float *origin, float h, const int *dims, const V *points,
                 int count, float *distance, V *normal) {
    for (int i = 0; i < count; i++) {
        distance[i] = sample(grid, origin, h, dims, points[i]);
        if (normal) normal[i] = gradient(grid, origin, h, dims, points[i]);
    }
}

typedef struct {
    int steps;
    float dt, gravity, damping, friction, stretch, compress, bend, bend_open, speed_limit;
} Settings;

// links: pairs (i, j) with rest lengths; the first `springs` are cloth edges,
// the rest are bending links. pull: 0..1 strength toward target per step.
void simulate(V *x, const float *inverse_mass, int count, const int *links, const float *rest,
              int springs, int link_count, const V *target, const float *pull, const float *margin,
              const float *grid, const float *origin, float h, const int *dims, const Settings *s) {
    V *v = calloc(count, sizeof(V));
    V *p = malloc(count * sizeof(V));
    float dt = s->dt, dt2 = dt * dt;
    for (int step = 0; step < s->steps; step++) {
        float keep = 1.0f - s->damping * dt;
        for (int i = 0; i < count; i++) {
            if (inverse_mass[i] <= 0) { p[i] = x[i]; continue; }
            v[i].y -= s->gravity * dt;
            v[i] = mul(v[i], keep);
            p[i] = add(x[i], mul(v[i], dt));
        }
        for (int k = 0; k < link_count; k++) {
            // Alternate the sweep direction so no side is favoured.
            int c = (step & 1) ? link_count - 1 - k : k;
            int i = links[c * 2], j = links[c * 2 + 1];
            float w = inverse_mass[i] + inverse_mass[j];
            if (w <= 0) continue;
            V d = sub(p[j], p[i]);
            float length = sqrtf(dot(d, d));
            if (length < 1e-9f) continue;
            float error = length - rest[c];
            float compliance;
            if (c < springs) compliance = error > 0 ? s->stretch : s->compress;
            else compliance = error < 0 ? s->bend : s->bend_open;
            if (compliance < 0) continue;
            V push = mul(d, error / (length * (w + compliance / dt2)));
            p[i] = add(p[i], mul(push, inverse_mass[i]));
            p[j] = sub(p[j], mul(push, inverse_mass[j]));
        }
        for (int i = 0; i < count; i++) {
            if (inverse_mass[i] <= 0) continue;
            if (pull[i] > 0) p[i] = add(p[i], mul(sub(target[i], p[i]), pull[i]));
            float distance = sample(grid, origin, h, dims, p[i]);
            if (distance < margin[i]) {
                V n = gradient(grid, origin, h, dims, p[i]);
                p[i] = add(p[i], mul(n, margin[i] - distance));
                V moved = sub(p[i], x[i]);
                V along = sub(moved, mul(n, dot(moved, n)));
                p[i] = sub(p[i], mul(along, s->friction));
            }
            v[i] = mul(sub(p[i], x[i]), 1.0f / dt);
            float speed = sqrtf(dot(v[i], v[i]));
            if (speed > s->speed_limit) {
                v[i] = mul(v[i], s->speed_limit / speed);
                p[i] = add(x[i], mul(v[i], dt));
            }
            x[i] = p[i];
        }
    }
    free(v);
    free(p);
}
