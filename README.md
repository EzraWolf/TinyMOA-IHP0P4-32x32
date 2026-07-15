![](../../workflows/gds/badge.svg) ![](../../workflows/docs/badge.svg) ![](../../workflows/test/badge.svg) ![](../../workflows/fpga/badge.svg)

# TinyMOA 32x32 Core

Digital compute-in-memory (DCIM) 32x32 array core.

Documentation in progress.

Roughly equivalent DCIM vs SA comparison (32x32, 8b/8b weight/activation) using yosys XC7. Same operations/cycle, SA just has higher initial cycle latency to first MVM.

Systolic array (all exact precision):
- SA LUT+DSP: 7.31K LUTS, 11.8K FFs, 1024 DSPs (max?)
- SA LUT-only: **_211K LUTS_**, 11.8K FFs

XNOR-SRAM (benchmarked against SA LUT-only):
- DCIM-E (exact precision): 25.3K LUTs, 10.3K FFs, 0.00% RMSE, 8.34x LUT-efficient
- DCIM-S (single precision): 21.2K LUTs, 10.3K FFs, 4.03% RMSE, 9.96x LUT-efficient
- DCIM-D (double precision): 23.2K LUTs, 10.3K FFs, 6.76% RMSE, 9.08x LUT-effient

NOTE: DCIM-D doesnt map well on an FPGA. It's less LUT efficient but at the transistor/bitcell level it's still more space efficient.
