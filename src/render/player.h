#pragma once

// The verified #dax component is also used by the damage handler. Another
// skinned object (e.g. the weapon) can have the same component, so require a
// reverse link to this actor. A vehicle can own the model's scene node.
static NOINLINE U component(U actor)
{
    if (!ram(actor, 0x2a4) || GET(actor + 0xc) != 0x08b55cc8 || GET(actor + 0x20) != actor)
        return 0;
    U hero = GET(actor + 0x40);
    if (!ram(hero, 0xa4) || GET(hero + 0xc) != 0x08b578f0 || GET(hero + 0x10) != 0x23646178 ||
        GET(hero + 0x90) != actor)
        return 0;
    return hero;
}
static int player_mesh(U actor, U mesh)
{
    return ram(mesh, 0x1e0) && GET(actor + 0x130) == mesh && GET(mesh + 0xc) == 0x08b55c80 &&
           GET(mesh + 0x1dc) == BONES;
}
// A zero result is a unique validated skin. A missing skin can be a flash
// after damage. Inconsistent data must never opt into that fallback.
enum { FOUND, MISSING, BAD_MODEL, DUPLICATE, BAD_SLOT };
static NOINLINE U identify(const Skin *list, U n, U total, Skin *pick, U *hero)
{
    if (n >= 32 || total > 1024)
        return BAD_SLOT;
    U ok = 0;
    for (U i = 0; i < n; ++i) {
        U a = list[i].actor, c = component(a);
        if (!c)
            continue;
        if (ok)
            return DUPLICATE;
        if (!player_mesh(a, list[i].mesh))
            return BAD_MODEL;
        if (total < BONES || list[i].slot > total - BONES)
            return BAD_SLOT;
        pick->actor = a;
        pick->mesh = list[i].mesh;
        pick->slot = list[i].slot;
        *hero = c;
        ok = 1;
    }
    if (!ok)
        return MISSING;
    // Never edit a palette if a second actor claims the same starting slot.
    for (U i = 0; i < n; ++i)
        if (list[i].slot == pick->slot && list[i].actor != pick->actor)
            return BAD_SLOT;
    return FOUND;
}
