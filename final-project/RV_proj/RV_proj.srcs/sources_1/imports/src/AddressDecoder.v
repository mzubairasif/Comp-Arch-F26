`timescale 1ns / 1ps

module AddressDecoder (
    input  wire [31:0] address,
    input  wire        readEnable,
    input  wire        writeEnable,
    output wire        DataMemWrite,
    output wire        DataMemRead,
    output wire        LEDWrite,
    output wire        SwitchReadEnable,
    output wire        ResetReadEnable,
    output wire        DataMemSelect,
    output wire        LEDSelect,
    output wire        SwitchSelect,
    output wire        ResetSelect
);

    // Unified Memory Map (matches Lab 8 & Lab 10):
    //   0x000 - 0x1FF (0 - 511)  : Data Memory / Stack (address[9] == 0)
    //   0x200 - 0x2FF (512 - 767): LED Output Register (address[9:8] == 2'b10, write-only)
    //   0x300         (768)      : Slide Switches      (address[9:8] == 2'b11, address[2] == 0, read-only)
    //   0x304         (772)      : Reset Push-Button   (address[9:8] == 2'b11, address[2] == 1, read-only)
    assign DataMemSelect    = (address[9]   == 1'b0);
    assign LEDSelect        = (address[9:8] == 2'b10);
    assign SwitchSelect     = (address[9:8] == 2'b11) && (address[2] == 1'b0);
    assign ResetSelect      = (address[9:8] == 2'b11) && (address[2] == 1'b1);

    assign DataMemWrite     = writeEnable && DataMemSelect;
    assign DataMemRead      = readEnable  && DataMemSelect;
    assign LEDWrite         = writeEnable && LEDSelect;
    assign SwitchReadEnable = readEnable  && SwitchSelect;
    assign ResetReadEnable  = readEnable  && ResetSelect;

endmodule
