`default_nettype none
// Unsigned W x W multiplier, two bits per cycle (W even). done is high for one cycle,
// (W/2) cycles after start, and p then holds until the next start.
module mul #(parameter W = 28) (
    input  wire           clk,
    input  wire           start,
    input  wire [W-1:0]   a,
    input  wire [W-1:0]   b,
    output wire [2*W-1:0] p,
    output reg            done
);
    reg [W-1:0]         m = 0, lo = 0;
    reg [W+1:0]         m3 = 0;
    reg [W-1:0]         hi = 0;
    reg [$clog2(W):0]   n = 0;
    initial done = 1'b0;

    wire [W+1:0] add = lo[1:0] == 2'd0 ? {(W+2){1'b0}}
                     : lo[1:0] == 2'd1 ? {2'b0, m}
                     : lo[1:0] == 2'd2 ? {1'b0, m, 1'b0}
                     : m3;
    wire [W+1:0] sum = {2'b0, hi} + add;
    assign p = {hi, lo};

    always @(posedge clk) begin
        done <= 1'b0;
        if (start) begin
            m <= a; m3 <= {2'b0, a} + {1'b0, a, 1'b0}; lo <= b; hi <= 0; n <= W / 2;
        end else if (n != 0) begin
            hi <= sum[W+1:2];
            lo <= {sum[1:0], lo[W-1:2]};
            n <= n - 1'b1;
            done <= n == 1;
        end
    end
endmodule
