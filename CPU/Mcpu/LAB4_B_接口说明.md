# 实验四 B 组（后端与写回）模块接口说明

> 依据：《实验四流水线处理器开发接口对齐文档(1).docx》＋课程要求（LoongArch32 Lite Level 2，五级流水线，17 条指令）。
> 分支：`feature/lab4-b-backend`（基于合并后的 `master` 53343c7）。
> 说明：先按接口文档把 B 的端口和时序做出来，端口名如与 A 现有代码不一致，后续统一改名即可。

## 1. B 修改的文件

`CPU/Mcpu/Loongarch32_Lite.srcs/sources_1/new/` 下：

| 文件 | 状态 |
|---|---|
| `regfile.sv` | 双读单写；r0 读 0、写 r0 丢弃；复位全部清 0；带写穿（WB 同拍写入的寄存器 ID 能直接读到新值） |
| `exe_stage.sv` | ALU + 两级旁路（EXE/MEM 优先，其次 MEM/WB，最后用 ID 读出值） |
| `exemem_reg.sv` | EXE/MEM 级间寄存器，复位清成气泡 |
| `mem_stage.sv` | 产生 `daddr/dread/dwrite/dwdata/dsel`，接收 `drdata`；`ld.b` 取字节并符号扩展 |
| `memwb_reg.sv` | MEM/WB 级间寄存器，携带 `alu_result`、`load_data`、`wb_sel` |
| `wb_stage.sv` | 按 `wb_sel` 选 ALU/访存结果；生成写回与 Golden Trace 调试信号 |
| `defines.v`（公共文件，已登记改动） | 新增 `MEM_WIDTH_*`、`WB_SEL_*`、`AND/SUB_W/NOR/SLTI/SLTUI/SRA_W/SRAI_W/SRLI_W/BEQ/BNE/BGEU/BLT/BGE/BLTU` 的 `alu_op` 编码 |

## 2. B 各模块端口

### 2.1 `exe_stage`

输入（来自 ID/EXE 寄存器，A 提供）：

| 端口 | 位宽 | 含义 |
|---|---|---|
| `exe_valid_i` | 1 | 该级是真实指令 |
| `exe_pc_i` | 32 | 指令 PC（给 `pcaddu12i` 用，也随流水传到写回做 trace） |
| `exe_src1_i` | 32 | 源操作数 1（rs1 读出值） |
| `exe_src2_i` | 32 | 已选好的第二操作数：R 型为 rs2 值，I 型/访存为已扩展的立即数 |
| `exe_store_data_i` | 32 | Store 要写的数据（rt 读出值） |
| `exe_rs1_i` | 5 | 源寄存器 1 号（旁路比较用） |
| `exe_rs2_i` | 5 | 源寄存器 2 号（R 型 rk，或 Store 的 rt；不用 rs2 时填 0） |
| `exe_rd_i` | 5 | 目的寄存器号 |
| `exe_alu_op_i` | 8 | `defines.v` 中的 ALU 操作码 |
| `exe_reg_write_i` | 1 | 写通用寄存器 |
| `exe_mem_read_i` | 1 | 加载指令 |
| `exe_mem_write_i` | 1 | 存储指令 |
| `exe_mem_width_i` | 2 | 00 无 / 01 字节 / 10 字 |
| `exe_wb_sel_i` | 1 | 0 写 ALU 结果 / 1 写访存数据 |

旁路输入：

| 端口 | 连接来源 |
|---|---|
| `mem_valid_i`、`mem_reg_write_i`、`mem_rd_i[4:0]`、`mem_wb_sel_i`、`mem_alu_result_i[31:0]` | `exemem_reg` 的 `mem_*` 输出（当前 MEM 级） |
| `mem_load_data_i[31:0]` | `mem_stage` 的 `mem_load_data_o`（`drdata` 经字节选择和符号扩展后的值） |
| `wb_reg_write_i`、`wb_rd_i[4:0]`、`wb_wd_i[31:0]` | `wb_stage` 的 `wb_wreg_o`、`wb_wa_o`、`wb_wd_o`（`wb_wreg_o` 已含 valid & rd≠0 门控） |

输出（接 `exemem_reg` 输入）：`exe_valid_o`、`exe_pc_o[31:0]`、`exe_alu_result_o[31:0]`、`exe_store_data_o[31:0]`、`exe_rd_o[4:0]`、`exe_reg_write_o`、`exe_mem_read_o`、`exe_mem_write_o`、`exe_mem_width_o[1:0]`、`exe_wb_sel_o`。

旁路规则：
1. MEM 级（EXE/MEM 寄存器）匹配 rs1/rs2 且 `valid && reg_write && rd≠0` → 优先前推；地址类指令前推 `mem_alu_result`，Load 前推 `mem_load_data`（因此 SoC 同拍返回 `drdata` 时，Load-use 即使不暂停也能算对；A 仍然加一拍暂停也不影响正确性）。
2. 否则 MEM/WB 级（`wb_wreg_o`）匹配 → 前推 `wb_wd_o`。
3. 否则使用 ID 传下来的 `exe_src1_i/exe_src2_i/exe_store_data_i`。
4. Store 的 `exe_src2_i` 是地址立即数，不参与 rs2 旁路；`exe_rs2_i` 只用来旁路 `exe_store_data_i`。

### 2.2 `exemem_reg`

输入：`exe_valid`、`exe_pc`、`exe_alu_result`、`exe_store_data`、`exe_rd`、`exe_reg_write`、`exe_mem_read`、`exe_mem_write`、`exe_mem_width`、`exe_wb_sel`；
输出：`mem_valid`、`mem_pc`、`mem_alu_result`、`mem_store_data`、`mem_rd`、`mem_reg_write`、`mem_mem_read`、`mem_mem_write`、`mem_mem_width`、`mem_wb_sel`。
复位：`mem_valid=0`，`mem_reg_write/mem_mem_read/mem_mem_write=0`，`mem_mem_width=00`。

### 2.3 `mem_stage`

输入：`mem_valid_i`、`mem_pc_i`、`mem_alu_result_i`、`mem_store_data_i`、`mem_rd_i`、`mem_reg_write_i`、`mem_mem_read_i`、`mem_mem_write_i`、`mem_mem_width_i`、`mem_wb_sel_i`、`drdata_i[31:0]`。
输出到 `memwb_reg`：`mem_valid_o`、`mem_pc_o`、`mem_alu_result_o`、`mem_load_data_o`、`mem_rd_o`、`mem_reg_write_o`、`mem_wb_sel_o`。
输出到 CPU 顶层（数据存储器总线）：`daddr_o[31:0]`、`dread_o`、`dwrite_o`、`dwdata_o[31:0]`、`dsel_o[3:0]`。

- `daddr_o`：访存时为 `mem_alu_result`，非访存/气泡时为 0。
- `dread_o = valid && mem_read`；`dwrite_o = valid && mem_write`。
- `dwdata_o = mem_store_data`（`st.b` 只用低 8 位）。
- `dsel_o`：Word → `1111`；Byte → `0001 << addr[1:0]`（`st.b` 与 `ld.b` 都给出字节选通，按最低两位地址）；无访存 → `0000`。
- `ld.b`：`drdata_i` 为 32 位整字，B 用 `addr[1:0]` 选出字节并符号扩展（如字节 `0xAA` → `0xFFFFFFAA`）。`ld.w` 直接取 `drdata_i`。

**与 C 的数据存储器约定**：`drdata_i` 返回 `daddr` 所在 32 位字（按 `{daddr[31:2],2'b00}` 对齐取整字），字节选择由 `dsel_o` 表示；`st.b` 时 SoC 把 `dwdata_o[7:0]` 写入 `dsel_o` 选中的字节通道；`ld.b` 的取字节和符号扩展在 CPU 的 `mem_stage` 完成。

### 2.4 `memwb_reg`

输入：`mem_valid`、`mem_pc`、`mem_alu_result`、`mem_load_data`、`mem_rd`、`mem_reg_write`、`mem_wb_sel`；
输出：`wb_valid`、`wb_pc`、`wb_alu_result`、`wb_load_data`、`wb_rd`、`wb_reg_write`、`wb_wb_sel`。

### 2.5 `wb_stage`

输入：`wb_valid_i`、`wb_pc_i`、`wb_alu_result_i`、`wb_load_data_i`、`wb_rd_i`、`wb_reg_write_i`、`wb_wb_sel_i`。
输出：`wb_wa_o[4:0]`、`wb_wreg_o`、`wb_wd_o[31:0]`（接 regfile 写口）；`debug_wb_pc`、`debug_wb_rf_wen`、`debug_wb_rf_wnum`、`debug_wb_rf_wdata`（接 CPU 顶层）。

- `wb_wd_o = wb_wb_sel_i ? wb_load_data_i : wb_alu_result_i`。
- `wb_wreg_o = debug_wb_rf_wen = wb_valid_i && wb_reg_write_i && (wb_rd_i != 5'd0)`。
- Store、分支、写 r0、气泡均不产生写使能和 trace 事件；同值重复写回照样产生事件。
- `debug_wb_rf_wnum = wb_rd_i`，`debug_wb_rf_wdata = wb_wd_o`，`debug_wb_pc = wb_pc_i`；字段顺序与课程模板 testbench 一致（PC、目的寄存器号、写回值）。

### 2.6 `regfile`

端口沿用工程：`cpu_clk_50M`、`cpu_rst_n`、`wa[4:0]`、`wd[31:0]`、`we`、`ra1[4:0]`、`rd1[31:0]`、`ra2[4:0]`、`rd2[31:0]`。
r0 恒读 0、写 r0 丢弃；复位清零全部寄存器；带同拍写穿。

## 3. A 在 ID 级需要提供的信号（按 17 条指令）

`alu_src_imm`、`branch`、`jump` 由 A 在 ID 内部使用：`src2` 先在 ID 选好最终操作数再送 EXE；分支/跳转由 A 的统一控制流模块在 ID 判定并产生 `branch_taken`、`stall_ifid`、`flush_ifid_idex`，B 的 EXE/MEM 不改 PC。

| 指令 | `alu_op` | `rs1` / `src1` | `rs2` / `src2` | `store_data` | `rd` | `reg_write` | `mem_read` / `mem_write` | `mem_width` | `wb_sel` |
|---|---|---|---|---|---|---|---|---|---|
| `add.w rd,rj,rk` | `ADD_W` | rj / R[rj] | rk / R[rk] | 0 | rd | 1 | 0 / 0 | 00 | 0 |
| `addi.w rd,rj,si12` | `ADDI_W` | rj / R[rj] | 0 / sext(si12) | 0 | rd | 1 | 0 / 0 | 00 | 0 |
| `or rd,rj,rk` | `OR` | rj / R[rj] | rk / R[rk] | 0 | rd | 1 | 0 / 0 | 00 | 0 |
| `ori rd,rj,ui12` | `ORI` | rj / R[rj] | 0 / zext(ui12) | 0 | rd | 1 | 0 / 0 | 00 | 0 |
| `andi rd,rj,ui12` | `ANDI` | rj / R[rj] | 0 / zext(ui12) | 0 | rd | 1 | 0 / 0 | 00 | 0 |
| `xor rd,rj,rk` | `XOR` | rj / R[rj] | rk / R[rk] | 0 | rd | 1 | 0 / 0 | 00 | 0 |
| `slti rd,rj,si12` | `SLTI` | rj / R[rj] | 0 / sext(si12) | 0 | rd | 1 | 0 / 0 | 00 | 0 |
| `sll.w rd,rj,rk` | `SLL`（8'h11） | rj / R[rj] | rk / R[rk]（用低 5 位） | 0 | rd | 1 | 0 / 0 | 00 | 0 |
| `lu12i.w rd,si20` | `LU12I_W` | 0 / 0（忽略） | 0 / {si20,12'b0} | 0 | rd | 1 | 0 / 0 | 00 | 0 |
| `pcaddu12i rd,si20` | `PCADDU12I` | 0 / 0（用 PC） | 0 / {{12{si20[19]}},si20,12'b0} | 0 | rd | 1 | 0 / 0 | 00 | 0 |
| `ld.w rd,rj,si12` | `ADD_W` | rj / R[rj] | 0 / sext(si12) | 0 | rd | 1 | 1 / 0 | 10 | 1 |
| `ld.b rd,rj,si12` | `ADD_W` | rj / R[rj] | 0 / sext(si12) | 0 | rd | 1 | 1 / 0 | 01 | 1 |
| `st.w rt,rj,si12` | `ADD_W` | rj / R[rj] | **rt** / sext(si12) | R[rt] | 0 | 0 | 0 / 1 | 10 | 0 |
| `st.b rt,rj,si12` | `ADD_W` | rj / R[rj] | **rt** / sext(si12) | R[rt] | 0 | 0 | 0 / 1 | 01 | 0 |
| `beq / bne / bgeu` | `BEQ/BNE/BGEU`（可不用） | — | — | 0 | 0 | 0 | 0 / 0 | 00 | 0（A 在 ID 判定并冲刷） |

注意：
- **`st.w/st.b` 的 `rs2` 必须填 rt**（用于 Store 数据的旁路），但 `src2` 必须是地址立即数 `sext(si12)`；两者不要混。
- `src2` 是已经选好的操作数，EXE 不再接收 `alu_src_imm`。
- 气泡/冲刷时 ID/EXE 至少保证 `valid=0、reg_write=0、mem_read=0、mem_write=0、mem_width=00、wb_sel=0`。
- 加载后的第一条使用指令由 A 按接口文档决定是否暂停：B 的 EXE 同时支持 MEM 级同拍前推，所以 A 暂停一拍或不暂停都不会算错。

### 3.1 A 的 `idexe_reg` 需要比原工程新增的字段

原骨架只有 `alutype/aluop/src1/src2/wa/wreg/debug_pc`。按接口文档需扩成：
`exe_valid`、`exe_pc`、`exe_src1`、`exe_src2`、`exe_store_data`、`exe_rs1`、`exe_rs2`、`exe_rd`、`exe_alu_op`、`exe_reg_write`、`exe_mem_read`、`exe_mem_write`、`exe_mem_width`、`exe_wb_sel`。
其中 `exe_rs1`、`exe_rs2` 是为 EXE 旁路比较新增的两组 5 位寄存器号。

## 4. 顶层后端连线（`Loongarch32_Lite.sv`，公共文件待与 A 一起合入）

```
exe_stage  --exe_*_o-->  exemem_reg  --mem_*-->  mem_stage  --mem_*_o-->  memwb_reg  --wb_*-->  wb_stage
   ^                         |                      |  ^                     ^                      |
   |                         | mem_valid/...        |  | drdata_i (top input) |                      |
   |<---- EXE/MEM 旁路 ------+                      |  +--- daddr/dread/dwrite/dwdata/dsel --> CPU 顶层
   |<---- mem_load_data (mem_stage.mem_load_data_o)-+
   |<---- MEM/WB 旁路：wb_wreg_o / wb_wa_o / wb_wd_o（wb_stage 输出）
   +---- wb_stage.wb_wa_o/wb_wd_o/wb_wreg_o --> regfile.wa/wd/we
```

CPU 顶层新增端口（与接口文档第二节一致）：`daddr[31:0]`、`dread`、`dwrite`、`dwdata[31:0]`、`dsel[3:0]` 输出，`drdata[31:0]` 输入；`debug_wb_pc`、`debug_wb_rf_wen`、`debug_wb_rf_wnum`、`debug_wb_rf_wdata` 保留原名。

## 5. 待与 A/C 确认的点

1. **分支判定级**：当前 B 的 EXE 不含分支比较，按接口文档由 A 统一控制流在 ID 判定（`bgeu` 的无符号比较也在 A 的 ID/控制模块完成）。若 A 决定放 EXE，需要再给 B 加比较输出。
2. **数据地址**：课程综合测试 `benchtest.asm` 用 `0x8040_0000` 作为数据区（`lu12i.w $r4,0x80400`）和 `0xBFD0_03F8/03FC` 作 UART，而 PPT/接口文档写 `.data = 0x8001_0000`。B 的 CPU 不做地址译码，以 C 的 SoC 实际译码和 `benchtest.asm` 为准。
3. **`drdata` 返回时序**：B 按“MEM 周期同拍组合返回整字”实现并验证；若 C 的 `data_ram` 是同步读（晚一拍），Load 数据和 Load-use 旁路需要改时序，请提前说。
4. `defines.v` 是公共文件：本次新增的编码已在第 1 节列出，合入前请在组内登记，避免与 A 的修改互相覆盖。

## 6. 验证情况

独立单元测试 `D:\dd_verify\lab4_b\tb_b_backend.sv`（iverilog 11，`-g2012`）已通过：
`ALL B-BACKEND CHECKS PASSED (trace events = 28)`，覆盖：
- 17 条指令相关的 ALU 运算：add/addi/sub/or/ori/andi/xor/slt/slti/sltu/sll.w/srl.w/sra.w/lu12i.w/pcaddu12i；
- 旁路优先级（EXE/MEM > MEM/WB）、Store 数据旁路、Load-use 同拍旁路；
- st.w/st.b/ld.w/ld.b 的地址、`dsel` 字节选通、`dwdata`、`ld.b` 正负符号扩展；
- r0 读 0 写忽略、气泡不写回、Store/分支无写回、Golden Trace 的 PC/rd/wdata 顺序与同值重复写回计数；
- regfile 写穿（WB 同拍写、ID 同拍读到新值）。