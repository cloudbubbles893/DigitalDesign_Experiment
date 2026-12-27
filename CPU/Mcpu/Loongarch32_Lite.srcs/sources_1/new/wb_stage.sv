`include "defines.v"

// WB stage (member B):
//   * selects ALU result (wb_sel = 0) or load data (wb_sel = 1)
//   * writes the register file
//   * drives Golden-Trace debug outputs (PC, rd, wdata)
// Rule: only a real writeback of a non-zero register produces a valid write /
//       trace event: valid && reg_write && rd != r0.
module wb_stage (
    input  wire                   wb_valid_i,
    input  wire [`INST_ADDR_BUS]  wb_pc_i,
    input  wire [`REG_BUS]        wb_alu_result_i,
    input  wire [`REG_BUS]        wb_load_data_i,
    input  wire [`REG_ADDR_BUS]   wb_rd_i,
    input  wire                   wb_reg_write_i,
    input  wire                   wb_wb_sel_i,

    // to regfile / forwarding
    output wire [`REG_ADDR_BUS]   wb_wa_o,
    output wire                   wb_wreg_o,
    output wire [`REG_BUS]        wb_wd_o,

    // Golden-Trace debug outputs
    output wire [`INST_ADDR_BUS]  debug_wb_pc,
    output wire                   debug_wb_rf_wen,
    output wire [`REG_ADDR_BUS]   debug_wb_rf_wnum,
    output wire [`REG_BUS]        debug_wb_rf_wdata
);

    wire [`REG_BUS] wdata = wb_wb_sel_i ? wb_load_data_i : wb_alu_result_i;
    wire            wen   = wb_valid_i && wb_reg_write_i && (wb_rd_i != 5'd0);

    assign wb_wa_o   = wb_rd_i;
    assign wb_wd_o   = wdata;
    assign wb_wreg_o = wen;

    assign debug_wb_pc       = wb_pc_i;
    assign debug_wb_rf_wen   = wen;
    assign debug_wb_rf_wnum  = wb_rd_i;
    assign debug_wb_rf_wdata = wdata;

endmodule