#pragma once

#include <pspkernel.h>

enum { PSP_SMEM_Addr = 2 };

typedef struct {
    SceSize size;
    u32 startaddr;
    u32 memsize;
} PspSysmemPartitionInfo;

int sceKernelGetModel(void);
int sceKernelQueryMemoryPartitionInfo(int partition, PspSysmemPartitionInfo *info);
SceUID sceKernelAllocPartitionMemory(SceUID partition, const char *name, int type,
                                    SceSize size, void *address);
void *sceKernelGetBlockHeadAddr(SceUID block);
int sceKernelFreePartitionMemory(SceUID block);
