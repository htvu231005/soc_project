`default_nettype none
// Reset synchronizer: asynchronous assertion, release two clock edges after
// rst_n_in rises. All other SoC flops use the synchronous rst_n_out, as the
// RV32I core requires, and see at least two reset edges per assertion.
module soc_reset_sync (
    input wire clk, rst_n_in,
    output wire rst_n_out
);
    reg [1:0] sync;
    always @(posedge clk or negedge rst_n_in) begin
        if (!rst_n_in) sync <= 2'b00;
        else sync <= {sync[0], 1'b1};
    end
    assign rst_n_out = sync[1];
endmodule
`default_nettype wire
