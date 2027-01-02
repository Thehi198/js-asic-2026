
module pio_gpio #(
    parameter int GPIO_WIDTH = pio_config::GPIO_WIDTH
)(
    input logic clk,

    input logic [GPIO_WIDTH-1:0] gpio_in,
    output logic [GPIO_WIDTH-1:0] gpio_out,
    output logic [GPIO_WIDTH-1:0] gpio_oe,

    input logic [GPIO_WIDTH-1:0] pin_out,
    input logic [GPIO_WIDTH-1:0] pin_dir,

    output logic [GPIO_WIDTH-1:0] pin_in
);

    assign gpio_out = pin_out;
    assign gpio_oe  = pin_dir;

    always_ff @(posedge clk) begin
        pin_in <= gpio_in;
    end

endmodule

