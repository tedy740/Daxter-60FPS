// Host tests only. These structures expose the fields used by the plugin.
#pragma once

#include <stddef.h>
#include <stdint.h>

typedef uint32_t u32;
typedef uint16_t u16;
typedef unsigned SceSize;
typedef int SceUID;

typedef struct {
    char modname[28];
    u32 text_addr;
    u32 text_size;
} SceModule;

enum { PSP_MODULE_KERNEL = 0x1000, PSP_MODULE_NO_STOP = 1 };

#define PSP_MODULE_INFO(name, flags, major, minor)                         \
    _Static_assert((flags) == (PSP_MODULE_KERNEL | PSP_MODULE_NO_STOP),     \
                   "Unexpected module flags");                             \
    static const char module_name[] = name

void sceKernelDcacheWritebackInvalidateRange(void *base, unsigned size);
void sceKernelIcacheInvalidateRange(void *base, unsigned size);
