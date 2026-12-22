`default_nettype none
// Shows a 6-bit Gray counter on the LEDs. Hold S1 (pin 4) to reset.
module top #(parameter PERIOD = 6_750_000) ( // 4 steps per second at 27 MHz
    input  wire       clk,
    input  wire       btn_rst_n,
    output wire [5:0] led_n
);
    wire rst_n, step;
    wire [5:0] gray;

    sync2 u_sync (.clk(clk), .d(btn_rst_n), .q(rst_n));
    tick #(.PERIOD(PERIOD)) u_tick (.clk(clk), .rst(!rst_n), .pulse(step));
    gray_counter #(.WIDTH(6)) u_gray (.clk(clk), .rst(!rst_n), .en(step), .gray(gray));

    assign led_n = ~gray;
endmodule
