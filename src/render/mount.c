// Submit the rider pose first. A mount may reuse it only on a verified match.
#include "state.h"

__attribute__((section(".mount"))) void mount_render(void)
{
    ((void (*)(void))(PATCH_BASE + 0x4000u))();
    if (S->enabled != MAGIC || !H->fast || S->mode != 1 || !S->active || H->numSkins < 2 ||
        H->numSkins >= 32 || H->numWorlds >= 128)
        return;
    // The verified player and the 11-bone model share a scene node.
    // No saved address, slot, map or ordering relative to other enemies.
    U node = GET(H->actor + 0x24);
    if (!ram(node, 0x200 + 0x2a4))
        return;
    U actor = node + 0x200;
    if (actor == H->actor || GET(actor + 0xc) != 0x08b55cc8 || GET(actor + 0x20) != actor ||
        GET(actor + 0x24) != node || GET(actor + 0x40))
        return;
    U mesh = GET(actor + 0x130);
    if (!ram(mesh, 0x1e0) || GET(mesh + 0xc) != 0x08b55c80 || GET(mesh + 0x18) != 0x217 ||
        GET(mesh + 0x24) != 0x2501 || GET(mesh + 0x1dc) != 11)
        return;
    U slot = 1024, addr = 0;
    for (U i = 0; i < H->numSkins; i++) {
        Skin *skin = H->skin + i;
        if (skin->actor != actor)
            continue;
        if (slot != 1024 || skin->mesh != mesh || skin->slot > 1013)
            return;
        slot = skin->slot;
    }
    if (slot < H->lastSlot + BONES || slot + 11 > GET(0x08b45730 + 4 * S->index))
        return;
    for (U i = 0; i < H->numWorlds; i++) {
        World *r = WORLD_LIST + i;
        if (r->model != actor + 0x50)
            continue;
        if (addr || r->camera != H->camera)
            return;
        addr = r->addr | GE;
    }
    if ((addr & 3) || addr < S->view + 48 + 80 || addr > (H->packets[6] | GE) - 52 ||
        !(addr + 52 <= S->root - 84 || addr >= S->root + 48 + 80))
        return;
    U *cmd = PTR(addr), *rider = PTR(S->root);
    U pal = GET(0x08b45728 + 4 * S->index) + 64 * slot;
    if (cmd[0] != 0x3a000000 || cmd[-20] != (0xb2000000 | (pal & 0xffffff)) ||
        cmd[-16] != 0xee00047f)
        return;
    // A real shared transform, not just nearby models. The pre-blend rider
    // matrix is saved bit-for-bit by midpoint(). Reject the entire update
    // if any input differs. Copy GE words only, never simulation data.
    for (U j = 0; j < 12; j++)
        if (cmd[1 + j] != pack(S->world.v[j], 0x3b000000) || (rider[j] >> 24) != 0x3b)
            return;
    for (U j = 0; j < 12; j++)
        cmd[1 + j] = rider[j];
    ++GET(PATCH_BASE + 0x20c0u);
}
