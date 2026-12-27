`include "defines.v"

module regfile(
    input  wire                  cpu_clk_50M,
    input  wire                  cpu_rst_n,

    // write port
    input  wire [`REG_ADDR_BUS]  wa,
    input  wire [`REG_BUS]       wd,
    input  wire                  we,

    // read port 1
    input  wire [`REG_ADDR_BUS]  ra1,
    output wire [`REG_BUS]       rd1,

    // read port 2
    input  wire [`REG_ADDR_BUS]  ra2,
    output wire [`REG_BUS]       rd2
);

    reg [`REG_BUS] regs [0:`REG_NUM-1];
    integer i;

    always @(posedge cpu_clk_50M) begin
        if (cpu_rst_n == `RST_ENABLE) begin
            for (i = 0; i < `REG_NUM; i = i + 1)
                regs[i] <= `ZERO_WORD;
        end
        else if ((we == `WRITE_ENABLE) && (wa != 5'd0)) begin
            regs[wa] <= wd;
        end
    end

    // r0 always reads zero.
    // Write-through: a read of the register being written in WB this cycle
    // returns the new value, covering the WB -> ID same-cycle corner case.
    assign rd1 = (cpu_rst_n == `RST_ENABLE) ? `ZERO_WORD :
                 (ra1 == 5'd0)              ? `ZERO_WORD :
                 ((we == `WRITE_ENABLE) && (wa == ra1) && (wa != 5'd0)) ? wd :
                 regs[ra1];

    assign rd2 = (cpu_rst_n == `RST_ENABLE) ? `ZERO_WORD :
                 (ra2 == 5'd0)              ? `ZERO_WORD :
                 ((we == `WRITE_ENABLE) && (wa == ra2) && (wa != 5'd0)) ? wd :
                 regs[ra2];

endmodule