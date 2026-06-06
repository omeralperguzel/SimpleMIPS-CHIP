`timescale 1ns/1ps

// ============================================================
// MEMORIES
// ============================================================
module dmem(input  logic        clk, we,
            input  logic [31:0] a, wd,
            output logic [31:0] rd);

  logic [31:0] RAM[63:0];
  assign rd = RAM[a[31:2]]; // word aligned

  always @(posedge clk)
    if (we) RAM[a[31:2]] <= wd;
endmodule

module imem(input  logic [5:0]  a,
            output logic [31:0] rd);

  logic [31:0] RAM[63:0];

  initial
    begin
      $readmemh("hexfile.dat",RAM);
    end

  assign rd = RAM[a]; // word aligned
endmodule

// ============================================================
// GENERIC PARTS
// ============================================================
module regfile(input  logic        clk, 
               input  logic        we3, 
               input  logic [4:0]  ra1, ra2, wa3, 
               input  logic [31:0] wd3, 
               output logic [31:0] rd1, rd2);

  logic [31:0] rf[31:0];

  always_ff @(posedge clk)
    if (we3) rf[wa3] <= wd3;	

  assign rd1 = (ra1 != 0) ? rf[ra1] : 0;
  assign rd2 = (ra2 != 0) ? rf[ra2] : 0;
endmodule

module adder(input  logic [31:0] a, b,
             output logic [31:0] y);
  assign y = a + b;
endmodule

module sl2(input  logic [31:0] a,
           output logic [31:0] y);
  assign y = {a[29:0], 2'b00};
endmodule

module signext(input  logic [15:0] a,
               output logic [31:0] y);
  assign y = {{16{a[15]}}, a};
endmodule

module flopr #(parameter WIDTH = 32)
              (input  logic             clk, reset,
               input  logic [WIDTH-1:0] d, 
               output logic [WIDTH-1:0] q);

  always_ff @(posedge clk, posedge reset)
    if (reset) q <= 0;
    else       q <= d;
endmodule

module flopenr #(parameter WIDTH = 32)
                (input  logic             clk, reset, en,
                 input  logic [WIDTH-1:0] d, 
                 output logic [WIDTH-1:0] q);

  always_ff @(posedge clk, posedge reset)
    if (reset)   q <= 0;
    else if (en) q <= d;
endmodule

module mux2 #(parameter WIDTH = 32)
             (input  logic [WIDTH-1:0] d0, d1, 
              input  logic             s, 
              output logic [WIDTH-1:0] y);
  assign y = s ? d1 : d0; 
endmodule

// ============================================================
// USER ALU IMPLEMENTATION
// ============================================================

module ALU(
    input logic [31:0] a, b,
    input logic [2:0]  f,
    output logic [31:0] y,
    output logic        z
);
  _MIPS_ALU_MAIN u_ALU (.a(a), .b(b), .f(f), .y(y), .z(z));
endmodule

module _MIPS_ALU_MAIN(
    input logic [31:0] a,b,
    input logic [2:0] f,
    output logic [31:0] y,
    output logic z
);
    logic [31:0] inverted_b;
    logic [31:0] mux2_out;
    logic [31:0] and_result;
    logic [31:0] or_result;
    logic [31:0] adder_sum;
    logic       adder_cout;
    logic [31:0] slt_result;

    _MIPS_alu_inv_32 inverter_cp(.b(b), .out_inv_b(inverted_b));
    
    _MIPS_alu_mux_2_1_32 mux2_cp(
        .input_0(b), .input_1(inverted_b),
        .select(f[2]), .out(mux2_out)
    );

    _MIPS_alu_and_32 and_cp(.a(a), .b(mux2_out), .y(and_result));
    _MIPS_alu_or_32 or_cp(.a(a), .b(mux2_out), .y(or_result));

    alu_nbit_full_adder full_adder_cp(
        .a(a), .b(mux2_out), .cin(f[2]),
        .sum(adder_sum), .cout(adder_cout)
    );

    assign slt_result = {31'b0, adder_sum[31]}; // Simplified Zero Ext for SLT

    _MIPS_alu_mux_4_1_32 mux4_cp(
        .input_0(and_result), .input_1(or_result),
        .input_2(adder_sum), .input_3(slt_result),
        .select(f[1:0]), .out(y)
    );

    assign z = (y == 32'b0);
endmodule

// --- Sub-modules for ALU ---

module _MIPS_alu_inv_32 #(parameter WIDTH =32)(input logic [WIDTH-1:0] b, output logic [WIDTH-1:0] out_inv_b);
    assign out_inv_b = ~b;
endmodule

module _MIPS_alu_and_32 #(parameter WIDTH =32)(input logic [WIDTH-1:0] a,b, output logic [WIDTH-1:0] y);
    assign y =  a & b;
endmodule

module _MIPS_alu_or_32 #(parameter WIDTH =32)(input logic [WIDTH-1:0] a,b, output logic [WIDTH-1:0] y);
    assign y =  a | b;
endmodule

module _MIPS_alu_mux_2_1_32 #(parameter WIDTH =32)(input logic [WIDTH-1:0] input_0, input_1, input logic select, output logic [WIDTH-1:0] out);
    assign out = select ? input_1 : input_0;
endmodule

module _MIPS_alu_mux_4_1_32 #(parameter WIDTH = 32)(input logic [WIDTH-1:0] input_0, input_1, input_2, input_3, input logic [1:0] select, output logic [WIDTH-1:0] out);
    always_comb begin
        case (select)
            2'b00: out = input_0;
            2'b01: out = input_1;
            2'b10: out = input_2;
            2'b11: out = input_3;
            default: out = 'x;
        endcase
    end
endmodule

module alu_nbit_full_adder #(parameter WIDTH =32)(input logic [WIDTH-1:0] a, b, input logic cin, output logic [WIDTH-1:0] sum, output logic cout);
    assign {cout, sum} = a + b + cin; // Behavioral implementation for simplicity/reliability
endmodule