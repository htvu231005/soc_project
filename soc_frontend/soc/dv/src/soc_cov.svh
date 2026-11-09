// Functional coverage of the SoC fabric. Every bin is reachable by design;
// impossible combinations are listed as ignore_bins with the reason.

typedef enum int {TR_CTRL, TR_PRESCALE, TR_MTIME_LO, TR_MTIME_HI, TR_CMP_LO, TR_CMP_HI, TR_STATUS, TR_INVALID} timer_reg_e;
typedef enum int {UR_TXDATA, UR_RXDATA, UR_STATUS, UR_DIV, UR_INVALID} uart_reg_e;
typedef enum int {GR_DIN, GR_DOUT, GR_DIR, GR_SET, GR_CLR, GR_TGL, GR_INVALID} gpio_reg_e;
typedef enum int {AR_ID, AR_CTRL, AR_STATUS, AR_A, AR_B, AR_C, AR_INVALID} accel_reg_e;

class soc_cov extends uvm_component;
    `uvm_component_utils(soc_cov)

    // ---------------- master 0 (data port) transactions ----------------
    covergroup cg_m0 with function sample(region_e r, bit wr, bit [1:0] resp, bit [3:0] strb,
                                          int order, int addr_wait, int resp_wait, bit [2:0] prot);
        option.per_instance = 0;
        cp_region: coverpoint r;
        cp_wr: coverpoint wr;
        cp_resp: coverpoint resp { bins okay = {OKAY}; bins slverr = {SLVERR}; bins decerr = {DECERR}; }
        x_region_dir_resp: cross cp_region, cp_wr, cp_resp {
            // the address map fixes the response of each region
            ignore_bins sram_err   = binsof(cp_region) intersect {R_SRAM} && binsof(cp_resp) intersect {SLVERR, DECERR};
            ignore_bins periph_dec = binsof(cp_region) intersect {R_TIMER, R_UART, R_GPIO, R_ACCEL} &&
                                     binsof(cp_resp) intersect {DECERR};
            ignore_bins hole       = binsof(cp_region) intersect {R_APB_HOLE} && binsof(cp_resp) intersect {OKAY, DECERR};
            ignore_bins unmapped   = binsof(cp_region) intersect {R_UNMAPPED} && binsof(cp_resp) intersect {OKAY, SLVERR};
        }
        cp_strb: coverpoint strb iff (wr) {
            bins full = {4'hF}; bins byte0 = {4'h1}; bins byte1 = {4'h2}; bins byte2 = {4'h4}; bins byte3 = {4'h8};
            bins half_lo = {4'h3}; bins half_hi = {4'hC}; bins none = {4'h0};
            bins other = {4'h5, 4'h6, 4'h7, 4'h9, 4'hA, 4'hB, 4'hD, 4'hE};
        }
        cp_order: coverpoint order iff (wr) { bins aw_first = {0}; bins w_first = {1}; bins same_cycle = {2}; }
        x_region_order: cross cp_region, cp_order;
        cp_addr_wait: coverpoint addr_wait { bins none = {0}; bins short = {[1:2]}; bins long = {[3:$]}; }
        cp_resp_wait: coverpoint resp_wait { bins none = {0}; bins short = {[1:3]}; bins long = {[4:$]}; }
        x_dir_resp_wait: cross cp_wr, cp_resp_wait;
        cp_prot: coverpoint prot;
    endgroup

    // ---------------- master 1 (instruction port) transactions ----------------
    covergroup cg_m1 with function sample(bit is_sram, bit wr, bit [1:0] resp, int order, int resp_wait);
        option.per_instance = 0;
        cp_sram: coverpoint is_sram;
        cp_wr: coverpoint wr;
        cp_resp: coverpoint resp { bins okay = {OKAY}; bins decerr = {DECERR}; }
        x_all: cross cp_sram, cp_wr, cp_resp {
            ignore_bins sram_dec  = binsof(cp_sram) intersect {1} && binsof(cp_resp) intersect {DECERR};
            ignore_bins other_ok  = binsof(cp_sram) intersect {0} && binsof(cp_resp) intersect {OKAY};
        }
        cp_order: coverpoint order iff (wr) { bins aw_first = {0}; bins w_first = {1}; bins same_cycle = {2}; }
        cp_resp_wait: coverpoint resp_wait { bins none = {0}; bins waited = {[1:$]}; }
    endgroup

    // ---------------- crossbar situations (sampled per cycle) ----------------
    covergroup cg_xbar with function sample(bit ar_contend, bit aw_contend, bit rd_blk0, bit rd_blk1,
                                            bit wr_blk0, bit wr_blk1, bit s0_b2b, bit s2_b2b,
                                            bit s0_rw, bit s1_rw, bit s2_rw, bit w_wait_aw0, bit w_wait_aw1);
        option.per_instance = 0;
        cp_ar_contend: coverpoint ar_contend { bins hit = {1}; }   // both masters read the SRAM
        cp_aw_contend: coverpoint aw_contend { bins hit = {1}; }   // both masters write the SRAM
        cp_rd_blk0: coverpoint rd_blk0 { bins hit = {1}; }         // next AR held, read in flight
        cp_rd_blk1: coverpoint rd_blk1 { bins hit = {1}; }
        cp_wr_blk0: coverpoint wr_blk0 { bins hit = {1}; }         // next AW held, write in flight
        cp_wr_blk1: coverpoint wr_blk1 { bins hit = {1}; }
        cp_s0_b2b: coverpoint s0_b2b { bins hit = {1}; }           // new AR in the R cycle
        // s2_b2b (new AR at the accelerator in its R cycle) cannot happen: only m0
        // reaches the accelerator and the crossbar holds a master's next AR until
        // its R completes. The argument is kept; no bin is defined for it.
        cp_s0_rw: coverpoint s0_rw { bins hit = {1}; }             // read and write wait together
        cp_s1_rw: coverpoint s1_rw { bins hit = {1}; }
        cp_s2_rw: coverpoint s2_rw { bins hit = {1}; }
        cp_w_wait0: coverpoint w_wait_aw0 { bins hit = {1}; }      // W valid before its AW is routed
        cp_w_wait1: coverpoint w_wait_aw1 { bins hit = {1}; }
    endgroup

    // ---------------- SRAM (accepted on the SRAM link) ----------------
    covergroup cg_sram with function sample(int bank, int op, bit rd_after_rmw, bit rmw_while_r_held);
        option.per_instance = 0;
        cp_bank: coverpoint bank { bins b[] = {[0:3]}; }
        cp_op: coverpoint op { bins rd = {0}; bins wr_full = {1}; bins wr_partial = {2}; }
        x_bank_op: cross cp_bank, cp_op;
        cp_rd_after_rmw: coverpoint rd_after_rmw { bins hit = {1}; }
        cp_rmw_r_held: coverpoint rmw_while_r_held { bins hit = {1}; }
    endgroup

    // ---------------- timer ----------------
    covergroup cg_timer_reg with function sample(timer_reg_e r, bit wr, bit partial);
        option.per_instance = 0;
        cp_reg: coverpoint r;
        cp_wr: coverpoint wr;
        x_reg_dir: cross cp_reg, cp_wr;
        cp_partial: coverpoint partial iff (wr) { bins full = {0}; bins partial = {1}; }
    endgroup
    covergroup cg_timer_ev with function sample(int ev);
        option.per_instance = 0;
        cp_ev: coverpoint ev {
            bins match_rise = {0}; bins match_fall = {1}; bins irq_rise = {2}; bins irq_fall = {3};
            bins carry_hi = {4}; bins wr_lo_counting = {5}; bins wr_hi_counting = {6};
            bins presc0 = {7}; bins presc1 = {8}; bins presc_small = {9}; bins presc_large = {10};
            bins hold_disabled = {11}; bins tick_with_prescale = {12};
        }
    endgroup

    // ---------------- UART ----------------
    covergroup cg_uart_reg with function sample(uart_reg_e r, bit wr, bit partial);
        option.per_instance = 0;
        cp_reg: coverpoint r;
        cp_wr: coverpoint wr;
        x_reg_dir: cross cp_reg, cp_wr;
        cp_partial: coverpoint partial iff (wr) { bins full = {0}; bins partial = {1}; }
    endgroup
    covergroup cg_uart_ev with function sample(int ev);
        option.per_instance = 0;
        cp_ev: coverpoint ev {
            bins tx_overflow = {0}; bins rx_overrun = {1}; bins rx_frame_err = {2}; bins rx_glitch = {3};
            bins clr_overrun = {4}; bins clr_frame = {5}; bins clr_overflow = {6};
            bins rx_read_empty = {7}; bins tx_level0 = {10}; bins tx_level1 = {11}; bins tx_level2 = {12};
            bins tx_level3 = {13}; bins tx_level4_drop = {14};
            bins rx_level1 = {21}; bins rx_level2 = {22}; bins rx_level3 = {23}; bins rx_level4 = {24};
            bins loopback_frame = {30}; bins tx_back_to_back = {31};
        }
    endgroup
    covergroup cg_uart_frame with function sample(bit tx, bit [7:0] data, int div, int ppm);
        option.per_instance = 0;
        cp_dir: coverpoint tx { bins rx = {0}; bins tx = {1}; }
        cp_data: coverpoint data { bins zero = {8'h00}; bins ones = {8'hFF}; bins alt = {8'h55, 8'hAA}; bins other = {[8'h01:8'hFE]}; }
        cp_div: coverpoint div { bins d4_7 = {[4:7]}; bins d8_15 = {[8:15]}; bins d16_up = {[16:$]}; }
        cp_ppm: coverpoint ppm iff (!tx) { bins slow = {[-300:-100]}; bins nominal = {[-99:99]}; bins fast = {[100:300]}; }
        x_dir_div: cross cp_dir, cp_div;
        x_dir_data: cross cp_dir, cp_data;
        x_div_ppm: cross cp_div, cp_ppm;      // received frames: baud error at every divisor class
    endgroup

    // ---------------- GPIO ----------------
    covergroup cg_gpio with function sample(gpio_reg_e r, bit wr, bit partial, bit [15:0] dir);
        option.per_instance = 0;
        cp_reg: coverpoint r;
        cp_wr: coverpoint wr;
        x_reg_dir: cross cp_reg, cp_wr;
        cp_partial: coverpoint partial iff (wr) { bins full = {0}; bins partial = {1}; }
        cp_dir: coverpoint dir { bins all_in = {16'h0000}; bins all_out = {16'hFFFF}; bins mixed = {[16'h0001:16'hFFFE]}; }
    endgroup
    covergroup cg_gpio_in with function sample(bit changed_in, bit changed_out_pin);
        option.per_instance = 0;
        cp_in: coverpoint changed_in { bins hit = {1}; }            // input pin change reached DIN
        cp_out: coverpoint changed_out_pin { bins hit = {1}; }      // gpio_out changed
    endgroup

    // ---------------- accelerator ----------------
    covergroup cg_accel_reg with function sample(accel_reg_e r, bit wr, bit partial);
        option.per_instance = 0;
        cp_reg: coverpoint r;
        cp_wr: coverpoint wr;
        x_reg_dir: cross cp_reg, cp_wr {
            // C, ID and STATUS reads/writes are all legal; nothing to ignore
        }
        cp_partial: coverpoint partial iff (wr) { bins full = {0}; bins partial = {1}; }
    endgroup
    covergroup cg_accel_op with function sample(bit accumulate, int operands, bit wrapped);
        option.per_instance = 0;
        cp_mode: coverpoint accumulate { bins fresh = {0}; bins accumulate = {1}; }
        cp_operands: coverpoint operands { bins zero = {0}; bins min_neg = {1}; bins max_pos = {2}; bins random = {3}; }
        cp_wrap: coverpoint wrapped { bins no_wrap = {0}; bins wrap = {1}; }
        x_mode_operands: cross cp_mode, cp_operands;
    endgroup
    covergroup cg_accel_ev with function sample(int ev, int c_index);
        option.per_instance = 0;
        cp_ev: coverpoint ev {
            bins start_ignored = {0}; bins status_busy = {1}; bins status_done = {2}; bins done_w1c = {3};
            bins c_read_busy = {4}; bins c_read = {5}; bins irq_rise = {6}; bins irq_fall = {7};
            bins start_clears_done = {8};
        }
        cp_c: coverpoint c_index iff (ev == 5) { bins c[] = {[0:15]}; }
    endgroup

    // ---------------- reset ----------------
    covergroup cg_reset with function sample(bit short_pulse, bit m0_rd, bit m0_wr, bit m1_rd, bit m1_wr,
                                             bit apb_busy, bit rmw, bit accel_busy, bit tx_busy, bit rx_busy, bit idle);
        option.per_instance = 0;
        cp_pulse: coverpoint short_pulse { bins long = {0}; bins short = {1}; }
        cp_m0_rd: coverpoint m0_rd { bins hit = {1}; }
        cp_m0_wr: coverpoint m0_wr { bins hit = {1}; }
        cp_m1_rd: coverpoint m1_rd { bins hit = {1}; }
        cp_m1_wr: coverpoint m1_wr { bins hit = {1}; }
        cp_apb: coverpoint apb_busy { bins hit = {1}; }
        cp_rmw: coverpoint rmw { bins hit = {1}; }
        cp_accel: coverpoint accel_busy { bins hit = {1}; }
        cp_tx: coverpoint tx_busy { bins hit = {1}; }
        cp_rx: coverpoint rx_busy { bins hit = {1}; }
        cp_idle: coverpoint idle { bins hit = {1}; }
    endgroup

    function new(string name, uvm_component parent);
        super.new(name, parent);
        cg_m0 = new(); cg_m1 = new(); cg_xbar = new(); cg_sram = new();
        cg_timer_reg = new(); cg_timer_ev = new();
        cg_uart_reg = new(); cg_uart_ev = new(); cg_uart_frame = new();
        cg_gpio = new(); cg_gpio_in = new();
        cg_accel_reg = new(); cg_accel_op = new(); cg_accel_ev = new();
        cg_reset = new();
    endfunction
endclass
