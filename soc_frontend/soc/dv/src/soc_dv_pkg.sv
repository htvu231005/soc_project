`timescale 1ns/1ps
// UVM 1.2 environment for soc_fabric.
package soc_dv_pkg;
    import uvm_pkg::*;
    `include "uvm_macros.svh"

    `include "soc_dv_defs.svh"
    `include "axil_agent.svh"
    `include "soc_cov.svh"
    `include "soc_io_agents.svh"
    `include "soc_checker.svh"
    `include "soc_env.svh"
    `include "soc_vseqs.svh"
    `include "soc_tests.svh"
endpackage
