/* Offsets form the ABI between game calls, assembly and C. Leave the holes
   zeroed for the runtime capture tables, pose history and GE scratch space. */
ENTRY(render)
SECTIONS {
  .xyz        (arena + 0x0000) : { *(.xyz) }
  .viewtail   (arena + 0x0180) : { *(.viewtail) }
  .submit     (arena + 0x0300) : { *(.submit) }
  ASSERT(. <= arena + 0x400, "submission overlaps effects")
  .phase      (arena + 0x0d80) : { *(.phase) }
  .vertices   (arena + 0x0e80) : { *(.vertices) }
  .consume    (arena + 0x0f00) : { *(.consume) }
  ASSERT(. <= arena + 0x1000, "queue overlaps world list")
  .checks     (arena + 0x1d00) : { *(.checks) }
  ASSERT(. <= arena + 0x2000, "queue overlaps frame data")
  .present    (arena + 0x2100) : { *(.display) }
  .mount      (arena + 0x2200) : { *(.mount) *mount.o(.text.ram .rodata*) }
  .prepare    (arena + 0x2630) : { *(.prepare) }
  .hooks      (arena + 0x2800) : { *(.hooks) }
  ASSERT(. <= arena + 0x2b00, "hooks overlap attachment")
  .recovery   (arena + 0x2c80) : { *(.recovery) }
  ASSERT(. <= arena + 0x2d64, "recovery overlaps state")
  .enabled    (arena + 0x3000) : { LONG(0xda606002) }
  .text       (arena + 0x4000) : { *(.entry) *(.text*) }
  .rodata : { *(.rodata* .srodata*) }
  .data : { *(.data* .sdata* .got) }
  .bss : { *(.bss* .sbss*) }
  .worldtail : { *(.worldtail) }
  ASSERT(retry == arena + 0x456c, "retry entry moved")
  ASSERT(still_held == arena + 0x4770, "hold entry moved")
  ASSERT(render == arena + 0x4000, "render entry moved")
  ASSERT(mount_render == arena + 0x2200, "mount entry moved")
  ASSERT(. <= arena + 0x8000, "renderer overlaps scene code")
  /DISCARD/ : { *(.MIPS.abiflags .reginfo .pdr .comment .note* .eh_frame*) }
}
