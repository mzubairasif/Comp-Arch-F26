`timescale 1ns / 1ps

module tb_task1_fsm;

    reg        clk;
    reg        btnU;
    reg        btnC;
    reg [15:0] sw;
    wire [15:0] led;

    // Useful waveform probes
    wire        clk_1mhz    = uut.clk_1mhz;
    wire [31:0] pc          = uut.pc;
    wire [31:0] instruction = uut.instruction;
    wire [31:0] sp          = uut.rf_inst.regs[2];
    wire [31:0] fsm_state   = uut.rf_inst.regs[20]; // s4: 0=WAIT, 1=COUNT
    wire [31:0] count_reg   = uut.rf_inst.regs[8];  // s0

    integer errors;

    // Speed up clock divider & debouncer in simulation (FPGA defaults: 50 and 10000)
    TopLevelProcessor #(
        .CLK_HALF_PERIOD(1),
        .DEBOUNCE_LIMIT(2),
        .MEM_FILE("asm/task1_fsm.mem")
    ) uut (
        .clk(clk),
        .btnU(btnU),
        .btnC(btnC),
        .sw(sw),
        .led(led)
    );

    initial begin
        clk = 1'b0;
        forever #5 clk = ~clk; // 100 MHz input clock
    end

    always @(led) begin
        $display("[%0t] LED=%0d | PC=0x%03h | SP=%0d | State(s4)=%0d",
                 $time, led, pc[11:0], sp, fsm_state);
    end

    initial begin
        errors = 0;
        btnU   = 1'b1;
        btnC   = 1'b0;
        sw     = 16'd0;

        // Shorten delay loop (PC 0x80: li t0, 244; li t2, 10) to 6 iterations for fast sim
        #1;
        uut.imem_inst.memory[32] = 32'h00600293; // addi t0, x0, 6
        uut.imem_inst.memory[33] = 32'h00000393; // addi t2, x0, 0 (shift by 0 -> 6 iters)

        #40;
        btnU = 1'b0;

        // Wait until processor enters idle loop
        #400;
        if (led !== 16'd0 || sp !== 32'd508 || fsm_state !== 32'd0) begin
            $display("FAIL [Idle]: led=%0d sp=%0d state=%0d", led, sp, fsm_state);
            errors = errors + 1;
        end

        // Test 1: Set switches = 4, verify countdown 4 -> 3 -> 2 -> 1 -> 0 and switch ignoring
        sw = 16'd4;
        wait (led == 16'd4);
        #40;
        if (sp !== 32'd492) begin
            $display("FAIL [Stack]: expected sp=492 inside countdown, got %0d", sp);
            errors = errors + 1;
        end
        sw = 16'd15; // Change switches mid-countdown (must be ignored!)
        wait (led == 16'd3);
        sw = 16'd0;
        wait (led == 16'd2);
        wait (led == 16'd1);
        wait (led == 16'd0);
        #300;
        if (led !== 16'd0 || sp !== 32'd508 || fsm_state !== 32'd0) begin
            $display("FAIL [Post-Countdown]: led=%0d sp=%0d state=%0d", led, sp, fsm_state);
            errors = errors + 1;
        end

        // Test 2: Start countdown from 7, then press btnC mid-countdown -> immediate reset
        sw = 16'd7;
        wait (led == 16'd7);
        wait (led == 16'd6);
        sw   = 16'd0;
        btnC = 1'b1;
        wait (led == 16'd0);
        #300;
        if (sp !== 32'd508 || fsm_state !== 32'd0) begin
            $display("FAIL [Reset Abort]: sp=%0d state=%0d", sp, fsm_state);
            errors = errors + 1;
        end
        btnC = 1'b0;
        #200;

        if (errors == 0)
            $display("=== TASK 1 FSM SIMULATION PASSED (0 errors) ===");
        else
            $display("=== TASK 1 FSM SIMULATION FAILED (%0d errors) ===", errors);
        $finish;
    end

endmodule
