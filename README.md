# SimpleMIPS-CHIP

A 32-bit Single-Cycle MIPS Processor featuring a 2-Way Set Associative Data Cache and Hardware Performance Counters.

## Project Overview

This project implements a classic MIPS architecture integrated with a modern memory hierarchy. In this design, the processor does not communicate directly with the asynchronous main memory. Instead, a 2-Way Set Associative Cache is placed between the processor's data interface and the Main Memory (DMEM).

A hardware Finite State Machine (FSM) Controller manages memory operations, handling cache misses by stalling the processor and performing multi-cycle block fills from the main memory.

## Key Components

### 1. Processor (mips.sv / mipsparts.sv)

- 32-bit Single-Cycle architecture.
- Supports standard MIPS instructions: R-type (Add, Sub, And, Or, Slt), LW, SW, BEQ, ADDI, and J.
- Modified datapath with stall capability using enabled flip-flops (flopenr) for the Program Counter and gated write-enable signals for the Register File.

### 2. Data Cache (cache.sv)

- 2-Way Set Associative organization.
- 4 Sets with 2-word blocks (8 words total).
- LRU (Least Recently Used) replacement policy.
- Write-through policy for memory updates.
- Combinational hit detection and read output.
- Synchronous updates on the negative edge of the clock to ensure timing stability with the FSM.

### 3. FSM Memory Controller (mipstop.sv)

- Manages the "Stall" signal to freeze the processor during cache misses.
- Coordinates the 2-cycle fetch required to fill a 2-word cache block.
- States:
  - IDLE: Monitoring processor requests and handling hits/writes.
  - FETCH_W0: Fetching the first word of the block from DMEM.
  - FETCH_W1: Fetching the second word of the block from DMEM.

### 4. Performance Counters

- Built-in hardware registers to monitor system efficiency.
- Tracks:
  - Total Instructions Executed.
  - Total Memory Accesses (LW/SW).
  - Cache Hits and Cache Misses.
- Outputs a Performance Report via a SystemVerilog final block, calculating the Cache Hit Rate.

## Memory Mapping

- Instruction Memory (IMEM): Initialized from hexfile.dat.
- Data Memory (DMEM): 64-word word-aligned RAM.
- Cache Index: addr[4:3]
- Cache Offset: addr[2]
- Cache Tag: addr[31:5]

## How to Run

1. Ensure you have a SystemVerilog simulator installed (e.g., Icarus Verilog, Aldec Riviera-PRO, or ModelSim).
2. Prepare your MIPS assembly and compile it into hexfile.dat.
3. Compile the source files:
   - mipstop.sv (Top level)
   - cache.sv
   - mipsparts.sv
4. Run the simulation. The Hardware Performance Report will be displayed in the console at the end of the simulation.

## Architecture Diagram (Conceptual)

Processor [PC, dataadr, writedata]
|
v
[ FSM Controller ] <---> [ Cache Module ]
| |
+------------------------+
|
v
[ Main Memory (DMEM) ]
