`default_nettype none
// One unclocked lookup table. In simulation it gets a unit delay so loops can run.
module node #(parameter [15:0] INIT = 16'h0000) (
    input wire i0, input wire i1, input wire i2, input wire i3, output wire f
);
`ifdef SIM
    wire [3:0] sel = {i3, i2, i1, i0};
    assign #3 f = (^sel === 1'bx) ? 1'b0 : INIT[sel];
`else
    (* keep *) LUT4 #(.INIT(INIT)) lut (.F(f), .I0(i0), .I1(i1), .I2(i2), .I3(i3));
`endif
endmodule
