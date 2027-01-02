
module controller #(
    parameter int DATA_WIDTH    = pio_config::DATA_WIDTH,
    parameter int PC_WIDTH      = pio_config::PC_WIDTH,
    parameter int PAYLOAD_WIDTH = pio_config::PAYLOAD_WIDTH,
    parameter int GPIO_WIDTH    = pio_config::GPIO_WIDTH,
    parameter int IRQ_COUNT     = pio_config::IRQ_COUNT
)(
    input logic clk,
    input logic rst_n,
    input logic enable,

ration
    input logic shift_left,

    // instruction
    input pio_config::opcode_t opcode,
    input logic [PAYLOAD_WIDTH-1:0] payload,
    input logic valid,

    // registers
    input logic [DATA_WIDTH-1:0] x,
    input logic [DATA_WIDTH-1:0] y,
    input logic [DATA_WIDTH-1:0] isr,
    input logic [DATA_WIDTH-1:0] osr,

    output logic x_we,
    output logic [DATA_WIDTH-1:0] x_wdata,

    output logic y_we,
    output logic [DATA_WIDTH-1:0] y_wdata,

    output logic isr_we,
    output logic [DATA_WIDTH-1:0] isr_wdata,

    output logic osr_we,
    output logic [DATA_WIDTH-1:0] osr_wdata,

    output logic pc_inc,
    output logic pc_load,
    output logic [PC_WIDTH-1:0] pc_wdata,

    // gpios
    input logic [GPIO_WIDTH-1:0] gpio_in,
    input logic [GPIO_WIDTH-1:0] gpio_out_value,
    input logic [GPIO_WIDTH-1:0] gpio_dir_value,

    output logic gpio_out_we,
    output logic [GPIO_WIDTH-1:0] gpio_out_wdata,

    output logic gpio_dir_we,
    output logic [GPIO_WIDTH-1:0] gpio_dir_wdata,

    // fifos
    input logic tx_empty,
    input logic [DATA_WIDTH-1:0] tx_data,
    output logic tx_rd_en,

    
    input logic rx_full,
    output logic rx_wr_en,
    output logic [DATA_WIDTH-1:0] rx_wr_data,

    // irw
    input logic [IRQ_COUNT-1:0] irq_flags,
    output logic [IRQ_COUNT-1:0] irq_set,
    output logic [IRQ_COUNT-1:0] irq_clear,

    // status
    output logic busy,
    output logic stall,
    output logic error
);

    // JMP 
    localparam logic [3:0] JMP_ALWAYS     = 4'b0000;
    localparam logic [3:0] JMP_X_ZERO     = 4'b0001;
    localparam logic [3:0] JMP_X_NOT_ZERO = 4'b0010;
    localparam logic [3:0] JMP_Y_ZERO     = 4'b0100;
    localparam logic [3:0] JMP_Y_NOT_ZERO = 4'b0101;

    // SET 
    localparam logic [1:0] SET_X       = 2'b00;
    localparam logic [1:0] SET_Y       = 2'b01;
    localparam logic [1:0] SET_PINS    = 2'b10;
    localparam logic [1:0] SET_PINDIRS = 2'b11;

    // IN 
    localparam logic [2:0] IN_X    = 3'b000;
    localparam logic [2:0] IN_Y    = 3'b001;
    localparam logic [2:0] IN_PINS = 3'b010;
    localparam logic [2:0] IN_NULL = 3'b011;

    // OUT 
    localparam logic [2:0] OUT_X       = 3'b000;
    localparam logic [2:0] OUT_Y       = 3'b001;
    localparam logic [2:0] OUT_PINS    = 3'b010;
    localparam logic [2:0] OUT_PINDIRS = 3'b011;
    localparam logic [2:0] OUT_NULL    = 3'b100;

    // MOV 
    localparam logic [2:0] MOV_X       = 3'b000;
    localparam logic [2:0] MOV_Y       = 3'b001;
    localparam logic [2:0] MOV_ISR     = 3'b010;
    localparam logic [2:0] MOV_OSR     = 3'b011;
    localparam logic [2:0] MOV_PINS    = 3'b100;
    localparam logic [2:0] MOV_PINDIRS = 3'b101;
    localparam logic [2:0] MOV_NULL    = 3'b110;

    
    localparam logic [1:0] MOV_NONE    = 2'b00;
    localparam logic [1:0] MOV_INVERT  = 2'b01;
    localparam logic [1:0] MOV_REVERSE = 2'b10;

    // WAIT 
    localparam logic [2:0] WAIT_GPIO = 3'b000;
    localparam logic [2:0] WAIT_IRQ  = 3'b001;

    
    logic [3:0] jump_condition;
    logic [7:0] jump_target;

    logic [1:0] set_destination;
    logic [9:0] immediate;

    logic [2:0] source;
    logic [2:0] destination;
    logic [1:0] modifier;

    logic [4:0] bit_count;
    integer shift_count;

    logic [DATA_WIDTH-1:0] source_value;
    logic [DATA_WIDTH-1:0] result_value;
    logic [DATA_WIDTH-1:0] bit_mask;
    logic [DATA_WIDTH-1:0] out_bits;

    logic jump_taken;
    logic condition_met;
    logic bad_instruction;

    integer i;
    integer index;

    
    function automatic logic [DATA_WIDTH-1:0] reverse_bits(
        input logic [DATA_WIDTH-1:0] value
    );
        for (int j = 0; j < DATA_WIDTH; j++)
            reverse_bits[j] = value[DATA_WIDTH-1-j];
    endfunction

    
    always_comb begin

    
        pc_inc = 1'b0;
        pc_load = 1'b0;
        pc_wdata = '0;

        x_we = 1'b0;
        x_wdata = x;

        y_we = 1'b0;
        y_wdata = y;

        isr_we = 1'b0;
        isr_wdata = isr;

        osr_we = 1'b0;
        osr_wdata = osr;

        gpio_out_we = 1'b0;
        gpio_out_wdata = gpio_out_value;

        gpio_dir_we = 1'b0;
        gpio_dir_wdata = gpio_dir_value;

        tx_rd_en = 1'b0;

        rx_wr_en = 1'b0;
        rx_wr_data = isr;

        irq_set = '0;
        irq_clear = '0;

        stall = 1'b0;
        jump_taken = 1'b0;
        condition_met = 1'b0;
        bad_instruction = 1'b0;

        source_value = '0;
        result_value = '0;
        bit_mask = '0;
        out_bits = '0;

        shift_count = 0;
        bit_count = payload[8:4];

        jump_condition = payload[11:8];
        jump_target = payload[7:0];

        set_destination = payload[11:10];
        immediate = payload[9:0];

        source = payload[11:9];
        destination = payload[11:9];
        modifier = payload[5:4];

        index = 0;

        // Generate shift count and mask
        shift_count = (bit_count == 0) ? DATA_WIDTH : bit_count;

        for (i = 0; i < DATA_WIDTH; i++) begin
            if (i < shift_count)
                bit_mask[i] = 1'b1;
        end

        if (enable) begin

            if (!valid) begin
                bad_instruction = 1'b1;
            end else begin

                case (opcode)

                    pio_config::NOP: begin
                        pc_inc = 1'b1;
                    end

                    pio_config::JMP: begin

                        case (jump_condition)
                            JMP_ALWAYS:
                                jump_taken = 1'b1;

                            JMP_X_ZERO:
                                jump_taken = (x == 0);

                            JMP_X_NOT_ZERO:
                                jump_taken = (x != 0);

                            JMP_Y_ZERO:
                                jump_taken = (y == 0);

                            JMP_Y_NOT_ZERO:
                                jump_taken = (y != 0);

                            default:
                                bad_instruction = 1'b1;
                        endcase

                        if (jump_taken) begin
                            pc_load = 1'b1;
                            pc_wdata = jump_target;
                        end else if (!bad_instruction) begin
                            pc_inc = 1'b1;
                        end
                    end

                    pio_config::WAIT: begin

                        index = payload[7:0];

                        case (payload[10:8])

                            WAIT_GPIO: begin
                                if (index < GPIO_WIDTH)
                                    condition_met =
                                        (gpio_in[index] == payload[11]);
                                else
                                    bad_instruction = 1'b1;
                            end

                            WAIT_IRQ: begin
                                if (index < IRQ_COUNT)
                                    condition_met =
                                        (irq_flags[index] == payload[11]);
                                else
                                    bad_instruction = 1'b1;
                            end

                            default:
                                bad_instruction = 1'b1;

                        endcase

                        if (condition_met)
                            pc_inc = 1'b1;
                        else if (!bad_instruction)
                            stall = 1'b1;
                    end

                    pio_config::IN: begin

                        case (payload[11:9])

                            IN_X:
                                source_value = x;

                            IN_Y:
                                source_value = y;

                            IN_PINS:
                                source_value = DATA_WIDTH'(gpio_in);

                            IN_NULL:
                                source_value = '0;

                            default:
                                bad_instruction = 1'b1;

                        endcase

                        if (!bad_instruction) begin
                            if (shift_left) begin
                                result_value =
                                    (isr << shift_count) |
                                    (source_value & bit_mask);
                            end else begin
                                result_value =
                                    (isr >> shift_count) |
                                    ((source_value & bit_mask)
                                    << (DATA_WIDTH-shift_count));
                            end

                            isr_we = 1'b1;
                            isr_wdata = result_value;
                            pc_inc = 1'b1;
                        end
                    end

                    pio_config::OUT: begin

                        case (payload[11:9])

                            OUT_X:
                                source_value = x;

                            OUT_Y:
                                source_value = y;

                            OUT_PINS:
                                source_value = DATA_WIDTH'(gpio_out_value);

                            OUT_PINDIRS:
                                source_value = DATA_WIDTH'(gpio_dir_value);

                            OUT_NULL:
                                source_value = '0;

                            default:
                                bad_instruction = 1'b1;

                        endcase

                        if (!bad_instruction) begin

                            if (shift_left) begin
                                out_bits = osr >> (DATA_WIDTH-shift_count);
                                osr_wdata = osr << shift_count;
                            end else begin
                                out_bits = osr & bit_mask;
                                osr_wdata = osr >> shift_count;
                            end

                            osr_we = 1'b1;

                            case (payload[11:9])

                                OUT_X: begin
                                    x_we = 1'b1;
                                    x_wdata =
                                        (x & ~bit_mask) | out_bits;
                                end

                                OUT_Y: begin
                                    y_we = 1'b1;
                                    y_wdata =
                                        (y & ~bit_mask) | out_bits;
                                end

                                OUT_PINS: begin
                                    gpio_out_we = 1'b1;
                                    for (i = 0; i < GPIO_WIDTH; i++) begin
                                        if (i < shift_count)
                                            gpio_out_wdata[i] = out_bits[i];
                                    end
                                end

                                OUT_PINDIRS: begin
                                    gpio_dir_we = 1'b1;
                                    for (i = 0; i < GPIO_WIDTH; i++) begin
                                        if (i < shift_count)
                                            gpio_dir_wdata[i] = out_bits[i];
                                    end
                                end

                                OUT_NULL: begin
                                end

                                default: begin
                                end

                            endcase

                            pc_inc = 1'b1;
                        end
                    end

                    pio_config::PUSH: begin

                        if (rx_full && payload[11]) begin
                            stall = 1'b1;
                        end else begin

                            if (!rx_full) begin
                                rx_wr_en = 1'b1;
                                rx_wr_data = isr;
                                isr_we = 1'b1;
                                isr_wdata = '0;
                            end

                            pc_inc = 1'b1;
                        end
                    end

                    pio_config::PULL: begin

                        if (tx_empty && payload[11]) begin
                            stall = 1'b1;
                        end else begin

                            osr_we = 1'b1;

                            if (tx_empty) begin
                                osr_wdata = '0;
                            end else begin
                                osr_wdata = tx_data;
                                tx_rd_en = 1'b1;
                            end

                            pc_inc = 1'b1;
                        end
                    end

                    pio_config::MOV: begin

                        case (payload[8:6])

                            MOV_X:
                                source_value = x;

                            MOV_Y:
                                source_value = y;

                            MOV_ISR:
                                source_value = isr;

                            MOV_OSR:
                                source_value = osr;

                            MOV_PINS:
                                source_value = DATA_WIDTH'(gpio_in);

                            MOV_PINDIRS:
                                source_value = DATA_WIDTH'(gpio_dir_value);

                            MOV_NULL:
                                source_value = '0;

                            default:
                                bad_instruction = 1'b1;

                        endcase

                        case (payload[5:4])

                            MOV_NONE:
                                result_value = source_value;

                            MOV_INVERT:
                                result_value = ~source_value;

                            MOV_REVERSE:
                                result_value = reverse_bits(source_value);

                            default:
                                bad_instruction = 1'b1;

                        endcase

                        if (!bad_instruction) begin

                            case (payload[11:9])

                                MOV_X: begin
                                    x_we = 1'b1;
                                    x_wdata = result_value;
                                end

                                MOV_Y: begin
                                    y_we = 1'b1;
                                    y_wdata = result_value;
                                end

                                MOV_ISR: begin
                                    isr_we = 1'b1;
                                    isr_wdata = result_value;
                                end

                                MOV_OSR: begin
                                    osr_we = 1'b1;
                                    osr_wdata = result_value;
                                end

                                MOV_PINS: begin
                                    gpio_out_we = 1'b1;
                                    gpio_out_wdata =
                                        result_value[GPIO_WIDTH-1:0];
                                end

                                MOV_PINDIRS: begin
                                    gpio_dir_we = 1'b1;
                                    gpio_dir_wdata =
                                        result_value[GPIO_WIDTH-1:0];
                                end

                                MOV_NULL: begin
                                end

                                default:
                                    bad_instruction = 1'b1;

                            endcase

                            if (!bad_instruction)
                                pc_inc = 1'b1;
                        end
                    end

                    pio_config::SET: begin

                        case (set_destination)

                            SET_X: begin
                                x_we = 1'b1;
                                x_wdata = DATA_WIDTH'(immediate);
                            end

                            SET_Y: begin
                                y_we = 1'b1;
                                y_wdata = DATA_WIDTH'(immediate);
                            end

                            SET_PINS: begin
                                gpio_out_we = 1'b1;
                                gpio_out_wdata =
                                    immediate[GPIO_WIDTH-1:0];
                            end

                            SET_PINDIRS: begin
                                gpio_dir_we = 1'b1;
                                gpio_dir_wdata =
                                    immediate[GPIO_WIDTH-1:0];
                            end

                            default:
                                bad_instruction = 1'b1;

                        endcase

                        if (!bad_instruction)
                            pc_inc = 1'b1;
                    end

                    pio_config::IRQ: begin

                        index = payload[10:8];

                        if (index < IRQ_COUNT) begin

                            if (payload[11])
                                irq_clear[index] = 1'b1;
                            else
                                irq_set[index] = 1'b1;

                            pc_inc = 1'b1;

                        end else begin
                            bad_instruction = 1'b1;
                        end
                    end

                    default: begin
                        bad_instruction = 1'b1;
                    end

                endcase
            end
        end
    end

    // Sticky error flag
    always_ff @(posedge clk or negedge rst_n) begin
        if (!rst_n)
            error <= 1'b0;
        else if (enable && bad_instruction)
            error <= 1'b1;
    end

    assign busy = enable;

endmodule

