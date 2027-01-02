
module registers #(
    parameter int DATA_WIDTH = pio_config::DATA_WIDTH,
    parameter int PC_WIDTH   = pio_config::PC_WIDTH,
    parameter int GPIO_WIDTH = pio_config::GPIO_WIDTH,
    parameter int IRQ_COUNT  = pio_config::IRQ_COUNT
)(
    input logic clk,
    input logic rst_n,

    input logic x_we,
    input logic [DATA_WIDTH-1:0] x_wdata,
    output logic [DATA_WIDTH-1:0] x,

    input logic y_we,
    input logic [DATA_WIDTH-1:0] y_wdata,
    output logic [DATA_WIDTH-1:0] y,


    input logic isr_we,
    input logic [DATA_WIDTH-1:0] isr_wdata,
    input logic isr_shift_en,
    input logic isr_shift_left,
    input logic [DATA_WIDTH-1:0] isr_shift_data,
    input logic [$clog2(DATA_WIDTH+1)-1:0] isr_shift_count,
    output logic [DATA_WIDTH-1:0] isr,


    input logic osr_we,
    input logic [DATA_WIDTH-1:0] osr_wdata,
    input logic osr_shift_en,
    input logic osr_shift_left,
    input logic [$clog2(DATA_WIDTH+1)-1:0] osr_shift_count,
    output logic [DATA_WIDTH-1:0] osr,


    input logic pc_load,
    input logic [PC_WIDTH-1:0] pc_wdata,
    input logic pc_inc,
    output logic [PC_WIDTH-1:0] pc,


    input logic gpio_out_we,
    input logic [GPIO_WIDTH-1:0] gpio_out_wdata,
    output logic [GPIO_WIDTH-1:0] gpio_out,

    //gpio: 1 = output, 0 = input
    input logic gpio_dir_we,
    input logic [GPIO_WIDTH-1:0] gpio_dir_wdata,
    output logic [GPIO_WIDTH-1:0] gpio_dir,

    
    input logic [IRQ_COUNT-1:0] irq_set,
    input logic [IRQ_COUNT-1:0] irq_clear,
    output logic [IRQ_COUNT-1:0] irq_flags
);

    
    always_ff @(posedge clk or negedge rst_n) begin
        if (!rst_n) begin
            x         <= '0;
            y         <= '0;
            isr       <= '0;
            osr       <= '0;
            pc        <= '0;
            gpio_out  <= '0;
            gpio_dir  <= '0;
            irq_flags <= '0;
        end else begin
            if (x_we)
                x <= x_wdata;
            if (y_we)
                y <= y_wdata;
           
            if (isr_we)
                isr <= isr_wdata;
            else if (isr_shift_en && isr_shift_count != 0) begin
                if (isr_shift_left)
                    isr <= (isr << isr_shift_count) |
                           (isr_shift_data & ({DATA_WIDTH{1'b1}} >> (DATA_WIDTH-isr_shift_count)));
                else
                    isr <= (isr >> isr_shift_count) |
                           (isr_shift_data << (DATA_WIDTH-isr_shift_count));
            end
            
            if (osr_we)
                osr <= osr_wdata;
            else if (osr_shift_en && osr_shift_count != 0) begin
                if (osr_shift_left)
                    osr <= osr << osr_shift_count;
                else
                    osr <= osr >> osr_shift_count;
            end

            if (pc_load)
                pc <= pc_wdata;
            else if (pc_inc)
                pc <= pc + 1'b1;

            if (gpio_out_we)
                gpio_out <= gpio_out_wdata;

            if (gpio_dir_we)
                gpio_dir <= gpio_dir_wdata;

            irq_flags <= (irq_flags | irq_set) & (~irq_clear);
        end
    end

endmodule
