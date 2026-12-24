
`timescale 1ns/1ps

module tb_iterative_decrypt;

    reg clk = 0;
    reg rst_n = 0;
    reg start = 0;

    reg [79:0] key = 0;
    reg [63:0] ciphertext = 0;

    wire [63:0] plaintext;
    wire done;
    wire busy;

    integer test_count = 0;
    integer i;

    reg [79:0] random_key;
    reg [63:0] random_plaintext;

    reg finished = 0;

    present_iterative_decrypt dut (
        .clk(clk),
        .rst_n(rst_n),
        .start(start),
        .key(key),
        .ciphertext(ciphertext),
        .plaintext(plaintext),
        .done(done),
        .busy(busy)
    );

    always #5 clk = ~clk;


    // ---------------------------------------------------------
    // PRESENT S-BOX
    // ---------------------------------------------------------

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


    // ---------------------------------------------------------
    // INDEPENDENT PRESENT-80 ENCRYPTION REFERENCE MODEL
    //
    // Used to generate ciphertext for decryption tests.
    // This is testbench-only code and is not synthesized.
    // ---------------------------------------------------------

    function [63:0] present_encrypt;

        input [63:0] plain;
        input [79:0] user_key;

        reg [63:0] state;
        reg [63:0] permuted;
        reg [79:0] key_work;

        integer round_num;
        integer nibble;
        integer bit_index;

        begin

            state = plain;
            key_work = user_key;

            for (round_num = 1;
                 round_num <= 31;
                 round_num = round_num + 1) begin

                // Add round key
                state = state ^ key_work[79:16];

                // S-box layer
                for (nibble = 0;
                     nibble < 16;
                     nibble = nibble + 1) begin

                    state[nibble*4 +: 4] =
                        sbox(state[nibble*4 +: 4]);

                end

                // Permutation layer
                permuted = 64'b0;

                for (bit_index = 0;
                     bit_index < 63;
                     bit_index = bit_index + 1) begin

                    permuted[(16*bit_index)%63] =
                        state[bit_index];

                end

                permuted[63] = state[63];

                state = permuted;

                // PRESENT-80 key schedule
                key_work = {
                    key_work[18:0],
                    key_work[79:19]
                };

                key_work[79:76] =
                    sbox(key_work[79:76]);

                key_work[19:15] =
                    key_work[19:15] ^ round_num;

            end

            // Final whitening key
            present_encrypt = state ^ key_work[79:16];

        end

    endfunction


    // ---------------------------------------------------------
    // TEST TASK
    //
    // Encrypts the supplied plaintext using the reference model,
    // then asks the DUT to decrypt the resulting ciphertext.
    // ---------------------------------------------------------

    task run_vector;

        input [79:0] test_key;
        input [63:0] expected_plaintext;

        reg [63:0] expected_ciphertext;

        begin

            key = test_key;
            expected_ciphertext =
                present_encrypt(expected_plaintext, test_key);

            ciphertext = expected_ciphertext;

            @(negedge clk);
            start = 1'b1;

            @(negedge clk);
            start = 1'b0;

            wait (done === 1'b1);

            #1;

            $display("------------------------------------------");
            $display("TEST NUMBER : %0d", test_count + 1);
            $display("KEY         : %020h", key);
            $display("PLAINTEXT   : %016h", expected_plaintext);
            $display("CIPHERTEXT  : %016h", ciphertext);
            $display("DECRYPTED   : %016h", plaintext);

            if (plaintext !== expected_plaintext) begin

                $display("RESULT      : FAIL");

                $fatal(1,
                    "Mismatch in test %0d",
                    test_count + 1);

            end

            $display("RESULT      : PASS");

            test_count = test_count + 1;

            @(negedge clk);

        end

    endtask


    // ---------------------------------------------------------
    // MAIN TEST SEQUENCE
    // ---------------------------------------------------------

    initial begin

        $display("");
        $display("==========================================");
        $display(" PRESENT-80 ITERATIVE DECRYPTOR");
        $display(" EXTENDED FUNCTIONAL VERIFICATION");
        $display("==========================================");
        $display("");


        // Verify the reference model against the published KAT.
        if (present_encrypt(
                64'h0000000000000000,
                80'h00000000000000000000
            ) !== 64'h5579C1387B228445) begin

            $fatal(1,
                "REFERENCE MODEL FAILED KNOWN-ANSWER TEST");

        end

        $display("Reference encryption model: PASS");


        // Reset
        repeat (3) @(negedge clk);
        rst_n = 1'b1;

        @(negedge clk);


        // Test 1: Published PRESENT-80 known-answer vector
        $display("");
        $display("TEST 1: PUBLISHED KNOWN-ANSWER VECTOR");

        run_vector(
            80'h00000000000000000000,
            64'h0000000000000000
        );


        // Tests 2-17: Randomized round-trip verification
        $display("");
        $display("RUNNING 16 RANDOMIZED TESTS");


        for (i = 0; i < 16; i = i + 1) begin

            random_key = {$random, $random, $random};
            random_plaintext = {$random, $random};

            run_vector(
                random_key,
                random_plaintext
            );

        end


        // Final result
        $display("");
        $display("==========================================");
        $display(" VERIFICATION SUMMARY");
        $display("==========================================");

        $display("Total tests : %0d", test_count);

        if (test_count == 17) begin

            $display("FINAL RESULT: ALL TESTS PASSED");

            finished = 1'b1;

        end else begin

            $fatal(1,
                "Incorrect test count: %0d",
                test_count);

        end

        #20;
        $finish;

    end


    // ---------------------------------------------------------
    // GLOBAL SIMULATION TIMEOUT
    // ---------------------------------------------------------

    initial begin

        #100000;

        if (!finished)
            $fatal(1, "SIMULATION TIMEOUT");

    end

endmodule
