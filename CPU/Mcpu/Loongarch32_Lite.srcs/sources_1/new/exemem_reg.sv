`include "defines.v"

// EXE/MEM pipeline register (member B).
// Reset clears the stage to a bubble (valid = 0 and all write/read controls = 0).
module exemem_reg (
    input  wire                   cpu_clk_50M,
    input  wire                   cpu_rst_n,

    // from EXE stage
    input  wire                   exe_valid,
    input  wire [`INST_ADDR_BUS]  exe_pc,
    input  wire [`REG_BUS]        exe_alu_result,
    input  wire [`REG_BUS]        exe_store_data,
    input  wire [`REG_ADDR_BUS]   exe_rd,
    input  wire                   exe_reg_write,
    input  wire                   exe_mem_read,
    input  wire                   exe_mem_write,
    input  wire [`MEM_WIDTH_BUS]  exe_mem_width,
    input  wire                   exe_wb_sel,

    // to MEM stage
    output reg                    mem_valid,
    output reg  [`INST_ADDR_BUS]  mem_pc,
    output reg  [`REG_BUS]        mem_alu_result,
    output reg  [`REG_BUS]        mem_store_data,
    output reg  [`REG_ADDR_BUS]   mem_rd,
    output reg                    mem_reg_write,
    output reg                    mem_mem_read,
    output reg                    mem_mem_write,
    output reg  [`MEM_WIDTH_BUS]  mem_mem_width,
    output reg                    mem_wb_sel
);

    always @(posedge cpu_clk_50M) begin
        if (cpu_rst_n == `RST_ENABLE) begin
            mem_valid       <= 1'b0;
            mem_pc          <= `PC_INIT;
            mem_alu_result  <= `ZERO_WORD;
            mem_store_data  <= `ZERO_WORD;
            mem_rd          <= `REG_NOP;
            mem_reg_write   <= `WRITE_DISABLE;
            mem_mem_read    <= `READ_DISABLE;
            mem_mem_write   <= `WRITE_DISABLE;
            mem_mem_width   <= `MEM_WIDTH_NONE;
            mem_wb_sel      <= `WB_SEL_ALU;
        end
        else begin
            mem_valid       <= exe_valid;
            mem_pc          <= exe_pc;
            mem_alu_result  <= exe_alu_result;
            mem_store_data  <= exe_store_data;
            mem_rd          <= exe_rd;
            mem_reg_write   <= exe_reg_write;
            mem_mem_read    <= exe_mem_read;
            mem_mem_write   <= exe_mem_write;
            mem_mem_width   <= exe_mem_width;
            mem_wb_sel      <= exe_wb_sel;
        end
    end

endmodule