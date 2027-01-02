package pio_config;
    
    //General Config
    localparam int DATA_WIDTH = 16;
    localparam int INSTR_WIDTH = 16;
    
    localparam int PC_WIDTH = 8;
    localparam int FIFO_DEPTH = 4;
    localparam int GPIO_NUM = 8;
    localparam int SIDESET_NUM = 5;

    localparam int IRQ_COUNT = 8;


    //Instr Format - 16 bits, 4 bit instr, remaining 12 depends
    localparam int OPCODE_WIDTH = 4;
    localparam int PAYLOAD_WIDTH = 12;

    typedef enum logic [OPCODE_WIDTH-1:0] {
        NOP = 4'b0000,
        JMP = 4'b0001,
        WAIT = 4'b0010,
        IN = 4'b0011,
        OUT = 4'b0100,
        PUSH = 4'b0101,
        PULL = 4'b0110,
        MOV = 4'b0111,
        SET = 4'b1000,
        IRQ = 4'b1001
    } opcode_t

    typedef struct packed {
        opcode_t opcode;
        logic [PAYLAOD_WIDTH-1:0] payload;
    } instruction_t

    // registers
    typedef enum logic [2:0] {
        REG_X = 3'b000,
        REG_Y = 3'b001,
        ISR = 3'b010,
        OSR = 3'b011,
        PC = 3'b100,
        PINS = 3'b101,
        NULL = 3'b110
    } register_t

endpackage
