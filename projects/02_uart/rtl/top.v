`default_nettype none
// Counts in plain binary on the LEDs and reports each new value over UART.
// Hold S1 (pin 4) to reset.
module top #(
    parameter PERIOD = 6_750_000,       // 4 steps per second at 27 MHz
    parameter DIV    = 234              // 115200 baud at 27 MHz
) (
    input  wire       clk,
    input  wire       btn_rst_n,
    output wire [5:0] led_n,
    output wire       uart_tx
);
    wire rst_n, step;
    reg [5:0] count = 0;
    reg stepped = 1'b0;                 // high once count holds the new value

    sync2 u_sync (.clk(clk), .d(btn_rst_n), .q(rst_n));
    tick #(.PERIOD(PERIOD)) u_tick (.clk(clk), .rst(!rst_n), .pulse(step));

    always @(posedge clk) begin
        stepped <= step && rst_n;
        if (!rst_n)    count <= 0;
        else if (step) count <= count + 1'b1;
    end

    report #(.DIV(DIV)) u_report (
        .clk(clk), .rst(!rst_n), .start(stepped), .value(count), .tx(uart_tx));

    assign led_n = ~count;
endmodule
