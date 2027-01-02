module decoder #(
    parameter int OPCODE_WIDTH  = pio_config::OPCODE_WIDTH,
    parameter int PAYLOAD_WIDTH = pio_config::PAYLOAD_WIDTH,
    parameter int INSTR_WIDTH = OPCODE_WIDTH + PAYLOAD_WIDTH
)(
    input logic [INSTR_WIDTH-1:0] instruction,

    output pio_config::pio_opcode_t opcode,
    output logic [PAYLOAD_WIDTH-1:0] payload,

    output logic valid
);

    always_comb begin
        opcode  = pio_config::opcode_t'(instruction[INSTR_WIDTH-1:PAYLOAD_WIDTH]);
        payload = instruction[PAYLOAD_WIDTH-1:0];

        // Check whether is currently defined, imm val stuff/alu for future instr would go here
        valid = 1'b1;

        case (opcode)
            pio_config::OP_NOP,
            pio_config::OP_JMP,
            pio_config::OP_WAIT,
            pio_config::OP_IN,
            pio_config::OP_OUT,
            pio_config::OP_PUSH,
            pio_config::OP_PULL,
            pio_config::OP_MOV,
            pio_config::OP_SET,
            pio_config::OP_IRQ: ;
            
            default: valid = 1'b0;
        endcase
    end

endmodule

