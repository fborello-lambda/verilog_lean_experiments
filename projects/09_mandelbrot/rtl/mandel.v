`default_nettype none
// Iterates z = z^2 + c in signed Q4.24 until |z|^2 > 4 or maxit steps, and returns the
// number of steps. Matches lean/Mandel.lean bit for bit. |cx|, |cy| must be below 8.
module mandel (
    input  wire               clk,
    input  wire               start,   // may be given at any time; abandons the old point
    input  wire signed [27:0] cx,
    input  wire signed [27:0] cy,
    input  wire [7:0]         maxit,
    output reg                done,    // one cycle
    output reg  [7:0]         count
);
    reg signed [27:0] x = 0, y = 0, a = 0, b = 0;
    reg        running = 0, go = 0;
    initial begin done = 1'b0; count = 0; end

    wire [27:0] ax = x[27] ? -x : x;
    wire [27:0] ay = y[27] ? -y : y;
    wire [55:0] pxx, pyy, pxy;
    wire        ready, unused_1, unused_2;
    mul u_xx (.clk(clk), .start(go), .a(ax), .b(ax), .p(pxx), .done(ready));
    mul u_yy (.clk(clk), .start(go), .a(ay), .b(ay), .p(pyy), .done(unused_1));
    mul u_xy (.clk(clk), .start(go), .a(ax), .b(ay), .p(pxy), .done(unused_2));

    wire [31:0] xx = pxx[55:24];
    wire [31:0] yy = pyy[55:24];
    wire [31:0] xy2 = pxy[54:23];
    wire        escaped = {1'b0, xx} + {1'b0, yy} > 33'h4000000;  // 4.0
    wire signed [27:0] product = (x[27] ^ y[27]) ? -$signed(xy2[27:0]) : $signed(xy2[27:0]);

    always @(posedge clk) begin
        done <= 1'b0;
        go <= 1'b0;
        if (start) begin
            a <= cx; b <= cy; x <= 0; y <= 0; count <= 0; running <= 1'b1; go <= 1'b1;
        end else if (running && ready && !go) begin
            if (escaped || count == maxit) begin
                running <= 1'b0; done <= 1'b1;
            end else begin
                x <= $signed(xx[27:0]) - $signed(yy[27:0]) + a;
                y <= product + b;
                count <= count + 1'b1;
                go <= 1'b1;
            end
        end
    end
endmodule
