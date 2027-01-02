
module top #(
    parameter int DATA_WIDTH = pio_config::DATA_WIDTH,
    parameter int INSTR_WIDTH = pio_config::INSTR_WIDTH,
    parameter int PC_WIDTH = pio_config::PC_WIDTH,
    parameter int GPIO_WIDTH = pio_config::GPIO_WIDTH,
    parameter int FIFO_DEPTH = pio_config::FIFO_DEPTH,
    parameter int IRQ_COUNT = pio_config::IRQ_COUNT
)(
    input logic clk,
    input logic rst_n,

    input logic enable,
    input logic [PC_WIDTH-1:0] pc_start,

    input logic imem_we,
    input logic [PC_WIDTH-1:0] imem_addr,
    input logic [INSTR_WIDTH-1:0] imem_wdata,

    input logic tx_wr_en,
    input logic [DATA_WIDTH-1:0] tx_wr_data,
    output logic tx_full,

    input logic rx_rd_en,
    output logic [DATA_WIDTH-1:0] rx_rd_data,
    output logic rx_empty,

    input logic [GPIO_WIDTH-1:0] gpio_in,
    output logic [GPIO_WIDTH-1:0] gpio_out,
    output logic [GPIO_WIDTH-1:0] gpio_oe,

    output logic irq,
    output logic busy,
    output logic stall,
    output logic error
);


    logic [INSTR_WIDTH-1:0] instruction;
    logic [PC_WIDTH-1:0] pc;

    pio_config::opcode_t opcode;
    logic [pio_config::PAYLOAD_WIDTH-1:0] payload;
    logic instruction_valid;

    i_mem #(
        .INSTR_WIDTH(INSTR_WIDTH),
        .PC_WIDTH(PC_WIDTH),
        .DEPTH(1 << PC_WIDTH)
    ) imem (
        .clk(clk),
        .rst_n(rst_n),
        .write_en(imem_we),
        .write_addr(imem_addr),
        .write_data(imem_wdata),
        .read_addr(pc),
        .instruction(instruction)
    );

    decoder decoder (
        .instruction(instruction),
        .opcode(opcode),
        .payload(payload),
        .valid(instruction_valid)
    );

    logic [DATA_WIDTH-1:0] x, y, isr, osr;

    logic x_we, y_we;
    logic [DATA_WIDTH-1:0] x_wdata, y_wdata;

    logic isr_we, osr_we;
    logic [DATA_WIDTH-1:0] isr_wdata, osr_wdata;

    logic isr_shift_en, isr_shift_left;
    logic [DATA_WIDTH-1:0] isr_shift_data;
    logic [$clog2(DATA_WIDTH+1)-1:0] isr_shift_count;

    logic osr_shift_en, osr_shift_left;
    logic [$clog2(DATA_WIDTH+1)-1:0] osr_shift_count;

    logic pc_load, pc_inc;
    logic [PC_WIDTH-1:0] pc_wdata;

    logic gpio_out_we, gpio_dir_we;
    logic [GPIO_WIDTH-1:0] gpio_out_wdata;
    logic [GPIO_WIDTH-1:0] gpio_dir_wdata;

    logic [IRQ_COUNT-1:0] irq_set, irq_clear, irq_flags;

    registers #(
        .DATA_WIDTH(DATA_WIDTH),
        .PC_WIDTH(PC_WIDTH),
        .GPIO_WIDTH(GPIO_WIDTH),
        .IRQ_COUNT(IRQ_COUNT)
    ) registers (
        .clk(clk),
        .rst_n(rst_n),

        .x_we(x_we),
        .x_wdata(x_wdata),
        .x(x),

        .y_we(y_we),
        .y_wdata(y_wdata),
        .y(y),

        .isr_we(isr_we),
        .isr_wdata(isr_wdata),
        .isr_shift_en(isr_shift_en),
        .isr_shift_left(isr_shift_left),
        .isr_shift_data(isr_shift_data),
        .isr_shift_count(isr_shift_count),
        .isr(isr),

        .osr_we(osr_we),
        .osr_wdata(osr_wdata),
        .osr_shift_en(osr_shift_en),
        .osr_shift_left(osr_shift_left),
        .osr_shift_count(osr_shift_count),
        .osr(osr),

        .pc_load(pc_load),
        .pc_wdata(pc_wdata),
        .pc_inc(pc_inc),
        .pc(pc),

        .gpio_out_we(gpio_out_we),
        .gpio_out_wdata(gpio_out_wdata),
        .gpio_out(gpio_out),

        .gpio_dir_we(gpio_dir_we),
        .gpio_dir_wdata(gpio_dir_wdata),
        .gpio_dir(gpio_oe),

        .irq_set(irq_set),
        .irq_clear(irq_clear),
        .irq_flags(irq_flags)
    );

    
    logic tx_rd_en;
    logic [DATA_WIDTH-1:0] tx_rd_data;
    logic tx_empty;

    logic rx_wr_en;
    logic [DATA_WIDTH-1:0] rx_wr_data;
    logic rx_full;

    tx_fifo #(
        .DATA_WIDTH(DATA_WIDTH),
        .FIFO_DEPTH(FIFO_DEPTH)
    ) tx_fifo (
        .clk(clk),
        .rst_n(rst_n),
        .wr_en(tx_wr_en),
        .wr_data(tx_wr_data),
        .rd_en(tx_rd_en),
        .rd_data(tx_rd_data),
        .full(tx_full),
        .empty(tx_empty),
        .count()
    );

    rx_fifo #(
        .DATA_WIDTH(DATA_WIDTH),
        .FIFO_DEPTH(FIFO_DEPTH)
    ) rx_fifo (
        .clk(clk),
        .rst_n(rst_n),
        .wr_en(rx_wr_en),
        .wr_data(rx_wr_data),
        .rd_en(rx_rd_en),
        .rd_data(rx_rd_data),
        .full(rx_full),
        .empty(rx_empty),
        .count()
    );

    controller #(
        .DATA_WIDTH(DATA_WIDTH),
        .PC_WIDTH(PC_WIDTH),
        .GPIO_WIDTH(GPIO_WIDTH),
        .IRQ_COUNT(IRQ_COUNT)
    ) controller (
        .clk(clk),
        .rst_n(rst_n),
        .enable(enable),
        .pc_start(pc_start),

        .opcode(opcode),
        .payload(payload),
        .instruction_valid(instruction_valid),

        .x(x),
        .y(y),
        .isr(isr),
        .osr(osr),
        .pc(pc),

        .gpio_in(gpio_in),
        .irq_flags(irq_flags),

        .tx_data(tx_rd_data),
        .tx_empty(tx_empty),
        .tx_rd_en(tx_rd_en),

        .rx_full(rx_full),
        .rx_wr_en(rx_wr_en),
        .rx_wr_data(rx_wr_data),

        .x_we(x_we),
        .x_wdata(x_wdata),
        .y_we(y_we),
        .y_wdata(y_wdata),

        .isr_we(isr_we),
        .isr_wdata(isr_wdata),
        .isr_shift_en(isr_shift_en),
        .isr_shift_left(isr_shift_left),
        .isr_shift_data(isr_shift_data),
        .isr_shift_count(isr_shift_count),

        .osr_we(osr_we),
        .osr_wdata(osr_wdata),
        .osr_shift_en(osr_shift_en),
        .osr_shift_left(osr_shift_left),
        .osr_shift_count(osr_shift_count),

        .pc_load(pc_load),
        .pc_wdata(pc_wdata),
        .pc_inc(pc_inc),

        .gpio_out_we(gpio_out_we),
        .gpio_out_wdata(gpio_out_wdata),
        .gpio_dir_we(gpio_dir_we),
        .gpio_dir_wdata(gpio_dir_wdata),

        .irq_set(irq_set),
        .irq_clear(irq_clear),

        .busy(busy),
        .stall(stall),
        .error(error)
    );

    assign irq = |irq_flags;

endmodule

