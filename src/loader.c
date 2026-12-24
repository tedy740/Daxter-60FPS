#include <pspkernel.h>

#include "loader.h"

typedef struct { uint32_t pc, size, before, after; } Range;
typedef struct { uint32_t pc, mask; } Edit;
typedef struct { uint32_t offset, size, source; } Segment;

#include "payload-v.h"

#define COUNT(array) (sizeof(array) / sizeof((array)[0]))
#define REQUIRED_TEXT_END 0x08b32b1cu

_Static_assert(V_SIZE == ARENA_SIZE, "Unexpected arena size");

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

static int verify(const volatile uint32_t *text, int patched)
{
    for (uint32_t i = 0; i < COUNT(ranges); ++i) {
        const Range *range = ranges + i;
        if (crc32(text + (range->pc - GAME_TEXT) / 4, range->size) !=
            (patched ? range->after : range->before))
            return 0;
    }
    return 1;
}

// Applying the same XOR masks a second time restores the original words.
static void toggle(volatile uint32_t *text)
{
    for (uint32_t i = 0; i < COUNT(delta); ++i)
        text[(delta[i].pc - GAME_TEXT) / 4] ^= delta[i].mask;
    for (uint32_t i = 0; i < COUNT(ranges); ++i)
        refresh(ranges[i].pc, ranges[i].size);
}

int install_patch(volatile uint32_t *text, uint32_t address, uint32_t size,
                  volatile uint32_t *arena)
{
    if (!text || !arena || address != GAME_TEXT || size < REQUIRED_TEXT_END - GAME_TEXT ||
        size > ARENA_ADDRESS - GAME_TEXT || !verify(text, 0))
        return 0;

    // The packed stream omits zero-filled spans. Segment offsets are in bytes.
    for (uint32_t i = 0; i < V_SIZE / 4; ++i)
        arena[i] = 0;
    for (uint32_t i = 0; i < COUNT(segments); ++i) {
        const Segment *segment = segments + i;
        for (uint32_t j = 0; j < segment->size / 4; ++j)
            arena[segment->offset / 4 + j] = stream[segment->source / 4 + j];
    }

    // Only redirect execution once the entire arena is ready.
    refresh(ARENA_ADDRESS, V_SIZE);
    if (crc32(arena, V_SIZE) != V_CRC)
        return 0;

    toggle(text);
    if (verify(text, 1))
        return 1;

    toggle(text);
    return verify(text, 0) ? 0 : -1;
}
