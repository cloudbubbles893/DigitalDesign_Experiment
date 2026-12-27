`include "defines.v"

// EXE stage (member B):
//   * ALU for arithmetic / logic / shift / lui / pcaddu12i / address calculation
//   * operand forwarding: EXE/MEM (priority 1) -> MEM/WB (priority 2) -> ID value
// Notes:
//   * ID stage must already mux src2 to the final ALU operand
//     (immediate for I-type / load / store, rs2 value for R-type).
//   * For stores, exe_src2_i is the address immediate and exe_rs2_i is the rt
//     register number, used only to forward exe_store_data_i.
//   * Branch / jump decisions are made by A in ID/control; EXE does not touch PC.
module exe_stage (
    // from ID/EXE pipeline register
    input  wire                   exe_valid_i,
    input  wire [`INST_ADDR_BUS]  exe_pc_i,
    input  wire [`REG_BUS]        exe_src1_i,
    input  wire [`REG_BUS]        exe_src2_i,
    input  wire [`REG_BUS]        exe_store_data_i,
    input  wire [`REG_ADDR_BUS]   exe_rs1_i,
    input  wire [`REG_ADDR_BUS]   exe_rs2_i,
    input  wire [`REG_ADDR_BUS]   exe_rd_i,
    input  wire [`ALUOP_BUS]      exe_alu_op_i,
    input  wire                   exe_reg_write_i,
    input  wire                   exe_mem_read_i,
    input  wire                   exe_mem_write_i,
    input  wire [`MEM_WIDTH_BUS]  exe_mem_width_i,
    input  wire                   exe_wb_sel_i,

    // forwarding from EXE/MEM stage register (current MEM stage)
    input  wire                   mem_valid_i,
    input  wire                   mem_reg_write_i,
    input  wire [`REG_ADDR_BUS]   mem_rd_i,
    input  wire                   mem_wb_sel_i,
    input  wire [`REG_BUS]        mem_alu_result_i,
    input  wire [`REG_BUS]        mem_load_data_i,

    // forwarding from MEM/WB stage (wb_stage final writeback value)
    input  wire                   wb_reg_write_i,
    input  wire [`REG_ADDR_BUS]   wb_rd_i,
    input  wire [`REG_BUS]        wb_wd_i,

    // outputs to EXE/MEM pipeline register
    output wire                   exe_valid_o,
    output wire [`INST_ADDR_BUS]  exe_pc_o,
    output wire [`REG_BUS]        exe_alu_result_o,
    output wire [`REG_BUS]        exe_store_data_o,
    output wire [`REG_ADDR_BUS]   exe_rd_o,
    output wire                   exe_reg_write_o,
    output wire                   exe_mem_read_o,
    output wire                   exe_mem_write_o,
    output wire [`MEM_WIDTH_BUS]  exe_mem_width_o,
    output wire                   exe_wb_sel_o
);

    // Value that the instruction currently in MEM stage will write back.
    // mem_load_data_i is already sign-extended by mem_stage.
    wire [`REG_BUS] mem_fwd_data = mem_wb_sel_i ? mem_load_data_i : mem_alu_result_i;

    wire mem_fwd1 = mem_valid_i && mem_reg_write_i && (mem_rd_i != 5'd0) && (mem_rd_i == exe_rs1_i);
    wire mem_fwd2 = mem_valid_i && mem_reg_write_i && (mem_rd_i != 5'd0) && (mem_rd_i == exe_rs2_i);

    wire wb_fwd1  = wb_reg_write_i && (wb_rd_i != 5'd0) && (wb_rd_i == exe_rs1_i);
    wire wb_fwd2  = wb_reg_write_i && (wb_rd_i != 5'd0) && (wb_rd_i == exe_rs2_i);

    // src1 (base / rs1)
    wire [`REG_BUS] src1_fwd = mem_fwd1 ? mem_fwd_data :
                               wb_fwd1  ? wb_wd_i :
                               exe_src1_i;

    // src2 as ALU operand.
    // For stores exe_src2_i is the immediate, so rs2 forwarding must NOT be applied.
    wire [`REG_BUS] src2_id_or_fwd = mem_fwd2 ? mem_fwd_data :
                                     wb_fwd2  ? wb_wd_i :
                                     exe_src2_i;
    wire [`REG_BUS] src2_alu = exe_mem_write_i ? exe_src2_i : src2_id_or_fwd;

    // store data (rt value) gets its own forwarding path
    wire [`REG_BUS] store_data_fwd = mem_fwd2 ? mem_fwd_data :
                                     wb_fwd2  ? wb_wd_i :
                                     exe_store_data_i;

    // signed views for slt / sra
    wire signed [`REG_BUS] src1_s = src1_fwd;
    wire signed [`REG_BUS] src2_s = src2_alu;

    reg [`REG_BUS] alu_result;

    always @(*) begin
        case (exe_alu_op_i)
            `LoongArch32_ADD_W,
            `LoongArch32_ADDI_W:   alu_result = src1_fwd + src2_alu;

            `LoongArch32_SUB_W,
            `LoongArch32_SUBU:     alu_result = src1_fwd - src2_alu;

            `LoongArch32_AND,
            `LoongArch32_ANDI:     alu_result = src1_fwd & src2_alu;

            `LoongArch32_OR,
            `LoongArch32_ORI:      alu_result = src1_fwd | src2_alu;

            `LoongArch32_XOR:      alu_result = src1_fwd ^ src2_alu;

            `LoongArch32_NOR:      alu_result = ~(src1_fwd | src2_alu);

            `LoongArch32_SLT,
            `LoongArch32_SLTI:     alu_result = (src1_s < src2_s) ? 32'd1 : 32'd0;

            `LoongArch32_SLTU,
            `LoongArch32_SLTUI:    alu_result = (src1_fwd < src2_alu) ? 32'd1 : 32'd0;

            // sll.w uses the existing `LoongArch32_SLL encoding (8'h11)
            `LoongArch32_SLL:      alu_result = src1_fwd << src2_alu[4:0];

            `LoongArch32_SRL_W:    alu_result = src1_fwd >> src2_alu[4:0];

            `LoongArch32_SRA_W:    alu_result = src1_s >>> src2_alu[4:0];

            // lu12i.w: src2 already holds si20 << 12
            `LoongArch32_LU12I_W:  alu_result = src2_alu;

            // pcaddu12i: src2 already holds sign-extended si20 << 12
            `LoongArch32_PCADDU12I: alu_result = exe_pc_i + src2_alu;

            default:               alu_result = `ZERO_WORD;
        endcase
    end

    assign exe_valid_o      = exe_valid_i;
    assign exe_pc_o         = exe_pc_i;
    assign exe_alu_result_o = alu_result;
    assign exe_store_data_o = store_data_fwd;
    assign exe_rd_o         = exe_rd_i;
    assign exe_reg_write_o  = exe_reg_write_i;
    assign exe_mem_read_o   = exe_mem_read_i;
    assign exe_mem_write_o  = exe_mem_write_i;
    assign exe_mem_width_o  = exe_mem_width_i;
    assign exe_wb_sel_o     = exe_wb_sel_i;

endmodule