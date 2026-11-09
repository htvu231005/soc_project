// Virtual sequences. Each counts its randomized iterations in `iters`.

localparam bit [31:0] TIMER_A = 32'h1000_0000;
localparam bit [31:0] UART_A  = 32'h1000_1000;
localparam bit [31:0] GPIO_A  = 32'h1000_2000;
localparam bit [31:0] ACCEL_A = 32'h2000_0000;

class soc_base_vseq extends uvm_sequence;
    `uvm_object_utils(soc_base_vseq)
    soc_env env;
    int unsigned n = 1000;          // requested iterations
    int unsigned iters;             // randomized iterations performed
    axil_item pending[2][$];        // non-blocking items still in flight, per master

    function new(string name = "soc_base_vseq");
        super.new(name);
    endfunction

    // One AXI4-Lite transaction on master m (0 data port, 1 instruction port).
    task xfer(int m, bit wr, bit [31:0] a, bit [31:0] d, bit [3:0] s, bit wait_rsp,
              bit quick, output axil_item it);
        it = axil_item::type_id::create("it");
        start_item(it, -1, m ? env.m1.sqr : env.m0.sqr);
        if (!it.randomize() with { is_write == wr; addr == a; data == d; strb == (wr ? s : 4'h0); })
            `uvm_fatal("VSEQ", "randomize failed")
        if (quick) begin it.addr_delay = 0; it.data_delay = 0; it.resp_delay = 0; end
        finish_item(it);
        if (wait_rsp) wait (it.done);
        else begin
            pending[m].push_back(it);
            while (pending[m].size() > 6) begin wait (pending[m][0].done); void'(pending[m].pop_front()); end
        end
    endtask

    task rd(int m, bit [31:0] a, output bit [31:0] d, output bit [1:0] r, input bit quick = 1);
        axil_item it;
        xfer(m, 0, a, 0, 0, 1, quick, it);
        d = it.rdata; r = it.resp;
    endtask

    task wr(int m, bit [31:0] a, bit [31:0] d, bit [3:0] s = 4'hF, bit quick = 1);
        axil_item it;
        xfer(m, 1, a, d, s, 1, quick, it);
    endtask

    task rd_nb(int m, bit [31:0] a);
        axil_item it;
        xfer(m, 0, a, 0, 0, 0, 0, it);
    endtask

    task wr_nb(int m, bit [31:0] a, bit [31:0] d, bit [3:0] s);
        axil_item it;
        xfer(m, 1, a, d, s, 0, 0, it);
    endtask

    task drain();
        for (int m = 0; m < 2; m++) begin
            foreach (pending[m][i]) wait (pending[m][i].done);
            pending[m].delete();
        end
    endtask

    task cycles(int k);
        repeat (k) @(posedge env.m0.vif.clk);
    endtask

    function bit [3:0] rand_strb();
        randcase
            50: return 4'hF;
            16: return 4'h1 << $urandom_range(0, 3);
            14: return $urandom_range(0, 1) ? 4'h3 : 4'hC;
            15: return $urandom_range(1, 14);
            5:  return 4'h0;
        endcase
    endfunction

    function bit [31:0] rand_sram_addr();
        bit [31:0] w;
        randcase
            70: w = $urandom_range(0, SRAM_WORDS - 1);
            15: w = 1024 * $urandom_range(0, 3) + $urandom_range(0, 3);            // bank starts
            15: w = 1024 * $urandom_range(1, 4) - 1 - $urandom_range(0, 3);        // bank ends
        endcase
        return (w << 2) | ($urandom_range(0, 9) == 0 ? $urandom_range(0, 3) : 0);  // some unaligned
    endfunction

    // Any address: windows, holes, invalid offsets, unmapped space.
    function bit [31:0] rand_any_addr();
        randcase
            30: return rand_sram_addr();
            8:  return TIMER_A + 4 * $urandom_range(0, 8);
            8:  return UART_A + 4 * $urandom_range(0, 5);
            8:  return GPIO_A + 4 * $urandom_range(0, 7);
            3:  return TIMER_A + $urandom_range(0, 4095);
            3:  return 32'h1000_3000 + $urandom_range(0, 32'hCFFF);                // APB holes
            12: return ACCEL_A + 4 * $urandom_range(0, 40);
            3:  return ACCEL_A + $urandom_range(0, 32'hFFFF);
            5:  return 32'h0000_4000 + $urandom_range(0, 32'h0FFF_BFFF);           // above the SRAM
            5:  return $urandom();                                                   // anywhere
            5:  return 32'h2001_0000 + $urandom_range(0, 32'h0FFE_FFFF);
            5:  return 32'h3000_0000 + $urandom();
            5:  return 32'h1001_0000 + $urandom_range(0, 32'h0FFE_FFFF);
        endcase
    endfunction

    task set_uart_div(bit [15:0] div);
        bit [31:0] d; bit [1:0] r;
        // only while nothing is on either UART line
        while (!(env.cfg.uart_tx_idle && !env.cfg.uart_rx_line_busy && !env.cfg.uart_rx_busy)) cycles(8);
        wr(0, UART_A + 12, div);
    endtask

    task wait_uart_idle();
        while (!(env.cfg.uart_tx_idle && !env.cfg.uart_rx_line_busy && !env.cfg.uart_rx_busy)) cycles(8);
    endtask
endclass

// ---------------------------------------------------------------------------
// Reset values of every register, then a short directed pass over each block.
class soc_smoke_vseq extends soc_base_vseq;
    `uvm_object_utils(soc_smoke_vseq)
    function new(string name = "soc_smoke_vseq");
        super.new(name);
    endfunction
    task body();
        bit [31:0] d; bit [1:0] r;
        for (int i = 0; i < 9; i++) begin rd(0, TIMER_A + 4 * i, d, r); iters++; end
        for (int i = 0; i < 6; i++) begin rd(0, UART_A + 4 * i, d, r); iters++; end
        for (int i = 0; i < 8; i++) begin rd(0, GPIO_A + 4 * i, d, r); iters++; end
        for (int i = 0; i < 36; i++) begin rd(0, ACCEL_A + 4 * i, d, r); iters++; end
        wr(0, 32'h100, 32'h1234_5678); rd(0, 32'h100, d, r); rd(1, 32'h100, d, r);
        wr(0, ACCEL_A + 16, 32'h01010101); wr(0, ACCEL_A + 32, 32'h02020202);
        wr(0, ACCEL_A + 4, 1);
        do rd(0, ACCEL_A + 8, d, r); while (!d[1]);
        for (int i = 0; i < 16; i++) rd(0, ACCEL_A + 64 + 4 * i, d, r);
        set_uart_div(8);
        wr(0, UART_A, 8'h41);
        wait_uart_idle();
        wr(0, GPIO_A + 8, 16'h00FF); wr(0, GPIO_A + 4, 16'h00A5); rd(0, GPIO_A, d, r);
        wr(0, TIMER_A, 1); cycles(20); rd(0, TIMER_A + 8, d, r);
        iters += 20;
    endtask
endclass

// ---------------------------------------------------------------------------
// SRAM: both ports, byte/half/word strobes (read-modify-write), all banks.
class soc_sram_vseq extends soc_base_vseq;
    `uvm_object_utils(soc_sram_vseq)
    function new(string name = "soc_sram_vseq");
        super.new(name);
    endfunction
    task body();
        fork
            begin : port_d
                repeat (n * 3 / 5) begin
                    bit [31:0] a = rand_sram_addr();
                    if ($urandom_range(0, 99) < 55) wr_nb(0, a, $urandom(), rand_strb());
                    else rd_nb(0, a);
                    iters++;
                    if ($urandom_range(0, 19) == 0) cycles($urandom_range(1, 6));
                end
            end
            begin : port_i
                repeat (n * 2 / 5) begin
                    bit [31:0] a = rand_sram_addr();
                    if ($urandom_range(0, 99) < 15) wr_nb(1, a, $urandom(), rand_strb());
                    else rd_nb(1, a);
                    iters++;
                    if ($urandom_range(0, 19) == 0) cycles($urandom_range(1, 6));
                end
            end
        join
        drain();
    endtask
endclass

// ---------------------------------------------------------------------------
// Everything at once from both ports, including error windows. The reference
// model predicts every register, so random register writes are allowed.
class soc_chaos_vseq extends soc_base_vseq;
    `uvm_object_utils(soc_chaos_vseq)
    function new(string name = "soc_chaos_vseq");
        super.new(name);
    endfunction
    task body();
        set_uart_div(5);
        fork
            begin
                repeat (n * 3 / 4) begin
                    bit [31:0] a = rand_any_addr();
                    bit [31:0] d = $urandom();
                    // keep the UART divisor usable: a random value could stall the line for ever
                    if (region_of(a) == R_UART && a[11:2] == 3) d[15:0] = $urandom_range(4, 12);
                    if ($urandom_range(0, 1)) wr_nb(0, a, d, rand_strb()); else rd_nb(0, a);
                    iters++;
                end
            end
            begin
                repeat (n / 4) begin
                    bit [31:0] a = $urandom_range(0, 3) ? rand_sram_addr() : rand_any_addr();
                    if ($urandom_range(0, 4) == 0) wr_nb(1, a, $urandom(), rand_strb()); else rd_nb(1, a);
                    iters++;
                end
            end
        join
        drain();
    endtask
endclass

// ---------------------------------------------------------------------------
// Error responses: unmapped space, APB holes, invalid offsets, I-port outside SRAM.
class soc_err_vseq extends soc_base_vseq;
    `uvm_object_utils(soc_err_vseq)
    function new(string name = "soc_err_vseq");
        super.new(name);
    endfunction
    function bit [31:0] err_addr(int m);
        if (m == 1) return $urandom_range(0, 1) ? rand_any_addr() | 32'h0000_4000 : 32'h1000_0000 + $urandom_range(0, 32'hFFFF);
        randcase
            25: return 32'h0000_4000 + $urandom_range(0, 32'hFFFF_BFFF);
            20: return 32'h1000_3000 + $urandom_range(0, 32'hCFFF);
            10: return TIMER_A + 4 * $urandom_range(7, 1023);
            10: return UART_A + 4 * $urandom_range(4, 1023);
            10: return GPIO_A + 4 * $urandom_range(6, 1023);
            15: return ACCEL_A + 4 * ($urandom_range(0, 1) ? 3 : $urandom_range(12, 15));
            10: return ACCEL_A + 4 * $urandom_range(32, 16383);
        endcase
    endfunction
    task body();
        fork
            repeat (n * 2 / 3) begin
                bit [31:0] a = err_addr(0);
                if ($urandom_range(0, 1)) wr_nb(0, a, $urandom(), rand_strb()); else rd_nb(0, a);
                iters++;
            end
            repeat (n / 3) begin
                bit [31:0] a = err_addr(1);
                if ($urandom_range(0, 1)) wr_nb(1, a, $urandom(), rand_strb()); else rd_nb(1, a);
                iters++;
            end
        join
        drain();
    endtask
endclass

// ---------------------------------------------------------------------------
class soc_timer_vseq extends soc_base_vseq;
    `uvm_object_utils(soc_timer_vseq)
    function new(string name = "soc_timer_vseq");
        super.new(name);
    endfunction
    task body();
        bit [31:0] d, lo; bit [1:0] r;
        repeat (n) begin
            randcase
                10: begin   // prescaler
                        bit [15:0] p;
                        randcase 3: p = 0; 3: p = 1; 3: p = $urandom_range(2, 15); 1: p = $urandom_range(16, 65535); endcase
                        wr(0, TIMER_A + 4, p, $urandom_range(0, 4) ? 4'hF : 4'h1);
                    end
                12: wr(0, TIMER_A, $urandom_range(0, 3), $urandom_range(0, 5) ? 4'hF : 4'h2);
                8:  wr(0, TIMER_A + 8, $urandom_range(0, 1) ? 32'hFFFF_FFF0 + $urandom_range(0, 15) : $urandom(),
                       $urandom_range(0, 4) ? 4'hF : rand_strb());
                5:  wr(0, TIMER_A + 12, $urandom_range(0, 1) ? $urandom_range(0, 3) : $urandom(), rand_strb());
                12: begin   // compare a little ahead of (or behind) the counter
                        rd(0, TIMER_A + 8, lo, r);
                        rd(0, TIMER_A + 12, d, r);
                        wr(0, TIMER_A + 20, $urandom_range(0, 5) ? d : $urandom());
                        wr(0, TIMER_A + 16, lo + $urandom_range(0, 60) - 10);
                    end
                4:  wr(0, TIMER_A + 16 + 4 * $urandom_range(0, 1), $urandom(), rand_strb());
                20: rd(0, TIMER_A + 4 * $urandom_range(0, 6), d, r, 0);
                10: begin   // poll the match flag
                        int k = 0;
                        do begin rd(0, TIMER_A + 24, d, r); k++; end while (!d[0] && k < 30);
                    end
                5:  begin wr(0, TIMER_A + 4 * $urandom_range(7, 1023), $urandom()); rd(0, TIMER_A + 4 * $urandom_range(7, 1023), d, r); end
                2:  wr(0, TIMER_A + 24, $urandom(), rand_strb());            // STATUS is read-only
                14: cycles($urandom_range(1, 80));
            endcase
            iters++;
        end
        // one tick with the largest prescaler, so every prescaler bit toggles
        wr(0, TIMER_A, 0);
        wr(0, TIMER_A + 4, 16'hFFFF);
        wr(0, TIMER_A, 1);
        cycles(65600);
        rd(0, TIMER_A + 8, d, r);
        iters++;
    endtask
endclass

// ---------------------------------------------------------------------------
class soc_uart_vseq extends soc_base_vseq;
    `uvm_object_utils(soc_uart_vseq)
    bit stop_rx;
    function new(string name = "soc_uart_vseq");
        super.new(name);
    endfunction
    task send_frames(int k);
        uart_item f;
        repeat (k) begin
            while (env.cfg.rx_quiet) cycles(16);
            f = uart_item::type_id::create("f");
            start_item(f, -1, env.uart_sqr);
            if (!f.randomize()) `uvm_fatal("VSEQ", "uart randomize")
            finish_item(f);
            iters++;
        end
    endtask
    task send_good(int k);
        uart_item f;
        repeat (k) begin
            while (env.cfg.rx_quiet) cycles(16);
            f = uart_item::type_id::create("f");
            start_item(f, -1, env.uart_sqr);
            if (!f.randomize() with { kind == UF_GOOD; }) `uvm_fatal("VSEQ", "uart randomize")
            finish_item(f);
            iters++;
        end
    endtask
    function bit [7:0] tx_byte();
        randcase
            5:  return 8'h00;
            5:  return 8'hFF;
            3:  return 8'h55;
            3:  return 8'hAA;
            84: return $urandom();
        endcase
    endfunction
    // Baud tolerance corners: the line at the specified limit (+-2.7 % at
    // DIV = 4, +-3 % above) at the smallest divisors, where one receiver
    // clock is the largest fraction of a bit.
    task tolerance_sweep();
        bit [31:0] d; bit [1:0] r;
        uart_item f;
        for (int div = 4; div <= 8; div++) begin
            set_uart_div(div);
            for (int k = 0; k < 2; k++) begin
                // near the limit; small ppm and idle differences move the start
                // edge to every phase of the receiver clock
                repeat (16) begin
                    while (env.cfg.rx_quiet) cycles(16);
                    f = uart_item::type_id::create("f");
                    start_item(f, -1, env.uart_sqr);
                    if (!f.randomize() with { kind == UF_GOOD; idle_bits <= 3;
                                              k == 0 -> ppm inside {[-uart_item::max_ppm:-uart_item::max_ppm + 30]};
                                              k == 1 -> ppm inside {[uart_item::max_ppm - 30:uart_item::max_ppm]}; })
                        `uvm_fatal("VSEQ", "uart randomize")
                    finish_item(f);
                    iters++;
                end
                wait_uart_idle();
                repeat (4) rd(0, UART_A + 4, d, r);
                rd(0, UART_A + 8, d, r);
                wr(0, UART_A + 8, 32'h60, 4'h1);     // clear overrun / framing flags
            end
        end
    endtask
    task body();
        bit [31:0] d; bit [1:0] r;
        tolerance_sweep();
        set_uart_div($urandom_range(4, 10));
        repeat (n / 4) begin
            randcase
                15: begin   // burst into the TX FIFO, sometimes past its depth
                        int k = $urandom_range(1, 7);
                        repeat (k) wr(0, UART_A, tx_byte(), $urandom_range(0, 7) ? 4'h1 : 4'hF);
                        iters += k;
                    end
                3:  begin   // receiver overrun: five frames without a read, then clear it
                        send_good(5);
                        wait_uart_idle();
                        wr(0, UART_A + 8, 32'h20, 4'h1);
                        repeat (5) rd(0, UART_A + 4, d, r);
                        iters++;
                    end
                2:  begin   // divisor corners (DIV = 1, upper byte set), then back to a usable value
                        wait_uart_idle();
                        randcase
                            1: wr(0, UART_A + 12, 16'h0001);
                            1: wr(0, UART_A + 12, 16'h0104);
                            1: wr(0, UART_A + 12, 16'hFFFF);
                        endcase
                        rd(0, UART_A + 12, d, r);
                        set_uart_div($urandom_range(4, 10));
                        iters++;
                    end
                10: send_frames($urandom_range(1, 6));
                25: begin rd(0, UART_A + 4, d, r, 0); iters++; end              // pop RX
                15: begin rd(0, UART_A + 4 * $urandom_range(0, 3), d, r, 0); iters++; end
                8:  begin wr(0, UART_A + 8, $urandom_range(0, 255), $urandom_range(0, 3) ? 4'h1 : 4'h2); iters++; end
                4:  begin set_uart_div($urandom_range(0, 1) ? $urandom_range(4, 7) : $urandom_range(8, 20)); iters++; end
                2:  begin wait_uart_idle(); wr(0, UART_A + 12, 16'h0, 4'h2); iters++; end  // upper byte only
                3:  begin   // loopback: our own TX feeds RX
                        wait_uart_idle();
                        // receiver events are ignored in the post-reset quiet window
                        while (env.cfg.rx_quiet) cycles(16);
                        env.uart_drv.vif.loopback = 1;
                        repeat ($urandom_range(1, 4)) wr(0, UART_A, $urandom(), 4'h1);
                        wait_uart_idle();
                        repeat (6) rd(0, UART_A + 4, d, r);
                        env.uart_drv.vif.loopback = 0;
                        iters += 4;
                    end
                4:  begin wr(0, UART_A + 4 * $urandom_range(4, 1023), $urandom()); rd(0, UART_A + 4 * $urandom_range(4, 1023), d, r); iters++; end
                14: cycles($urandom_range(5, 200));
            endcase
        end
        wait_uart_idle();
        repeat (6) rd(0, UART_A + 4, d, r);
        // one frame each way at a very large divisor, so every baud counter bit toggles
        // 0xFFFE: tx/rx counters start at 0xFFFD and ceil(DIV/2) = 0x7FFF sets every
        // low bit of the receiver's start offset
        set_uart_div(16'hFFFE);
        rd(0, UART_A + 12, d, r);
        wr(0, UART_A, 8'h96, 4'h1);
        begin
            uart_item f = uart_item::type_id::create("f");
            start_item(f, -1, env.uart_sqr);
            if (!f.randomize() with { kind == UF_GOOD; ppm == 0; idle_bits == 0; }) `uvm_fatal("VSEQ", "uart randomize")
            finish_item(f);
        end
        wait_uart_idle();
        rd(0, UART_A + 4, d, r);
        set_uart_div(8);
        iters += 2;
    endtask
endclass

// ---------------------------------------------------------------------------
class soc_gpio_vseq extends soc_base_vseq;
    `uvm_object_utils(soc_gpio_vseq)
    function new(string name = "soc_gpio_vseq");
        super.new(name);
    endfunction
    task body();
        bit [31:0] d; bit [1:0] r;
        gpio_item g;
        repeat (n) begin
            randcase
                20: begin
                        g = gpio_item::type_id::create("g");
                        start_item(g, -1, env.gpio_sqr);
                        if (!g.randomize()) `uvm_fatal("VSEQ", "gpio randomize")
                        finish_item(g);
                    end
                15: wr(0, GPIO_A + 4, $urandom(), rand_strb(), 0);
                10: begin
                        bit [15:0] dir;
                        randcase 2: dir = 16'h0000; 2: dir = 16'hFFFF; 6: dir = $urandom(); endcase
                        wr(0, GPIO_A + 8, dir, $urandom_range(0, 3) ? 4'hF : rand_strb(), 0);
                    end
                18: wr(0, GPIO_A + 4 * $urandom_range(3, 5), $urandom(), rand_strb(), 0);
                30: rd(0, GPIO_A + 4 * $urandom_range(0, 5), d, r, 0);
                3:  begin wr(0, GPIO_A + 4 * $urandom_range(6, 1023), $urandom()); rd(0, GPIO_A + 4 * $urandom_range(6, 1023), d, r); end
                4:  cycles($urandom_range(1, 10));
                6:  begin   // inputs change while DIN is read back to back: checks the
                            // synchronizer latency cycle by cycle
                        fork
                            repeat (8) rd_nb(0, GPIO_A);
                            begin
                                g = gpio_item::type_id::create("g");
                                start_item(g, -1, env.gpio_sqr);
                                if (!g.randomize() with { wait_cycles inside {[2:12]}; }) `uvm_fatal("VSEQ", "gpio randomize")
                                finish_item(g);
                            end
                        join
                        drain();
                    end
            endcase
            iters++;
        end
    endtask
endclass

// ---------------------------------------------------------------------------
class soc_accel_vseq extends soc_base_vseq;
    `uvm_object_utils(soc_accel_vseq)
    function new(string name = "soc_accel_vseq");
        super.new(name);
    endfunction
    function bit [31:0] operand_row(int cls);
        bit [31:0] v;
        case (cls)
            0: v = 0;
            1: v = 32'h8080_8080;
            2: v = 32'h7F7F_7F7F;
            default: v = $urandom();
        endcase
        return v;
    endfunction
    task body();
        bit [31:0] d; bit [1:0] r;
        int cls;
        repeat (n) begin
            cls = $urandom_range(0, 9);
            cls = cls == 0 ? 0 : cls == 1 ? 1 : cls == 2 ? 2 : 3;
            for (int i = 0; i < 8; i++)
                wr(0, ACCEL_A + 16 + 4 * i, operand_row(cls == 3 && $urandom_range(0, 7) == 0 ? $urandom_range(0, 2) : cls),
                   $urandom_range(0, 9) ? 4'hF : rand_strb(), 0);
            if ($urandom_range(0, 9) == 0) rd(0, ACCEL_A + 16 + 4 * $urandom_range(0, 7), d, r, 0);
            wr(0, ACCEL_A + 4, $urandom_range(0, 9) < 3 ? 3 : 1);
            if ($urandom_range(0, 4) == 0) wr(0, ACCEL_A + 4, $urandom_range(0, 1) ? 3 : 1);   // ignored: busy
            if ($urandom_range(0, 9) == 0) rd(0, ACCEL_A + 64 + 4 * $urandom_range(0, 15), d, r); // C while busy
            do rd(0, ACCEL_A + 8, d, r, 0); while (!d[1]);
            for (int i = 0; i < 16; i++) if ($urandom_range(0, 3)) rd_nb(0, ACCEL_A + 64 + 4 * i);
            drain();
            if ($urandom_range(0, 1)) wr(0, ACCEL_A + 8, 2);
            if ($urandom_range(0, 19) == 0) begin
                rd(0, ACCEL_A + 4 * ($urandom_range(0, 1) ? 3 : $urandom_range(12, 15)), d, r);
                wr(0, ACCEL_A + 4 * $urandom_range(32, 200), $urandom());
                wr(0, ACCEL_A + 4 * $urandom_range(16, 31), $urandom());      // C is read-only
                wr(0, ACCEL_A, $urandom());                                  // ID is read-only
            end
            if ($urandom_range(0, 19) == 0) rd(0, ACCEL_A, d, r);
            if ($urandom_range(0, 29) == 0) begin   // CTRL/STATUS writes that must do nothing
                wr(0, ACCEL_A + 4, 32'h1, 4'h2);     // start bit set, byte 0 not written
                wr(0, ACCEL_A + 4, 32'h2);           // byte 0 written, start bit clear
                wr(0, ACCEL_A + 8, 32'h2, 4'h2);     // W1C bit set, byte 0 not written
                wr(0, ACCEL_A + 8, 32'h1);           // byte 0 written, W1C bit clear
                rd(0, ACCEL_A + 8, d, r);
            end
            if ($urandom_range(0, 39) == 0) accumulate_until_wrap();
            if ($urandom_range(0, 19) == 0) restart_storm();
            iters++;
        end
    endtask
    // 4 * (-128 * -128) per start: the ninth start overflows the 20-bit accumulators
    task accumulate_until_wrap();
        bit [31:0] d; bit [1:0] r;
        for (int i = 0; i < 8; i++) wr(0, ACCEL_A + 16 + 4 * i, 32'h8080_8080);
        for (int k = 0; k < 9; k++) begin
            wr(0, ACCEL_A + 4, k == 0 ? 1 : 3);
            do rd(0, ACCEL_A + 8, d, r); while (!d[1]);
        end
        rd(0, ACCEL_A + 64, d, r);
    endtask
    // start requests back to back: one lands right after busy drops, while the
    // array's valid chain is still running (clear meets valid in the PEs)
    task restart_storm();
        bit [31:0] d; bit [1:0] r;
        wr(0, ACCEL_A + 4, 1);
        repeat ($urandom_range(12, 20)) wr_nb(0, ACCEL_A + 4, $urandom_range(0, 1) ? 3 : 1, 4'hF);
        drain();
        do rd(0, ACCEL_A + 8, d, r); while (d[0]);
    endtask
endclass

// ---------------------------------------------------------------------------
// Random traffic on every block while asynchronous resets hit at random times.
class soc_reset_vseq extends soc_base_vseq;
    `uvm_object_utils(soc_reset_vseq)
    bit stop;
    event accel_started;
    function new(string name = "soc_reset_vseq");
        super.new(name);
    endfunction
    task traffic_sram(int m);
        while (!stop) begin
            bit [31:0] a = rand_sram_addr();
            if ($urandom_range(0, 1)) wr_nb(m, a, $urandom(), rand_strb()); else rd_nb(m, a);
            if ($urandom_range(0, 7) == 0) cycles($urandom_range(1, 20));
        end
    endtask
    task traffic_periph();
        bit [31:0] d; bit [1:0] r;
        uart_item f;
        while (!stop) begin
            if (env.cfg.uart_div == UART_RESET_DIV && env.cfg.uart_tx_idle && !env.cfg.uart_rx_line_busy &&
                !env.cfg.uart_rx_busy)
                wr(0, UART_A + 12, 6);
            randcase
                3: begin
                       for (int i = 0; i < 8; i++) wr(0, ACCEL_A + 16 + 4 * i, $urandom());
                       wr(0, ACCEL_A + 4, $urandom_range(0, 1) ? 3 : 1);
                       -> accel_started;
                       repeat ($urandom_range(0, 12)) rd(0, ACCEL_A + 8, d, r);
                   end
                2: if (env.cfg.uart_div != UART_RESET_DIV) repeat ($urandom_range(1, 3)) wr(0, UART_A, $urandom());
                2: if (env.cfg.uart_div != UART_RESET_DIV && !env.cfg.rx_quiet) begin
                       f = uart_item::type_id::create("f");
                       start_item(f, -1, env.uart_sqr);
                       if (!f.randomize() with { kind == UF_GOOD; }) `uvm_fatal("VSEQ", "uart randomize")
                       finish_item(f);
                   end
                2: rd(0, UART_A + 4, d, r);
                2: wr(0, TIMER_A, 1);
                2: rd(0, TIMER_A + 8, d, r);
                2: wr(0, GPIO_A + 4 * $urandom_range(1, 5), $urandom());
                1: rd(0, GPIO_A, d, r);
                2: cycles($urandom_range(1, 30));
            endcase
        end
    endtask
    task body();
        fork
            traffic_sram(0);
            traffic_sram(1);
            traffic_periph();
            begin
                repeat (n) begin
                    if ($urandom_range(0, 4) == 0) begin   // reset while the accelerator runs
                        @(accel_started);
                        cycles($urandom_range(0, 8));
                    end else
                        cycles($urandom_range(20, 600));
                    if ($urandom_range(0, 1)) env.rst.pulse($urandom_range(3000, 15000), $urandom_range(1000, 18000));
                    else env.rst.pulse($urandom_range(21000, 100000), $urandom_range(1000, 18000));
                    iters++;
                end
                stop = 1;
            end
        join
        drain();
        // reset values after the last pulse
        env.rst.pulse(50000, 5000);
        begin
            bit [31:0] d; bit [1:0] r;
            for (int i = 0; i < 7; i++) rd(0, TIMER_A + 4 * i, d, r);
            for (int i = 0; i < 4; i++) rd(0, UART_A + 4 * i, d, r);
            for (int i = 0; i < 6; i++) rd(0, GPIO_A + 4 * i, d, r);
            for (int i = 0; i < 32; i++) if (accel_word_ok(i)) rd(0, ACCEL_A + 4 * i, d, r);
        end
    endtask
endclass
