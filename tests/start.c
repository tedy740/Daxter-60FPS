// Drive the ARK callback once per test process. All PSP addresses are tokens.
#include <assert.h>
#include <stdlib.h>
#include <string.h>

#include "../src/start.c"

static StartCallback handler;
static SceModule game = {"dax", GAME_TEXT, 0x3ee900};
static SceModule other = {"daxter", GAME_TEXT, 0x3ee900};
static SceModule *expected_module;
static const char *scenario;
static Region expected_region;
static int model, previous_result, dispatched, chained;
static int models, params, queries, allocs, heads, installs, frees;
enum { BLOCK_ID = 71 };

static int scenario_is(const char *name)
{
    return !strcmp(scenario, name);
}

static int prior_callback(SceModule *module)
{
    assert(module == expected_module);
    ++chained;
    return previous_result;
}

StartCallback sctrlHENSetStartModuleHandler(StartCallback next)
{
    assert(next && !handler);
    handler = next;
    return scenario_is("no_handler") ? NULL : prior_callback;
}

int sceKernelGetModel(void)
{
    assert(scenario_is("no_handler") || (chained == dispatched && !previous_result));
    assert(++models == 1);
    return model;
}

int sctrlGetInitPARAM(const char *key, u16 *type, u32 *size, void *buffer)
{
    int id = !strcmp(key, "DISC_ID");
    assert(models == 1 && !queries && (id || !strcmp(key, "DISC_VERSION")));
    assert(size && *size && buffer && !type);
    ++params;
    if (scenario_is(id ? "missing_id" : "missing_version"))
        return -1;

    const char *disc = expected_region == REGION_US ? "UCUS98618" : "UCES00044";
    const char *value = id ? disc : "1.00";
    if (id && scenario_is("wrong_id"))
        value = "UCUS98654";
    if (!id && scenario_is("wrong_version"))
        value = "1.01";
    if (id && scenario_is("id_suffix"))
        value = expected_region == REGION_US ? "UCUS98618X" : "UCES00044X";
    if (!id && scenario_is("version_suffix"))
        value = "1.000";

    size_t count = strlen(value) + !scenario_is("unterminated");
    assert(count <= *size);
    memcpy(buffer, value, count);
    *size = (u32)count;
    if (scenario_is(id ? "empty_id" : "empty_version"))
        *size = 0;
    if (scenario_is(id ? "oversize_id" : "oversize_version"))
        *size = UINT32_MAX;
    return 0;
}

int sceKernelQueryMemoryPartitionInfo(int partition, PspSysmemPartitionInfo *info)
{
    assert(partition == 2 && info && info->size == sizeof(*info));
    assert(params == 2 && ++queries == 1);
    if (scenario_is("query_failed"))
        return -1;
    info->startaddr = scenario_is("alias") ? 0x88800000 : 0x08800000;
    if (scenario_is("wrong_base"))
        info->startaddr = 0x08900000;
    unsigned mib = scenario_is("large") ? 55 : scenario_is("small") ? 23 : 24;
    info->memsize = mib * 1024u * 1024u;
    return 0;
}

SceUID sceKernelAllocPartitionMemory(SceUID partition, const char *name, int type,
                                    SceSize size, void *address)
{
    assert(queries == 1 && ++allocs == 1);
    assert(partition == 2 && name && !strcmp(name, module_name));
    assert(type == PSP_SMEM_Addr && size == 0xf000 && (uintptr_t)address == 0x09ff0000);
    return scenario_is("allocation_failed") ? -1 : BLOCK_ID;
}

void *sceKernelGetBlockHeadAddr(SceUID id)
{
    assert(id == BLOCK_ID && allocs == 1 && ++heads == 1);
    if (scenario_is("null_block"))
        return NULL;
    return (void *)(uintptr_t)(scenario_is("wrong_block") ? 0x09fe0000 : 0x09ff0000);
}

int install_patch(volatile uint32_t *text, uint32_t pc, uint32_t size,
                  volatile uint32_t *arena, Region region)
{
    assert(region == expected_region);
    assert(heads == 1 && ++installs == 1 && !frees);
    assert((uintptr_t)text == game.text_addr && pc == game.text_addr);
    assert(size == game.text_size && (uintptr_t)arena == 0x09ff0000);
    if (scenario_is("rollback_failed"))
        return -1;
    if (scenario_is("wrong_code") || scenario_is("rolled_back"))
        return 0;
    return 1;
}

int sceKernelFreePartitionMemory(SceUID id)
{
    assert(id == BLOCK_ID && heads == 1 && ++frees == 1);
    return 0;
}

static void invoke(SceModule *module, int result)
{
    expected_module = module;
    previous_result = result;
    ++dispatched;
    int before = chained;
    assert(handler(module) == (scenario_is("no_handler") ? 0 : result));
    assert(chained == before + !scenario_is("no_handler"));
}

int main(int argc, char **argv)
{
    assert(argc == 9);
    scenario = argv[1];
    model = atoi(argv[2]);
    expected_region = !strcmp(argv[8], "US") ? REGION_US : REGION_EU;
    if (expected_region == REGION_US)
        game.text_size = 0x3ee700;
    assert(!strcmp(module_name, "Daxter60Full"));
    assert(module_start(0, NULL) == 0 && handler);

    invoke(NULL, 0);
    invoke(&other, 0);
    if (!scenario_is("no_handler")) {
        invoke(&game, -21);
        invoke(&game, 1);
    }
    assert(!models && !params && !queries && !allocs && !heads && !installs && !frees);

    invoke(&game, 0);
    assert(models == 1);
    assert(params == atoi(argv[3]) && queries == atoi(argv[4]) && allocs == atoi(argv[5]));
    assert(heads == (allocs && !scenario_is("allocation_failed")));
    assert(installs == atoi(argv[6]) && frees == atoi(argv[7]));

    // A second notification must chain to the old handler without reinstalling.
    invoke(&game, 0);
    invoke(&other, -8);
    assert(models == 1 && installs == atoi(argv[6]) && frees == atoi(argv[7]));
    return 0;
}
