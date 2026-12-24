#pragma once

// The probe keeps the real list in VIEW_LIST. Expose only the eight known
// roles to the normal player, camera and GE validators. Never reorder the GE
// list. An extra shadow has its own camera and restores the absolute view.
static NOINLINE int select_views(U start, U end)
{
    U n = H->views, lead = n & 1, last = n - 4;
    for (U i = 0; i < n; ++i) {
        U p = VIEW_LIST[i];
        if (p < start || p > end - 52 || (p & 3) || (i && p < VIEW_LIST[i - 1] + 52))
            return 0;
    }
    // A shadow pair is a different camera followed 73 GE words later
    // by a full restoration. An optional leading shadow precedes the sky.
    if (n > 8) {
        U *main = PTR((VIEW_LIST[last] | GE) + 4);
        for (U i = 0; i < last; i++) {
            if (i >= lead && i < lead + 3)
                continue;
            U p = VIEW_LIST[i];
            if (p < start + 56 || VIEW_LIST[i + 1] - p != 73 * 4)
                return 0;
            U *s = PTR(p | GE), *r = PTR(VIEW_LIST[i + 1] | GE);
            if (s[-14] != 0xd504196e || s[-13] != 0x3a000000 || !packet(s - 12, 0x3b) ||
                *s != 0x3c000000 || !packet(s + 1, 0x3d) || r[-13] != 0x3a000000 ||
                *r != 0x3c000000 || !packet(r + 1, 0x3d))
                return 0;
            if (i >= lead) {
                // Only exact, independently validated duplicates can be updated.
                for (U j = 0; j < 12; ++j)
                    if (r[1 + j] != main[j])
                        return 0;
                ++i;
            }
        }
        // The sky can have a different translation from the main scene.
        U *a = PTR((VIEW_LIST[lead] | GE) + 4), *b = PTR((VIEW_LIST[lead + 2] | GE) + 4);
        for (U j = 0; j < 12; ++j)
            if (a[j] != b[j])
                return 0;
    }
    for (U i = 0; i < 4; i++) {
        H->packets[i] = VIEW_LIST[lead + i];
        H->packets[i + 4] = VIEW_LIST[last + i];
    }
    return 1;
}
static NOINLINE void repeat_camera(const U *camera)
{
    for (U i = 4 + (H->views & 1); i < H->views - 4; i += 2) {
        U *q = PTR((VIEW_LIST[i] | GE) + 4);
        for (U j = 0; j < 12; ++j)
            q[j] = camera[j];
    }
}
