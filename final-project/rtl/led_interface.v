`timescale 1ns / 1ps

module led_interface (
    input  wire        clk,
    input  wire        rst,
    input  wire        writeEnable,
    input  wire [31:0] writeData,
    output reg  [15:0] leds = 16'd0
);

    always @(posedge clk) begin
        if (rst)
            leds <= 16'd0;
        else if (writeEnable)
            leds <= writeData[15:0];
    end

endmodule
