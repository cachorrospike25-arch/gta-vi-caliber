// Small z-buffered triangle rasteriser used by the asset scripts, both for
// previews and for baking mesh attributes into UV space. Built on first use
// by raster.py (gcc -O3 -shared).
#include <math.h>

// screen: x, y in pixels, z depth (smaller wins). attr: k floats per vertex.
// persp: 1 / w per vertex, or null for affine interpolation.
void raster(int w, int h, int tris, const int *index, const float *screen,
            const float *persp, int k, const float *attr, float *depth,
            float *out, int *ids) {
  for (int t = 0; t < tris; t++) {
    const int ia = index[t * 3], ib = index[t * 3 + 1], ic = index[t * 3 + 2];
    const float *a = screen + ia * 3, *b = screen + ib * 3, *c = screen + ic * 3;
    const float area = (b[0] - a[0]) * (c[1] - a[1]) - (b[1] - a[1]) * (c[0] - a[0]);
    if (fabsf(area) < 1e-12f) continue;
    int x0 = (int)floorf(fminf(a[0], fminf(b[0], c[0])) - 0.5f);
    int x1 = (int)ceilf(fmaxf(a[0], fmaxf(b[0], c[0])) - 0.5f);
    int y0 = (int)floorf(fminf(a[1], fminf(b[1], c[1])) - 0.5f);
    int y1 = (int)ceilf(fmaxf(a[1], fmaxf(b[1], c[1])) - 0.5f);
    if (x0 < 0) x0 = 0;
    if (y0 < 0) y0 = 0;
    if (x1 > w - 1) x1 = w - 1;
    if (y1 > h - 1) y1 = h - 1;
    const float inv = 1.0f / area;
    for (int y = y0; y <= y1; y++) {
      for (int x = x0; x <= x1; x++) {
        const float px = x + 0.5f, py = y + 0.5f;
        const float wa = ((b[0] - px) * (c[1] - py) - (b[1] - py) * (c[0] - px)) * inv;
        const float wb = ((c[0] - px) * (a[1] - py) - (c[1] - py) * (a[0] - px)) * inv;
        const float wc = 1.0f - wa - wb;
        if (wa < -1e-5f || wb < -1e-5f || wc < -1e-5f) continue;
        const float z = wa * a[2] + wb * b[2] + wc * c[2];
        const int p = y * w + x;
        if (z >= depth[p]) continue;
        depth[p] = z;
        if (ids) ids[p] = t;
        float la = wa, lb = wb, lc = wc;
        if (persp) {
          la *= persp[ia];
          lb *= persp[ib];
          lc *= persp[ic];
          const float s = 1.0f / (la + lb + lc);
          la *= s;
          lb *= s;
          lc *= s;
        }
        const float *aa = attr + ia * k, *ab = attr + ib * k, *ac = attr + ic * k;
        float *o = out + p * k;
        for (int j = 0; j < k; j++) o[j] = la * aa[j] + lb * ab[j] + lc * ac[j];
      }
    }
  }
}
