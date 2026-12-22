`timescale 1ns/1ns
// Stand-ins for the generated primitives: ring i toggles every 9+i ns while enabled.
module ro_array (input wire [15:0] en, output reg [15:0] out);
    initial out = 16'hffff;
    genvar i;
    generate for (i = 0; i < 16; i = i + 1) begin : g
        always begin
            wait (en[i]);
            while (en[i]) #(9 + i) out[i] = ~out[i];
            out[i] = 1'b1;
        end
    end endgenerate
endmodule

module heaters (input wire clk, input wire [1:0] heat);
endmodule
