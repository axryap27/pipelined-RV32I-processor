// Template for Northwestern - CompEng 361 - Lab3 -- Version 1.1
// Groupname: Manash, Aarya (Group 11)
// NetIDs: org0708, lxk9828

// Some useful defines...please add your own
`define WORD_WIDTH 32
`define NUM_REGS 32
`define OPCODE_COMPUTE     7'b0110011
`define OPCODE_COMPUTE_IMM 7'b0010011
`define OPCODE_BRANCH      7'b1100011
`define OPCODE_LOAD        7'b0000011
`define OPCODE_STORE       7'b0100011 
`define OPCODE_LUI         7'b0110111
`define OPCODE_AUIPC       7'b0010111
`define OPCODE_JAL 7'b1101111
`define OPCODE_JALR 7'b1100111
`define FUNC_ADD      3'b000
`define AUX_FUNC_ADD  7'b0000000
`define AUX_FUNC_SUB  7'b0100000
`define SIZE_BYTE  2'b00
`define SIZE_HWORD 2'b01
`define SIZE_WORD  2'b10


module SingleCycleCPU(halt, clk, rst);
   output halt;
   input clk, rst;

   wire [`WORD_WIDTH-1:0] PC, InstWord; 
   wire [`WORD_WIDTH-1:0] DataAddr, StoreData, DataWord;
   wire [`WORD_WIDTH-1:0] ALUOut;
   wire [1:0]  MemSize;
   wire        MemWrEn;
   
   wire [4:0]  Rsrc1, Rsrc2, Rdst;
   wire [`WORD_WIDTH-1:0] Rdata1, Rdata2, RWrdata, ImmI;
   wire        RWrEn;

   wire [`WORD_WIDTH-1:0] NPC, PC_Plus_4;
   wire [6:0]  opcode;

   wire [6:0]  funct7;
   wire [2:0]  funct3;
   
   //
   // what type of instruction signal from defines
   // OPCODE based
   wire is_rtype = (opcode == `OPCODE_COMPUTE); 
   wire is_itype = (opcode == `OPCODE_COMPUTE_IMM); 
   wire is_branch = (opcode == `OPCODE_BRANCH);
   wire is_store = (opcode == `OPCODE_STORE);
   wire is_load = (opcode == `OPCODE_LOAD);
   wire is_lui = (opcode == `OPCODE_LUI);
   wire is_auipc = (opcode == `OPCODE_AUIPC);
   wire is_jal = (opcode == `OPCODE_JAL);
   wire is_jalr = (opcode == `OPCODE_JALR);

   // validity wires
   wire rtype_valid;
   wire itype_valid;
   wire branch_valid;
   wire jalr_valid;

   wire invalid_op;

   //
   //R-type, I-type
   assign ImmI = {{20{InstWord[31]}}, InstWord[31:20]}; // sign extended
   wire [`WORD_WIDTH-1:0] aluB = is_itype ? ImmI : Rdata2; 
   wire [6:0] aluAux = (is_rtype || funct3 == 3'b101)? funct7 : 7'b0;

   //
   // Branching
   wire [`WORD_WIDTH-1:0] ImmB = {{20{InstWord[31]}},InstWord[7],InstWord[30:25],InstWord[11:8],1'b0};
   wire [`WORD_WIDTH-1:0] PC_Plus_ImmB = PC + ImmB;
   wire branch_taken = (funct3 == 3'b000) ? (Rdata1 == Rdata2):
                       (funct3 == 3'b001) ? (Rdata1 != Rdata2):
                       (funct3 == 3'b100) ? ($signed(Rdata1) < $signed(Rdata2)) :
                       (funct3 == 3'b101) ? ($signed(Rdata1) >= $signed(Rdata2)) :
                       (funct3 == 3'b110) ? (Rdata1 < Rdata2) :
                       (funct3 == 3'b111) ? (Rdata1 >= Rdata2) :
                       1'b0;

   //
   // Loads and Stores
   wire [`WORD_WIDTH-1:0] ImmS = {{20{InstWord[31]}}, InstWord[31:25], InstWord[11:7]};
   wire store_valid = (funct3 < 3'b011);
   wire load_valid = (funct3 != 3'b011 && funct3 != 3'b110 && funct3 != 3'b111);
   assign MemSize = funct3[1:0];
   assign DataAddr = Rdata1 + (is_store ? ImmS : ImmI);
   assign StoreData = Rdata2;

   
   //
   // alignment signals
   wire misaligned = (is_load || is_store) && 
                     ((MemSize == `SIZE_WORD && DataAddr[1:0] != 2'b00) || (MemSize == `SIZE_HWORD && DataAddr[0]));
   // Misaligned fetch is true if the next instruction is not byte aligned
   wire misaligned_fetch = (NPC[1:0] != 2'b00);

   //
   // LUI (Load Upper Immediate) & AUIPC (Add Upper Immediate to PC)
   wire[`WORD_WIDTH-1:0] ImmU = {InstWord[31:12],12'b0};

   // for auipc
   wire[`WORD_WIDTH-1:0] PC_Plus_ImmU = PC + ImmU;

   //
   // Jumps
   wire [`WORD_WIDTH-1:0] ImmJAL = {{12{InstWord[31]}}, InstWord[19:12], InstWord[20], InstWord[30:21],1'b0};
   wire [`WORD_WIDTH-1:0] PC_Plus_ImmJAL = PC + ImmJAL;

   // Jump targets and immediates
   wire [`WORD_WIDTH-1:0] ImmJALR = ImmI;
   wire [`WORD_WIDTH-1:0] JALR_Sum = Rdata1 + ImmJALR;
   wire [`WORD_WIDTH-1:0] RS1_Plus_ImmJALR = {JALR_Sum[31:1], 1'b0};


   //
   //Data Loading and Read/Write Data MUX 
   wire [`WORD_WIDTH-1:0] LoadData = (funct3 == 3'b000) ? {{24{DataWord[7]}}, DataWord[7:0]} :
                          (funct3 == 3'b001) ? {{16{DataWord[15]}}, DataWord[15:0]} :
                          (funct3 == 3'b100) ? {24'b0,DataWord[7:0]} :
                          (funct3 == 3'b101) ? {16'b0, DataWord[15:0]} :
                          DataWord;

   // Writeback data MUX
   // For load we write the loaded data
   // For LUI and AUPIC we writeback the immediate values / computed with PC value respectively
   // FOR JAL and JALR the writeback is PC+4 since we save that before jumping
   assign RWrdata = (is_load) ? LoadData : 
                    (is_lui) ? ImmU :
                    (is_auipc) ? PC_Plus_ImmU :
                    (is_jal || is_jalr) ? PC_Plus_4 :
                    ALUOut;


   // Valid wire MUX logic
   //simplified logic
   wire id_rtype_valid =  ((funct7 == 7'b0000000) || (funct7 == 7'b0100000 && (funct3 == 3'b000 || funct3 == 3'b101)));
   
   //full mapping for reference
   // (funct3 == 3'b000 && (funct7 == 7'b0000000 || funct7 == 7'b0100000)) ||  // add/sub
   //                (funct3 == 3'b001 && (funct7 == 7'b0000000)) ||                          // sll
   //                (funct3 == 3'b010 && (funct7 == 7'b0000000)) ||                          // slt
   //                (funct3 == 3'b011 && (funct7 == 7'b0000000)) ||                          // sltu
   //                (funct3 == 3'b100 && (funct7 == 7'b0000000)) ||                          // xor
   //                (funct3 == 3'b101 && (funct7 == 7'b0000000 || funct7 == 7'b0100000)) ||  // srl/sra
   //                (funct3 == 3'b110 && (funct7 == 7'b0000000)) ||                          // or
   //                (funct3 == 3'b111 && (funct7 == 7'b0000000));                            // and

   //simplified logic
   wire id_itype_valid =  ((funct3[1:0] != 2'b01) || (funct7 == 7'b0000000) || (funct7 == 7'b0100000 && funct3 == 3'b101));
   
   //full mapping
   // (funct3 == 3'b000) ||                                                    // addi
   //                (funct3 == 3'b010) ||                                                    // slti
   //                (funct3 == 3'b011) ||                                                    // sltiu
   //                (funct3 == 3'b100) ||                                                    // xori
   //                (funct3 == 3'b110) ||                                                    // ori
   //                (funct3 == 3'b111) ||                                                    // andi
   //                (funct3 == 3'b001 && funct7 == 7'b0000000) ||                            // slli
   //                (funct3 == 3'b101 && (funct7 == 7'b0000000 || funct7 == 7'b0100000));    // srli/srai

   //Branch validity and jump and link register
   assign branch_valid = !(funct3 == 3'b010 || funct3 == 3'b011);
   assign jalr_valid = (funct3 == 3'b000);

   //invalid opcode check
   assign invalid_op = !(is_rtype && rtype_valid || is_itype && itype_valid || is_branch && branch_valid || is_store && store_valid || is_load && load_valid 
                        || is_lui || is_auipc || is_jal || is_jalr && jalr_valid);
   assign halt = (invalid_op || misaligned || misaligned_fetch);
     
   //
   // System State 
   Mem   MEM(.InstAddr(PC), .InstOut(InstWord), 
            .DataAddr(DataAddr), .DataSize(MemSize), .DataIn(StoreData), .DataOut(DataWord), .WE(MemWrEn), .CLK(clk));

   RegFile RF(.AddrA(Rsrc1), .DataOutA(Rdata1), 
	      .AddrB(Rsrc2), .DataOutB(Rdata2), 
	      .AddrW(Rdst), .DataInW(RWrdata), .WenW(RWrEn), .CLK(clk));

   Reg PC_REG(.Din(NPC), .Qout(PC), .WE(1'b1), .CLK(clk), .RST(rst));

   //
   // Instruction Decode
   assign opcode = InstWord[6:0];   
   assign Rdst = InstWord[11:7]; 
   assign Rsrc1 = InstWord[19:15]; 
   assign Rsrc2 = InstWord[24:20];
   assign funct3 = InstWord[14:12];  // R-Type, I-Type, S-Type
   assign funct7 = InstWord[31:25];  // R-Type

   //Memory Write Enable
   assign MemWrEn = (is_store && !halt);
   //Read/Write Enable
   assign RWrEn =   (is_rtype || is_itype || is_load || is_lui || is_auipc || is_jal || is_jalr) && (!halt);

   // Hardwired to support R-Type instructions -- please add muxes and other control signals
   ExecutionUnit EU(.out(ALUOut), .opA(Rdata1), .opB(aluB), .func(funct3), .auxFunc(aluAux));

   // Fetch Address Datapath
   assign PC_Plus_4 = PC + 4;
   assign NPC = (is_branch && branch_taken) ? PC_Plus_ImmB : 
                (is_jal) ? PC_Plus_ImmJAL : 
                (is_jalr) ? RS1_Plus_ImmJALR :
                PC_Plus_4;
   
endmodule // SingleCycleCPU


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

