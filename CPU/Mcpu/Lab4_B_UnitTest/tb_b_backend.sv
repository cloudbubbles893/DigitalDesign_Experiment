`timescale 1ns / 1ps
`include "defines.v"

module tb_b_backend;

    reg clk = 0;
    always #5 clk = ~clk;

    reg rst_n;

    // ---------------- EXE stage inputs (driven by TB, mimics ID/EXE reg) ----------------
    reg         exe_valid;
    reg  [31:0] exe_pc;
    reg  [31:0] exe_src1, exe_src2, exe_store_data;
    reg  [4:0]  exe_rs1, exe_rs2, exe_rd;
    reg  [7:0]  exe_alu_op;
    reg         exe_reg_write, exe_mem_read, exe_mem_write;
    reg  [1:0]  exe_mem_width;
    reg         exe_wb_sel;

    // ---------------- EXE outputs ----------------
    wire        exe_valid_w, exe_reg_write_w, exe_mem_read_w, exe_mem_write_w, exe_wb_sel_w;
    wire [31:0] exe_pc_w, exe_alu_result_w, exe_store_data_w;
    wire [4:0]  exe_rd_w;
    wire [1:0]  exe_mem_width_w;

    // ---------------- MEM stage pipeline register outputs ----------------
    wire        mem_valid, mem_reg_write, mem_mem_read, mem_mem_write, mem_wb_sel;
    wire [31:0] mem_pc, mem_alu_result, mem_store_data;
    wire [4:0]  mem_rd;
    wire [1:0]  mem_mem_width;

    // ---------------- MEM stage outputs ----------------
    wire        mem_valid_o, mem_reg_write_o, mem_wb_sel_o;
    wire [31:0] mem_pc_o, mem_alu_result_o, mem_load_data, mem_rd_o_w;
    wire [4:0]  mem_rd_o;
    wire [31:0] daddr, dwdata;
    wire        dread, dwrite;
    wire [3:0]  dsel;
    wire [31:0] drdata;

    // ---------------- MEM/WB pipeline register outputs ----------------
    wire        wb_valid, wb_reg_write, wb_wb_sel;
    wire [31:0] wb_pc, wb_alu_result, wb_load_data;
    wire [4:0]  wb_rd;

    // ---------------- WB stage outputs ----------------
    wire [4:0]  wb_wa;
    wire        wb_wreg;
    wire [31:0] wb_wd;
    wire [31:0] debug_wb_pc, debug_wb_rf_wdata;
    wire        debug_wb_rf_wen;
    wire [4:0]  debug_wb_rf_wnum;

    // ---------------- regfile ----------------
    reg  [4:0]  ra1, ra2;
    wire [31:0] rd1, rd2;

    // ---------------- data memory model (word addressed, byte enables) ----------------
    reg  [31:0] dmem [0:255];
    integer mi;
    initial for (mi = 0; mi < 256; mi = mi + 1) dmem[mi] = 32'h0;

    assign drdata = dmem[daddr[9:2]];

    always @(posedge clk) begin
        if (rst_n && dwrite) begin
            if (dsel == 4'b1111) begin
                dmem[daddr[9:2]] <= dwdata;
            end
            else begin
                if (dsel[0]) dmem[daddr[9:2]][7:0]   <= dwdata[7:0];
                if (dsel[1]) dmem[daddr[9:2]][15:8]  <= dwdata[7:0];
                if (dsel[2]) dmem[daddr[9:2]][23:16] <= dwdata[7:0];
                if (dsel[3]) dmem[daddr[9:2]][31:24] <= dwdata[7:0];
            end
        end
    end

    // ---------------- DUT chain ----------------
    exe_stage u_exe (
        .exe_valid_i(exe_valid), .exe_pc_i(exe_pc),
        .exe_src1_i(exe_src1), .exe_src2_i(exe_src2), .exe_store_data_i(exe_store_data),
        .exe_rs1_i(exe_rs1), .exe_rs2_i(exe_rs2), .exe_rd_i(exe_rd),
        .exe_alu_op_i(exe_alu_op),
        .exe_reg_write_i(exe_reg_write), .exe_mem_read_i(exe_mem_read), .exe_mem_write_i(exe_mem_write),
        .exe_mem_width_i(exe_mem_width), .exe_wb_sel_i(exe_wb_sel),
        .mem_valid_i(mem_valid), .mem_reg_write_i(mem_reg_write), .mem_rd_i(mem_rd),
        .mem_wb_sel_i(mem_wb_sel), .mem_alu_result_i(mem_alu_result), .mem_load_data_i(mem_load_data),
        .wb_reg_write_i(wb_wreg), .wb_rd_i(wb_wa), .wb_wd_i(wb_wd),
        .exe_valid_o(exe_valid_w), .exe_pc_o(exe_pc_w),
        .exe_alu_result_o(exe_alu_result_w), .exe_store_data_o(exe_store_data_w),
        .exe_rd_o(exe_rd_w), .exe_reg_write_o(exe_reg_write_w),
        .exe_mem_read_o(exe_mem_read_w), .exe_mem_write_o(exe_mem_write_w),
        .exe_mem_width_o(exe_mem_width_w), .exe_wb_sel_o(exe_wb_sel_w)
    );

    exemem_reg u_exemem (
        .cpu_clk_50M(clk), .cpu_rst_n(rst_n),
        .exe_valid(exe_valid_w), .exe_pc(exe_pc_w),
        .exe_alu_result(exe_alu_result_w), .exe_store_data(exe_store_data_w),
        .exe_rd(exe_rd_w), .exe_reg_write(exe_reg_write_w),
        .exe_mem_read(exe_mem_read_w), .exe_mem_write(exe_mem_write_w),
        .exe_mem_width(exe_mem_width_w), .exe_wb_sel(exe_wb_sel_w),
        .mem_valid(mem_valid), .mem_pc(mem_pc),
        .mem_alu_result(mem_alu_result), .mem_store_data(mem_store_data),
        .mem_rd(mem_rd), .mem_reg_write(mem_reg_write),
        .mem_mem_read(mem_mem_read), .mem_mem_write(mem_mem_write),
        .mem_mem_width(mem_mem_width), .mem_wb_sel(mem_wb_sel)
    );

    mem_stage u_mem (
        .mem_valid_i(mem_valid), .mem_pc_i(mem_pc),
        .mem_alu_result_i(mem_alu_result), .mem_store_data_i(mem_store_data),
        .mem_rd_i(mem_rd), .mem_reg_write_i(mem_reg_write),
        .mem_mem_read_i(mem_mem_read), .mem_mem_write_i(mem_mem_write),
        .mem_mem_width_i(mem_mem_width), .mem_wb_sel_i(mem_wb_sel),
        .drdata_i(drdata),
        .mem_valid_o(mem_valid_o), .mem_pc_o(mem_pc_o),
        .mem_alu_result_o(mem_alu_result_o), .mem_load_data_o(mem_load_data),
        .mem_rd_o(mem_rd_o), .mem_reg_write_o(mem_reg_write_o), .mem_wb_sel_o(mem_wb_sel_o),
        .daddr_o(daddr), .dread_o(dread), .dwrite_o(dwrite), .dwdata_o(dwdata), .dsel_o(dsel)
    );

    memwb_reg u_memwb (
        .cpu_clk_50M(clk), .cpu_rst_n(rst_n),
        .mem_valid(mem_valid_o), .mem_pc(mem_pc_o),
        .mem_alu_result(mem_alu_result_o), .mem_load_data(mem_load_data),
        .mem_rd(mem_rd_o), .mem_reg_write(mem_reg_write_o), .mem_wb_sel(mem_wb_sel_o),
        .wb_valid(wb_valid), .wb_pc(wb_pc),
        .wb_alu_result(wb_alu_result), .wb_load_data(wb_load_data),
        .wb_rd(wb_rd), .wb_reg_write(wb_reg_write), .wb_wb_sel(wb_wb_sel)
    );

    wb_stage u_wb (
        .wb_valid_i(wb_valid), .wb_pc_i(wb_pc),
        .wb_alu_result_i(wb_alu_result), .wb_load_data_i(wb_load_data),
        .wb_rd_i(wb_rd), .wb_reg_write_i(wb_reg_write), .wb_wb_sel_i(wb_wb_sel),
        .wb_wa_o(wb_wa), .wb_wreg_o(wb_wreg), .wb_wd_o(wb_wd),
        .debug_wb_pc(debug_wb_pc), .debug_wb_rf_wen(debug_wb_rf_wen),
        .debug_wb_rf_wnum(debug_wb_rf_wnum), .debug_wb_rf_wdata(debug_wb_rf_wdata)
    );

    regfile u_regfile (
        .cpu_clk_50M(clk), .cpu_rst_n(rst_n),
        .wa(wb_wa), .wd(wb_wd), .we(wb_wreg),
        .ra1(ra1), .rd1(rd1), .ra2(ra2), .rd2(rd2)
    );

    // ---------------- trace collector ----------------
    reg [31:0] tr_pc   [0:255];
    reg [4:0]  tr_rd   [0:255];
    reg [31:0] tr_data [0:255];
    integer    tr_cnt;
    integer    errors;

    always @(posedge clk) begin
        if (!rst_n) begin
            tr_cnt = 0;
        end
        else if (debug_wb_rf_wen) begin
            tr_pc[tr_cnt]   = debug_wb_pc;
            tr_rd[tr_cnt]   = debug_wb_rf_wnum;
            tr_data[tr_cnt] = debug_wb_rf_wdata;
            tr_cnt = tr_cnt + 1;
        end
    end

    // ---------------- helpers ----------------
    task issue;
        input [31:0] pc;
        input [4:0]  rs1, rs2, rd;
        input [31:0] src1, src2, sdata;
        input [7:0]  aluop;
        input        rw, mr, mw;
        input [1:0]  width;
        input        wbsel;
        begin
            @(negedge clk);
            exe_valid      = 1'b1;
            exe_pc         = pc;
            exe_rs1        = rs1;
            exe_rs2        = rs2;
            exe_rd         = rd;
            exe_src1       = src1;
            exe_src2       = src2;
            exe_store_data = sdata;
            exe_alu_op     = aluop;
            exe_reg_write  = rw;
            exe_mem_read   = mr;
            exe_mem_write  = mw;
            exe_mem_width  = width;
            exe_wb_sel     = wbsel;
            @(posedge clk);
            #1;
        end
    endtask

    task idle;
        begin
            @(negedge clk);
            exe_valid      = 1'b0;
            exe_pc         = 32'h0;
            exe_rs1        = 5'd0;
            exe_rs2        = 5'd0;
            exe_rd         = 5'd0;
            exe_src1       = 32'h0;
            exe_src2       = 32'h0;
            exe_store_data = 32'h0;
            exe_alu_op     = 8'h0;
            exe_reg_write  = 1'b0;
            exe_mem_read   = 1'b0;
            exe_mem_write  = 1'b0;
            exe_mem_width  = `MEM_WIDTH_NONE;
            exe_wb_sel     = 1'b0;
            @(posedge clk);
            #1;
        end
    endtask

    task check_trace;
        input integer idx;
        input [31:0] pc;
        input [4:0]  rd;
        input [31:0] data;
        begin
            if (idx >= tr_cnt) begin
                $display("FAIL trace[%0d]: missing (expected pc=%08h rd=%0d data=%08h)", idx, pc, rd, data);
                errors = errors + 1;
            end
            else if ((tr_pc[idx] !== pc) || (tr_rd[idx] !== rd) || (tr_data[idx] !== data)) begin
                $display("FAIL trace[%0d]: got pc=%08h rd=%0d data=%08h, expected pc=%08h rd=%0d data=%08h",
                         idx, tr_pc[idx], tr_rd[idx], tr_data[idx], pc, rd, data);
                errors = errors + 1;
            end
        end
    endtask

    task check32;
        input [255:0] name;
        input [31:0] got;
        input [31:0] exp;
        begin
            if (got !== exp) begin
                $display("FAIL %0s: got %08h expected %08h", name, got, exp);
                errors = errors + 1;
            end
        end
    endtask

    // ---------------- test sequence ----------------
    integer k;
    initial begin
        errors = 0;
        rst_n = 1'b0;
        exe_valid = 0; exe_pc = 0; exe_rs1 = 0; exe_rs2 = 0; exe_rd = 0;
        exe_src1 = 0; exe_src2 = 0; exe_store_data = 0; exe_alu_op = 0;
        exe_reg_write = 0; exe_mem_read = 0; exe_mem_write = 0;
        exe_mem_width = `MEM_WIDTH_NONE; exe_wb_sel = 0;
        ra1 = 0; ra2 = 0;

        repeat (3) @(posedge clk);
        #1 rst_n = 1'b1;

        // ---------- ALU + forwarding sequence ----------
        // I1: addi.w r1, r0, 100
        issue(32'h80000000, 0, 0, 1, 32'h0, 32'd100, 32'h0, `LoongArch32_ADDI_W, 1, 0, 0, `MEM_WIDTH_NONE, 0);
        // I2: add.w r2, r1, r1  -> forward from MEM (100+100=200)
        issue(32'h80000004, 1, 1, 2, 32'hDEADBEEF, 32'hDEADBEEF, 32'h0, `LoongArch32_ADD_W, 1, 0, 0, `MEM_WIDTH_NONE, 0);
        // I3: add.w r2, r2, r1  -> src1 from MEM(200) + src2 from WB(100) = 300
        issue(32'h80000008, 2, 1, 2, 32'hDEADBEEF, 32'hDEADBEEF, 32'h0, `LoongArch32_ADD_W, 1, 0, 0, `MEM_WIDTH_NONE, 0);
        // I4: add.w r3, r2, r2  -> both MEM and WB match r2; MEM priority -> 300+300=600
        issue(32'h8000000C, 2, 2, 3, 32'hDEADBEEF, 32'hDEADBEEF, 32'h0, `LoongArch32_ADD_W, 1, 0, 0, `MEM_WIDTH_NONE, 0);
        // I5: lu12i.w r4, 0x80400000
        issue(32'h80000010, 0, 0, 4, 32'hDEADBEEF, 32'h80400000, 32'h0, `LoongArch32_LU12I_W, 1, 0, 0, `MEM_WIDTH_NONE, 0);
        // I6: pcaddu12i r5, 0xFFFFF000 at pc=0x80000014 -> 0x7FFFF014
        issue(32'h80000014, 0, 0, 5, 32'hDEADBEEF, 32'hFFFFF000, 32'h0, `LoongArch32_PCADDU12I, 1, 0, 0, `MEM_WIDTH_NONE, 0);
        // I7: ori r6, r0, 0xABCD
        issue(32'h80000018, 0, 0, 6, 32'h0, 32'h0000ABCD, 32'h0, `LoongArch32_ORI, 1, 0, 0, `MEM_WIDTH_NONE, 0);
        // I8: andi r7, r6, 0xFF00 -> forward r6 from MEM
        issue(32'h8000001C, 6, 0, 7, 32'hDEADBEEF, 32'h0000FF00, 32'h0, `LoongArch32_ANDI, 1, 0, 0, `MEM_WIDTH_NONE, 0);
        // I9: xor r8, r6, r7 -> r6 from WB, r7 from MEM
        issue(32'h80000020, 6, 7, 8, 32'hDEADBEEF, 32'hDEADBEEF, 32'h0, `LoongArch32_XOR, 1, 0, 0, `MEM_WIDTH_NONE, 0);
        // I10: addi.w r10, r0, -5
        issue(32'h80000024, 0, 0, 10, 32'h0, 32'hFFFFFFFB, 32'h0, `LoongArch32_ADDI_W, 1, 0, 0, `MEM_WIDTH_NONE, 0);
        // I11: slti r11, r10, 0 -> forward r10 from MEM, -5 < 0 -> 1
        issue(32'h80000028, 10, 0, 11, 32'hDEADBEEF, 32'h0, 32'h0, `LoongArch32_SLTI, 1, 0, 0, `MEM_WIDTH_NONE, 0);
        // I12: slti r12, r10, -10 -> r10 from WB, -5 < -10 -> 0
        issue(32'h8000002C, 10, 0, 12, 32'hDEADBEEF, 32'hFFFFFFF6, 32'h0, `LoongArch32_SLTI, 1, 0, 0, `MEM_WIDTH_NONE, 0);
        // I13: addi.w r14, r0, 4
        issue(32'h80000030, 0, 0, 14, 32'h0, 32'd4, 32'h0, `LoongArch32_ADDI_W, 1, 0, 0, `MEM_WIDTH_NONE, 0);
        // I14: sll.w r13, r6, r14 -> r6 from regfile (0xABCD), r14 from MEM (4)
        issue(32'h80000034, 6, 14, 13, 32'h0000ABCD, 32'hDEADBEEF, 32'h0, `LoongArch32_SLL, 1, 0, 0, `MEM_WIDTH_NONE, 0);
        // I15: srl.w r15, r10, r14 -> r14 from WB (4), 0xFFFFFFFB >> 4 = 0x0FFFFFFF
        issue(32'h80000038, 10, 14, 15, 32'hFFFFFFFB, 32'hDEADBEEF, 32'h0, `LoongArch32_SRL_W, 1, 0, 0, `MEM_WIDTH_NONE, 0);
        // I16: sra.w r16, r10, r14 -> r14 already in regfile (4), arithmetic -> 0xFFFFFFFF
        issue(32'h8000003C, 10, 14, 16, 32'hFFFFFFFB, 32'd4, 32'h0, `LoongArch32_SRA_W, 1, 0, 0, `MEM_WIDTH_NONE, 0);
        // I17: slt r17, r10, r0 -> -5 < 0 -> 1
        issue(32'h80000040, 10, 0, 17, 32'hFFFFFFFB, 32'h0, 32'h0, `LoongArch32_SLT, 1, 0, 0, `MEM_WIDTH_NONE, 0);
        // I18: sltu r18, r10, r0 -> 0xFFFFFFFB < 0 false -> 0
        issue(32'h80000044, 10, 0, 18, 32'hFFFFFFFB, 32'h0, 32'h0, `LoongArch32_SLTU, 1, 0, 0, `MEM_WIDTH_NONE, 0);
        // I19: sub.w r19, r0, r6 -> 0 - 0xABCD = 0xFFFF5433
        issue(32'h80000048, 0, 6, 19, 32'h0, 32'h0000ABCD, 32'h0, `LoongArch32_SUB_W, 1, 0, 0, `MEM_WIDTH_NONE, 0);
        // I20: addi.w r25, r0, 0x5A5
        issue(32'h8000004C, 0, 0, 25, 32'h0, 32'h000005A5, 32'h0, `LoongArch32_ADDI_W, 1, 0, 0, `MEM_WIDTH_NONE, 0);

        repeat (5) idle;

        // expected traces from ALU sequence (20 events)
        check_trace( 0, 32'h80000000,  1, 32'h00000064);
        check_trace( 1, 32'h80000004,  2, 32'h000000C8);
        check_trace( 2, 32'h80000008,  2, 32'h0000012C);
        check_trace( 3, 32'h8000000C,  3, 32'h00000258);
        check_trace( 4, 32'h80000010,  4, 32'h80400000);
        check_trace( 5, 32'h80000014,  5, 32'h7FFFF014);
        check_trace( 6, 32'h80000018,  6, 32'h0000ABCD);
        check_trace( 7, 32'h8000001C,  7, 32'h0000AB00);
        check_trace( 8, 32'h80000020,  8, 32'h000000CD);
        check_trace( 9, 32'h80000024, 10, 32'hFFFFFFFB);
        check_trace(10, 32'h80000028, 11, 32'h00000001);
        check_trace(11, 32'h8000002C, 12, 32'h00000000);
        check_trace(12, 32'h80000030, 14, 32'h00000004);
        check_trace(13, 32'h80000034, 13, 32'h000ABCD0);
        check_trace(14, 32'h80000038, 15, 32'h0FFFFFFF);
        check_trace(15, 32'h8000003C, 16, 32'hFFFFFFFF);
        check_trace(16, 32'h80000040, 17, 32'h00000001);
        check_trace(17, 32'h80000044, 18, 32'h00000000);
        check_trace(18, 32'h80000048, 19, 32'hFFFF5433);
        check_trace(19, 32'h8000004C, 25, 32'h000005A5);

        // regfile final values for a few registers
        ra1 = 5'd2;  #1; check32("reg r2",  rd1, 32'h0000012C);
        ra1 = 5'd3;  #1; check32("reg r3",  rd1, 32'h00000258);
        ra1 = 5'd19; #1; check32("reg r19", rd1, 32'hFFFF5433);
        ra1 = 5'd25; #1; check32("reg r25", rd1, 32'h000005A5);

        // ---------- r0 write must be ignored and produce no trace ----------
        issue(32'h80000050, 0, 0, 0, 32'h0, 32'd5, 32'h0, `LoongArch32_ADDI_W, 1, 0, 0, `MEM_WIDTH_NONE, 0);
        // bubble with valid=0 but reg_write=1 must also produce no trace
        @(negedge clk);
        exe_valid = 1'b0; exe_rd = 5'd30; exe_reg_write = 1'b1; exe_alu_op = `LoongArch32_ADDI_W;
        exe_src1 = 0; exe_src2 = 32'd9; exe_mem_read = 0; exe_mem_write = 0; exe_wb_sel = 0;
        @(posedge clk); #1;
        exe_valid = 1'b0; exe_rd = 0; exe_reg_write = 0; exe_alu_op = 0; exe_src2 = 0;

        repeat (4) idle;
        if (tr_cnt !== 20) begin
            $display("FAIL r0/bubble write produced trace: tr_cnt=%0d expected 20", tr_cnt);
            errors = errors + 1;
        end
        ra1 = 5'd0; #1; check32("r0 read", rd1, 32'h0);
        ra2 = 5'd0; #1; check32("r0 read2", rd2, 32'h0);

        // ---------- register write-through (WB -> ID same cycle) ----------
        // issue addi.w r26, r0, 0x777, it enters MEM at posedge
        issue(32'h80000054, 0, 0, 26, 32'h0, 32'h00000777, 32'h0, `LoongArch32_ADDI_W, 1, 0, 0, `MEM_WIDTH_NONE, 0);
        // idle: at next posedge it moves MEM -> WB; after this returns it is in WB
        idle;
        // now wb_wreg_o expected 1, wb_wa_o = 26, wb_wd_o = 0x777
        ra1 = 5'd26; #1;
        check32("write-through rd1 before posedge", rd1, 32'h00000777);
        check32("wb wd", wb_wd, 32'h00000777);
        if (wb_wreg !== 1'b1 || wb_wa !== 5'd26) begin
            $display("FAIL WB write port unexpected: wreg=%b wa=%0d", wb_wreg, wb_wa);
            errors = errors + 1;
        end
        @(posedge clk); #1; // regfile written + trace logged
        ra1 = 5'd26; #1;
        check32("reg r26 after writeback", rd1, 32'h00000777);

        // ---------- store / load tests ----------
        // S1: st.w 0x80400000 <- 0x11223344
        issue(32'h80000100, 0, 0, 0, 32'h80400000, 32'h0, 32'h11223344, `LoongArch32_ADD_W, 0, 0, 1, `MEM_WIDTH_WORD, 0);
        check32("st.w daddr", daddr, 32'h80400000);
        check32("st.w dwdata", dwdata, 32'h11223344);
        if (dwrite !== 1'b1 || dread !== 1'b0 || dsel !== 4'b1111) begin
            $display("FAIL st.w bus: dwrite=%b dread=%b dsel=%b", dwrite, dread, dsel);
            errors = errors + 1;
        end
        idle;
        check32("dmem[0] after st.w", dmem[0], 32'h11223344);

        // S2: st.b [0x80400004 + 1] <- 0xAA (lane 1)
        issue(32'h80000104, 0, 0, 0, 32'h80400004, 32'h1, 32'h000000AA, `LoongArch32_ADD_W, 0, 0, 1, `MEM_WIDTH_BYTE, 0);
        check32("st.b daddr", daddr, 32'h80400005);
        check32("st.b dwdata", dwdata, 32'h000000AA);
        if (dwrite !== 1'b1 || dsel !== 4'b0010) begin
            $display("FAIL st.b bus: dwrite=%b dsel=%b", dwrite, dsel);
            errors = errors + 1;
        end
        idle;
        // 0x80400005 is byte 1 of the word at 0x80400004 -> dmem[1]
        check32("dmem[1] after st.b lane1", dmem[1], 32'h0000AA00);

        // S3: ld.b r20, [0x80400004 + 1] -> sign extend 0xAA -> 0xFFFFFFAA
        issue(32'h80000108, 0, 0, 20, 32'h80400004, 32'h1, 32'h0, `LoongArch32_ADD_W, 1, 1, 0, `MEM_WIDTH_BYTE, 1);
        check32("ld.b daddr", daddr, 32'h80400005);
        check32("ld.b drdata", drdata, 32'h0000AA00);
        check32("ld.b load_data", mem_load_data, 32'hFFFFFFAA);
        if (dread !== 1'b1 || dwrite !== 1'b0 || dsel !== 4'b0010) begin
            $display("FAIL ld.b bus: dread=%b dwrite=%b dsel=%b", dread, dwrite, dsel);
            errors = errors + 1;
        end
        idle; idle;

        // S4: ld.w r21, [0x80400000] -> 0x11223344
        issue(32'h8000010C, 0, 0, 21, 32'h80400000, 32'h0, 32'h0, `LoongArch32_ADD_W, 1, 1, 0, `MEM_WIDTH_WORD, 1);
        check32("ld.w daddr", daddr, 32'h80400000);
        check32("ld.w load_data", mem_load_data, 32'h11223344);
        if (dread !== 1'b1 || dsel !== 4'b1111) begin
            $display("FAIL ld.w bus: dread=%b dsel=%b", dread, dsel);
            errors = errors + 1;
        end
        idle; idle;

        // S5: st.b [0x80400004 + 3] <- 0x7F (lane 3)
        issue(32'h80000110, 0, 0, 0, 32'h80400004, 32'h3, 32'h0000007F, `LoongArch32_ADD_W, 0, 0, 1, `MEM_WIDTH_BYTE, 0);
        check32("st.b3 daddr", daddr, 32'h80400007);
        if (dwrite !== 1'b1 || dsel !== 4'b1000) begin
            $display("FAIL st.b3 bus: dwrite=%b dsel=%b", dwrite, dsel);
            errors = errors + 1;
        end
        idle;
        check32("dmem[1] after st.b lane3", dmem[1], 32'h7F00AA00);

        // S6: ld.b r22, [0x80400007] -> 0x7F sign extend -> 0x0000007F
        issue(32'h80000114, 0, 0, 22, 32'h80400004, 32'h3, 32'h0, `LoongArch32_ADD_W, 1, 1, 0, `MEM_WIDTH_BYTE, 1);
        check32("ld.b3 daddr", daddr, 32'h80400007);
        check32("ld.b3 load_data", mem_load_data, 32'h0000007F);
        if (dread !== 1'b1 || dsel !== 4'b1000) begin
            $display("FAIL ld.b3 bus: dread=%b dsel=%b", dread, dsel);
            errors = errors + 1;
        end
        idle; idle;

        // S7: ld.w r23, [0x80400004] -> 0x7F00AA00
        issue(32'h80000118, 0, 0, 23, 32'h80400004, 32'h0, 32'h0, `LoongArch32_ADD_W, 1, 1, 0, `MEM_WIDTH_WORD, 1);
        check32("ld.w2 load_data", mem_load_data, 32'h7F00AA00);
        idle; idle;

        // S8: store-data forwarding: addi.w r27, r0, 0x12345678; st.w [0x80400010] <- r27
        issue(32'h8000011C, 0, 0, 27, 32'h0, 32'h12345678, 32'h0, `LoongArch32_ADDI_W, 1, 0, 0, `MEM_WIDTH_NONE, 0);
        issue(32'h80000120, 0, 27, 0, 32'h80400010, 32'h0, 32'h0, `LoongArch32_ADD_W, 0, 0, 1, `MEM_WIDTH_WORD, 0);
        check32("st.w fwd daddr", daddr, 32'h80400010);
        check32("st.w fwd dwdata", dwdata, 32'h12345678);
        if (dwrite !== 1'b1 || dsel !== 4'b1111) begin
            $display("FAIL st.w fwd bus: dwrite=%b dsel=%b", dwrite, dsel);
            errors = errors + 1;
        end
        idle;
        check32("dmem[4] after fwd st.w", dmem[4], 32'h12345678);

        // S9: load-use bypass: ld.w r28, [0x80400004]; add.w r29, r28, r0 (no stall)
        issue(32'h80000124, 0, 0, 28, 32'h80400004, 32'h0, 32'h0, `LoongArch32_ADD_W, 1, 1, 0, `MEM_WIDTH_WORD, 1);
        issue(32'h80000128, 28, 0, 29, 32'hDEADBEEF, 32'h0, 32'h0, `LoongArch32_ADD_W, 1, 0, 0, `MEM_WIDTH_NONE, 0);
        idle; idle; idle;

        // total trace count check
        // ALU 20 + r26 1 + sd r20,r21,r22,r23 (4) + r27 1 + r28,r29 (2) = 28
        if (tr_cnt !== 28) begin
            $display("FAIL total trace count: got %0d expected 28", tr_cnt);
            errors = errors + 1;
        end
        check_trace(20, 32'h80000054, 26, 32'h00000777);
        // r27 is issued at 0x8000011C before stores? Actually issued after loads, so order:
        // indices: 20=r26(0x54), 21=ld.b r20(0x108), 22=ld.w r21(0x10C), 23=ld.b r22(0x114),
        //          24=ld.w r23(0x118), 25=addi r27(0x11C), 26=ld.w r28(0x124), 27=add r29(0x128)
        check_trace(21, 32'h80000108, 20, 32'hFFFFFFAA);
        check_trace(22, 32'h8000010C, 21, 32'h11223344);
        check_trace(23, 32'h80000114, 22, 32'h0000007F);
        check_trace(24, 32'h80000118, 23, 32'h7F00AA00);
        check_trace(25, 32'h8000011C, 27, 32'h12345678);
        check_trace(26, 32'h80000124, 28, 32'h7F00AA00);
        check_trace(27, 32'h80000128, 29, 32'h7F00AA00);

        // store must never produce a writeback
        // (already reflected by exact trace count == 28)

        if (errors == 0)
            $display("ALL B-BACKEND CHECKS PASSED (trace events = %0d)", tr_cnt);
        else
            $display("B-BACKEND CHECKS FAILED: %0d error(s)", errors);
        $finish;
    end

endmodule