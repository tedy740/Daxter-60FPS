#pragma once

// The capture hooks and frame scheduler use fixed offsets into these structures.
typedef unsigned U;
typedef struct {
    float v[12];
} Mat;
typedef union {
    float f;
    U u;
} Bits;
enum { BONES = 47, VIEWS = 8 };
typedef struct {
    U enabled, active, seen, mixed, raw, rejected, cuts, reason;
    U serial, root, palette, view, words, event, index, mode;
    float eye[3];
    Mat world, camera, sky, shadow, bones[BONES];
    U lastPose;
} State;
_Static_assert(sizeof(State) == 2528, "pose history layout");
#define PTR(a) ((U *)(a))
#define GET(a) (*PTR(a))
#define S ((State *)(PATCH_BASE + 0x3000u))
#define MAGIC 0xda606002u
#define NOINLINE __attribute__((noinline))

// Display timestamps and identity fields. Keep unused slots in the ABI.
typedef struct {
    U syncIn, syncOut, present, previous, reserved, end, armed;
    U hero, generation, hp, shadow;
    U found, different, absent, badModel, ambiguous, badSlot;
    U viewOnly, damage, missingAfterDamage, stale, skipShadow;
    U padding[14];
    U hurtAt, hurt, firstPerson, trimmedFrames;
} Profile;
_Static_assert(sizeof(Profile) == 0xa0, "profile layout");
#define P ((Profile *)(PATCH_BASE + 0x2000u))

typedef struct {
    U model, addr, camera, pad;
} World;
typedef struct {
    U actor, slot, mesh, pad;
} Skin;
typedef struct {
    U fast, owner, timer, worlds, views, skins;
    U actor, camera, mesh, lastOwner, lastIndex, lastSlot;
    U numViews, numWorlds, numSkins, ready;
    U packets[12];
    U failures[12];
    U extra[24]; // Shared frame counters. See display/frame.S.
    World world[48];
    Skin skin[32];
} Capture;
enum { MISSING_FRAMES = 10, MISSING_TOTAL = 11 };
_Static_assert(__builtin_offsetof(Capture, extra) == 0xa0, "frame counter offset");
_Static_assert(__builtin_offsetof(Capture, world) == 0x100, "world offset");
_Static_assert(__builtin_offsetof(Capture, skin) == 0x400, "skin offset");
_Static_assert(sizeof(Capture) == 0x600, "capture layout");
#define H ((Capture *)(PATCH_BASE + 0x3a00u))
#define GE 0x40000000u
#define WORLD_LIST ((World *)(PATCH_BASE + 0x1000u))
#define WORLD_CAP 128u
#define VIEW_LIST PTR(PATCH_BASE + 0xd00u)
#define VIEW_CAP 24u
_Static_assert(0xd00 + VIEW_CAP * sizeof(U) <= 0xd80, "views overlap phase timer");
_Static_assert(0x1000 + WORLD_CAP * sizeof(World) <= 0x1800, "world overlaps code");
NOINLINE
static int ram(U p, U n) { return p >= 0x08804000 && p <= 0x0a000000 - n && !(p & 3); }

static inline U pack(float f, U tag) { return (((Bits){.f = f}).u >> 8) | tag; }
