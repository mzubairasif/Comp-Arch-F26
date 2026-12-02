`timescale 1ns / 1ps

module clock_divider #(
    parameter HALF_PERIOD = 50 // 100 MHz / (2 * 50) = 1 MHz processor clock
) (
    input  wire clk_in,
    input  wire rst,
    output reg  clk_out = 1'b0
);

    reg [7:0] count = 8'd0;

    always @(posedge clk_in) begin
        if (rst) begin
            count   <= 8'd0;
            clk_out <= 1'b0;
        end else if (count == HALF_PERIOD - 1) begin
            count   <= 8'd0;
            clk_out <= ~clk_out;
        end else begin
            count   <= count + 8'd1;
        end
    end

endmodule
