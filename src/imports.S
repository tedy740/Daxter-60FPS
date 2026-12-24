/* ARK resolves these two SystemCtrlForKernel imports at load time. */
#include <pspimport.s>

IMPORT_START SystemCtrlForKernel, 0x00090000
IMPORT_FUNC SystemCtrlForKernel, 0x1C90BECB, sctrlHENSetStartModuleHandler
IMPORT_FUNC SystemCtrlForKernel, 0xFCE44FB8, sctrlGetInitPARAM
