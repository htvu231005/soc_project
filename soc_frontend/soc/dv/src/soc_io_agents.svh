// UART line driver, GPIO input driver, reset controller and the shared config.

typedef enum int {UF_GOOD, UF_BAD_STOP, UF_GLITCH} uart_frame_e;

class uart_item extends uvm_sequence_item;
    rand uart_frame_e kind;
    rand bit [7:0]    data;
    rand int          ppm;          // baud error in 1/10000 (-300 .. +300 = +-3 %)
    rand int unsigned low_bits;     // UF_BAD_STOP: stop bit held low this many bit times
    rand int unsigned idle_bits;    // idle line before the frame, in bit times
    constraint c_kind { kind dist {UF_GOOD := 85, UF_BAD_STOP := 10, UF_GLITCH := 5}; }
    // the receiver tolerates +-3 % for DIV >= 5 but only +-2.7 % at DIV = 4
    // (see soc_uart.v); the checker updates this when DIV changes
    static int max_ppm = 300;
    constraint c_ppm  { ppm inside {[-max_ppm:max_ppm]}; }
    constraint c_low  { low_bits inside {[1:4]}; }
    constraint c_idle { idle_bits dist {0 := 50, [1:3] := 40, [4:20] := 10}; }
    constraint c_data { data dist {8'h00 := 5, 8'hFF := 5, 8'h55 := 3, 8'hAA := 3, [8'h01:8'hFE] :/ 84}; }
    `uvm_object_utils(uart_item)
    function new(string name = "uart_item");
        super.new(name);
    endfunction
endclass

// Frame record for the end-to-end receiver check.
class uart_sent extends uvm_object;
    bit       good;
    bit [7:0] data;
    `uvm_object_utils(uart_sent)
    function new(string name = "uart_sent");
        super.new(name);
    endfunction
endclass

class soc_dv_cfg extends uvm_object;
    `uvm_object_utils(soc_dv_cfg)
    uart_sent uart_q[$];            // frames on uart_rx, oldest first
    bit [15:0] uart_div = UART_RESET_DIV;   // mirrored from the model
    bit        uart_tx_idle = 1;
    bit        uart_rx_line_busy;   // driver is sending
    int unsigned resets;            // reset pulses applied so far
    bit        last_pulse_short;    // last reset pulse shorter than a clock period
    bit        rx_quiet;            // receiver events ignored after a reset cut a frame
    bit        uart_rx_busy;        // receiver in the middle of a frame (from the model's probe)
    function new(string name = "soc_dv_cfg");
        super.new(name);
    endfunction
endclass

class uart_driver extends uvm_driver #(uart_item);
    `uvm_component_utils(uart_driver)
    virtual uart_if vif;
    soc_dv_cfg cfg;
    soc_cov cov;
    longint n_frames[3];

    function new(string name, uvm_component parent);
        super.new(name, parent);
    endfunction

    task run_phase(uvm_phase phase);
        uart_item it;
        realtime bit_t;
        uart_sent s;
        vif.rx_drv = 1'b1;
        forever begin
            seq_item_port.get_next_item(it);
            // no new frame until the receiver has recovered from a reset
            while (cfg.rx_quiet) #20ns;
            cfg.uart_rx_line_busy = 1;
            bit_t = cfg.uart_div * 20.0 * (1.0 + it.ppm / 10000.0);
            #(bit_t * it.idle_bits);
            n_frames[it.kind]++;
            `uvm_info("UART_DRV", $sformatf("frame kind=%s data=%02h div=%0d ppm=%0d", it.kind.name(), it.data,
                      cfg.uart_div, it.ppm), UVM_HIGH)
            if (it.kind == UF_GOOD) cov.cg_uart_frame.sample(0, it.data, cfg.uart_div, it.ppm);
            if (it.kind == UF_GLITCH) begin
                // low pulse well under half a bit: not a start bit
                vif.rx_drv = 1'b0; #(bit_t * 0.25);
                vif.rx_drv = 1'b1; #(bit_t * 2.0);
            end else begin
                s = uart_sent::type_id::create("s");
                s.good = (it.kind == UF_GOOD); s.data = it.data;
                cfg.uart_q.push_back(s);
                vif.rx_drv = 1'b0; #(bit_t);
                for (int i = 0; i < 8; i++) begin vif.rx_drv = it.data[i]; #(bit_t); end
                if (it.kind == UF_BAD_STOP) begin vif.rx_drv = 1'b0; #(bit_t * it.low_bits); end
                vif.rx_drv = 1'b1; #(bit_t);
            end
            cfg.uart_rx_line_busy = 0;
            seq_item_port.item_done();
        end
    endtask
endclass

class gpio_item extends uvm_sequence_item;
    rand bit [15:0]   value;
    rand int unsigned wait_cycles;
    rand int unsigned phase_ps;     // drive point inside the clock period
    constraint c_wait  { wait_cycles dist {0 := 30, [1:5] := 50, [6:40] := 20}; }
    constraint c_phase { phase_ps inside {[1000:19000]}; }
    `uvm_object_utils(gpio_item)
    function new(string name = "gpio_item");
        super.new(name);
    endfunction
endclass

class gpio_driver extends uvm_driver #(gpio_item);
    `uvm_component_utils(gpio_driver)
    virtual gpio_if vif;
    longint n_changes;
    function new(string name, uvm_component parent);
        super.new(name, parent);
    endfunction
    task run_phase(uvm_phase phase);
        gpio_item it;
        forever begin
            seq_item_port.get_next_item(it);
            repeat (it.wait_cycles) @(posedge vif.clk);
            @(posedge vif.clk);
            #(it.phase_ps * 1ps);
            vif.gin = it.value;
            n_changes++;
            seq_item_port.item_done();
        end
    endtask
endclass

// External reset: asserted asynchronously between clock edges.
class rst_ctrl extends uvm_component;
    `uvm_component_utils(rst_ctrl)
    virtual rst_if vif;
    soc_dv_cfg cfg;
    function new(string name, uvm_component parent);
        super.new(name, parent);
    endfunction
    // width_ps < 20000 gives a pulse shorter than one clock period.
    task pulse(int unsigned width_ps, int unsigned phase_ps);
        @(posedge vif.clk);
        #(phase_ps * 1ps);
        vif.rst_n = 1'b0;
        cfg.resets++;
        cfg.last_pulse_short = (width_ps < 20000);
        #(width_ps * 1ps);
        vif.rst_n = 1'b1;
        // wait for the synchronizer to release the fabric
        wait (vif.rst_sync_n === 1'b1);
        @(posedge vif.clk);
    endtask
    task power_on();
        vif.rst_n = 1'b0;
        repeat (5) @(posedge vif.clk);
        #3ns vif.rst_n = 1'b1;
        wait (vif.rst_sync_n === 1'b1);
        repeat (2) @(posedge vif.clk);
    endtask
endclass
