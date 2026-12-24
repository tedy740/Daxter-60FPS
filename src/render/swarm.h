#pragma once

// Match by actor identity, mesh and generation instead of draw order.
// Only translations of the small rigid enemies and their matching lights.
enum { LIMIT = 24 };
typedef struct {
    U actor, mesh, id, serial, root, light, mode, lastLight;
    float pos[3], previous[3], glow[3], priorGlow[3];
    U x, z;
} Bug;
typedef struct {
    U roots, lights, spawned, cuts, found, scanned, ambiguous, reserved;
    Bug bugs[LIMIT];
} Swarm;
#define F ((Swarm *)(PATCH_BASE + 0x400))
_Static_assert(sizeof(Swarm) <= 0x900, "overlap with hooks");
#include "rail.h"

static NOINLINE void swarm(U **view, const float *eye, int mix)
{
    U serial = S->serial;
    F->found = 0;
    for (U i = 0; i < H->worlds; i++) {
        World *r = WORLD_LIST + i;
        U a = r->model - 0x50;
        if (r->camera != H->camera || !ram(a, 0x138) || GET(a + 12) != 0x08b55a40)
            continue;
        U mesh = GET(a + 0x130);
        if (!ram(mesh, 0x28) || GET(mesh + 12) != 0x08b55c00)
            continue;
        U type = GET(mesh + 0x18);
        if ((type == 0x5a5 || type == 0x5a7) && GET(mesh + 0x24) == 0x2501) {
            rail_collect(a, mesh, r->addr | GE, view);
            continue;
        }
        if (GET(mesh + 0x18) != 0x1da || GET(mesh + 0x24) != 0x2501)
            continue;
        U addr = r->addr | GE;
        if ((addr & 3) || addr < (U)view[5] + 48 || addr > (U)view[6] - 88)
            continue;
        U *p = PTR(addr);
        if (p[0] != 0x3a000000 || p[13] != 0x9b000000 || p[18] != 0x13041824 ||
            p[19] != 0x0a000000 || !packet(p + 1, 0x3b))
            continue;
        const float *source = (const float *)(a + 0x80);
        float delta[3];
        for (U j = 0; j < 3; j++)
            delta[j] = unpack(p[10 + j]) - (source[j] - eye[j]);
        if (!(dot(delta, delta) < 0.0001f))
            continue;
        U id = GET(a + 0x1c);
        Bug *b = 0;
        for (U j = 0; j < LIMIT; j++) {
            Bug *k = F->bugs + j;
            if (k->actor == a && k->mesh == mesh && k->id == id) {
                b = k;
                break;
            }
            if (!b && (!k->actor || serial - k->serial > 2))
                b = k;
        }
        if (!b || (b->actor && b->serial == serial))
            continue;
        int valid =
            mix && b->actor == a && b->mesh == mesh && b->id == id && serial - b->serial == 2;
        b->actor = a;
        b->mesh = mesh;
        b->id = id;
        b->serial = serial;
        b->root = addr;
        b->light = 0;
        b->x = pack(source[0], 0x3b000000);
        b->z = pack(source[2], 0x3b000000);
        ++F->found;
        for (U j = 0; j < 3; j++) {
            b->previous[j] = b->pos[j];
            b->pos[j] = unpack(p[10 + j]);
            delta[j] = b->pos[j] - b->previous[j] + eye[j] - S->eye[j];
        }
        if (valid && !(dot(delta, delta) < 1.0f)) {
            ++F->cuts;
            valid = 0;
        }
        b->mode = valid;
        if (!valid) {
            ++F->spawned;
            continue;
        }
        for (U j = 0; j < 3; j++) {
            float v = (b->previous[j] + b->pos[j]) * 0.5f - (eye[j] - S->eye[j]) * 0.5f;
            p[10 + j] = pack(v, 0x3b000000);
        }
        ++F->roots;
    }
    if (RAIL->pending)
        rail_finish(eye, mix);
    if (!F->found)
        return;
    // The light pass uses absolute coordinates. Only inspect the bounded
    // tail between two validated view packets, never vertices or textures.
    U *end = view[7] - 1;
    U *p = view[6] + 12;
    if (end - p > 3072)
        return;
    F->scanned += end - p;
    for (; p + 45 <= end; p++) {
        if (*p != 0x3a000000 || p[20] != 0xdf0000a2 || p[38] != 0x1200019f || p[42] != 0x04040004 ||
            p[1] != p[5] || p[1] != p[9] || p[2] != 0x3b000000 || p[3] != 0x3b000000 ||
            p[4] != 0x3b000000 || p[6] != 0x3b000000 || p[7] != 0x3b000000 || p[8] != 0x3b000000 ||
            !packet(p + 1, 0x3b))
            continue;
        U x = p[10], z = p[12];
        Bug *match = 0;
        for (U j = 0; j < LIMIT; j++) {
            Bug *b = F->bugs + j;
            if (b->serial != serial || b->x != x || b->z != z)
                continue;
            float y = unpack(p[11]) - b->pos[1] - eye[1];
            if (!(y > 0.015f && y < 0.075f))
                continue;
            if (match) {
                match = 0;
                ++F->ambiguous;
                break;
            }
            match = b;
        }
        if (match && !match->light)
            match->light = (U)p;
        else if (match) {
            match->light = 1;
            ++F->ambiguous;
        }
        p += 42;
    }
    for (U i = 0; i < LIMIT; i++) {
        Bug *b = F->bugs + i;
        if (b->serial != serial || b->light <= 1)
            continue;
        U *q = PTR(b->light);
        int valid = b->mode && serial - b->lastLight == 2;
        for (U j = 0; j < 3; ++j) {
            b->priorGlow[j] = b->glow[j];
            b->glow[j] = unpack(q[10 + j]);
            if (valid)
                q[10 + j] = pack((b->priorGlow[j] + b->glow[j]) * 0.5f, 0x3b000000);
        }
        if (valid) {
            ++F->lights;
            b->mode |= 2;
        }
        b->lastLight = serial;
    }
}
