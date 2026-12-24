#pragma once
#include "state.h"

static NOINLINE int packet(const U *p, U opcode)
{
    for (U j = 0; j < 12; ++j)
        if ((p[j] >> 24) != opcode)
            return 0;
    return 1;
}

static NOINLINE float dot(const float *a, const float *b) { return a[0] * b[0] + a[1] * b[1] + a[2] * b[2]; }

static int normalize(float *v)
{
    float q = dot(v, v);
    if (!(q > 0.001f))
        return 0;
    float r = 1.0f / __builtin_sqrtf(q);
    for (U j = 0; j < 3; ++j)
        v[j] *= r;
    return 1;
}

static NOINLINE int rotation(float *v)
{
    // Orthogonalize the midpoint, keeping a right-handed coordinate system.
    if (!normalize(v))
        return 0;
    float d = dot(v, v + 3);
    for (U j = 0; j < 3; ++j)
        v[3 + j] -= d * v[j];
    if (!normalize(v + 3))
        return 0;
    v[6] = v[1] * v[5] - v[2] * v[4];
    v[7] = v[2] * v[3] - v[0] * v[5];
    v[8] = v[0] * v[4] - v[1] * v[3];
    return 1;
}

static float unpack(U w) { return ((Bits){.u = w << 8}).f; }

static NOINLINE int midpoint(Mat *out, Mat *history, const U *p, int rigid)
{
    int rotated = 0;
    if (rigid) {
        for (U j = 0; j < 9; ++j)
            if (history->v[j] != unpack(p[j])) {
                rotated = 1;
                break;
            }
    }
    for (U j = 0; j < 12; ++j) {
        float v = unpack(p[j]);
        out->v[j] = (history->v[j] + v) * 0.5f;
        history->v[j] = v;
    }
    if (rotated && !rotation(out->v)) {
        for (U j = 0; j < 9; ++j)
            out->v[j] = history->v[j];
    }
    return rotated;
}

static NOINLINE void send(U *p, const Mat *m, U tag)
{
    for (U j = 0; j < 12; ++j)
        p[j] = pack(m->v[j], tag);
}

// The full palette has already passed tag validation. Write each affine
// component once, preserving the original unpack / average / pack order.
static NOINLINE void skin_pose(U *p, Mat *history, int blend)
{
    for (U j = 0; j < 12; j += 2) {
        float a = unpack(p[j]), b = unpack(p[j + 1]);
        if (blend) {
            p[j] = pack((history->v[j] + a) * 0.5f, 0x2b000000);
            p[j + 1] = pack((history->v[j + 1] + b) * 0.5f, 0x2b000000);
        }
        history->v[j] = a;
        history->v[j + 1] = b;
    }
}

static NOINLINE void interpolate(U *bones, U *root, U **view, U *shadow, const float *eye, int mix)
{
    Mat tmp, camera, sky;
    // On reappearance there is a previous camera but no previous visible body.
    int bodyMix = mix == 1;
    float delta[3], origin[3];
    for (U j = 0; j < 3; ++j) {
        delta[j] = (eye[j] - S->eye[j]) * 0.5f;
        origin[j] = eye[j] - delta[j];
        S->eye[j] = eye[j];
    }
    if (root)
        midpoint(&tmp, &S->world, root, mix);
    int rotated = midpoint(&camera, &S->camera, view[5], mix);
    midpoint(&sky, &S->sky, view[0], mix);
    if (mix) {
        // The list was clipped for the current view. Move X/Y to the
        // midpoint, but keep the depth axis closer to the submitted pose.
        // Use the same basis for eye-relative geometry and absolute passes.
        if (rotated)
            for (U j = 2; j < 9; j += 3)
                camera.v[j] = S->camera.v[j] + (camera.v[j] - S->camera.v[j]) * 0.25f;
        // Scene geometry is relative to the CURRENT eye. Move the view's origin
        // and compensate the actor, whose world matrix is already eye-relative.
        for (U j = 0; j < 3; ++j) {
            if (root)
                tmp.v[9 + j] -= delta[j];
            camera.v[9 + j] =
                camera.v[j] * delta[0] + camera.v[3 + j] * delta[1] + camera.v[6 + j] * delta[2];
        }
        if (root && bodyMix)
            send(root, &tmp, 0x3b000000);
        // Avoid introducing quantization jitter into a stationary view.
        if (rotated || dot(delta, delta) > 0.0f) {
            send(view[5], &camera, 0x3d000000);
            for (U j = 0; j < 3; ++j)
                camera.v[9 + j] = -(camera.v[j] * origin[0] + camera.v[3 + j] * origin[1] +
                                    camera.v[6 + j] * origin[2]);
            send(view[4], &camera, 0x3d000000);
            send(view[6], &camera, 0x3d000000);
        }
        send(view[0], &sky, 0x3d000000);
        send(view[2], &sky, 0x3d000000);
        for (U j = 9; j < 12; ++j)
            sky.v[j] = 0;
        send(view[1], &sky, 0x3d000000);
    }
    if (!root)
        return;
    if (shadow) {
        midpoint(&tmp, &S->shadow, shadow, mix);
        if (bodyMix && P->shadow)
            send(shadow, &tmp, 0x3b000000);
        P->shadow = 1;
    }
    for (U i = 0; i < BONES; ++i) {
        U *p = bones + 16 * i;
        // Final skin matrices contain inverse bind transforms. Blend the
        // entire affine map so each skinned vertex follows its endpoints.
        skin_pose(p, &S->bones[i], bodyMix);
    }
}
