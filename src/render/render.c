// Match the recorded GE packets before writing any interpolated transforms.
#include "matrices.h"
#include "swarm.h"
#include "scenes.h"
#include "player.h"

// The four-bone attachment can be emitted before or after the player.
// Require proximity, type, slot and transfer packet to agree, otherwise skip.
typedef struct {
    U actor, mesh, root, palette, count, serial, moved, secondPass;
    Mat world, bones[4];
} Attachment;
#define A ((Attachment *)(PATCH_BASE + 0x2b00u))
_Static_assert(sizeof(Attachment) <= 0x120, "attachment overlaps queue state");
static NOINLINE void attachment(U base, U total, U end, U *root, U *after, const float *eye,
                                int mix)
{
    A->moved = 0;
    U actor = 0, mesh = 0, slot = total;
    // Identify the attachment by its type and rig. The order of the display
    // list and the number of unrelated actors both change during combat.
    for (U i = 0; i < H->skins; ++i) {
        Skin *skin = H->skin + i;
        U a = skin->actor, m = skin->mesh;
        if (!ram(a, 0x2a4) || GET(a + 0xc) != 0x08b55cc8 || GET(a + 0x130) != m || !ram(m, 0x1e0) ||
            GET(m + 0x1dc) != 4)
            continue;
        if (actor)
            return;
        actor = a;
        mesh = m;
        slot = skin->slot;
    }
    if (!actor || slot < H->lastSlot + BONES || slot > total - 4)
        return;
    U p = 0, second = 0;
    for (U i = 0; i < H->worlds; ++i) {
        World *r = WORLD_LIST + i;
        if (r->camera != H->camera || r->model != actor + 0x50)
            continue;
        U candidate = (r->addr | GE) + 4;
        if (candidate < (H->packets[5] | GE) + 136 || candidate > (U)after - 48 ||
            (candidate & 3) || (candidate & ~GE) > end - 48)
            return;
        if (!p)
            p = candidate;
        else if (!second && candidate == p + 108 * 4)
            second = candidate;
        else
            return;
    }
    if (!p)
        return;
    U pal = base + 64 * slot;
    U *obj = PTR(p), *bones = PTR(pal);
    if (obj[-1] != 0x3a000000 || obj[-21] != (0xb2000000 | (pal & 0xffffff)) ||
        obj[-17] != 0xee00007f || !packet(obj, 0x3b))
        return;
    // A second pass reuses the same model with a texture matrix.
    if (second) {
        U *copy = PTR(second);
        if (copy[-1] != 0x3a000000 || copy[-14] != 0x40000000)
            return;
        for (U j = 0; j < 12; ++j)
            if (copy[j] != obj[j])
                return;
    }
    for (U i = 0; i < 4; i++)
        if (!packet(bones + 16 * i, 0x2b) || bones[16 * i + 12] != 0x0b000000)
            return;
    float d[3];
    for (U i = 0; i < 3; i++)
        d[i] = unpack(obj[9 + i]) - unpack(root[9 + i]);
    if (!(dot(d, d) < 9.0f))
        return;
    mix = mix && A->actor == actor && A->mesh == mesh && S->serial - A->serial == 2;
    A->actor = actor;
    A->mesh = mesh;
    A->serial = S->serial;
    A->root = p;
    A->palette = pal;
    Mat tmp;
    midpoint(&tmp, &A->world, obj, mix);
    if (mix) {
        for (U j = 0; j < 3; j++)
            tmp.v[9 + j] -= (eye[j] - S->eye[j]) * 0.5f;
        send(obj, &tmp, 0x3b000000);
        if (second) {
            send(PTR(second), &tmp, 0x3b000000);
            ++A->secondPass;
        }
        ++A->count;
        A->moved = 1;
    }
    for (U i = 0; i < 4; i++) {
        skin_pose(bones + 16 * i, &A->bones[i], mix);
    }
}

static void health(U hero, U serial)
{
    U hp = GET(hero + 0xa0);
    if (P->hero == hero && P->hp > hp && P->hp <= 64) {
        ++P->damage;
        P->hurtAt = serial;
        P->hurt = 1;
    }
    if (P->hero != hero || serial - P->hurtAt > 90)
        P->hurt = 0;
    P->hp = hp;
}

// frame.S records these indices in Capture.failures. Value 12 is reserved for a hold.
enum FrameResult {
    ACCEPTED = 0,
    WRONG_PASS = 1,
    INVALID_CONTEXT = 2,
    CAPTURE_LIMIT = 3,
    INVALID_ACTOR = 4,
    INVALID_SLOT = 5,
    INVALID_WORLD = 6,
    INVALID_ROOT = 7,
    INVALID_VIEW = 8,
    STALE_POSE = 9,
    INVALID_BONES = 10,
    POSITION_MISMATCH = 11,
};

// Called once for each completed list. A nonzero result rejects the frame.
NOINLINE U update(void)
{
    U idx = GET(0x08b456fc), serial = GET(0x08b45ae8);
    S->mode = 0;
    S->serial = serial;
    S->index = idx;
    U timer = H->timer, owner = H->owner;
    if (idx > 1 || GET(0x08b45800) != 0 || !ram(timer, 0x1c) || !ram(owner, 0x90) ||
        GET(owner + 0x8c) != timer || GET(timer + 0x18) != owner || GET(timer + 8) != 33)
        return WRONG_PASS;
    S->event = GET(owner + 0x84);
    U start = GET(0x08b45720 + 4 * idx), end = GET(0x08b45708);
    U base = GET(0x08b45728 + 4 * idx), total = GET(0x08b45730 + 4 * idx);
    S->words = (end - start) >> 2;
    if (!ram(start, 0x20000) || end - start > 0x20000 || end - start < 0x800 || (end & 3) ||
        !ram(base, 0x10000) || total > 1024)
        return INVALID_CONTEXT;
    if (H->views == 7)
        for (U i = 0; i < 7; i++)
            H->packets[i] = VIEW_LIST[i];
    if (H->views < 7 || H->views >= VIEW_CAP || H->worlds >= WORLD_CAP || H->skins >= 32)
        return CAPTURE_LIMIT;
    Skin chosen = {0, 0, 0, 0};
    U hero = 0, result = identify(H->skin, H->skins, total, &chosen, &hero);
    if (result == BAD_SLOT) {
        ++P->badSlot;
        return INVALID_SLOT;
    }
    if (result == DUPLICATE) {
        ++P->ambiguous;
        return INVALID_ACTOR;
    }
    if (result == BAD_MODEL) {
        ++P->badModel;
        return INVALID_ACTOR;
    }
    U actor = chosen.actor, mesh = chosen.mesh, slot = chosen.slot;
    U first = GET(0x08bdf7d8);

    // An occluded player can still have a valid camera. Recheck the actor
    // and its generation before carrying that view across a missing pose.
    if (result == MISSING) {
        ++P->absent;
        if (!P->hero || component(H->actor) != P->hero || !player_mesh(H->actor, H->mesh) ||
            GET(H->actor + 0x1c) != P->generation || owner != H->lastOwner ||
            H->camera != owner + 0x200 || !ram(H->camera, 0x100) ||
            GET(H->camera + 12) != 0x08b567e0)
            return INVALID_CONTEXT;
        int sight =
            ram(P->hero, 0x314) && GET(P->hero + 0x310) == 0x101 && GET(H->actor + 0x38) == 0x2701;
        if (!sight && (!H->fast || H->extra[MISSING_FRAMES] >= 8))
            return INVALID_CONTEXT;
        for (U j = 0; j < H->worlds; j++)
            if (WORLD_LIST[j].model == H->actor + 0x50)
                return INVALID_WORLD;
        health(P->hero, serial);
        if (P->hurt)
            ++P->missingAfterDamage;
        if (H->views > 7 && !select_views(start, end))
            return INVALID_VIEW;
        U *v[VIEWS];
        v[3] = 0;
        for (U i = 0; i < 7; i++) {
            U ix = i + (H->views > 7 && i >= 3);
            U p = H->packets[ix];
            if (p < start || p > end - 52 || (p & 3) || (ix && p < H->packets[ix - 1] + 52))
                return INVALID_VIEW;
            U *packetStart = PTR(p | GE);
            if (*packetStart != 0x3c000000 || !packet(packetStart + 1, 0x3d))
                return INVALID_VIEW;
            v[i + (i >= 3)] = packetStart + 1;
        }
        for (U j = 0; j < 9; ++j)
            if (v[4][j] != v[5][j] || v[4][j] != v[6][j])
                return INVALID_VIEW;
        for (U j = 9; j < 12; ++j)
            if (v[5][j] & 0xffffff)
                return INVALID_VIEW;
        const float *eye = (const float *)(H->camera + 0x84);
        float d[3];
        for (U j = 0; j < 3; j++)
            d[j] = eye[j] - S->eye[j];
        if (sight) {
            ++P->firstPerson;
            if (!H->fast || dot(d, d) > 4.0f || serial - S->lastPose > 2) {
                if (S->event != serial || !(dot(d, d) < 1.0e10f))
                    return STALE_POSE;
                S->active = 0;
                P->shadow = 0;
                interpolate(0, 0, v, 0, eye, 0);
                S->lastPose = serial;
                ++S->raw;
                ++S->cuts;
                return ACCEPTED;
            }
        }
        if (!(dot(d, d) <= 4.0f) || serial - S->lastPose > 2)
            return STALE_POSE;
        P->shadow = 0;
        ++H->extra[MISSING_FRAMES];
        ++H->extra[MISSING_TOTAL];
        S->active = 0;
        if (S->event == serial && serial - S->lastPose == 2) {
            if (H->worlds < WORLD_CAP)
                swarm(v, (const float *)(H->camera + 0x84), 1);
            interpolate(0, 0, v, 0, (const float *)(H->camera + 0x84), 1);
            if (H->views > 8)
                repeat_camera(v[4]);
            ++P->viewOnly;
            S->lastPose = serial;
            S->mode = 2;
            ++S->mixed;
        } else
            ++S->raw;
        return ACCEPTED;
    }

    // Find a unique world matrix for the player in this camera pass.
    ++P->found;
    if (actor != first)
        ++P->different;
    if (H->views < 8 || !select_views(start, end))
        return INVALID_VIEW;
    U palette = base + 64 * slot;
    U cursor = 0, camera = 0;
    for (U i = 0; i < H->worlds; ++i) {
        World *r = WORLD_LIST + i;
        if (r->model != actor + 0x50)
            continue;
        U p = r->addr & ~GE;
        if (p < start + 80 || p > end - 52 || cursor)
            return INVALID_WORLD;
        cursor = p;
        camera = r->camera;
    }
    if (!cursor || !ram(camera, 0x100))
        return INVALID_WORLD;
    U *root = PTR((cursor | GE) + 4), *bones = PTR(palette);
    if (root[-1] != 0x3a000000 || root[-21] != (0xb2000000 | (palette & 0xffffff)) ||
        root[-17] != 0xee00147f || !packet(root, 0x3b))
        return INVALID_ROOT;
    U *view[VIEWS];
    for (U i = 0; i < VIEWS; ++i) {
        U p = H->packets[i];
        if (p < start || p > end - 52 || (p & 3) || (i && p < H->packets[i - 1] + 52))
            return INVALID_VIEW;
        view[i] = PTR((p | GE) + 4);
        if (view[i][-1] != 0x3c000000 || (view[i][0] >> 24) != 0x3d)
            return INVALID_VIEW;
    }
    if (H->packets[3] < start + 52 || view[5] >= root || root >= view[6])
        return INVALID_VIEW;
    U *shadow = view[3] - 13;
    if (shadow[-1] != 0x3a000000 || !packet(shadow, 0x3b))
        return INVALID_VIEW;

    // A respawn or camera change invalidates the previous transform history.
    U generation = GET(actor + 0x1c);
    if (P->hero != hero || P->generation != generation) {
        P->shadow = 0;
        H->extra[MISSING_FRAMES] = 0;
        S->active = 0;
    }
    health(hero, serial);
    P->hero = hero;
    P->generation = generation;
    // Queue traversal is ordered, but the first caster can be somebody
    // else. Leave shadow matrices alone unless that specific pass is known.
    if (first != actor || (H->views & 1) || GET(0x08b44fa0) != (H->views - 6) / 2) {
        shadow = 0;
        P->shadow = 0;
        ++P->skipShadow;
    }
    if (S->active &&
        (actor != H->actor || owner != H->lastOwner || mesh != H->mesh || camera != H->camera)) {
        ++S->cuts;
        S->active = 0;
    }
    H->actor = actor;
    H->mesh = mesh;
    H->camera = camera;
    H->lastOwner = owner;
    H->lastIndex = idx;
    H->lastSlot = slot;
    S->palette = palette;
    S->root = (U)root;
    S->view = (U)view[5];

    // Between simulation ticks, reuse the existing pose without blending twice.
    if (S->event != serial && H->fast && serial - S->lastPose == 1) {
        ++S->raw;
        return ACCEPTED;
    }
    if (S->event != serial)
        return STALE_POSE;
    for (U i = 0; i < 7; ++i)
        if (i != 3 && !packet(view[i], 0x3d))
            return INVALID_VIEW;
    for (U j = 0; j < 9; ++j)
        if (view[4][j] != view[5][j] || view[4][j] != view[6][j])
            return INVALID_VIEW;
    for (U j = 9; j < 12; ++j)
        if (view[5][j] & 0xffffff)
            return INVALID_VIEW;
    for (U i = 0; i < BONES; ++i)
        if (!packet(bones + 16 * i, 0x2b) || bones[16 * i + 12] != 0x0b000000)
            return INVALID_BONES;
    const float *eye = (const float *)(camera + 0x84);
    float d[3];
    for (U j = 0; j < 3; ++j)
        d[j] = unpack(root[9 + j]) - (*(float *)(actor + 0x80 + 4 * j) - eye[j]);
    if (!(dot(d, d) < 0.0001f))
        return POSITION_MISMATCH;
    int mix = S->active;
    if (mix) {
        for (U j = 0; j < 3; ++j)
            d[j] = eye[j] - S->eye[j];
        int cut = serial - S->lastPose != 2 || dot(d, d) > 4.0f;
        for (U j = 0; j < 3; ++j)
            d[j] = unpack(root[9 + j]) - S->world.v[9 + j];
        if (cut || dot(d, d) > 4.0f) {
            ++S->cuts;
            mix = 0;
        }
    }

    // After occlusion the camera can interpolate while the body reseeds.
    int resume = H->fast && H->extra[MISSING_FRAMES] && serial - S->lastPose == 2;
    H->extra[MISSING_FRAMES] = 0;
    swarm(view, eye, mix || resume);
    attachment(base, total, end, root, view[6], eye, mix);
    if (resume)
        mix = 2;
    interpolate(bones, root, view, shadow, eye, mix);
    if (mix && H->views > 8)
        repeat_camera(view[4]);
    S->active = 1;
    S->lastPose = serial;
    if (mix) {
        ++S->mixed;
        S->mode = mix;
    } else
        ++S->raw;
    return ACCEPTED;
}
