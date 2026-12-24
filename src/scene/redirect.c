/*
 * The producer has closed the GE list but has not written it back yet.
 * For eligible static meshes the GE can read vertices directly from RAM.
 * Copy only relocated commands to the unused half of the same list.
 */
typedef unsigned Word;

typedef struct {
    Word cursor, vertices, size, commands, length;
} Record;

typedef struct {
    Word count, redirected, bytes, reserved;
    Record records[96];
} Context;

_Static_assert(sizeof(Word) == 4 && sizeof(Context) == 1936, "record.S layout");

#define READ(addr) (*(volatile Word *)(addr))
#define LIST(addr) ((volatile Word *)((addr) | 0x40000000u))

/* Exclude both live list buffers, the vertex buffers and the palettes. */
static inline __attribute__((always_inline))
int independent(Word addr, Word size, Word pool)
{
    return !(addr & 15u) && addr >= 0x08be0000u && addr <= 0x09ef0000u - size &&
           (addr + size <= pool || addr >= pool + 0xa0000u);
}

static inline Word transfer(Word addr)
{
    return 0xb2000000u | (addr & 0xffffffu);
}

static inline Word stride(Word addr)
{
    return 0xb3000080u | ((addr >> 8) & 0xff0000u);
}

static inline Word shape(Word size)
{
    return 0xee00007fu | ((size - 512u) << 1);
}

/*
 * Require OFFSET, VTYPE, VADDR, one or more triangle strips and RET.
 * On failure, only unused scratch space has changed.
 */
static inline int relocate(const Record *record, volatile Word *out, Word padded)
{
    const Word *input = (const Word *)record->commands;
    Word i = 0, limit = record->length / 4;

    while (i + 5 <= limit) {
        Word vertex = input[i + 2];
        if (input[i] != 0x13041820u || input[i + 1] != 0x120001b9u ||
            (vertex & 0xff000003u) != 0x01000000u)
            return 0;

        Word offset = vertex & 0xffffffu;
        if (offset >= record->size)
            return 0;

        Word left = record->size - offset;
        out[i] = 0x13000000u | (record->vertices >> 8);
        out[i + 1] = 0x120001b9u;
        out[i + 2] = vertex + (record->vertices & 255u);
        i += 3;

        Word command = input[i];
        if (command >> 16 != 0x0404u)
            return 0;
        do {
            Word count = command & 65535u;
            if (count < 3u || count * 20u > left || i + 1 >= limit)
                return 0;
            left -= count * 20u;
            out[i++] = command;
            command = input[i];
        } while (command >> 16 == 0x0404u);

        if (command != 0x0b000000u)
            return 0;
        out[i++] = command;
    }

    /* Allow up to three zero words, then preserve the DMA padding. */
    if (!i || limit - i > 3)
        return 0;
    for (; i < limit; i++) {
        if (input[i])
            return 0;
        out[i] = 0;
    }
    for (; i < padded / 4; i++)
        out[i] = input[i];
    return 1;
}

void redirect(Context *ctx)
{
    Word count = ctx->count;
    ctx->count = 0;
    if (!count || count > 96u || READ(0x08b45800u))
        return;

    /* Only the two known 128 KiB lists can provide a scratch page. */
    Word index = READ(0x08b456fcu);
    if (index > 1u || READ(0x08b456f0u) != 0x20000u ||
        READ(0x08b456f4u) != 0x20000u || READ(0x08b456f8u) != 0x10000u)
        return;

    Word pool = READ(0x08b45718u);
    if ((pool & 63u) || pool < 0x08be0000u || pool > 0x09e60000u ||
        READ(0x08b4571cu) != pool + 0x20000u || READ(0x08b45720u) != pool + 0x40000u ||
        READ(0x08b45724u) != pool + 0x60000u || READ(0x08b45728u) != pool + 0x80000u ||
        READ(0x08b4572cu) != pool + 0x90000u)
        return;

    Word start = pool + 0x40000u + (index << 17), end = READ(0x08b45708u);
    if ((end & 3u) || end < start + 88 || end > start + 0x10000u ||
        LIST(end)[-2] != 0x0f000000u || LIST(end)[-1] != 0x0c000000u)
        return;

    Word next = start + 0x10000u;
    Word lower = start | 0x40000000u;
    Word limit = (end - 88u) | 0x40000000u;
    for (Word j = 0; j < count; j++) {
        const Record *record = &ctx->records[j];
        Word cursor = record->cursor;
        if (cursor < lower || cursor > limit || (cursor & 3u))
            continue;
        lower = cursor + 80u;

        Word n = record->size;
        if (n < MIN_DMA || n > 0x30000u || (n & 511u) || record->length < 20u ||
            record->length > 0x4000u || (record->length & 15u))
            continue;
        Word size = (record->length + 511u) & ~511u;
        if (next + size > start + 0x20000u || !independent(record->vertices, n, pool) ||
            !independent(record->commands, size, pool))
            continue;

        /* Verify the vertex, command and palette transfers before touching the list. */
        volatile Word *w = LIST(cursor);
        if (w[0] != transfer(record->vertices) || w[1] != stride(record->vertices) ||
            w[2] != 0xb4182000u || w[3] != 0xb5040080u || w[4] != shape(n) ||
            w[5] != 0xea000001u || w[6] != transfer(record->commands) ||
            w[7] != stride(record->commands) || w[8] != 0xb4182000u + n ||
            w[9] != 0xb5040080u || w[10] != shape(size) ||
            w[11] != 0xea000001u || (w[12] >> 24) != 0xb2u ||
            (w[13] & 0xfffeffffu) != 0xb3080080u ||
            w[14] != 0xb4182000u + n + size || w[15] != 0xb5040080u ||
            (w[16] & 0xfff003ffu) != 0xee00007fu ||
            0x182000u + n + size + 512u + ((w[16] & 0xffc00u) >> 1) > 0x200000u ||
            w[17] != 0xea000001u || w[18] != 0x13041600u || w[19] != 0x0a000000u)
            continue;

        if (!relocate(record, LIST(next), size))
            continue;
        w[6] = transfer(next);
        w[7] = stride(next);
        for (Word k = 0; k < 6; k++)
            w[k] = 0;

        /* Keep the compiler's register allocation. The release builder
         * replaces these two counters with a branch to the loop tail. */
        ctx->redirected++;
        ctx->bytes += n;
        next += size;
    }
}
