`default_nettype none
// One-cycle pulse every PERIOD clock cycles.
module tick #(parameter PERIOD = 2) (
    input  wire clk,
    input  wire rst,
    output wire pulse
);
    reg [$clog2(PERIOD)-1:0] count = 0;
    assign pulse = (count == PERIOD - 1);
    always @(posedge clk)
        count <= (rst || pulse) ? 0 : count + 1'b1;
endmodule
