#pragma once

// Transit System. Several materials can reference a single carriage.
// Validate the whole group before moving any copy. Never touch the actor.
enum { CARS = 12, PASSES = 8 };
typedef struct {
    U actor, mesh, id, serial, count, addr[PASSES];
    Mat previous;
} Car;
typedef struct {
    U pending, poses, moved, packets, skipped, full;
    Car cars[CARS];
} Rail;
#define RAIL ((Rail *)PTR(PATCH_BASE + 0x1800u))
#define RAIL_ADDR(p) ((U)(p))
_Static_assert(__builtin_offsetof(Rail, cars) == 24, "rail counters");
_Static_assert(0x1000 + WORLD_CAP * sizeof(World) <= 0x1800, "rail overlaps world");
_Static_assert(0x1800 + sizeof(Rail) <= 0x1d00, "rail overlaps display checks");

static NOINLINE void rail_collect(U actor, U mesh, U addr, U **view)
{
    if (GET(actor + 0x20) != actor || GET(actor + 0x14) != 0x236d646c)
        return;
    U id = GET(actor + 0x1c);
    Car *c = 0;
    for (U i = 0; i < CARS; i++) {
        Car *x = RAIL->cars + i;
        if (x->actor == actor) {
            c = x;
            break;
        }
        if (!c && !x->count && (!x->actor || S->serial - x->serial > 2))
            c = x;
    }
    if (!c) {
        ++RAIL->full;
        return;
    }
    RAIL->pending = 1;
    if (c->actor != actor || c->mesh != mesh || c->id != id) {
        c->actor = actor;
        c->mesh = mesh;
        c->id = id;
        c->serial = S->serial;
    }
    U *p = PTR(addr);
    if (c->count >= PASSES || (addr & 3) || addr < RAIL_ADDR(view[5]) + 48 ||
        addr > RAIL_ADDR(view[6]) - 60 || *p != 0x3a000000 || p[13] != 0x9b000000)
        goto bad;
    if (c->count) {
        U *first = PTR(c->addr[0]);
        for (U j = 1; j <= 12; j++)
            if (p[j] != first[j])
                goto bad;
    } else {
        if (!packet(p + 1, 0x3b))
            goto bad;
        const float *model = (const float *)PTR(actor + 0x50);
        for (U j = 0; j < 9; j++)
            if (p[1 + j] != pack(model[j + j / 3], 0x3b000000))
                goto bad;
    }
    c->addr[c->count++] = addr;
    return;
bad:
    c->count = PASSES + 1;
}

static NOINLINE void rail_finish(const float *eye, int mix)
{
    RAIL->pending = 0;
    for (U i = 0; i < CARS; i++) {
        Car *c = RAIL->cars + i;
        U n = c->count;
        if (!n)
            continue;
        c->count = 0;
        if (n > PASSES)
            goto bad;
        U *m = PTR(c->addr[0]) + 1;
        const float *xyz = (const float *)PTR(c->actor + 0x80);
        float error[3], delta[3];
        for (U j = 0; j < 3; j++) {
            float v = unpack(m[9 + j]);
            error[j] = v - (xyz[j] - eye[j]);
            delta[j] = v - c->previous.v[9 + j] + (eye[j] - S->eye[j]);
        }
        if (!(dot(error, error) < 0.0001f))
            goto bad;
        ++RAIL->poses;
        float d = dot(delta, delta);
        int valid = mix && S->serial - c->serial == 2 && d > 0.0001f && d < 1.0f;
        for (U j = 0; valid && j < 9; j++) {
            float diff = unpack(m[j]) - c->previous.v[j];
            if (!(diff * diff < 0.01f))
                valid = 0;
        }
        c->serial = S->serial;
        Mat tmp;
        midpoint(&tmp, &c->previous, m, valid);
        if (!valid)
            continue;
        for (U j = 0; j < 3; j++)
            tmp.v[9 + j] -= (eye[j] - S->eye[j]) * 0.5f;
        for (U j = 0; j < n; j++)
            send(PTR(c->addr[j]) + 1, &tmp, 0x3b000000);
        ++RAIL->moved;
        RAIL->packets += n;
        continue;
    bad:
        ++RAIL->skipped;
        c->actor = 0;
    }
}
