// The multiplier returns a * b, for every pair of 6-bit inputs.
module mul_check (input wire clk, input wire [5:0] a, input wire [5:0] b);
    reg [2:0] t = 0;
    reg [5:0] ha = 0, hb = 0;
    wire [11:0] p;
    wire done;
    wire start = t == 0;
    mul #(.W(6)) dut (.clk(clk), .start(start), .a(a), .b(b), .p(p), .done(done));
    always @(posedge clk) begin
        if (t != 7) t <= t + 1;
        if (start) begin ha <= a; hb <= b; end
        // start at t=0, three steps, result from t=4 on
        assert (done == (t == 4));
        if (t >= 4) assert (p == {6'd0, ha} * {6'd0, hb});
    end
endmodule
