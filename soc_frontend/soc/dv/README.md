# SoC UVM verification scaffold

This directory establishes the UVM compile structure, pin interfaces, passive AXI observation on the existing `soc_top`, an AXI-Lite master agent for module-level harnesses, basic protocol assertions, and a Questa runner.

Run from the repository root:

```powershell
python soc/dv/sim/run_uvm.py --compile-only
python soc/dv/sim/run_uvm.py --test smoke_test --plusarg SRAM_INIT=soc/build/sw/<image>.hex
```

## Integration boundary

The present `soc_top` exposes only clock/reset, UART, GPIO, and halt pins. Its AXI links are internal signals driven by the CPU and interconnect. `tb_top.sv` therefore connects the AXI interfaces as passive hierarchical probes; it does not connect the active AXI driver to the DUT. Direct AXI stimulus must use a separate module-level test harness that instantiates the target (`soc_axil_sram`, `soc_axil2apb`, `soc_accel`, or the crossbar) and wires the active agent to its slave/master ports. Firmware-mode tests use `.hex` preload through the existing SRAM model.

The scoreboard, RAL map, UART/GPIO agents, functional sequences and named tests are initial scaffolds. They still need register models, expected-value checking, stimulus, and pass/fail criteria before they constitute the detailed regression matrix. Coverage currently samples observed address region/read-write/byte strobe; response class, source port, contention, accelerator operand boundaries, UART conditions, and reset phases remain to be added. `soc_bind.sv` checks AXI hold-stability on the CPU I/D links only.

The runner currently targets Questa (`vlog`/`vsim`) with UVM available. It compiles and runs the scaffold; the legacy `soc/scripts/run_soc_tests.py` remains the executable functional regression until each UVM test is implemented.
