`timescale 1ns / 1ps

module immGen (
    input  wire [31:0] instruction,
    output reg  [31:0] immExt
);

    always @(*) begin
        case (instruction[6:0])
            // I-type: ADDI, LW, JALR
            7'b0010011,
            7'b0000011,
            7'b1100111: immExt = {{20{instruction[31]}}, instruction[31:20]};

            // S-type: SW
            7'b0100011: immExt = {{20{instruction[31]}}, instruction[31:25], instruction[11:7]};

            // B-type: BEQ, BNE (12-bit signed halfword offset; shifted << 1 in branchAdder)
            7'b1100011: immExt = {{20{instruction[31]}}, instruction[31], instruction[7], instruction[30:25], instruction[11:8]};

            // U-type: LUI (upper 20 bits placed in [31:12], lower 12 bits zero)
            7'b0110111: immExt = {instruction[31:12], 12'd0};

            // J-type: JAL (20-bit signed halfword offset; shifted << 1 in branchAdder)
            7'b1101111: immExt = {{12{instruction[31]}}, instruction[31], instruction[19:12], instruction[20], instruction[30:21]};

            default:    immExt = 32'd0;
        endcase
    end

endmodule
