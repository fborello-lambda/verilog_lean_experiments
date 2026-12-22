`default_nettype none
// Running average: y follows x with a time constant of about 2^K updates. The model is
// lean/Filter.lean.
module ema #(parameter W = 20, parameter K = 3) (
    input  wire         clk,
    input  wire         load,  // jump straight to x
    input  wire         en,    // one update
    input  wire [W-1:0] x,
    output wire [W-1:0] y
);
    reg [W+K-1:0] acc = 0;
    assign y = acc[W+K-1:K];
    always @(posedge clk) begin
        if (load) acc <= {x, {K{1'b0}}};
        else if (en) acc <= acc - y + x;
    end
endmodule
