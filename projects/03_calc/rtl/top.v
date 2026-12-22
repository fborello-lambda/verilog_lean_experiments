`default_nettype none
// UART calculator. Hold S1 (pin 4) to reset.
module top #(parameter DIV = 234) (     // 115200 baud at 27 MHz
    input  wire       clk,
    input  wire       btn_rst_n,
    input  wire       uart_rx,
    output wire       uart_tx,
    output wire [5:0] led_n
);
    wire rst_n, rx_valid, rx_err, tx_valid, tx_ready;
    wire [7:0] rx_data, tx_data;
    wire [5:0] shown;

    sync2 u_sync (.clk(clk), .d(btn_rst_n), .q(rst_n));
    uart_rx #(.DIV(DIV)) u_rx (
        .clk(clk), .rst(!rst_n), .rx(uart_rx),
        .data(rx_data), .valid(rx_valid), .err(rx_err));
    calc u_calc (
        .clk(clk), .rst(!rst_n), .rx_data(rx_data), .rx_valid(rx_valid), .rx_err(rx_err),
        .tx_data(tx_data), .tx_valid(tx_valid), .tx_ready(tx_ready), .busy(), .shown(shown));
    uart_tx #(.DIV(DIV)) u_tx (
        .clk(clk), .rst(!rst_n), .data(tx_data), .valid(tx_valid), .ready(tx_ready),
        .tx(uart_tx));

    assign led_n = ~shown;
endmodule
