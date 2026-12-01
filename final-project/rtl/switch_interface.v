`timescale 1ns / 1ps

module switch_interface (
    input  wire [15:0] switches,
    output wire [31:0] readData
);

    assign readData = {16'd0, switches};

endmodule
