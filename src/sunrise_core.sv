module sunrise_core (
    input logic clk, rst, ibus_ready, dbus_ready,
    input logic [31:0] ibus_rdata, dbus_rdata,
    output logic ibus_req, dbus_req, dbus_we, 
    output logic [31:0] ibus_addr, dbus_addr, dbus_wdata,
    output logic [1:0] dbus_size
    
);

    //PC instantiation
    logic pc_write_enable, ID_EX_Branch_out, ID_EX_Jump_out, ID_EX_JALR_out, ID_EX_HALT_out;
    logic redirect, taken;

    logic stall_mem, fetch_hold;
    logic  out_valid;
    logic [31:0] out_instr, out_pc;
    logic [31:0] target;

    
    fetch_unit fetch_module (
        .clk(clk),
        .rst(rst),
        .redirect(redirect),
        .hold(fetch_hold),
        .ibus_ready(ibus_ready),
        .target(target),
        .ibus_rdata(ibus_rdata),
        .ibus_req(ibus_req),
        .out_valid(out_valid),
        .ibus_addr(ibus_addr),
        .out_instr(out_instr),
        .out_pc(out_pc)
    );

    //PC Adder Logic
    logic [31:0] EX_Mem_pc_out, Branch_Target, ID_EX_imm_out, ID_EX_pc_out;
    //logic branch_flush;


   // assign branch_flush = ID_EX_Branch_out && ALU_Zero_Flag;

    assign redirect = (ID_EX_Jump_out | (ID_EX_Branch_out & taken) | ID_EX_HALT_out) & ~stall_mem;



    //Branch Target Logic
    assign Branch_Target = ID_EX_pc_out + ID_EX_imm_out;

    //Instruction Memory (IM) instantiation

    //Output instruction from IM
    logic [31:0] instruction;

    assign instruction = out_valid ? out_instr : 32'b0;

    // InstructionMem im_module (
    //     .clk(clk),
    //     .pc(pc_new_out),
    //     .imem_write_enable(imem_write_enable),
    //     .imem_write_addr(imem_write_addr),
    //     .imem_write_data(imem_write_data),
    //     .instruction(instruction)
    // );
   
    //IF/ID Register instantiation
    logic IF_ID_write;
    logic [31:0] IF_ID_pc_out, IF_ID_instruction_out;

    IF_ID_Register if_id_module (
        .clk(clk),
        .rst(rst),
        .ID_IF_write(~fetch_hold),
        .flush(redirect),
        .pc_in(out_pc),
        .instruction_in(instruction),
        .pc_out(IF_ID_pc_out),
        .instruction_out(IF_ID_instruction_out)
    );

    //ImmGen Instantiation
    logic [31:0] ImmGen_imm_out;
    ImmGen immgen_module (
        .instruction(IF_ID_instruction_out),
        .imm(ImmGen_imm_out)
    );

    //Control Unit (CU) instantiation
    logic [1:0] Asel;
    logic ALUSrc, MemtoReg, RegWrite, MemRead, MemWrite, CU_Branch, Uses_rs2, Jump, JALR, Halt, Uses_rs1;
    logic [3:0] ALUOp;
    CU cu_module (
        .opcode(IF_ID_instruction_out[6:0]),    //Need to type cast as type opcode 
        .funct3(IF_ID_instruction_out[14:12]),
        .funct7(IF_ID_instruction_out[31:25]),
        .RegWrite(RegWrite),
        .MemtoReg(MemtoReg),
        .ALUSrc(ALUSrc),
        .MemRead(MemRead),
        .MemWrite(MemWrite),
        .Branch(CU_Branch),
        .Uses_rs2(Uses_rs2),
        .ALUOp(ALUOp),
        .ASel(Asel),
        .Jump(Jump),
        .JALR(JALR),
        .Halt(Halt),
        .Uses_rs1(Uses_rs1)
    );

    //Hazard Detection Unit (HDU) instantiation
    logic Hazard_Flush, ID_EX_MemRead_out;
    logic [4:0] ID_EX_rd_out;

    HDU hdu_module (
        .rs1(IF_ID_instruction_out[19:15]),
        .rs2(IF_ID_instruction_out[24:20]),
        .rd(ID_EX_rd_out), // This line might need adjustment if ID_EX_rd_out is not properly declared
        .MemRead(ID_EX_MemRead_out),
        .RS1_Use(Uses_rs1),
        .RS2_Use(Uses_rs2),
        .pc_write(pc_write_enable),
        .flush(Hazard_Flush),
        .IF_ID_write(IF_ID_write)
    );
    //End of Hazard Detection Unit (HDU) instantiation

    //Register File (RF) instantiation
    logic [31:0] RF_data1_out, RF_data2_out, RF_Write_Data;
    logic [4:0] MEM_WB_rd;
    logic MEM_WB_RegWrite_out;
    Register reg_module (
        .clk(clk),
        .rst(rst),
        .reg1(IF_ID_instruction_out[19:15]),
        .reg2(IF_ID_instruction_out[24:20]),
        .WriteReg(MEM_WB_rd),
        .WriteData(RF_Write_Data),
        .RegWrite(MEM_WB_RegWrite_out),
        .data1(RF_data1_out),
        .data2(RF_data2_out)
    );
    //End of Register File (RF) instantiation

    //ID/EX Register instantiation
    logic [3:0] ID_EX_ALUOp_out;
    logic [2:0] ID_EX_funct3;
    logic [31:0] ID_EX_data1_out, ID_EX_data2_out;
    logic [4:0] ID_EX_rs1_out, ID_EX_rs2_out;
    logic [1:0] ID_EX_ASel_out;
    logic ID_EX_RegWrite_out, ID_EX_ALUSrc_out, ID_EX_MemWrite_out, ID_EX_Uses_rs2_out, ID_EX_MemtoReg_out;

    ID_EX_Reg id_ex_module (
        .clk(clk),
        .rst(rst),
        .HDU_flush(Hazard_Flush),
        .Branch_flush(redirect),
        .hold(stall_mem),
        .pc_in(IF_ID_pc_out),
        .data1_in(RF_data1_out),
        .data2_in(RF_data2_out),
        .imm_in(ImmGen_imm_out),
        .rs1_in(IF_ID_instruction_out[19:15]),
        .rs2_in(IF_ID_instruction_out[24:20]),
        .rd_in(IF_ID_instruction_out[11:7]),
        .RegWrite_in(RegWrite),
        .MemtoReg_in(MemtoReg),
        .ALUSrc_in(ALUSrc),
        .MemRead_in(MemRead),
        .MemWrite_in(MemWrite),
        .Branch_in(CU_Branch),
        .Uses_rs2_in(Uses_rs2),
        .ALUOp_in(ALUOp),
        .funct3(IF_ID_instruction_out[14:12]),
        .ASel_in(Asel),
        .Jump(Jump),
        .JALR(JALR),
        .HALT(Halt),
        .ALUOp_out(ID_EX_ALUOp_out),
        .pc_out(ID_EX_pc_out),
        .data1_out(ID_EX_data1_out),
        .data2_out(ID_EX_data2_out),
        .imm_out(ID_EX_imm_out),
        .rs1_out(ID_EX_rs1_out),
        .rs2_out(ID_EX_rs2_out),
        .rd_out(ID_EX_rd_out),
        .RegWrite_out(ID_EX_RegWrite_out),
        .MemtoReg_out(ID_EX_MemtoReg_out),
        .ALUSrc_out(ID_EX_ALUSrc_out),
        .MemRead_out(ID_EX_MemRead_out),
        .MemWrite_out(ID_EX_MemWrite_out),
        .Branch_out(ID_EX_Branch_out),
        .Uses_rs2_out(ID_EX_Uses_rs2_out),
        .ASel_out(ID_EX_ASel_out),
        .funct3_out(ID_EX_funct3),
        .Jump_out(ID_EX_Jump_out),
        .JALR_out(ID_EX_JALR_out),
        .HALT_out(ID_EX_HALT_out)
    );
    //End of ID/EX Register instantiation

    //Forwarding Muxes and ALUSrc Mux instantiation
    logic [31:0] EX_Mem_Data, ALU_input1, Forwarding_Mux2_out, ALU_input2, Forwarding_Mux1_out, ex_result;
    logic [1:0] ForwardA, ForwardB;


    assign Forwarding_Mux1_out = (ForwardA == 2'b00) ? ID_EX_data1_out :
                        (ForwardA == 2'b01) ? RF_Write_Data :
                        (ForwardA == 2'b10) ? EX_Mem_Data : 32'b0;

    assign ALU_input1 = (ID_EX_ASel_out == 2'b00) ? Forwarding_Mux1_out :
                        (ID_EX_ASel_out == 2'b01) ? ID_EX_pc_out :
                        (ID_EX_ASel_out == 2'b10) ? 1'b0 : 32'b0;


    assign Forwarding_Mux2_out = (ForwardB == 2'b00) ? ID_EX_data2_out  :
                                 (ForwardB == 2'b01) ? RF_Write_Data  :
                                 (ForwardB == 2'b10) ? EX_Mem_Data  :   32'b0;

    assign ALU_input2 = (ID_EX_ALUSrc_out) ? ID_EX_imm_out    :   Forwarding_Mux2_out;

    //Branch Unit
    BranchUnit branch_unit_module (
        .reg1(Forwarding_Mux1_out),
        .reg2(Forwarding_Mux2_out),
        .funct3(ID_EX_funct3),
        .branch(taken)
    );

    //Forwarding Muxes and ImmMux Instatiation End 

    //ALU instantiation 
    
    logic [31:0] ALU_result;

    ALU_design alu_module (
        .alu_Op(ID_EX_ALUOp_out),
        .reg1(ALU_input1),
        .reg2(ALU_input2),
        .alu_result(ALU_result)
    );

    assign ex_result = ID_EX_Jump_out ? (ID_EX_pc_out + 4) : ALU_result;

    assign target = ID_EX_HALT_out ? ID_EX_pc_out : ID_EX_JALR_out ? {ALU_result[31:1], 1'b0} : Branch_Target;

    //ALU instantiation End

    //EX_Mem instantiation start 
    //NOTE: EX_MEM_Data, EX_MEM_Branch, EX_MEM_ALU_Zero, EX_MEM_pc_out, EX_Mem_Imm already declared above 
    logic [31:0] EX_Mem_data2_out;
    logic [4:0] EX_Mem_rd_out;
    logic [2:0] EX_Mem_funct3;
    logic EX_Mem_RegWrite_out, EX_Mem_MemtoReg_out, EX_Mem_MemRead_out, EX_Mem_MemWrite_out;

    assign dbus_req   = EX_Mem_MemRead_out | EX_Mem_MemWrite_out;
    assign dbus_we    = EX_Mem_MemWrite_out;
    assign dbus_size  = EX_Mem_funct3[1:0];
    assign dbus_addr  = EX_Mem_Data;
    assign dbus_wdata = EX_Mem_data2_out;
    assign stall_mem  = dbus_req & ~dbus_ready;
    assign fetch_hold = ~pc_write_enable | stall_mem;

    EX_Mem_Reg ex_mem_module (
        .clk(clk),
        .rst(rst),
        .hold(stall_mem),
        .pc_in(ID_EX_pc_out),
        .ALU_result_in(ex_result),
        .data2_in(Forwarding_Mux2_out),
        .rd_in(ID_EX_rd_out),
        .funct3_in(ID_EX_funct3),
        .RegWrite_in(ID_EX_RegWrite_out),
        .MemtoReg_in(ID_EX_MemtoReg_out),
        .MemRead_in(ID_EX_MemRead_out),
        .MemWrite_in(ID_EX_MemWrite_out),
        .pc_out(EX_Mem_pc_out),
        .ALU_result_out(EX_Mem_Data),
        .data2_out(EX_Mem_data2_out),
        .rd_out(EX_Mem_rd_out),
        .RegWrite_out(EX_Mem_RegWrite_out),
        .MemtoReg_out(EX_Mem_MemtoReg_out),
        .MemRead_out(EX_Mem_MemRead_out),
        .MemWrite_out(EX_Mem_MemWrite_out),
        .funct3_out(EX_Mem_funct3)
    );

    //EX_Mem instantiation end

    //Forwarding Unit instantiation
    //NOTE: ForwardA, ForwardB already declared above
    
    FDU fdu_module (
        .ID_EX_rs1(ID_EX_rs1_out),
        .ID_EX_rs2(ID_EX_rs2_out),
        .EX_MEM_rd(EX_Mem_rd_out),
        .EX_MEM_RegWrite(EX_Mem_RegWrite_out),
        .MEM_WB_rd(MEM_WB_rd),
        .MEM_WB_RegWrite(MEM_WB_RegWrite_out),
        .ForwardA(ForwardA),
        .ForwardB(ForwardB)
    );

    //Forwarding Unit instantiation end

    //Data Memory (DM) instantiation
    // logic [31:0] DM_ReadData_out;

    // DataMem dm_module (
    //     .clk(clk),
    //     .MemWrite(EX_Mem_MemWrite_out),
    //     .MemRead(EX_Mem_MemRead_out),
    //     .size(EX_Mem_funct3[1:0]),
    //     .WriteData(EX_Mem_data2_out),
    //     .Address(EX_Mem_Data),
    //     .ReadData(DM_ReadData_out)
    // );

    logic [31:0] LSU_Data_out;

    LSU lsu_module (
        .funct3(EX_Mem_funct3),
        .rdata(dbus_rdata),
        .load_data(LSU_Data_out)
    );

        
    //Data Memory (DM) instantiation end

    //Mem_WB Register instantiation
    //Note : MEM_WB_rd, MEM_WB_RegWrite_out already declared above
    logic [31:0] MEM_WB_pc_out, MEM_WB_ReadData_out, MEM_WB_ALU_result_out;
    logic [4:0] MEM_WB_rd_out;
    logic MEM_WB_MemtoReg_out;

    Mem_WB_Reg mem_wb_module (
        .clk(clk),
        .rst(rst),
        .hold(stall_mem),
        .pc_in(EX_Mem_pc_out),
        .ReadData_in(LSU_Data_out),
        .ALU_result_in(EX_Mem_Data),
        .rd_in(EX_Mem_rd_out),
        .RegWrite_in(EX_Mem_RegWrite_out),
        .MemtoReg_in(EX_Mem_MemtoReg_out),
        .pc_out(MEM_WB_pc_out),
        .ReadData_out(MEM_WB_ReadData_out),
        .ALU_result_out(MEM_WB_ALU_result_out),
        .rd_out(MEM_WB_rd),
        .RegWrite_out(MEM_WB_RegWrite_out),
        .MemtoReg_out(MEM_WB_MemtoReg_out)
    );

    //Mem_WB Register instantiation end
    assign RF_Write_Data = (MEM_WB_MemtoReg_out) ? MEM_WB_ReadData_out  :   MEM_WB_ALU_result_out;

    // assign pc_out = pc_new_out;
    // assign alu_result_out = ALU_result;
    // assign writeback_data_out = RF_Write_Data;


endmodule