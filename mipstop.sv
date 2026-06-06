// ============================================================
// TOP LEVEL MODULE with Cache & Performance Counters
// ============================================================
module top(input         clk, reset, 
           output [31:0] writedata, dataadr, 
           output        memwrite);

  wire [31:0] pc, instr, readdata;
  wire        hit, stall;
  wire        memtoreg;
  
  // FSM and Control Signals
  logic [31:0] cache_addr, cache_din;
  logic        cache_we;
  wire [31:0]  cache_out;
  wire [31:0]  dmem_rd;

  // Performance Counters (64-bit)
  logic [63:0] total_instr;
  logic [63:0] total_mem_access;
  logic [63:0] cache_hits;
  logic [63:0] cache_misses;

  // FSM State Definition
  typedef enum logic [1:0] {IDLE, FETCH_W0, FETCH_W1} statetype;
  statetype state, nextstate;

  // --- Memory Hierarchy Logic ---
  // Place Cache between Processor and DMEM
  cache data_cache(
    .addr(cache_addr),
    .clk(clk),
    .rst(!reset), // Dynamic polarity: reset is high-active, cache rst is low-active
    .we(cache_we),
    .din(cache_din),
    .out(cache_out),
    .hit(hit)
  );

  // Main Memory (DMEM)
  dmem dmem(clk, memwrite, cache_addr, writedata, dmem_rd);

  // FSM Controller for Cache Misses
  always_ff @(posedge clk or posedge reset) begin
    if (reset) state <= IDLE;
    else       state <= nextstate;
  end

  always_comb begin
    nextstate = IDLE;
    stall = 1'b0;
    cache_we = 1'b0;
    cache_addr = dataadr;
    cache_din = writedata;

    case (state)
      IDLE: begin
        if (memtoreg && !hit) begin
          nextstate = FETCH_W0;
          stall = 1'b1;
        end else if (memwrite) begin
          cache_we = 1'b1; // Write-through to cache
          cache_din = writedata;
          nextstate = IDLE;
        end else begin
          nextstate = IDLE;
        end
      end

      FETCH_W0: begin
        stall = 1'b1;
        cache_we = 1'b1;
        cache_addr = {dataadr[31:3], 3'b000};
        cache_din = dmem_rd; // Fetch first word of block
        nextstate = FETCH_W1;
      end

      FETCH_W1: begin
        stall = 1'b1;
        cache_we = 1'b1;
        cache_addr = {dataadr[31:3], 3'b100};
        cache_din = dmem_rd; // Fetch second word of block
        nextstate = IDLE;
      end
    endcase
  end

  // Assign readdata to processor
  assign readdata = cache_out;

  // Instantiate MIPS Processor
  mips mips(clk, reset, stall, pc, instr, memwrite, memtoreg, dataadr, writedata, readdata);
  
  // Instruction Memory
  imem imem(pc[7:2], instr);

  // --- Performance Counter Logic ---
  initial begin
    total_instr = 0;
    total_mem_access = 0;
    cache_hits = 0;
    cache_misses = 0;
  end

  always_ff @(posedge clk) begin
    if (!reset && !stall) begin
        total_instr <= total_instr + 1;
        if (memtoreg || memwrite) begin
            total_mem_access <= total_mem_access + 1;
            if (hit) cache_hits <= cache_hits + 1;
            else     cache_misses <= cache_misses + 1;
        end
    end
  end

  // Visual Performance Report
  final begin
    $display("\n--- MIPS Performance Report ---");
    $display("Total Instructions Executed: %0d", total_instr);
    $display("Total Memory Accesses:      %0d", total_mem_access);
    $display("Cache Hits:                 %0d", cache_hits);
    $display("Cache Misses:               %0d", cache_misses);
    if (total_mem_access > 0)
      $display("Cache Hit Rate:             %0.2f%%", (100.0 * cache_hits) / total_mem_access);
    $display("-------------------------------\n");
  end

endmodule

// ============================================================
// MIPS PROCESSOR (Updated with Stall)
// ============================================================
module mips(input  logic        clk, reset, stall,
            output logic [31:0] pc,
            input  logic [31:0] instr,
            output logic        memwrite, memtoreg,
            output logic [31:0] aluout, writedata,
            input  logic [31:0] readdata);

  logic        branch, pcsrc, zero,
               alusrc, regdst, regwrite, jump;
  logic [2:0]  alucontrol;

  controller c(instr[31:26], instr[5:0], zero,
               memtoreg, memwrite, pcsrc,
               alusrc, regdst, regwrite, jump,
               alucontrol);
               
  datapath dp(clk, reset, stall, memtoreg, pcsrc,
              alusrc, regdst, regwrite, jump,
              alucontrol,
              zero, pc, instr,
              aluout, writedata, readdata);
endmodule

// ============================================================
// CONTROLLER (Unchanged)
// ============================================================
module controller(input  logic [5:0] op, funct,
                  input  logic       zero,
                  output logic       memtoreg, memwrite,
                  output logic       pcsrc, alusrc,
                  output logic       regdst, regwrite,
                  output logic       jump,
                  output logic [2:0] alucontrol);

  logic [1:0] aluop;
  logic       branch;

  maindec md(op, memtoreg, memwrite, branch,
             alusrc, regdst, regwrite, jump,
             aluop);
  aludec  ad(funct, aluop, alucontrol);

  assign pcsrc = branch & zero;
endmodule

module maindec(input  logic [5:0] op,
               output logic       memtoreg, memwrite,
               output logic       branch, alusrc,
               output logic       regdst, regwrite,
               output logic       jump,
               output logic [1:0] aluop);

  logic [8:0] controls;

  assign {regwrite, regdst, alusrc,
          branch, memwrite,
          memtoreg, jump, aluop} = controls;

  always_comb
    case(op)
      6'b000000: controls = 9'b110000010; // Rtype
      6'b100011: controls = 9'b101001000; // LW
      6'b101011: controls = 9'b001010000; // SW
      6'b000100: controls = 9'b000100001; // BEQ
      6'b001000: controls = 9'b101000000; // ADDI
      6'b000010: controls = 9'b000000100; // J
      default:   controls = 9'bxxxxxxxxx; // Illegal
    endcase
endmodule

module aludec(input  logic [5:0] funct,
              input  logic [1:0] aluop,
              output logic [2:0] alucontrol);

  always_comb
    case(aluop)
      2'b00: alucontrol = 3'b010;  // add (for lw/sw/addi)
      2'b01: alucontrol = 3'b110;  // sub (for beq)
      default: case(funct)          // R-TYPE
          6'b100000: alucontrol = 3'b010; // ADD
          6'b100010: alucontrol = 3'b110; // SUB
          6'b100100: alucontrol = 3'b000; // AND
          6'b100101: alucontrol = 3'b001; // OR
          6'b101010: alucontrol = 3'b111; // SLT
          default:   alucontrol = 3'bxxx; 
        endcase
    endcase
endmodule

// ============================================================
// DATAPATH (Updated with Stall Logic)
// ============================================================
module datapath(
    input logic clk, reset, stall,
    input logic memtoreg, pcsrc,
    input logic alusrc, regdst,
    input logic regwrite, jump,
    input logic [2:0] alucontrol,
    output logic zero,
    output logic [31:0] pc,
    input logic [31:0] instr,
    output logic [31:0] aluout, writedata,
    input logic [31:0] readdata);

    logic [31:0] PCPlus4, SignImm, SignImm_Shifted;
    logic [31:0] BranchTarget, PCBranchPath, PCJumpAddr, NextPC;
    logic [31:0] SrcA, SrcB, WriteBackData, RD2;
    logic [4:0]  WriteReg;

    // --- Instruction Fetch ---
    // Use flopenr to stall PC
    flopenr #(32) PCReg(clk, reset, !stall, NextPC, pc);
    adder PCPlus4Adder(pc, 32'd4, PCPlus4);

    // --- Instruction Decode ---
    mux2 #(5) RegDstMux(instr[20:16], instr[15:11], regdst, WriteReg);
    
    // Gate Register File Write with !stall
    regfile RF(
        .clk(clk), .we3(regwrite & !stall),
        .ra1(instr[25:21]), .ra2(instr[20:16]),
        .wa3(WriteReg), .wd3(WriteBackData),
        .rd1(SrcA), .rd2(RD2)
    );
    
    signext SignExt(instr[15:0], SignImm);

    // --- Execution ---
    mux2 #(32) ALUSrcMux(RD2, SignImm, alusrc, SrcB);

    // Instantiate ALU
    ALU ALUUnit(
        .a(SrcA), .b(SrcB),
        .f(alucontrol),
        .y(aluout), .z(zero)
    );

    // --- Branch/Jump Logic ---
    sl2 ShiftLeft(SignImm, SignImm_Shifted);
    adder BranchAdder(PCPlus4, SignImm_Shifted, BranchTarget);
    mux2 #(32) BranchMux(PCPlus4, BranchTarget, pcsrc, PCBranchPath);
    
    assign PCJumpAddr = {PCPlus4[31:28], instr[25:0], 2'b00};
    mux2 #(32) PCJumpMux(PCBranchPath, PCJumpAddr, jump, NextPC);

    // --- Memory/Writeback ---
    mux2 #(32) MemtoRegMux(aluout, readdata, memtoreg, WriteBackData);
    
    assign writedata = RD2;

endmodule
