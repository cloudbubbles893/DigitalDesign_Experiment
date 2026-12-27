`include "defines.v"

// MEM/WB pipeline register (member B).
// Carries both ALU result and load data; wb_stage selects the final value by wb_sel.
module memwb_reg (
    input  wire                   cpu_clk_50M,
    input  wire                   cpu_rst_n,

    // from MEM stage
    input  wire                   mem_valid,
    input  wire [`INST_ADDR_BUS]  mem_pc,
    input  wire [`REG_BUS]        mem_alu_result,
    input  wire [`REG_BUS]        mem_load_data,
    input  wire [`REG_ADDR_BUS]   mem_rd,
    input  wire                   mem_reg_write,
    input  wire                   mem_wb_sel,

    // to WB stage
    output reg                    wb_valid,
    output reg  [`INST_ADDR_BUS]  wb_pc,
    output reg  [`REG_BUS]        wb_alu_result,
    output reg  [`REG_BUS]        wb_load_data,
    output reg  [`REG_ADDR_BUS]   wb_rd,
    output reg                    wb_reg_write,
    output reg                    wb_wb_sel
);

    always @(posedge cpu_clk_50M) begin
        if (cpu_rst_n == `RST_ENABLE) begin
            wb_valid       <= 1'b0;
            wb_pc          <= `PC_INIT;
            wb_alu_result  <= `ZERO_WORD;
            wb_load_data   <= `ZERO_WORD;
            wb_rd          <= `REG_NOP;
            wb_reg_write   <= `WRITE_DISABLE;
            wb_wb_sel      <= `WB_SEL_ALU;
        end
        else begin
            wb_valid       <= mem_valid;
            wb_pc          <= mem_pc;
            wb_alu_result  <= mem_alu_result;
            wb_load_data   <= mem_load_data;
            wb_rd          <= mem_rd;
            wb_reg_write   <= mem_reg_write;
            wb_wb_sel      <= mem_wb_sel;
        end
    end

endmodule