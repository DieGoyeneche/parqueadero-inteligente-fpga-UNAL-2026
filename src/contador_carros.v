module contador_carros(
    input wire clk,rst_n,
    input wire entro,
    input wire salio,
    input wire [3:0] ocupado,
    output reg [2:0] adentro,
    output wire[2:0] libres,
    output wire[2:0] en_via
);

// cuantos cupos ocupados hay
wire [2:0] estacionados = ocupado [0] + ocupado [1] + 
            ocupado [2] + ocupado [3];

always @(posedge clk, negedge rst_n) begin
    if(!rst_n)
    adentro <= 3'd0;
    else begin
      if (entro && adentro < 3'd4)
        adentro <= adentro + 3'd1;
      else if (salio && adentro > 3'd0)
        adentro <= adentro - 3'd1;

      if (adentro < estacionados)
         adentro <= estacionados;
    end   
end
    assign libres = 3'd4 - adentro;

    assign en_via = (adentro > estacionados) ? (adentro - estacionados) : 3'd0;
endmodule