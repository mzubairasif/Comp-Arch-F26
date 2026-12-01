# ==============================================================================
# Task 1: Lab 10 Countdown FSM Assembly (Calibrated for 1 MHz FPGA Clock)
# Uses strictly Base RV32I instructions: ADDI, SLL, LW, SW, BEQ, BNE, JAL, JALR
#
# Memory-Mapped I/O Map (Lab 8 & Lab 10):
#   Data Memory / Stack : 0x000 - 0x1FF (sp = 508 = 0x1FC)
#   LEDs (write-only)   : 0x200 (512)
#   Switches (read-only): 0x300 (768)
#   Reset Btn (read-only): 0x304 (772)
# ==============================================================================

_start:
    li   sp, 508            # Top of 512-byte Data Memory (0x1FC)
    li   s1, 512            # s1 = 0x200 (LEDs)
    li   s2, 768            # s2 = 0x300 (Switches)
    li   s3, 772            # s3 = 0x304 (Reset button btnC)
    li   s4, 0              # s4 = FSM state (0 = WAIT, 1 = COUNTDOWN)

# State 0: Input Waiting State
s_wait:
    li   s4, 0
    sw   zero, 0(s1)        # Clear LEDs

wait_poll:
    lw   t0, 0(s3)          # Check reset button
    bnez t0, s_wait
    lw   a0, 0(s2)          # Read switches
    beqz a0, wait_poll      # Stay waiting while switches == 0

# State 1: Countdown State
s_count:
    li   s4, 1
    jal  ra, countdown      # Call countdown(a0)
    j    s_wait             # Return to wait state

# Subroutine: countdown(a0 = initial count)
countdown:
    addi sp, sp, -16        # Allocate stack frame
    sw   ra, 12(sp)         # Save return address
    sw   s0, 8(sp)          # Save callee-saved counter s0
    mv   s0, a0             # s0 = current count

count_loop:
    sw   s0, 0(s1)          # Display current count on LEDs
    jal  ra, delay          # Wait ~1 second (also polls reset)
    bnez a0, count_reset    # Abort immediately if reset pressed during delay
    lw   t0, 0(s3)          # Poll reset directly
    bnez t0, count_reset
    addi s0, s0, -1         # Decrement counter
    bnez s0, count_loop     # Continue while s0 != 0
    sw   zero, 0(s1)        # Reached zero: clear LEDs
    j    count_exit

count_reset:
    sw   zero, 0(s1)        # Clear LEDs immediately on reset

count_exit:
    lw   s0, 8(sp)          # Restore s0
    lw   ra, 12(sp)         # Restore ra
    addi sp, sp, 16         # Deallocate stack frame
    ret

# Subroutine: delay (~1 second at 1 MHz; 4 cycles/iter * 249,856 = 999,424 cycles)
# Returns a0 = 0 on normal timeout, a0 = 1 if reset button pressed
delay:
    li   t0, 244            # Base count = 244
    li   t2, 10             # Shift by 10 -> 244 << 10 = 249,856 iterations
    sll  t0, t0, t2

delay_loop:
    lw   t1, 0(s3)          # Poll reset button inside delay loop
    bnez t1, delay_rst
    addi t0, t0, -1
    bnez t0, delay_loop
    li   a0, 0              # Normal completion
    ret

delay_rst:
    li   a0, 1              # Reset triggered
    ret
