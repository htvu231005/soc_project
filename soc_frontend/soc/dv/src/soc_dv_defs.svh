// Memory map and expected responses, written from soc/docs/soc_spec.md and
// independently of the RTL decoders.

typedef enum int {R_SRAM, R_TIMER, R_UART, R_GPIO, R_APB_HOLE, R_ACCEL, R_UNMAPPED} region_e;

localparam bit [1:0] OKAY   = 2'b00;
localparam bit [1:0] SLVERR = 2'b10;
localparam bit [1:0] DECERR = 2'b11;
localparam int SRAM_WORDS   = 4096;            // 16 KiB = 4 x sram_2k_macro
localparam bit [15:0] UART_RESET_DIV = 16'd434;

function automatic region_e region_of(bit [31:0] a);
    if (a[31:14] == 0) return R_SRAM;
    if (a[31:16] == 16'h1000) begin
        case (a[15:12])
            4'd0: return R_TIMER;
            4'd1: return R_UART;
            4'd2: return R_GPIO;
            default: return R_APB_HOLE;
        endcase
    end
    if (a[31:16] == 16'h2000) return R_ACCEL;
    return R_UNMAPPED;
endfunction

// Slave index behind the crossbar, -1 when the crossbar answers itself.
function automatic int slave_of(region_e r);
    case (r)
        R_SRAM: return 0;
        R_TIMER, R_UART, R_GPIO, R_APB_HOLE: return 1;
        R_ACCEL: return 2;
        default: return -1;
    endcase
endfunction

function automatic bit accel_word_ok(int w);
    return w == 0 || w == 1 || w == 2 || (w >= 4 && w <= 11) || (w >= 16 && w <= 31);
endfunction

// Master 0 = data port (all windows), master 1 = instruction port (SRAM only).
function automatic bit [1:0] expected_resp(int master, bit [31:0] a);
    region_e r = region_of(a);
    if (master == 1) return (r == R_SRAM) ? OKAY : DECERR;
    case (r)
        R_SRAM:     return OKAY;
        R_TIMER:    return (a[11:2] <= 6) ? OKAY : SLVERR;
        R_UART:     return (a[11:2] <= 3) ? OKAY : SLVERR;
        R_GPIO:     return (a[11:2] <= 5) ? OKAY : SLVERR;
        R_APB_HOLE: return SLVERR;
        R_ACCEL:    return accel_word_ok(a[15:2]) ? OKAY : SLVERR;
        default:    return DECERR;
    endcase
endfunction

function automatic bit [31:0] byte_mask(bit [3:0] s);
    return {{8{s[3]}}, {8{s[2]}}, {8{s[1]}}, {8{s[0]}}};
endfunction

function automatic bit [31:0] merge32(bit [31:0] o, bit [31:0] n, bit [3:0] s);
    return (o & ~byte_mask(s)) | (n & byte_mask(s));
endfunction

// Sign-extend a 20-bit accumulator value.
function automatic int wrap20(longint v);
    bit [19:0] t = v[19:0];
    return {{12{t[19]}}, t};
endfunction
