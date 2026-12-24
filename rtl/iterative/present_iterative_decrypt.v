
`timescale 1ns/1ps

module present_iterative_decrypt(
    input wire clk,
    input wire rst_n,
    input wire start,
    input wire [79:0] key,
    input wire [63:0] ciphertext,
    output reg [63:0] plaintext,
    output reg done,
    output reg busy
);

    localparam IDLE   = 2'd0;
    localparam KEYGEN = 2'd1;
    localparam DECRYPT = 2'd2;

    reg [1:0] state;

    reg [79:0] key_work;
    reg [63:0] round_keys [0:31];

    reg [5:0] key_count;
    reg [5:0] round_count;

    reg [63:0] data_work;

    integer n;

    // ------------------------------------------------
    // PRESENT S-box
    // ------------------------------------------------

    function [3:0] sbox;
        input [3:0] x;
        begin
            case (x)
                4'h0: sbox = 4'hC;
                4'h1: sbox = 4'h5;
                4'h2: sbox = 4'h6;
                4'h3: sbox = 4'hB;
                4'h4: sbox = 4'h9;
                4'h5: sbox = 4'h0;
                4'h6: sbox = 4'hA;
                4'h7: sbox = 4'hD;
                4'h8: sbox = 4'h3;
                4'h9: sbox = 4'hE;
                4'hA: sbox = 4'hF;
                4'hB: sbox = 4'h8;
                4'hC: sbox = 4'h4;
                4'hD: sbox = 4'h7;
                4'hE: sbox = 4'h1;
                4'hF: sbox = 4'h2;
                default: sbox = 4'h0;
            endcase
        end
    endfunction

    // ------------------------------------------------
    // Correct inverse PRESENT S-box
    // ------------------------------------------------

    function [3:0] inv_sbox;
        input [3:0] x;
        begin
            case (x)
                4'h0: inv_sbox = 4'h5;
                4'h1: inv_sbox = 4'hE;
                4'h2: inv_sbox = 4'hF;
                4'h3: inv_sbox = 4'h8;
                4'h4: inv_sbox = 4'hC;
                4'h5: inv_sbox = 4'h1;
                4'h6: inv_sbox = 4'h2;
                4'h7: inv_sbox = 4'hD;
                4'h8: inv_sbox = 4'hB;
                4'h9: inv_sbox = 4'h4;
                4'hA: inv_sbox = 4'h6;
                4'hB: inv_sbox = 4'h3;
                4'hC: inv_sbox = 4'h0;
                4'hD: inv_sbox = 4'h7;
                4'hE: inv_sbox = 4'h9;
                4'hF: inv_sbox = 4'hA;
                default: inv_sbox = 4'h0;
            endcase
        end
    endfunction

    // ------------------------------------------------
    // PRESENT-80 key update
    // ------------------------------------------------

    function [79:0] key_update;
        input [79:0] kin;
        input [4:0] rc;

        reg [79:0] k;

        begin
            // Rotate key left by 61 bits
            k = {kin[18:0], kin[79:19]};

            // Apply S-box to the most significant nibble
            k[79:76] = sbox(k[79:76]);

            // XOR round counter into bits 19:15
            k[19:15] = k[19:15] ^ rc;

            key_update = k;
        end
    endfunction

    // ------------------------------------------------
    // Inverse S-box layer
    // ------------------------------------------------

    function [63:0] inv_sbox_layer;
        input [63:0] x;

        integer j;

        begin
            for (j = 0; j < 16; j = j + 1)
                inv_sbox_layer[j*4 +: 4] =
                    inv_sbox(x[j*4 +: 4]);
        end
    endfunction

    // ------------------------------------------------
    // Inverse PRESENT permutation
    // ------------------------------------------------

    function [63:0] inv_player;
        input [63:0] x;

        integer j;

        begin
            for (j = 0; j < 63; j = j + 1)
                inv_player[j] = x[(16*j) % 63];

            inv_player[63] = x[63];
        end
    endfunction

    // Combinational next round key
    wire [79:0] key_next;

    assign key_next = key_update(key_work, key_count[4:0]);

    // ------------------------------------------------
    // Main sequential controller
    // ------------------------------------------------

    always @(posedge clk) begin

        if (!rst_n) begin

            state       <= IDLE;
            key_work    <= 80'd0;
            key_count   <= 6'd0;
            round_count <= 6'd0;

            data_work   <= 64'd0;
            plaintext   <= 64'd0;

            done        <= 1'b0;
            busy        <= 1'b0;

            for (n = 0; n < 32; n = n + 1)
                round_keys[n] <= 64'd0;

        end else begin

            done <= 1'b0;

            case (state)

                // ------------------------------------
                // IDLE
                // ------------------------------------

                IDLE: begin

                    busy <= 1'b0;

                    if (start) begin

                        key_work <= key;

                        // Initial key K0
                        round_keys[0] <= key[79:16];

                        key_count <= 6'd1;

                        busy <= 1'b1;

                        state <= KEYGEN;

                    end
                end

                // ------------------------------------
                // Generate K1 through K31
                // ------------------------------------

                KEYGEN: begin

                    key_work <= key_next;

                    round_keys[key_count] <= key_next[79:16];

                    if (key_count == 6'd31) begin

                        // Initial AddRoundKey with K31
                        data_work <= ciphertext ^ key_next[79:16];

                        round_count <= 6'd31;

                        state <= DECRYPT;

                    end else begin

                        key_count <= key_count + 1'b1;

                    end
                end

                // ------------------------------------
                // PRESENT inverse rounds
                // ------------------------------------

                DECRYPT: begin

                    if (round_count == 6'd1) begin

                        plaintext <=
                            inv_sbox_layer(
                                inv_player(data_work)
                            ) ^ round_keys[0];

                        done <= 1'b1;
                        busy <= 1'b0;

                        state <= IDLE;

                    end else begin

                        data_work <=
                            inv_sbox_layer(
                                inv_player(data_work)
                            ) ^ round_keys[round_count - 1'b1];

                        round_count <= round_count - 1'b1;

                    end

                end

                default: begin

                    state <= IDLE;
                    busy <= 1'b0;

                end

            endcase
        end
    end

endmodule
