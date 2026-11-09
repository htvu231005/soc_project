// Standalone, active AXI4-Lite UVM environment for the three leaf slaves.
//
// This package deliberately does not depend on soc_pkg.  It can be compiled
// with tb_axil_unit_top without pulling in the passive SoC-level scaffold.
package axil_unit_pkg;
  import uvm_pkg::*;
  `include "uvm_macros.svh"

  typedef enum int unsigned {
    AXIL_UNIT_SRAM  = 0,
    AXIL_UNIT_APB   = 1,
    AXIL_UNIT_ACCEL = 2
  } axil_unit_port_e;

  class axil_unit_item extends uvm_sequence_item;
    rand bit [31:0] addr;
    rand bit [31:0] data;
    rand bit [3:0]  strb;
    rand bit        is_write;
    // aw_delay and w_delay describe when AW/W first become valid.  When
    // w_before_aw is clear, w_delay is measured from the AW start; setting it
    // to zero therefore creates a same-cycle AW/W presentation.
    rand int unsigned aw_delay;
    rand int unsigned w_delay;
    rand int unsigned response_stall;
    rand bit          w_before_aw;
    bit [1:0]         resp;
    bit [31:0]        rdata;
    bit               reset_aborted;
    axil_unit_port_e  port;

    `uvm_object_utils_begin(axil_unit_item)
      `uvm_field_int(addr,           UVM_DEFAULT)
      `uvm_field_int(data,           UVM_DEFAULT)
      `uvm_field_int(strb,           UVM_DEFAULT)
      `uvm_field_int(is_write,       UVM_DEFAULT)
      `uvm_field_int(aw_delay,       UVM_DEFAULT)
      `uvm_field_int(w_delay,        UVM_DEFAULT)
      `uvm_field_int(response_stall, UVM_DEFAULT)
      `uvm_field_int(w_before_aw,    UVM_DEFAULT)
      `uvm_field_int(resp,           UVM_DEFAULT)
      `uvm_field_int(rdata,          UVM_DEFAULT)
      `uvm_field_int(reset_aborted,  UVM_DEFAULT)
      `uvm_field_enum(axil_unit_port_e, port, UVM_DEFAULT)
    `uvm_object_utils_end

    constraint c_delays {
      aw_delay inside {[0:8]};
      w_delay inside {[0:8]};
      response_stall inside {[0:12]};
    }

    function new(string name = "axil_unit_item");
      super.new(name);
    endfunction
  endclass

  class axil_unit_cfg extends uvm_object;
    `uvm_object_utils(axil_unit_cfg)
    virtual axil_if vif;
    axil_unit_port_e port;
    int unsigned timeout_cycles = 2000;

    function new(string name = "axil_unit_cfg");
      super.new(name);
    endfunction
  endclass

  class axil_unit_sequencer extends uvm_sequencer #(axil_unit_item);
    `uvm_component_utils(axil_unit_sequencer)
    function new(string name, uvm_component parent);
      super.new(name, parent);
    endfunction
  endclass

  // The RTL leaf slaves intentionally accept AW and W together.  The driver
  // still raises each VALID independently and keeps an early channel stable
  // until the other channel arrives, which exercises the legal W-before-AW,
  // AW-before-W, and same-cycle cases without assuming independent READYs.
  class axil_unit_driver extends uvm_driver #(axil_unit_item);
    `uvm_component_utils(axil_unit_driver)
    axil_unit_cfg cfg;
    uvm_analysis_port #(axil_unit_item) done_ap;

    function new(string name, uvm_component parent);
      super.new(name, parent);
      done_ap = new("done_ap", this);
    endfunction

    function void build_phase(uvm_phase phase);
      super.build_phase(phase);
      if (!uvm_config_db#(axil_unit_cfg)::get(this, "", "cfg", cfg))
        `uvm_fatal("AXIL_UNIT/CFG", "missing active AXI configuration")
    endfunction

    task automatic drive_idle();
      cfg.vif.drv_cb.awaddr  <= '0;
      cfg.vif.drv_cb.awprot  <= '0;
      cfg.vif.drv_cb.awvalid <= 1'b0;
      cfg.vif.drv_cb.wdata   <= '0;
      cfg.vif.drv_cb.wstrb   <= '0;
      cfg.vif.drv_cb.wvalid  <= 1'b0;
      cfg.vif.drv_cb.bready  <= 1'b0;
      cfg.vif.drv_cb.araddr  <= '0;
      cfg.vif.drv_cb.arprot  <= '0;
      cfg.vif.drv_cb.arvalid <= 1'b0;
      cfg.vif.drv_cb.rready  <= 1'b0;
    endtask

    task automatic abort_transaction(axil_unit_item tr, string where);
      drive_idle();
      tr.reset_aborted = 1'b1;
      tr.resp = 2'bxx;
      tr.rdata = 'x;
      `uvm_info("AXIL_UNIT/RESET", $sformatf("%s aborted by reset", where), UVM_MEDIUM)
    endtask

    task automatic timeout_transaction(axil_unit_item tr, string where);
      drive_idle();
      tr.reset_aborted = 1'b0;
      tr.resp = 2'bxx;
      tr.rdata = 'x;
      `uvm_error("AXIL_UNIT/TIMEOUT", $sformatf("%s exceeded %0d clocks", where, cfg.timeout_cycles))
    endtask

    task automatic drive_write(axil_unit_item tr);
      int unsigned aw_left;
      int unsigned w_left;
      int unsigned cycles;
      int unsigned stall_left;
      bit aw_active, w_active, aw_done, w_done;

      tr.reset_aborted = 1'b0;
      tr.rdata = '0;
      tr.resp = 2'bxx;
      if (tr.w_before_aw) begin
        w_left  = tr.w_delay;
        aw_left = tr.w_delay + tr.aw_delay + 1;
      end else begin
        aw_left = tr.aw_delay;
        w_left  = tr.aw_delay + tr.w_delay;
      end
      aw_active = 1'b0;
      w_active = 1'b0;
      aw_done = 1'b0;
      w_done = 1'b0;
      cycles = 0;
      cfg.vif.drv_cb.bready <= 1'b0;

      while (!aw_done || !w_done) begin
        @(cfg.vif.drv_cb);
        cycles++;
        if (cfg.vif.rst_n !== 1'b1) begin
          abort_transaction(tr, "write address/data phase");
          return;
        end
        if (cycles > cfg.timeout_cycles) begin
          timeout_transaction(tr, "write address/data phase");
          return;
        end
        if (aw_active && cfg.vif.drv_cb.awready) begin
          cfg.vif.drv_cb.awvalid <= 1'b0;
          aw_active = 1'b0;
          aw_done = 1'b1;
        end
        if (w_active && cfg.vif.drv_cb.wready) begin
          cfg.vif.drv_cb.wvalid <= 1'b0;
          w_active = 1'b0;
          w_done = 1'b1;
        end
        if (!aw_active && !aw_done) begin
          if (aw_left == 0) begin
            cfg.vif.drv_cb.awaddr  <= tr.addr;
            cfg.vif.drv_cb.awprot  <= 3'b000;
            cfg.vif.drv_cb.awvalid <= 1'b1;
            aw_active = 1'b1;
          end else begin
            aw_left--;
          end
        end
        if (!w_active && !w_done) begin
          if (w_left == 0) begin
            cfg.vif.drv_cb.wdata  <= tr.data;
            cfg.vif.drv_cb.wstrb  <= tr.strb;
            cfg.vif.drv_cb.wvalid <= 1'b1;
            w_active = 1'b1;
          end else begin
            w_left--;
          end
        end
      end

      stall_left = tr.response_stall;
      while (stall_left != 0) begin
        @(cfg.vif.drv_cb);
        cycles++;
        if (cfg.vif.rst_n !== 1'b1) begin
          abort_transaction(tr, "write response stall");
          return;
        end
        if (cycles > cfg.timeout_cycles) begin
          timeout_transaction(tr, "write response stall");
          return;
        end
        stall_left--;
      end

      cfg.vif.drv_cb.bready <= 1'b1;
      forever begin
        @(cfg.vif.drv_cb);
        cycles++;
        if (cfg.vif.rst_n !== 1'b1) begin
          abort_transaction(tr, "write response phase");
          return;
        end
        if (cycles > cfg.timeout_cycles) begin
          timeout_transaction(tr, "write response phase");
          return;
        end
        if (cfg.vif.drv_cb.bvalid) begin
          tr.resp = cfg.vif.drv_cb.bresp;
          cfg.vif.drv_cb.bready <= 1'b0;
          return;
        end
      end
    endtask

    task automatic drive_read(axil_unit_item tr);
      int unsigned ar_left;
      int unsigned cycles;
      int unsigned stall_left;
      bit ar_active, ar_done;

      tr.reset_aborted = 1'b0;
      tr.rdata = 'x;
      tr.resp = 2'bxx;
      ar_left = tr.aw_delay;
      ar_active = 1'b0;
      ar_done = 1'b0;
      cycles = 0;
      cfg.vif.drv_cb.rready <= 1'b0;

      while (!ar_done) begin
        @(cfg.vif.drv_cb);
        cycles++;
        if (cfg.vif.rst_n !== 1'b1) begin
          abort_transaction(tr, "read address phase");
          return;
        end
        if (cycles > cfg.timeout_cycles) begin
          timeout_transaction(tr, "read address phase");
          return;
        end
        if (ar_active && cfg.vif.drv_cb.arready) begin
          cfg.vif.drv_cb.arvalid <= 1'b0;
          ar_active = 1'b0;
          ar_done = 1'b1;
        end
        if (!ar_active && !ar_done) begin
          if (ar_left == 0) begin
            cfg.vif.drv_cb.araddr  <= tr.addr;
            cfg.vif.drv_cb.arprot  <= 3'b000;
            cfg.vif.drv_cb.arvalid <= 1'b1;
            ar_active = 1'b1;
          end else begin
            ar_left--;
          end
        end
      end

      stall_left = tr.response_stall;
      while (stall_left != 0) begin
        @(cfg.vif.drv_cb);
        cycles++;
        if (cfg.vif.rst_n !== 1'b1) begin
          abort_transaction(tr, "read response stall");
          return;
        end
        if (cycles > cfg.timeout_cycles) begin
          timeout_transaction(tr, "read response stall");
          return;
        end
        stall_left--;
      end

      cfg.vif.drv_cb.rready <= 1'b1;
      forever begin
        @(cfg.vif.drv_cb);
        cycles++;
        if (cfg.vif.rst_n !== 1'b1) begin
          abort_transaction(tr, "read response phase");
          return;
        end
        if (cycles > cfg.timeout_cycles) begin
          timeout_transaction(tr, "read response phase");
          return;
        end
        if (cfg.vif.drv_cb.rvalid) begin
          tr.resp = cfg.vif.drv_cb.rresp;
          tr.rdata = cfg.vif.drv_cb.rdata;
          cfg.vif.drv_cb.rready <= 1'b0;
          return;
        end
      end
    endtask

    function void publish(axil_unit_item tr);
      axil_unit_item observed;
      observed = axil_unit_item::type_id::create("completed_item");
      observed.copy(tr);
      observed.port = cfg.port;
      done_ap.write(observed);
    endfunction

    task run_phase(uvm_phase phase);
      axil_unit_item tr;
      drive_idle();
      forever begin
        seq_item_port.get_next_item(tr);
        wait (cfg.vif.rst_n === 1'b1);
        if (tr.is_write)
          drive_write(tr);
        else
          drive_read(tr);
        publish(tr);
        seq_item_port.item_done();
      end
    endtask
  endclass

  class axil_unit_agent extends uvm_agent;
    `uvm_component_utils(axil_unit_agent)
    axil_unit_cfg cfg;
    axil_unit_sequencer sqr;
    axil_unit_driver drv;

    function new(string name, uvm_component parent);
      super.new(name, parent);
    endfunction

    function void build_phase(uvm_phase phase);
      super.build_phase(phase);
      if (!uvm_config_db#(axil_unit_cfg)::get(this, "", "cfg", cfg))
        `uvm_fatal("AXIL_UNIT/CFG", "missing agent configuration")
      uvm_config_db#(axil_unit_cfg)::set(this, "drv", "cfg", cfg);
      sqr = axil_unit_sequencer::type_id::create("sqr", this);
      drv = axil_unit_driver::type_id::create("drv", this);
    endfunction

    function void connect_phase(uvm_phase phase);
      drv.seq_item_port.connect(sqr.seq_item_export);
    endfunction
  endclass

  class axil_unit_coverage extends uvm_component;
    `uvm_component_utils(axil_unit_coverage)
    uvm_analysis_imp #(axil_unit_item, axil_unit_coverage) analysis_export;

    covergroup cg with function sample(axil_unit_item tr);
      option.per_instance = 1;
      cp_port: coverpoint tr.port {
        bins sram = {AXIL_UNIT_SRAM};
        bins apb = {AXIL_UNIT_APB};
        bins accel = {AXIL_UNIT_ACCEL};
      }
      cp_kind: coverpoint tr.is_write { bins read = {0}; bins write = {1}; }
      cp_resp: coverpoint tr.resp iff (!tr.reset_aborted) {
        bins okay = {2'b00};
        bins slverr = {2'b10};
        bins decerr = {2'b11};
      }
      cp_strb: coverpoint tr.strb iff (tr.is_write) {
        bins full = {4'hf};
        bins zero = {4'h0};
        bins one_byte[] = {4'h1, 4'h2, 4'h4, 4'h8};
        bins two_byte[] = {4'h3, 4'h5, 4'h6, 4'h9, 4'ha, 4'hc};
        bins other = default;
      }
      cp_aw_delay: coverpoint tr.aw_delay {
        bins zero = {0}; bins short = {[1:2]}; bins long = {[3:8]};
      }
      cp_w_delay: coverpoint tr.w_delay iff (tr.is_write) {
        bins zero = {0}; bins short = {[1:2]}; bins long = {[3:8]};
      }
      cp_order: coverpoint tr.w_before_aw iff (tr.is_write) {
        bins aw_first_or_same = {0}; bins w_first = {1};
      }
      cp_response_stall: coverpoint tr.response_stall {
        bins none = {0}; bins short = {[1:3]}; bins long = {[4:12]};
      }
      cross cp_port, cp_kind, cp_resp;
      cross cp_kind, cp_strb, cp_order;
    endgroup

    function new(string name, uvm_component parent);
      super.new(name, parent);
      analysis_export = new("analysis_export", this);
      cg = new;
    endfunction

    function void write(axil_unit_item tr);
      cg.sample(tr);
    endfunction
  endclass

  class axil_unit_base_seq extends uvm_sequence #(axil_unit_item);
    `uvm_object_utils(axil_unit_base_seq)

    function new(string name = "axil_unit_base_seq");
      super.new(name);
    endfunction

    function automatic bit [31:0] merge_bytes(
      input bit [31:0] old_value,
      input bit [31:0] new_value,
      input bit [3:0]  strb
    );
      bit [31:0] result;
      int byte_index;
      result = old_value;
      for (byte_index = 0; byte_index < 4; byte_index++)
        if (strb[byte_index])
          result[byte_index*8 +: 8] = new_value[byte_index*8 +: 8];
      return result;
    endfunction

    function automatic int unsigned random_transactions();
      int unsigned count;
      if (!$value$plusargs("AXIL_UNIT_TXN=%d", count))
        count = 160;
      return count;
    endfunction

    task automatic write_expect(
      input bit [31:0] addr,
      input bit [31:0] data,
      input bit [3:0]  strb,
      input bit [1:0]  expected_resp = 2'b00,
      input int         w_before_aw = -1,
      input bit         same_cycle = 1'b0,
      input int         aw_delay = -1,
      input int         w_delay = -1,
      input int         response_stall = -1,
      input bit         expect_abort = 1'b0
    );
      axil_unit_item tr;
      tr = axil_unit_item::type_id::create("write_item");
      start_item(tr);
      if (!tr.randomize())
        `uvm_fatal("AXIL_UNIT/RAND", "unable to randomize write item")
      tr.is_write = 1'b1;
      tr.addr = addr;
      tr.data = data;
      tr.strb = strb;
      if (w_before_aw >= 0)
        tr.w_before_aw = w_before_aw[0];
      if (same_cycle) begin
        tr.w_before_aw = 1'b0;
        tr.aw_delay = 0;
        tr.w_delay = 0;
      end
      if (aw_delay >= 0)
        tr.aw_delay = aw_delay;
      if (w_delay >= 0)
        tr.w_delay = w_delay;
      if (response_stall >= 0)
        tr.response_stall = response_stall;
      finish_item(tr);
      if (expect_abort) begin
        if (!tr.reset_aborted)
          `uvm_error("AXIL_UNIT/RESET", $sformatf("write 0x%08x completed during reset test", addr))
      end else if (tr.reset_aborted) begin
        `uvm_error("AXIL_UNIT/RESET", $sformatf("write 0x%08x unexpectedly aborted", addr))
      end else if (tr.resp !== expected_resp) begin
        `uvm_error("AXIL_UNIT/BRESP",
          $sformatf("write 0x%08x got BRESP %b, expected %b", addr, tr.resp, expected_resp))
      end
    endtask

    task automatic read_expect(
      input bit [31:0] addr,
      input bit [31:0] expected_data,
      input bit [1:0]  expected_resp = 2'b00,
      input int         ar_delay = -1,
      input int         response_stall = -1,
      input bit         expect_abort = 1'b0
    );
      axil_unit_item tr;
      tr = axil_unit_item::type_id::create("read_item");
      start_item(tr);
      if (!tr.randomize())
        `uvm_fatal("AXIL_UNIT/RAND", "unable to randomize read item")
      tr.is_write = 1'b0;
      tr.addr = addr;
      if (ar_delay >= 0)
        tr.aw_delay = ar_delay;
      if (response_stall >= 0)
        tr.response_stall = response_stall;
      finish_item(tr);
      if (expect_abort) begin
        if (!tr.reset_aborted)
          `uvm_error("AXIL_UNIT/RESET", $sformatf("read 0x%08x completed during reset test", addr))
      end else if (tr.reset_aborted) begin
        `uvm_error("AXIL_UNIT/RESET", $sformatf("read 0x%08x unexpectedly aborted", addr))
      end else if (tr.resp !== expected_resp) begin
        `uvm_error("AXIL_UNIT/RRESP",
          $sformatf("read 0x%08x got RRESP %b, expected %b", addr, tr.resp, expected_resp))
      end else if ((expected_resp == 2'b00) && (tr.rdata !== expected_data)) begin
        `uvm_error("AXIL_UNIT/RDATA",
          $sformatf("read 0x%08x got 0x%08x, expected 0x%08x", addr, tr.rdata, expected_data))
      end
    endtask
  endclass

  class axil_sram_unit_seq extends axil_unit_base_seq;
    `uvm_object_utils(axil_sram_unit_seq)
    localparam int DEPTH = 64;
    bit [31:0] model [0:DEPTH-1];

    function new(string name = "axil_sram_unit_seq");
      super.new(name);
    endfunction

    task body();
      int i;
      int unsigned n;
      int unsigned index;
      bit [31:0] value;
      bit [3:0] strb;

      for (i = 0; i < DEPTH; i++) begin
        model[i] = $urandom;
        write_expect(i * 4, model[i], 4'hf, 2'b00, i[0], (i % 3) == 0);
      end

      // Every WSTRB pattern, including a no-op, is checked immediately.  This
      // is the direct test of the SRAM controller's read-modify-write path.
      for (i = 0; i < 16; i++) begin
        index = i * 3;
        value = $urandom;
        strb = i[3:0];
        write_expect(index * 4, value, strb, 2'b00, i[0], (i % 4) == 0);
        model[index] = merge_bytes(model[index], value, strb);
        read_expect(index * 4, model[index]);
      end

      for (n = 0; n < random_transactions(); n++) begin
        index = $urandom_range(0, DEPTH - 1);
        if ($urandom_range(0, 1)) begin
          value = $urandom;
          strb = $urandom_range(0, 15);
          write_expect(index * 4, value, strb, 2'b00, n[0], (n % 11) == 0);
          model[index] = merge_bytes(model[index], value, strb);
        end else begin
          read_expect(index * 4, model[index]);
        end
      end

      for (i = 0; i < DEPTH; i++)
        read_expect(i * 4, model[i]);
    endtask
  endclass

  class axil_apb_unit_seq extends axil_unit_base_seq;
    `uvm_object_utils(axil_apb_unit_seq)
    localparam bit [31:0] BASE = 32'h1000_0000;
    localparam int DEPTH = 64;
    localparam int ERROR_WORD = DEPTH - 1;
    bit [31:0] model [0:DEPTH-2];

    function new(string name = "axil_apb_unit_seq");
      super.new(name);
    endfunction

    task body();
      int i;
      int unsigned n;
      int unsigned index;
      bit [31:0] value;
      bit [3:0] strb;

      for (i = 0; i < ERROR_WORD; i++) begin
        model[i] = $urandom;
        write_expect(BASE + i * 4, model[i], 4'hf, 2'b00, i[0], (i % 3) == 0);
      end
      write_expect(BASE + ERROR_WORD * 4, 32'hdeca_fbad, 4'hf, 2'b10, 1, 1'b0);
      read_expect(BASE + ERROR_WORD * 4, '0, 2'b10);

      for (n = 0; n < random_transactions(); n++) begin
        index = $urandom_range(0, DEPTH - 1);
        value = $urandom;
        strb = $urandom_range(0, 15);
        if (index == ERROR_WORD) begin
          if ($urandom_range(0, 1))
            write_expect(BASE + index * 4, value, strb, 2'b10, n[0], (n % 9) == 0);
          else
            read_expect(BASE + index * 4, '0, 2'b10);
        end else if ($urandom_range(0, 1)) begin
          write_expect(BASE + index * 4, value, strb, 2'b00, n[0], (n % 9) == 0);
          model[index] = merge_bytes(model[index], value, strb);
        end else begin
          read_expect(BASE + index * 4, model[index]);
        end
      end

      for (i = 0; i < ERROR_WORD; i++)
        read_expect(BASE + i * 4, model[i]);
    endtask
  endclass

  class axil_accel_unit_seq extends axil_unit_base_seq;
    `uvm_object_utils(axil_accel_unit_seq)
    localparam bit [31:0] BASE = 32'h2000_0000;
    byte signed a [0:3][0:3];
    byte signed b [0:3][0:3];
    bit signed [19:0] c_model [0:3][0:3];

    function new(string name = "axil_accel_unit_seq");
      super.new(name);
    endfunction

    task automatic load_operands();
      int i;
      int j;
      bit [31:0] word;
      for (i = 0; i < 4; i++) begin
        word = '0;
        for (j = 0; j < 4; j++)
          word[j*8 +: 8] = a[i][j];
        write_expect(BASE + 32'h10 + i * 4, word, 4'hf, 2'b00, i[0], (i == 0));
      end
      for (i = 0; i < 4; i++) begin
        word = '0;
        for (j = 0; j < 4; j++)
          word[j*8 +: 8] = b[i][j];
        write_expect(BASE + 32'h20 + i * 4, word, 4'hf, 2'b00, i[0], (i == 0));
      end
    endtask

    task automatic calculate_model(input bit accumulate);
      int i;
      int j;
      int k;
      int signed dot;
      int signed total;
      for (i = 0; i < 4; i++) begin
        for (j = 0; j < 4; j++) begin
          dot = 0;
          for (k = 0; k < 4; k++)
            dot += $signed(a[i][k]) * $signed(b[k][j]);
          total = accumulate ? $signed(c_model[i][j]) : 0;
          total += dot;
          c_model[i][j] = total[19:0];
        end
      end
    endtask

    task automatic wait_and_check_result(input bit accumulate);
      int poll;
      int i;
      int j;
      bit [31:0] status;
      bit [31:0] expected_word;
      bit done_seen;

      write_expect(BASE + 32'h04, accumulate ? 32'h3 : 32'h1, 4'h1, 2'b00,
        accumulate, !accumulate);
      done_seen = 1'b0;
      for (poll = 0; poll < 40; poll++) begin
        read_expect(BASE + 32'h08, '0);
        // Read it again through a raw item so status can be inspected while
        // preserving the normal response and backpressure checks.
        begin
          axil_unit_item status_tr;
          status_tr = axil_unit_item::type_id::create("status_poll");
          start_item(status_tr);
          if (!status_tr.randomize())
            `uvm_fatal("AXIL_UNIT/RAND", "unable to randomize accelerator status read")
          status_tr.is_write = 1'b0;
          status_tr.addr = BASE + 32'h08;
          finish_item(status_tr);
          if (status_tr.reset_aborted)
            `uvm_error("AXIL_UNIT/RESET", "accelerator status read aborted")
          else if (status_tr.resp !== 2'b00)
            `uvm_error("AXIL_UNIT/RRESP", $sformatf("accelerator status RRESP %b", status_tr.resp))
          else begin
            status = status_tr.rdata;
            if (status[1]) begin
              done_seen = 1'b1;
              break;
            end
          end
        end
      end
      if (!done_seen)
        `uvm_error("AXIL_UNIT/ACCEL", "accelerator did not raise done within 40 polls")
      for (i = 0; i < 4; i++) begin
        for (j = 0; j < 4; j++) begin
          expected_word = {{12{c_model[i][j][19]}}, c_model[i][j]};
          read_expect(BASE + 32'h40 + (4*i + j) * 4, expected_word);
        end
      end
    endtask

    task automatic set_edge_operands();
      int i;
      int j;
      for (i = 0; i < 4; i++) begin
        for (j = 0; j < 4; j++) begin
          case ((i + j) % 4)
            0: begin a[i][j] = -128; b[i][j] = 127; end
            1: begin a[i][j] = 127;  b[i][j] = -128; end
            2: begin a[i][j] = -1;   b[i][j] = 1; end
            default: begin a[i][j] = 1; b[i][j] = -1; end
          endcase
        end
      end
    endtask

    task automatic set_random_operands();
      int i;
      int j;
      for (i = 0; i < 4; i++)
        for (j = 0; j < 4; j++) begin
          a[i][j] = $urandom_range(0, 255) - 128;
          b[i][j] = $urandom_range(0, 255) - 128;
        end
    endtask

    task automatic set_full_scale_operands();
      int i;
      int j;
      for (i = 0; i < 4; i++)
        for (j = 0; j < 4; j++) begin
          a[i][j] = 127;
          b[i][j] = 127;
        end
    endtask

    task body();
      int i;
      int j;

      read_expect(BASE + 32'h00, 32'hacc0_0002);
      read_expect(BASE + 32'h0c, '0, 2'b10);
      write_expect(BASE + 32'h0c, 32'h1234_5678, 4'hf, 2'b10, 1, 1'b0);

      // Byte-lane update on the A register bank is a separate check from the
      // matrix tests below.
      write_expect(BASE + 32'h10, 32'h1122_3344, 4'hf, 2'b00, 0, 1'b1);
      write_expect(BASE + 32'h10, 32'haabb_ccdd, 4'h5, 2'b00, 1, 1'b0);
      read_expect(BASE + 32'h10, 32'h11bb_33dd);

      for (i = 0; i < 4; i++)
        for (j = 0; j < 4; j++)
          c_model[i][j] = '0;
      set_edge_operands();
      load_operands();
      calculate_model(1'b0);
      wait_and_check_result(1'b0);

      set_random_operands();
      load_operands();
      calculate_model(1'b0);
      wait_and_check_result(1'b0);

      // Nine 127x127 operations make every element exceed the signed 20-bit
      // positive range when accumulation is selected.  c_model keeps the RTL
      // truncation, so this checks the specified wrap behavior.
      set_full_scale_operands();
      load_operands();
      calculate_model(1'b0);
      wait_and_check_result(1'b0);
      for (i = 0; i < 8; i++) begin
        calculate_model(1'b1);
        wait_and_check_result(1'b1);
      end

      write_expect(BASE + 32'h08, 32'h2, 4'h1);
      read_expect(BASE + 32'h08, 32'h0);
    endtask
  endclass

  class axil_unit_test extends uvm_test;
    `uvm_component_utils(axil_unit_test)
    axil_unit_cfg sram_cfg;
    axil_unit_cfg apb_cfg;
    axil_unit_cfg accel_cfg;
    axil_unit_agent sram_agent;
    axil_unit_agent apb_agent;
    axil_unit_agent accel_agent;
    axil_unit_coverage coverage;

    function new(string name, uvm_component parent);
      super.new(name, parent);
    endfunction

    function void build_phase(uvm_phase phase);
      virtual axil_if sram_vif;
      virtual axil_if apb_vif;
      virtual axil_if accel_vif;
      super.build_phase(phase);
      if (!uvm_config_db#(virtual axil_if)::get(this, "", "sram_vif", sram_vif))
        `uvm_fatal("AXIL_UNIT/TB", "missing SRAM AXI interface")
      if (!uvm_config_db#(virtual axil_if)::get(this, "", "apb_vif", apb_vif))
        `uvm_fatal("AXIL_UNIT/TB", "missing APB AXI interface")
      if (!uvm_config_db#(virtual axil_if)::get(this, "", "accel_vif", accel_vif))
        `uvm_fatal("AXIL_UNIT/TB", "missing accelerator AXI interface")

      sram_cfg = axil_unit_cfg::type_id::create("sram_cfg");
      sram_cfg.vif = sram_vif;
      sram_cfg.port = AXIL_UNIT_SRAM;
      apb_cfg = axil_unit_cfg::type_id::create("apb_cfg");
      apb_cfg.vif = apb_vif;
      apb_cfg.port = AXIL_UNIT_APB;
      accel_cfg = axil_unit_cfg::type_id::create("accel_cfg");
      accel_cfg.vif = accel_vif;
      accel_cfg.port = AXIL_UNIT_ACCEL;

      uvm_config_db#(axil_unit_cfg)::set(this, "sram_agent", "cfg", sram_cfg);
      uvm_config_db#(axil_unit_cfg)::set(this, "apb_agent", "cfg", apb_cfg);
      uvm_config_db#(axil_unit_cfg)::set(this, "accel_agent", "cfg", accel_cfg);
      sram_agent = axil_unit_agent::type_id::create("sram_agent", this);
      apb_agent = axil_unit_agent::type_id::create("apb_agent", this);
      accel_agent = axil_unit_agent::type_id::create("accel_agent", this);
      coverage = axil_unit_coverage::type_id::create("coverage", this);
    endfunction

    function void connect_phase(uvm_phase phase);
      sram_agent.drv.done_ap.connect(coverage.analysis_export);
      apb_agent.drv.done_ap.connect(coverage.analysis_export);
      accel_agent.drv.done_ap.connect(coverage.analysis_export);
    endfunction

    task run_phase(uvm_phase phase);
      axil_sram_unit_seq sram_seq;
      axil_apb_unit_seq apb_seq;
      axil_accel_unit_seq accel_seq;
      phase.raise_objection(this);
      wait (sram_cfg.vif.rst_n === 1'b1);
      sram_seq = axil_sram_unit_seq::type_id::create("sram_seq");
      apb_seq = axil_apb_unit_seq::type_id::create("apb_seq");
      accel_seq = axil_accel_unit_seq::type_id::create("accel_seq");
      fork
        sram_seq.start(sram_agent.sqr);
        apb_seq.start(apb_agent.sqr);
        accel_seq.start(accel_agent.sqr);
      join
      phase.drop_objection(this);
    endtask

    function void check_phase(uvm_phase phase);
      uvm_report_server server;
      server = uvm_report_server::get_server();
      if (server.get_severity_count(UVM_ERROR) != 0)
        `uvm_fatal("AXIL_UNIT/FAIL", $sformatf("%0d UVM errors", server.get_severity_count(UVM_ERROR)))
    endfunction
  endclass
endpackage
