// Exercise the complete installation and rollback path on synthetic input.
#include <assert.h>
#include <string.h>

#include "../src/loader.c"

#define WORDS ((REQUIRED_TEXT_END - GAME_TEXT) / 4)

static uint32_t original[WORDS], text[WORDS], patched[WORDS];
static uint32_t block[ARENA_SIZE / 4 + 2];
static uint32_t *const arena = block + 1;
static int damage_arena, damage_text;
static unsigned text_flushes, arena_flushes;
static void *dirty;
static unsigned dirty_size;

void sceKernelDcacheWritebackInvalidateRange(void *base, unsigned size)
{
    assert(!dirty && base && size);
    assert((uintptr_t)base % 64 == 0 && size % 64 == 0);
    dirty = base;
    dirty_size = size;
}

void sceKernelIcacheInvalidateRange(void *base, unsigned size)
{
    assert(base == dirty && size == dirty_size);
    dirty = NULL;
    if ((uintptr_t)base == ARENA_ADDRESS) {
        ++arena_flushes;
        assert(size == ARENA_SIZE);
        if (damage_arena)
            arena[9] ^= 1;
    } else {
        if (damage_text) {
            text[(ranges[0].pc - GAME_TEXT) / 4] ^= 1;
            damage_text = 0;
        }
        const Range *range = &ranges[text_flushes++ % COUNT(ranges)];
        assert((uintptr_t)base == (range->pc & ~63u));
        assert((uintptr_t)base + size == ((range->pc + range->size + 63u) & ~63u));
    }
}

static void prepare_text(void)
{
    for (unsigned i = 0; i < WORDS; ++i)
        original[i] = 0xa5a50000u + i;
    memcpy(text, original, sizeof(text));
    memcpy(patched, original, sizeof(patched));

    for (unsigned i = 0; i < COUNT(delta); ++i) {
        uint32_t offset = delta[i].pc - GAME_TEXT;
        assert(offset % 4 == 0 && offset < sizeof(patched));
        patched[offset / 4] ^= delta[i].mask;
    }

    // Only the temporary test header has writable checksums. For a fixed
    // length, the CRC change from the same XOR edits is independent of input.
    for (unsigned i = 0; i < COUNT(ranges); ++i) {
        Range *range = &ranges[i];
        uint32_t offset = range->pc - GAME_TEXT;
        assert(offset % 4 == 0 && offset < sizeof(text));
        assert(range->size && range->size <= sizeof(text) - offset);
        uint32_t before = crc32(original + offset / 4, range->size);
        uint32_t after = crc32(patched + offset / 4, range->size);
        assert((before ^ after) == (range->before ^ range->after));
        range->before = before;
        range->after = after;
    }
}

static int attempt(void)
{
    return install_patch(text, GAME_TEXT, sizeof(text), arena);
}

static void reject_invalid_input(void)
{
    assert(!install_patch(NULL, GAME_TEXT, sizeof(text), arena));
    assert(!install_patch(text, GAME_TEXT, sizeof(text), NULL));
    assert(!install_patch(text, GAME_TEXT + 4, sizeof(text), arena));
    assert(!install_patch(text, GAME_TEXT, sizeof(text) - 1, arena));
    assert(!install_patch(text, GAME_TEXT, ARENA_ADDRESS - GAME_TEXT + 1, arena));
    for (unsigned i = 0; i < COUNT(ranges); ++i) {
        unsigned index = (ranges[i].pc - GAME_TEXT) / 4;
        text[index] ^= 1;
        assert(!attempt());
        text[index] ^= 1;
    }
    assert(!arena_flushes && !text_flushes && !dirty);
    assert(!memcmp(text, original, sizeof(text)));
}

static void check_rollback(void)
{
    // Reject a corrupted arena before changing any game instructions.
    damage_arena = 1;
    assert(!attempt());
    damage_arena = 0;
    assert(arena_flushes == 1 && !text_flushes);
    assert(!memcmp(text, original, sizeof(text)));

    // Force the verification after installation to fail.
    ranges[0].after ^= 1;
    assert(!attempt());
    ranges[0].after ^= 1;
    assert(!memcmp(text, original, sizeof(text)));
    assert(text_flushes == 2 * COUNT(ranges));

    // Simulate another writer touching a guarded instruction mid-install.
    // Undoing our own edits cannot restore the complete original range.
    damage_text = 1;
    assert(attempt() == -1);
    assert(text_flushes == 4 * COUNT(ranges));
    text[(ranges[0].pc - GAME_TEXT) / 4] ^= 1;
    assert(!memcmp(text, original, sizeof(text)));
}

static void check_success(void)
{
    assert(attempt() == 1);
    assert(!memcmp(text, patched, sizeof(text)));
    assert(!attempt());
    assert(arena_flushes == 4 && text_flushes == 5 * COUNT(ranges) && !dirty);
    assert(!memcmp(text, patched, sizeof(text)));
    assert(block[0] == 0xa5a5a5a5u && block[COUNT(block) - 1] == 0xa5a5a5a5u);
}

int main(void)
{
    memset(block, 0xa5, sizeof(block));
    prepare_text();
    reject_invalid_input();
    check_rollback();
    check_success();
    return 0;
}
