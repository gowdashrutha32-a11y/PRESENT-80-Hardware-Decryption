module present_pipelined_top(
 input wire clk, rst_n, start,
 input wire [79:0] key, input wire [63:0] ciphertext,
 output wire [63:0] plaintext, output wire done, busy
);
 present_pipelined_decrypt u_core(.clk(clk),.rst_n(rst_n),.start(start),
 .key(key),.ciphertext(ciphertext),.plaintext(plaintext),.done(done),.busy(busy));
endmodule
