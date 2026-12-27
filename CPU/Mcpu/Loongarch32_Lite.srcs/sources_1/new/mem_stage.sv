`include "defines.v"

// MEM stage (member B):
//   * drives the CPU data-memory request (daddr / dread / dwrite / dwdata / dsel)
//   * receives drdata in the same MEM cycle
//   * ld.w : load_data = drdata
//   * ld.b : take the byte selected by daddr[1:0] from the returned word and
//            sign-extend it to 32 bits
//   * passes PC / ALU result / load data / rd / controls to MEM/WB register
//
// Data memory contract with C (SoC):
//   drdata_i is the 32-bit word at {daddr[31:2], 2'b00}; byte lanes are
//   selected by dsel_o. The CPU does byte extraction and sign extension.
module mem_stage (
    // from EXE/MEM pipeline register
    input  wire                   mem_valid_i,
    input  wire [`INST_ADDR_BUS]  mem_pc_i,
    input  wire [`REG_BUS]        mem_alu_result_i,
    input  wire [`REG_BUS]        mem_store_data_i,
    input  wire [`REG_ADDR_BUS]   mem_rd_i,
    input  wire                   mem_reg_write_i,
    input  wire                   mem_mem_read_i,
    input  wire                   mem_mem_write_i,
    input  wire [`MEM_WIDTH_BUS]  mem_mem_width_i,
    input  wire                   mem_wb_sel_i,

    // data memory read data (same MEM cycle, combinational / same-cycle return)
    input  wire [`REG_BUS]        drdata_i,

    // to MEM/WB pipeline register
    output wire                   mem_valid_o,
    output wire [`INST_ADDR_BUS]  mem_pc_o,
    output wire [`REG_BUS]        mem_alu_result_o,
    output wire [`REG_BUS]        mem_load_data_o,
    output wire [`REG_ADDR_BUS]   mem_rd_o,
    output wire                   mem_reg_write_o,
    output wire                   mem_wb_sel_o,

    // data memory request (to CPU top -> SoC)
    output wire [`REG_BUS]        daddr_o,
    output wire                   dread_o,
    output wire                   dwrite_o,
    output wire [`REG_BUS]        dwdata_o,
    output wire [3:0]             dsel_o
);

    wire mem_access = mem_valid_i && (mem_mem_read_i || mem_mem_write_i);

    assign daddr_o  = mem_access ? mem_alu_result_i : `ZERO_WORD;
    assign dread_o  = mem_valid_i && mem_mem_read_i;
    assign dwrite_o = mem_valid_i && mem_mem_write_i;

    // st.b only uses the low 8 bits of dwdata; dsel tells SoC which lane.
    assign dwdata_o = mem_store_data_i;

    // byte selection: one-hot lane for byte access, all four lanes for word
    assign dsel_o = (!mem_access)                        ? 4'b0000 :
                    (mem_mem_width_i == `MEM_WIDTH_WORD) ? 4'b1111 :
                    (mem_mem_width_i == `MEM_WIDTH_BYTE) ? (4'b0001 << mem_alu_result_i[1:0]) :
                                                           4'b0000;

    // ld.b: extract the addressed byte from the returned word, sign-extend
    wire [`REG_BUS] dr_shifted = drdata_i >> {mem_alu_result_i[1:0], 3'b000};
    wire [7:0]      ld_byte    = dr_shifted[7:0];
    wire [`REG_BUS] ld_byte_sext = {{24{ld_byte[7]}}, ld_byte};
    wire [`REG_BUS] load_data  = (mem_mem_width_i == `MEM_WIDTH_BYTE) ? ld_byte_sext : drdata_i;

    assign mem_valid_o      = mem_valid_i;
    assign mem_pc_o         = mem_pc_i;
    assign mem_alu_result_o = mem_alu_result_i;
    assign mem_load_data_o  = (mem_valid_i && mem_mem_read_i) ? load_data : `ZERO_WORD;
    assign mem_rd_o         = mem_rd_i;
    assign mem_reg_write_o  = mem_reg_write_i;
    assign mem_wb_sel_o     = mem_wb_sel_i;

endmodule