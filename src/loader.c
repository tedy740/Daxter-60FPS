#include <pspkernel.h>

#include "loader.h"

typedef struct { uint32_t pc, size, before, after; } Range;
typedef struct { uint32_t pc, mask; } Edit;
typedef struct { uint32_t offset, size, source; } Segment;

#include "payload-v.h"

#define COUNT(array) (sizeof(array) / sizeof((array)[0]))
#define TEXT_END_EU 0x08b32b1cu
#define TEXT_END_US 0x08b328d4u

_Static_assert(V_SIZE == ARENA_SIZE, "Unexpected arena size");
_Static_assert(COUNT(ranges) == COUNT(ranges_us), "Region guard count mismatch");
_Static_assert(COUNT(delta) == COUNT(delta_us), "Region edit count mismatch");

static void refresh(uint32_t pc, uint32_t size)
{
    // Write data back before invalidating the corresponding instruction lines.
    uint32_t start = pc & ~63u;
    uint32_t end = (pc + size + 63u) & ~63u;
    sceKernelDcacheWritebackInvalidateRange((void *)(uintptr_t)start, end - start);
    sceKernelIcacheInvalidateRange((void *)(uintptr_t)start, end - start);
}

static uint32_t crc32(const volatile uint32_t *data, uint32_t size)
{
    const volatile unsigned char *bytes = (const volatile unsigned char *)data;
    uint32_t value = ~0u;
    for (uint32_t i = 0; i < size; ++i) {
        value ^= bytes[i];
        for (uint32_t bit = 0; bit < 8; ++bit)
            value = (value >> 1) ^ (0xedb88320u & (0u - (value & 1u)));
    }
    return ~value;
}

static int verify(const volatile uint32_t *text, const Range *guards, int patched)
{
    for (uint32_t i = 0; i < COUNT(ranges); ++i) {
        const Range *range = guards + i;
        if (crc32(text + (range->pc - GAME_TEXT) / 4, range->size) !=
            (patched ? range->after : range->before))
            return 0;
    }
    return 1;
}

// Applying the same XOR masks a second time restores the original words.
static void toggle(volatile uint32_t *text, const Range *guards, const Edit *edits)
{
    for (uint32_t i = 0; i < COUNT(delta); ++i)
        text[(edits[i].pc - GAME_TEXT) / 4] ^= edits[i].mask;
    for (uint32_t i = 0; i < COUNT(ranges); ++i)
        refresh(guards[i].pc, guards[i].size);
}

int install_patch(volatile uint32_t *text, uint32_t address, uint32_t size,
                  volatile uint32_t *arena, Region region)
{
    if (region != REGION_EU && region != REGION_US)
        return 0;
    const int us = region == REGION_US;
    const Range *guards = us ? ranges_us : ranges;
    const Edit *edits = us ? delta_us : delta;
    uint32_t end = us ? TEXT_END_US : TEXT_END_EU;
    if (!text || !arena || address != GAME_TEXT || size < end - GAME_TEXT ||
        size > ARENA_ADDRESS - GAME_TEXT || !verify(text, guards, 0))
        return 0;

    // The packed stream omits zero-filled spans. Segment offsets are in bytes.
    for (uint32_t i = 0; i < V_SIZE / 4; ++i)
        arena[i] = 0;
    for (uint32_t i = 0; i < COUNT(segments); ++i) {
        const Segment *segment = segments + i;
        for (uint32_t j = 0; j < segment->size / 4; ++j)
            arena[segment->offset / 4 + j] = stream[segment->source / 4 + j];
    }
    // Both versions share one packed renderer. US offsets are relative to the arena.
    if (us) {
        for (uint32_t i = 0; i < COUNT(arena_us); ++i)
            arena[arena_us[i].pc / 4] ^= arena_us[i].mask;
    }

    // Only redirect execution once the entire arena is ready.
    refresh(ARENA_ADDRESS, V_SIZE);
    if (crc32(arena, V_SIZE) != (us ? V_CRC_US : V_CRC))
        return 0;

    toggle(text, guards, edits);
    if (verify(text, guards, 1))
        return 1;

    toggle(text, guards, edits);
    return verify(text, guards, 0) ? 0 : -1;
}
