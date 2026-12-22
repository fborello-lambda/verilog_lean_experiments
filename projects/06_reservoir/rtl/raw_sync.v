`default_nettype none
// Brings the free-running node outputs into the clock domain.
module raw_sync (input wire clk, input wire [31:0] d, output reg [31:0] q);
    (* keep *) reg [31:0] meta;
    always @(posedge clk) begin
        meta <= d;
        q <= meta;
    end
endmodule
