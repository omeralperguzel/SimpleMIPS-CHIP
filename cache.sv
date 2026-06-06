// Optimized 2-Way Set Associative Cache with 2-Word Blocks
module cache (
    input  logic [31:0] addr,
    input  logic        clk, 
    input  logic        rst,    // Low-active reset
    input  logic        we,     // Write Enable (from FSM or Processor)
    input  logic [31:0] din,    // Data from Mem (on miss) or RegFile (on SW)
    output logic [31:0] out,
    output logic        hit
);

    // Cache parameters: 4 Sets, 2 Ways, 2 Words per block
    // Index: addr[4:3], Offset: addr[2], Tag: addr[31:5]
    logic [26:0] tags  [3:0][1:0];
    logic [31:0] data  [3:0][1:0][1:0];
    logic        valid [3:0][1:0];
    logic        lru   [3:0]; // 0: Way 0 is LRU, 1: Way 1 is LRU

    wire [1:0]  index  = addr[4:3];
    wire [26:0] tag    = addr[31:5];
    wire        offset = addr[2];

    // Combinational Hit Detection
    assign hit = (valid[index][0] && (tags[index][0] == tag)) ||
                 (valid[index][1] && (tags[index][1] == tag));

    // Combinational Read Output
    always_comb begin
        if (valid[index][0] && (tags[index][0] == tag))
            out = data[index][0][offset];
        else if (valid[index][1] && (tags[index][1] == tag))
            out = data[index][1][offset];
        else
            out = 32'b0;
    end

    // Sequential Update on Negative Edge
    always_ff @(negedge clk) begin
        if (rst == 1'b0) begin
            for (int i = 0; i < 4; i++) begin
                valid[i][0] <= 0; valid[i][1] <= 0;
                lru[i]      <= 0;
            end
        end else if (we) begin
            // Write/Update Logic
            if (hit) begin
                if (valid[index][0] && (tags[index][0] == tag)) begin
                    data[index][0][offset] <= din;
                    lru[index] <= 1; // Mark Way 1 as LRU
                end else begin
                    data[index][1][offset] <= din;
                    lru[index] <= 0; // Mark Way 0 as LRU
                end
            end else begin
                // Allocation on Miss
                if (lru[index] == 0) begin
                    valid[index][0] <= 1;
                    tags[index][0]  <= tag;
                    data[index][0][offset] <= din;
                    lru[index] <= 1;
                end else begin
                    valid[index][1] <= 1;
                    tags[index][1]  <= tag;
                    data[index][1][offset] <= din;
                    lru[index] <= 0;
                end
            end
        end else if (hit) begin
            // Update LRU on Read Hit
            if (valid[index][0] && (tags[index][0] == tag)) lru[index] <= 1;
            else lru[index] <= 0;
        end
    end

endmodule
