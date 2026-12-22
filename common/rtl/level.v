`default_nettype none
// How many LEDs a reading lights. The model is projects/07_touch/lean/Touch.lean.
module level (
    input  wire [19:0] baseline,
    input  wire [19:0] count,
    input  wire [3:0]  sens,     // one LED step is baseline >> sens
    output reg  [2:0]  lit
);
    wire [19:0] drop = count < baseline ? baseline - count : 20'd0;
    wire [19:0] step = baseline >> sens;
    reg [22:0] need;
    integer k;
    always @* begin
        lit = 0;
        need = 0;
        for (k = 1; k <= 6; k = k + 1) begin
            need = need + step;
            if (need < drop) lit = lit + 1'b1;
        end
    end
endmodule
