#include <pspkernel.h>
#include <pspsysmem_kernel.h>

#include "loader.h"

#define MODULE "Daxter60Full"
#define GAME_PARTITION 2
#define GAME_MEMORY (24u * 1024u * 1024u)

PSP_MODULE_INFO(MODULE, PSP_MODULE_KERNEL | PSP_MODULE_NO_STOP, 0, 99);

// See imports.S for the two ARK entry points.
typedef int (*StartCallback)(SceModule *);
extern StartCallback sctrlHENSetStartModuleHandler(StartCallback callback);
extern int sctrlGetInitPARAM(const char *key, u16 *type, u32 *size, void *value);

static StartCallback previous;
static int handled;

static int matches(const char *s, const char *expected)
{
    while (*expected && *s == *expected) {
        ++s;
        ++expected;
    }
    return *s == *expected;
}

static int read_parameter(const char *key, char value[32])
{
    u32 size = 31;
    if (sctrlGetInitPARAM(key, 0, &size, value) != 0 || !size || size > 31)
        return 0;
    value[size] = '\0';
    return 1;
}

static Region detect_region(void)
{
    // Kernel board IDs cover several revisions of the PSP-3000.
    switch (sceKernelGetModel()) {
    case 0:   // 01g
    case 1:   // 02g
    case 2:   // 03g
    case 3:   // 04g
    case 4:   // 05g, Go
    case 6:   // 07g
    case 8:   // 09g
    case 10:  // 11g, Street
        break;
    default:
        return REGION_UNKNOWN;
    }

    char disc[32] = {0}, version[32] = {0};
    Region region;
    if (!read_parameter("DISC_ID", disc))
        return REGION_UNKNOWN;
    if (matches(disc, "UCES00044"))
        region = REGION_EU;
    else if (matches(disc, "UCUS98618"))
        region = REGION_US;
    else
        return REGION_UNKNOWN;
    if (!read_parameter("DISC_VERSION", version) || !matches(version, "1.00"))
        return REGION_UNKNOWN;

    // Accept either alias of the standard 24 MiB game partition.
    PspSysmemPartitionInfo info = {.size = sizeof(info)};
    if (sceKernelQueryMemoryPartitionInfo(GAME_PARTITION, &info) != 0 ||
        (info.startaddr != 0x08800000u && info.startaddr != 0x88800000u) ||
        info.memsize != GAME_MEMORY)
        return REGION_UNKNOWN;
    return region;
}

static void install(SceModule *game, Region region)
{
    int id = sceKernelAllocPartitionMemory(GAME_PARTITION, MODULE, PSP_SMEM_Addr,
                                          ARENA_SIZE, (void *)ARENA_ADDRESS);
    if (id < 0)
        return;

    volatile uint32_t *arena = sceKernelGetBlockHeadAddr(id);
    volatile uint32_t *text = (volatile uint32_t *)(uintptr_t)game->text_addr;

    // A failed rollback may leave a live branch into the arena.
    if (arena != (volatile uint32_t *)ARENA_ADDRESS ||
        install_patch(text, game->text_addr, game->text_size, arena, region) == 0)
        sceKernelFreePartitionMemory(id);
}

static int on_start(SceModule *game)
{
    int result = previous ? previous(game) : 0;
    if (result || handled || !game || !matches(game->modname, "dax"))
        return result;

    handled = 1;
    Region region = detect_region();
    if (region != REGION_UNKNOWN)
        install(game, region);
    return result;
}

int module_start(SceSize size, void *arg)
{
    (void)size;
    (void)arg;
    previous = sctrlHENSetStartModuleHandler(on_start);
    return 0;
}
