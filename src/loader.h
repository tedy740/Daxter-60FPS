#ifndef DAXTER60_LOADER_H
#define DAXTER60_LOADER_H

#include <stdint.h>

// Branch targets in the payload assume these addresses.
#define GAME_TEXT      0x08804000u
#define ARENA_ADDRESS  0x09ff0000u
#define ARENA_SIZE     0xf000u

typedef enum { REGION_UNKNOWN, REGION_EU, REGION_US } Region;

// 1 installed, 0 unchanged or restored, -1 rollback failed.
// Only a return value of 0 allows the caller to free the arena.
int install_patch(volatile uint32_t *text, uint32_t address, uint32_t size,
                  volatile uint32_t *arena, Region region);

#endif
