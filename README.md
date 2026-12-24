# PRESENT-80 Decryption Hardware — Vivado 2025.2

Target used for synthesis: Zynq-7000 XC7Z020CLG484-1. This is a synthesis target;
it does not imply that a physical ZC702 board is available.

## Contents
- `rtl/iterative/present_iterative_decrypt.v`: iterative decryption core.
- `rtl/pipelined/present_pipelined_decrypt.v`: second registered implementation
  intended for architecture comparison. Its current implementation serialises
  key generation and round execution; it is not yet a fully overlapped
  31-stage streaming pipeline.
- `rtl/top`: wrapper modules.
- `sim`: known-answer testbenches.
- `constraints`: example clock constraint; physical pin constraints are omitted.

## PRESENT-80 known-answer test
Key:        00000000000000000000
Ciphertext: 5579C1387B228445
Plaintext:  0000000000000000

## Add files in Vivado
Add all `rtl/**/*.v` files as Design Sources. Add the testbench files as
Simulation Sources. Set `tb_iterative_decrypt` as simulation top for the first
test, then `tb_pipelined_decrypt`.

## Important engineering notes
1. The key schedule uses the PRESENT forward S-box on the most significant
   nibble after a 61-bit left rotation, then XORs the 5-bit round counter into
   bits [19:15].
2. Decryption order is: XOR K31, then for rounds 31 down to 1 apply inverse
   permutation, inverse S-box, and XOR K(r-1).
3. Run simulation before synthesis. Do not report PPA figures until Vivado
   generates them.
4. The XDC is an example 10 ns clock constraint, not a board-validated timing
   constraint. Only use it for an appropriate clock port in an actual project.
5. This is a starter implementation package. Review compile/elaboration
   diagnostics and validate both cores against multiple published test vectors
   before treating it as final.
