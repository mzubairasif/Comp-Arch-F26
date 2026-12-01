`timescale 1ns / 1ps

module tb_task2_bubblesort;

    reg        clk;
    reg        btnU;
    reg        btnC;
    reg [15:0] sw;
    wire [15:0] led;

    wire [31:0] pc          = uut.pc;
    wire [31:0] instruction = uut.instruction;
    wire [31:0] sp          = uut.rf_inst.regs[2];

    integer errors;

    TopLevelProcessor #(
        .CLK_HALF_PERIOD(1),
        .DEBOUNCE_LIMIT(2),
        .MEM_FILE("asm/task2_bubblesort.mem")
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

    always @(led) begin
        $display("[%0t] LED=%0d | PC=0x%03h | SP=%0d",
                 $time, led, pc[11:0], sp);
    end

    initial begin
        errors = 0;
        btnU   = 1'b1;
        btnC   = 1'b0;
        sw     = 16'd0;

        // Shorten delay loop at PC 0x16C..0x170 (word indices 91, 92) to 5 iterations
        // while keeping LUI + ADDI execution active in simulation
        #1;
        if (uut.imem_inst.memory[91] !== 32'h0003d2b7 || uut.imem_inst.memory[92] !== 32'h09028293) begin
            $display("FAIL [Patch Check]: unexpected instruction at word 91/92: %h %h",
                     uut.imem_inst.memory[91], uut.imem_inst.memory[92]);
            $finish;
        end
        uut.imem_inst.memory[91] = 32'h000002b7; // lui  t0, 0x00000
        uut.imem_inst.memory[92] = 32'h00528293; // addi t0, t0, 5

        #40;
        btnU = 1'b0;

        // Wait for processor to reach idle polling loop
        #400;
        if (led !== 16'd0 || sp !== 32'd508) begin
            $display("FAIL [Idle]: led=%0d sp=%0d", led, sp);
            errors = errors + 1;
        end

        // ---------------------------------------------------------------------
        // Test 1: Set sw = 0x00F6 (ANDI -> 6), press & release btnC -> sort [2,4,6,9,13,15]
        // ---------------------------------------------------------------------
        sw   = 16'h00F6;
        btnC = 1'b1;
        #250;
        btnC = 1'b0;

        wait (led == 16'd2);
        sw = 16'd0; // Changing switches mid-display must NOT disturb current sequence

        if (sp !== 32'd508) begin
            $display("FAIL [Stack Restore 1]: expected sp=508, got %0d", sp);
            errors = errors + 1;
        end
        if (uut.dmem_inst.mem[0] !== 32'd2  || uut.dmem_inst.mem[1] !== 32'd4  ||
            uut.dmem_inst.mem[2] !== 32'd6  || uut.dmem_inst.mem[3] !== 32'd9  ||
            uut.dmem_inst.mem[4] !== 32'd13 || uut.dmem_inst.mem[5] !== 32'd15) begin
            $display("FAIL [Sort 1]: mem=[%0d,%0d,%0d,%0d,%0d,%0d]",
                     uut.dmem_inst.mem[0], uut.dmem_inst.mem[1], uut.dmem_inst.mem[2],
                     uut.dmem_inst.mem[3], uut.dmem_inst.mem[4], uut.dmem_inst.mem[5]);
            errors = errors + 1;
        end

        wait (led == 16'd4);
        wait (led == 16'd6);
        wait (led == 16'd9);
        wait (led == 16'd13);
        wait (led == 16'd15);
        wait (led == 16'd0);

        // ---------------------------------------------------------------------
        // Test 2: Change sw = 0x00A1 (ANDI -> 1) and pulse btnC ONCE -> direct re-sort
        // Expected sorted array in DMEM[0..5]: [1, 2, 4, 9, 13, 15]
        // ---------------------------------------------------------------------
        sw   = 16'h00A1;
        btnC = 1'b1;
        #250;
        btnC = 1'b0;

        wait (led == 16'd1);
        if (sp !== 32'd508) begin
            $display("FAIL [Stack Restore 2]: expected sp=508, got %0d", sp);
            errors = errors + 1;
        end
        if (uut.dmem_inst.mem[0] !== 32'd1  || uut.dmem_inst.mem[1] !== 32'd2  ||
            uut.dmem_inst.mem[2] !== 32'd4  || uut.dmem_inst.mem[3] !== 32'd9  ||
            uut.dmem_inst.mem[4] !== 32'd13 || uut.dmem_inst.mem[5] !== 32'd15) begin
            $display("FAIL [Sort 2]: mem=[%0d,%0d,%0d,%0d,%0d,%0d]",
                     uut.dmem_inst.mem[0], uut.dmem_inst.mem[1], uut.dmem_inst.mem[2],
                     uut.dmem_inst.mem[3], uut.dmem_inst.mem[4], uut.dmem_inst.mem[5]);
            errors = errors + 1;
        end

        wait (led == 16'd2);
        wait (led == 16'd4);
        wait (led == 16'd9);
        wait (led == 16'd13);
        wait (led == 16'd15);

        // ---------------------------------------------------------------------
        // Test 3: Set sw = 0 and pulse btnC ONCE -> clears LEDs and stays idle
        // ---------------------------------------------------------------------
        sw   = 16'h0000;
        btnC = 1'b1;
        #250;
        btnC = 1'b0;
        #400;
        if (led !== 16'd0) begin
            $display("FAIL [Stop/Clear]: expected led=0, got %0d", led);
            errors = errors + 1;
        end

        if (errors == 0)
            $display("=== TASK 2 BUBBLE SORT SIMULATION PASSED (0 errors) ===");
        else
            $display("=== TASK 2 BUBBLE SORT SIMULATION FAILED (%0d errors) ===", errors);
        $finish;
    end

endmodule
