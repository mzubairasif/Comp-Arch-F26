`timescale 1ns / 1ps

module tb_new_instructions;

    reg        clk;
    reg        btnU;
    reg        btnC;
    reg [15:0] sw;
    wire [15:0] led;

    wire [31:0] pc          = uut.pc;
    wire [31:0] instruction = uut.instruction;
    wire [31:0] t0_reg      = uut.rf_inst.regs[5];
    wire [31:0] t3_reg      = uut.rf_inst.regs[28];
    wire [31:0] s0_mask     = uut.rf_inst.regs[8];

    TopLevelProcessor #(
        .CLK_HALF_PERIOD(1),
        .DEBOUNCE_LIMIT(2),
        .MEM_FILE("asm/test_new_instructions.mem")
    ) uut (
        .clk(clk),
        .btnU(btnU),
        .btnC(btnC),
        .sw(sw),
        .led(led)
    );

    initial begin
        clk = 1'b0;
        forever #5 clk = ~clk;
    end

    initial begin
        btnU = 1'b1;
        btnC = 1'b0;
        sw   = 16'd0;
        #40;
        btnU = 1'b0;

        // Wait for pass (0xAA) or fail (0xEE) on LEDs
        wait (led == 16'h00AA || led == 16'h00EE);
        #40;

        if (led == 16'h00AA && t0_reg == 32'h12345000 && s0_mask == 32'h0000001F) begin
            $display("=== NEW INSTRUCTIONS (LUI, BLT, ANDI, BGE) TEST PASSED ===");
            $display("    t0 (LUI 0x12345) = 0x%08h | s0 pass mask = 0x%02h | LED = 0x%04h",
                     t0_reg, s0_mask, led);
        end else begin
            $display("=== NEW INSTRUCTIONS TEST FAILED: LED=0x%04h t0=0x%08h s0=0x%02h ===",
                     led, t0_reg, s0_mask);
        end
        $finish;
    end

endmodule
