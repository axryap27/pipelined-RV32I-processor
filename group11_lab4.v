// Template for Northwestern - CompEng 361 - Lab4
// Groupname: 11
// Names: Aary Patel & Manash Dugar
// NetIDs: lxk9828   & 
// Compile: iverilog -o pipeline template_lab4.v lab4_tb.v

// Some useful defines...please add your own
`define WORD_WIDTH 32
`define NUM_REGS 32
`define OPCODE_COMPUTE    7'b0110011
`define OPCODE_IMM        7'b0010011
`define OPCODE_BRANCH     7'b1100011
`define OPCODE_LOAD       7'b0000011
`define OPCODE_STORE      7'b0100011
`define OPCODE_LUI        7'b0110111
`define OPCODE_AUIPC      7'b0010111
`define OPCODE_JAL        7'b1101111
`define OPCODE_JALR       7'b1100111
`define NOP_INST          32'h00000013
`define FUNC_ADD          3'b000
`define AUX_FUNC_ADD      7'b0000000
`define AUX_FUNC_SUB      7'b0100000
`define SIZE_BYTE         2'b00
`define SIZE_HWORD        2'b01
`define SIZE_WORD         2'b10
`define X0_REGISTER       5'b00000


module PipelinedCPU(halt, clk, rst);
   output halt;
   input  clk, rst;

   // -----------------------------------------------------------------------
   // Pipeline Stall / Squash Control Wires
   //
   // IMPORTANT PIPELINE RULES:
   // 1. MEM and WB NEVER stall. A global pipeline freeze on a load-use
   //    hazard is NOT allowed: on a load-use hazard, only IF and ID hold
   //    (stall_if = 1, stall_id = 1) and a bubble is inserted into ID/EX
   //    (squash_id_ex = 1), while EX/MEM and MEM/WB continue advancing.
   // 2. PipeReg resets/squashes to its `init` parameter, and an all-zero
   //    instruction word/opcode (0x00000000) decodes as illegal in RV32I.
   //    Instruction-word fields in pipeline registers reset to NOP
   //    (32'h00000013 = addi x0, x0, 0), and all fault/halt detection MUST
   //    be gated by the stage's `valid` bit (e.g., `wb_valid && wb_invalid_op`)
   //    so pipeline bubbles (valid == 0) never trigger a false halt.
   //
   // TODO: Replace these tied-off 1'b0 wires with your hazard detection,
   //       branch/jump flush, and precise-exception squash logic.
   // -----------------------------------------------------------------------


   wire stall_if      = ex_load_use;
   wire stall_id      = ex_load_use; // TODO: hold IF/ID on load-use hazard
   
   //we add ex_branch_taken to both squash if/id and id/ex because the 2 instructions fetched behind a taken branch are on the wrong path
   wire squash_if_id  = (ex_jal_valid || ex_jalr_valid || ex_branch_taken);
   wire stall_ex      = 1'b0; // TODO: keep 1'b0 (EX does not stall in standard RDV32I)
   wire squash_id_ex  = (ex_load_use || ex_jal_valid || ex_jalr_valid || ex_branch_taken);
   wire squash_ex_mem = 1'b0; // TODO: squash EX/MEM on exception if needed
   wire squash_mem_wb = 1'b0; // TODO: squash MEM/WB on exception if needed

   // -----------------------------------------------------------------------
   // Stage 1: Instruction Fetch (IF)
   // -----------------------------------------------------------------------
   wire [`WORD_WIDTH-1:0] if_pc, if_npc, if_pc_plus_4, if_inst;
   wire                   if_valid;

   assign if_valid     = 1'b1;
   assign if_pc_plus_4 = if_pc + 32'd4;
   
   // TODO: mux in branch/jump targets
   assign if_npc     =  (ex_jal_valid && !ex_jal_misaligned)       ?     (ex_pc_jal): 
                        (ex_jalr_valid && !ex_jalr_misaligned)     ?     (ex_pc_jalr):
                        (ex_branch_taken && !ex_branch_misaligned) ?     (ex_pc_branch):
                        (if_pc_plus_4); 

   Reg #(.width(`WORD_WIDTH), .init(32'h00000000)) PC_REG (
      .Din(if_npc), .Qout(if_pc), .WE(~stall_if), .CLK(clk), .RST(rst)
   );

   // IF/ID Pipeline Register: valid resets to 0, PC resets to 0, inst resets to NOP (32'h00000013)
   wire                   id_valid;
   wire [`WORD_WIDTH-1:0] id_pc, id_inst;

   PipeReg #(.width(1 + `WORD_WIDTH + `WORD_WIDTH), .init({1'b0, 32'h00000000, `NOP_INST})) IF_ID (
      .Din({if_valid, if_pc, if_inst}),
      .Qout({id_valid, id_pc, id_inst}),
      .WE(~stall_id),
      .Squash(squash_if_id),
      .CLK(clk),
      .RST(rst)
   );

   // -----------------------------------------------------------------------
   // Stage 2: Instruction Decode & Register File Read (ID)
   // -----------------------------------------------------------------------
   wire [6:0]             id_opcode = id_inst[6:0];
   wire [4:0]             id_rd     = id_inst[11:7];
   wire [2:0]             id_funct3 = id_inst[14:12];
   wire [4:0]             id_rs1    = id_inst[19:15];
   wire [4:0]             id_rs2    = id_inst[24:20];
   wire [6:0]             id_funct7 = id_inst[31:25];
   wire [`WORD_WIDTH-1:0] id_imm_i  = {{20{id_inst[31]}}, id_inst[31:20]};

   wire [`WORD_WIDTH-1:0] id_rdata1, id_rdata2;

   //
   //Type flags
   wire id_is_rtype = (id_opcode == `OPCODE_COMPUTE); 
   wire id_is_itype = (id_opcode == `OPCODE_IMM);
   wire id_is_store = (id_opcode == `OPCODE_STORE);
   wire id_is_load = (id_opcode == `OPCODE_LOAD);
   wire id_is_lui = (id_opcode == `OPCODE_LUI);
   wire id_is_auipc = (id_opcode == `OPCODE_AUIPC);
   wire id_is_jal = (id_opcode == `OPCODE_JAL);
   wire id_is_jalr = (id_opcode == `OPCODE_JALR);
   wire id_is_branch = (id_opcode == `OPCODE_BRANCH);
   

   //
   // Immediates
   //

   //Immediate Signed
   wire [`WORD_WIDTH-1:0] id_imm_s = {{20{id_inst[31]}}, id_inst[31:25], id_inst[11:7]};
   // LUI (Load Upper Immediate) & AUIPC (Add Upper Immediate to PC)
   wire[`WORD_WIDTH-1:0] id_imm_u = {id_inst[31:12],12'b0};
   // JAL
   wire[`WORD_WIDTH-1:0] id_imm_jal = {{12{id_inst[31]}}, id_inst[19:12], id_inst[20], id_inst[30:21], 1'b0};

   // Branching
   wire[`WORD_WIDTH-1:0] id_imm_b = {{20{id_inst[31]}}, id_inst[7], id_inst[30:25], id_inst[11:8], 1'b0};
   
   //Valid signals from lab3
   wire id_store_valid = (id_funct3 < 3'b011);
   wire id_load_valid = (id_funct3 != 3'b011 && id_funct3 != 3'b110 && id_funct3 != 3'b111);

   // Valid wire MUX logic
   //simplified logic from lab3
   wire id_rtype_valid =  ((id_funct7 == 7'b0000000) || (id_funct7 == 7'b0100000 && (id_funct3 == 3'b000 || id_funct3 == 3'b101)));
   wire id_itype_valid =  ((id_funct3[1:0] != 2'b01) || (id_funct7 == 7'b0000000) || (id_funct7 == 7'b0100000 && id_funct3 == 3'b101));

   //branching validity
   wire id_branch_valid = !(id_funct3 == 3'b010 && id_funct3 == 3'b011);


   //
   // Invalid operations

   wire id_invalid_op = !(id_is_rtype && id_rtype_valid || id_is_itype && id_itype_valid || id_is_store && id_store_valid || id_is_load && id_load_valid 
                        || id_is_lui || id_is_auipc || id_is_jal || id_is_jalr || id_is_branch && id_branch_valid);
   
   wire id_fault = id_valid && id_invalid_op;

   wire id_reg_write = (id_is_rtype || id_is_itype || id_is_load || id_is_auipc || id_is_lui || id_is_jal || id_is_jalr);
   wire id_use_imm = id_is_itype;
   wire id_mem_write = id_is_store;
   wire id_mem_read = id_is_load;

   // branches read both registers
   // this hooks branches into the existing forwarding and load-use logic
   wire id_use_rs1 = id_is_itype || id_is_load || id_is_store || id_is_rtype || id_is_jalr || id_is_branch; // jalr for milestone b
   wire id_use_rs2 = id_is_rtype || id_is_store || id_is_branch;  //  branching for milestone b



   // // Baseline decode supports R-type ADD/SUB and NOP (addi x0, x0, 0 = 32'h00000013)
   // // TODO: Extend decode and fault detection to full RV32I + alignment checks
   // wire id_is_r_addsub = (id_opcode == `OPCODE_COMPUTE) && (id_funct3 == `FUNC_ADD) &&
   //                       ((id_funct7 == `AUX_FUNC_ADD) || (id_funct7 == `AUX_FUNC_SUB));
   // wire id_is_nop      = (id_inst == `NOP_INST);
   // wire id_reg_write   = id_is_r_addsub;
   // wire id_use_imm     = id_is_nop;

   // -----------------------------------
   // ID/EX Pipeline Register
   // -----------------------------------
   wire                   ex_valid;
   wire [`WORD_WIDTH-1:0] ex_pc, ex_rdata1, ex_rdata2, ex_imm_i;
   wire [6:0]             ex_opcode;
   wire [4:0]             ex_rd;
   wire [2:0]             ex_funct3;
   wire [6:0]             ex_funct7;
   wire                   ex_reg_write, ex_use_imm;
   //added, used by EX for various logic & controlling, both inputs & outputs (temp mem vars)
   wire [`WORD_WIDTH-1:0] ex_imm_s;       //store address
   wire [`WORD_WIDTH-1:0] ex_imm_u;       //lui/auipc
   wire [`WORD_WIDTH-1:0] ex_imm_jal;
   wire [`WORD_WIDTH-1:0] ex_imm_b;
   wire                   ex_is_rtype;    //aluAux gating
   wire                   ex_is_lui;      //res select
   wire                   ex_is_auipc;    //res select
   wire                   ex_is_jal;
   wire                   ex_is_jalr;
   wire                   ex_is_branch;
   wire                   ex_mem_read;    //addy select, milestone B needs this for load-use hazard??
   wire                   ex_mem_write;   //addy select, carried onto mem
   wire                   ex_fault;       //carried to WB for halt
   wire [4:0]             ex_rs1;         // forwarding
   wire [4:0]             ex_rs2;
   wire                   ex_use_rs1;
   wire                   ex_use_rs2;


   PipeReg #(.width(1 + 32 + 32 + 32 + 32 + 7 + 5 + 3 + 7 + 2 + 32 + 32 + 6 + 12 + 2 + 32 + 32 + 1), .init(300'd0)) ID_EX (
      .Din({id_valid, id_pc, id_rdata1, id_rdata2, id_imm_i, id_opcode, id_rd, id_funct3, id_funct7,
            id_reg_write, id_use_imm, id_imm_s, id_imm_u, id_imm_jal, id_imm_b, id_is_rtype, id_is_lui, id_is_auipc, id_is_jal, id_is_jalr, id_is_branch, id_mem_read, 
            id_mem_write, id_fault, id_rs1, id_rs2, id_use_rs1, id_use_rs2}),
      .Qout({ex_valid, ex_pc, ex_rdata1, ex_rdata2, ex_imm_i, ex_opcode, ex_rd, ex_funct3, ex_funct7,
             ex_reg_write, ex_use_imm, ex_imm_s, ex_imm_u, ex_imm_jal, ex_imm_b, ex_is_rtype, ex_is_lui, ex_is_auipc, ex_is_jal, ex_is_jalr,ex_is_branch, ex_mem_read, 
             ex_mem_write, ex_fault, ex_rs1, ex_rs2, ex_use_rs1, ex_use_rs2}),
      .WE(~stall_ex),
      .Squash(squash_id_ex),
      .CLK(clk),
      .RST(rst)
   );

   // -----------------------------------------------------------------------
   // Stage 3: Execute (EX)
   // -----------------------------------------------------------------------
   // TODO: Add EX/MEM and MEM/WB forwarding muxes for ex_opA and ex_opB
   
   wire [`WORD_WIDTH-1:0] ex_opA      = mem_fwd1? mem_result: 
                                        wb_fwd1?  wb_rf_wdata: ex_rdata1;
   wire [`WORD_WIDTH-1:0] ex_opB      = ex_use_imm ? ex_imm_i : 
                                        mem_fwd2?    mem_result : 
                                        wb_fwd2?     wb_rf_wdata: ex_rdata2;
   wire [6:0]             ex_aux_func = (ex_is_rtype || ex_funct3 == 3'b101) ? ex_funct7 : 7'b0;
   wire [`WORD_WIDTH-1:0] ex_alu_out;
   wire [`WORD_WIDTH-1:0] ex_addr;     //address for loads and stores
   wire [`WORD_WIDTH-1:0] ex_result;
   wire [`WORD_WIDTH-1:0] ex_store_data = ex_opB;

   // Address for loads and stores, if its mem_write high its a store else load
   assign ex_addr = ex_opA + (ex_mem_write ? ex_imm_s : ex_imm_i);
   assign ex_result = (ex_mem_read || ex_mem_write) ? ex_addr :
                                        ex_is_lui   ? ex_imm_u :
                                        ex_is_auipc ? ex_pc + ex_imm_u :
                                        ex_is_jalr  ? ex_pc + 32'd4:
                                        ex_is_jal   ? ex_pc + 32'd4: // should I forward pc_plus_4?
                                        ex_alu_out;
   
   //Jumps
   wire [`WORD_WIDTH-1:0] ex_pc_jal = ex_pc + ex_imm_jal;
   wire ex_jal_valid = ex_is_jal && ex_valid;
   wire ex_jal_misaligned = ex_jal_valid && (ex_pc_jal[1:0] != 2'b00);

   wire [`WORD_WIDTH-1:0] ex_jalr_sum = ex_imm_i + ex_opA;
   wire [`WORD_WIDTH-1:0] ex_pc_jalr = {ex_jalr_sum[31:1], 1'b0};
   wire ex_jalr_valid = ex_is_jalr && ex_valid;
   wire ex_jalr_misaligned = ex_jalr_valid && (ex_pc_jalr[1:0] != 2'b00);

   //branches
   //branching condition chain logic taken from lab 3
   wire [`WORD_WIDTH-1:0] ex_pc_branch = ex_pc + ex_imm_b;
   wire ex_branch_taken = (ex_valid && ex_is_branch) && ((ex_funct3 == 3'b000) ? (ex_opA == ex_opB):
                                                         (ex_funct3 == 3'b001) ? (ex_opA != ex_opB):
                                                         (ex_funct3 == 3'b100) ? ($signed(ex_opA) < $signed(ex_opB)) :
                                                         (ex_funct3 == 3'b101) ? ($signed(ex_opA) >= $signed(ex_opB)) :
                                                         (ex_funct3 == 3'b110) ? (ex_opA < ex_opB) :
                                                         (ex_funct3 == 3'b111) ? (ex_opA >= ex_opB) :
                                                         1'b0);
   // only taken branches can fault
   wire ex_branch_misaligned = ex_branch_taken && ex_pc_branch[1:0] != 2'b00;
   wire ex_misaligned = ex_jal_misaligned || ex_jalr_misaligned || ex_branch_misaligned;

   wire ex_fault_any = ex_fault || ex_misaligned;

   ExecutionUnit EU (
      .out(ex_alu_out),
      .opA(ex_opA),
      .opB(ex_opB),
      .func(ex_funct3),
      .auxFunc(ex_aux_func)
   );

   // Load Use
   wire ex_load_use =  ex_valid && id_valid && ex_mem_read && ((id_use_rs1 && ex_rd == id_rs1) || 
                                                               (id_use_rs2 && ex_rd == id_rs2 && !id_is_store));

   // Forwarding
      // ex/mem -> ex
   wire mem_can_fwd = mem_valid && mem_reg_write && !mem_mem_read && mem_rd != `X0_REGISTER;
   wire mem_fwd1 = mem_can_fwd && ex_use_rs1 && (mem_rd == ex_rs1);
   wire mem_fwd2 = mem_can_fwd && ex_use_rs2 && (mem_rd == ex_rs2);

      // mem/wb -> ex
   wire wb_can_fwd = wb_rf_wen && wb_rd != `X0_REGISTER;
   wire wb_fwd1 = wb_can_fwd && ex_use_rs1 && (wb_rd == ex_rs1);
   wire wb_fwd2 = wb_can_fwd && ex_use_rs2 && (wb_rd == ex_rs2);


   // --------------------------------------------------------
   // EX/MEM Pipeline Register (MEM never stalls: WE is tied to 1'b1)
   // --------------------------------------------------------
   wire                   mem_valid;
   wire [`WORD_WIDTH-1:0] mem_pc, mem_store_data;
   wire [6:0]             mem_opcode;
   wire [4:0]             mem_rd;
   wire [2:0]             mem_funct3;
   wire [6:0]             mem_funct7;
   wire                   mem_reg_write;
   wire                   mem_mem_read;
   wire                   mem_mem_write;
   wire                   mem_fault;

   wire[4:0]              mem_rs2;
   //values passed along to 
   wire [`WORD_WIDTH-1:0] mem_result;

   PipeReg #(.width(1 + 32 + 32 + 32 + 7 + 5 + 3 + 7 + 1 + 3 + 5), .init(128'd0)) EX_MEM (
      .Din({ex_valid, ex_pc, ex_result, ex_store_data, ex_opcode, ex_rd, ex_funct3, ex_funct7, ex_reg_write, ex_mem_read, ex_mem_write, ex_fault_any, ex_rs2}),
      .Qout({mem_valid, mem_pc, mem_result, mem_store_data, mem_opcode, mem_rd, mem_funct3, mem_funct7, mem_reg_write, mem_mem_read, mem_mem_write, mem_fault, mem_rs2}),
      .WE(1'b1),
      .Squash(squash_ex_mem),
      .CLK(clk),
      .RST(rst)
   );

   // -----------------------------------------------------------------------
   // Stage 4: Memory (MEM)
   // -----------------------------------------------------------------------
   wire [`WORD_WIDTH-1:0] DataAddr  = mem_result;
   wire [`WORD_WIDTH-1:0] StoreData = wb_mem_fwd? wb_rf_wdata: mem_store_data;
   wire [`WORD_WIDTH-1:0] DataWord;
   wire [1:0]             MemSize   = mem_funct3[1:0];
   //same core logic as lab3, we either have a mem_read or write (load/store) 
   // then we check the last 2 bytes or byte based on mem size
   wire                   mem_misaligned = (mem_mem_read || mem_mem_write) &&
                                            (MemSize == `SIZE_WORD && DataAddr[1:0] != 2'b00 || MemSize == `SIZE_HWORD && DataAddr[0] != 1'b0);
   //write enable is high when mem is valid, we are writing (via store), not misaligned or faulted and no halting
   wire                   MemWrEn   = mem_valid && mem_mem_write && !mem_misaligned && !mem_fault && !halt;

   // Forwarding (mem/wb -> store data?)
   wire wb_mem_fwd = mem_valid && mem_mem_write && wb_rf_wen && wb_rd != `X0_REGISTER && (wb_rd == mem_rs2);

   // ------------------------------------------------------------
   // MEM/WB Pipeline Register (WB never stalls: WE is tied to 1'b1)
   // -------------------------------------------------------------
   wire                   wb_valid;
   wire [`WORD_WIDTH-1:0] wb_pc, wb_result;
   wire [6:0]             wb_opcode;
   wire [4:0]             wb_rd;
   wire [2:0]             wb_funct3;
   wire [6:0]             wb_funct7;
   wire                   wb_reg_write;
   //any fault wire
   wire                   mem_fault_any = (mem_fault || mem_misaligned);
   wire [`WORD_WIDTH-1:0] wb_data_word;
   wire                   wb_mem_read;
   wire                   wb_fault;

   PipeReg #(.width(1 + 32 + 32 + 7 + 5 + 3 + 7 + 1 + 34), .init(122'd0)) MEM_WB (
      .Din({mem_valid, mem_pc, mem_result, mem_opcode, mem_rd, mem_funct3, mem_funct7, mem_reg_write, mem_mem_read, mem_fault_any, DataWord}),
      .Qout({wb_valid, wb_pc, wb_result, wb_opcode, wb_rd, wb_funct3, wb_funct7, wb_reg_write, wb_mem_read, wb_fault, wb_data_word}),
      .WE(1'b1),
      .Squash(squash_mem_wb),
      .CLK(clk),
      .RST(rst)
   );

   // -----------------------------------------------------------------------
   // Stage 5: Writeback (WB) & Retirement
   // -----------------------------------------------------------------------

   // NOTE: Fault detection MUST be gated by wb_valid so reset/flushed bubbles
   //       (where wb_valid == 0 and wb_opcode == 7'b0000000) do not halt!
   assign                 halt = wb_valid && wb_fault;
   //load logic taken directly from lab3, wire names differ
   wire [`WORD_WIDTH-1:0] wb_data_load = (wb_funct3 == 3'b000) ? {{24{wb_data_word[7]}}, wb_data_word[7:0]} :
                                         (wb_funct3 == 3'b001) ? {{16{wb_data_word[15]}}, wb_data_word[15:0]} :
                                         (wb_funct3 == 3'b100) ? {24'b0,wb_data_word[7:0]} :
                                         (wb_funct3 == 3'b101) ? {16'b0, wb_data_word[15:0]} : wb_data_word;

   wire                   wb_rf_wen   = wb_valid && wb_reg_write && !halt;
   wire [4:0]             wb_rf_addr  = wb_rd;
   //if we need to read memory we load the data else we writeback immediately
   wire [`WORD_WIDTH-1:0] wb_rf_wdata = wb_mem_read ? wb_data_load : wb_result;

   // Required architectural state & retirement instances
   Mem MEM (
      .InstAddr(if_pc),
      .InstOut(if_inst),
      .DataAddr(DataAddr),
      .DataSize(MemSize),
      .DataIn(StoreData),
      .DataOut(DataWord),
      .WE(MemWrEn),
      .CLK(clk)
   );

   RegFile RF (
      .AddrA(id_rs1),
      .DataOutA(id_rdata1),
      .AddrB(id_rs2),
      .DataOutB(id_rdata2),
      .AddrW(wb_rf_addr),
      .DataInW(wb_rf_wdata),
      .WenW(wb_rf_wen),
      .CLK(clk)
   );

   Retire RETIRE (
      .Valid(wb_valid),
      .PC(wb_pc)
   );

endmodule // PipelinedCPU


//
// ALU from lab2
module ExecutionUnit(
		     output [31:0] out,
		     input [31:0]  opA,
		     input [31:0]  opB,
		     input [2:0]   func,
		     input [6:0]   auxFunc);

    //add
    wire [31:0] add = opA + opB;

    //subtract
    wire [31:0] sub = opA - opB;

    //shift amount: only the lower 5 bits of opB are used
    wire [4:0] shift = opB[4:0];

    //shift left logical (zero fills from right)
    wire [31:0] sll = opA << shift;

    //set less than, signed compare, result is 1 or 0
    wire [31:0] slt = {31'b0, $signed(opA) < $signed(opB)};

    //set less than unsigned, result is 1 or 0
    wire [31:0] sltu = {31'b0, opA < opB};

    //bitwise xor
    wire [31:0] xor1 = opA ^ opB;

    //shift right logical (zero fills from the left)
    wire [31:0] srl = opA >> shift;

    //shift right arithmetic (fills with the sign bit of opA)
    wire [31:0] sra = $signed(opA) >>> shift;

    //bitwise or
    wire [31:0] or1 = opA | opB;

    //bitwise and
    wire [31:0] and1 = opA & opB;



   //select the result by func; auxFunc[5] picks sub/add and sra/srl
   assign out = (func == 3'b000) ? (auxFunc[5] ? sub : add) :
                (func == 3'b001) ? sll :
                (func == 3'b010) ? slt :
                (func == 3'b011) ? sltu :
                (func == 3'b100) ? xor1 :
                (func == 3'b101) ? (auxFunc[5] ? sra : srl) :
                (func == 3'b110) ? or1 : and1;



endmodule // ExecutionUnit
