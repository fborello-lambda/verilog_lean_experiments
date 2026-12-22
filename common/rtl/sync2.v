`default_nettype none
// Two flip-flop synchronizer for one asynchronous bit.
module sync2 (
    input  wire clk,
    input  wire d,
    output reg  q = 1'b0
);
    reg meta = 1'b0;
    always @(posedge clk) {q, meta} <= {meta, d};
endmodule
