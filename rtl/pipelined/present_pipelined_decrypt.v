
`timescale 1ns/1ps

// PRESENT-80 sequential registered decryptor.
//
// Architecture:
//   Phase 1: Generate and store round keys K0 through K31.
//   Phase 2: Perform one inverse round per clock cycle.
//
// Note: This is a sequential round-based implementation, not a
// fully unrolled streaming pipeline.

module present_pipelined_decrypt(
    input wire clk,
    input wire rst_n,
    input wire start,
    input wire [79:0] key,
    input wire [63:0] ciphertext,
    output reg [63:0] plaintext,
    output reg done,
    output reg busy
);

    reg [79:0] kwork;
    reg [63:0] rk [0:31];
    reg [63:0] stage [0:31];

    reg [5:0] kg;
    reg [5:0] rd;
    reg active;

    integer i;

    // PRESENT substitution box.
    function [3:0] sb;
        input [3:0] x;
        begin
            case (x)
                4'h0: sb = 4'hC;
                4'h1: sb = 4'h5;
                4'h2: sb = 4'h6;
                4'h3: sb = 4'hB;
                4'h4: sb = 4'h9;
                4'h5: sb = 4'h0;
                4'h6: sb = 4'hA;
                4'h7: sb = 4'hD;
                4'h8: sb = 4'h3;
                4'h9: sb = 4'hE;
                4'hA: sb = 4'hF;
                4'hB: sb = 4'h8;
                4'hC: sb = 4'h4;
                4'hD: sb = 4'h7;
                4'hE: sb = 4'h1;
                4'hF: sb = 4'h2;
                default: sb = 4'h0;
            endcase
        end
    endfunction

    // Correct inverse PRESENT substitution box.
    function [3:0] isb;
        input [3:0] x;
        begin
            case (x)
                4'h0: isb = 4'h5;
                4'h1: isb = 4'hE;
                4'h2: isb = 4'hF;
                4'h3: isb = 4'h8;
                4'h4: isb = 4'hC;
                4'h5: isb = 4'h1;
                4'h6: isb = 4'h2;
                4'h7: isb = 4'hD;
                4'h8: isb = 4'hB;
                4'h9: isb = 4'h4;
                4'hA: isb = 4'h6;
                4'hB: isb = 4'h3;
                4'hC: isb = 4'h0;
                4'hD: isb = 4'h7;
                4'hE: isb = 4'h9;
                4'hF: isb = 4'hA;
                default: isb = 4'h0;
            endcase
        end
    endfunction

    // PRESENT-80 key schedule update.
    function [79:0] ku;
        input [79:0] a;
        input [4:0] c;

        reg [79:0] t;

        begin
            t = {a[18:0], a[79:19]};
            t[79:76] = sb(t[79:76]);
            t[19:15] = t[19:15] ^ c;
            ku = t;
        end
    endfunction

    // Inverse PRESENT permutation followed by inverse S-box.
    function [63:0] invround;
        input [63:0] a;

        integer j;
        reg [63:0] p;
        reg [63:0] s;

        begin
            for (j = 0; j < 63; j = j + 1)
                p[j] = a[(16*j) % 63];

            p[63] = a[63];

            for (j = 0; j < 16; j = j + 1)
                s[j*4 +: 4] = isb(p[j*4 +: 4]);

            invround = s;
        end
    endfunction

    wire [79:0] knext;

    assign knext = ku(kwork, kg[4:0]);

    always @(posedge clk) begin

        if (!rst_n) begin

            busy      <= 1'b0;
            done      <= 1'b0;
            plaintext <= 64'b0;
            active    <= 1'b0;

            kg        <= 6'd0;
            rd        <= 6'd0;
            kwork     <= 80'b0;

            for (i = 0; i < 32; i = i + 1) begin
                rk[i]    <= 64'b0;
                stage[i] <= 64'b0;
            end

        end else begin

            done <= 1'b0;

            // Accept a new transaction.
            if (!active && start) begin

                active <= 1'b1;
                busy   <= 1'b1;

                kwork <= key;
                rk[0] <= key[79:16];

                kg <= 6'd1;

            end

            // Phase 1: Generate K1 through K31.
            else if (active && kg <= 6'd31) begin

                kwork <= knext;
                rk[kg] <= knext[79:16];

                if (kg == 6'd31) begin

                    // Initial whitening with K31.
                    stage[31] <= ciphertext ^ knext[79:16];

                    rd <= 6'd31;
                    kg <= 6'd32;

                end else begin

                    kg <= kg + 1'b1;

                end

            end

            // Phase 2: Decrypt one round per clock.
            else if (active && kg == 6'd32) begin

                stage[rd - 1'b1] <=
                    invround(stage[rd]) ^ rk[rd - 1'b1];

                if (rd == 6'd1) begin

                    plaintext <=
                        invround(stage[1]) ^ rk[0];

                    done   <= 1'b1;
                    busy   <= 1'b0;
                    active <= 1'b0;
                    kg     <= 6'd0;

                end else begin

                    rd <= rd - 1'b1;

                end

            end

        end
    end

endmodule
