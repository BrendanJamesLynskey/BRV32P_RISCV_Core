# riscv-formal at full depth (checks.cfg) and the cache proofs at built size, run 48269119279, commit 8ff416a796ec16aad5ab19bbe95a7cd4955064d4

Depth is the sby file's (riscv-formal adds one step to the checks.cfg depth). Time is sby's wall clock on a
GitHub ubuntu-24.04 runner; TIMEOUT means the check was stopped by its shard's time limit (not finished at that depth).

| Check | Depth | Result | Time (s) | Last sby summary |
|---|---|---|---|---|
| cache_flat_built_d64 | 4 | PASS | 8093 | successful proof by k-induction. |
| cache_flat_built_i256 | 4 | TIMEOUT |  |  |
| causal_ch0 | 31 | PASS | 1262 | engine_0 (smtbmc boolector) returned pass |
| insn_add_ch0 | 21 | PASS | 660 | engine_0 (smtbmc boolector) returned pass |
| insn_addi_ch0 | 21 | PASS | 1093 | engine_0 (smtbmc boolector) returned pass |
| insn_amoadd_w_ch0 | 21 | PASS | 521 | engine_0 (smtbmc boolector) returned pass |
| insn_amoand_w_ch0 | 21 | PASS | 553 | engine_0 (smtbmc boolector) returned pass |
| insn_amomax_w_ch0 | 21 | PASS | 487 | engine_0 (smtbmc boolector) returned pass |
| insn_amomaxu_w_ch0 | 21 | PASS | 587 | engine_0 (smtbmc boolector) returned pass |
| insn_amomin_w_ch0 | 21 | PASS | 650 | engine_0 (smtbmc boolector) returned pass |
| insn_amominu_w_ch0 | 21 | PASS | 475 | engine_0 (smtbmc boolector) returned pass |
| insn_amoor_w_ch0 | 21 | PASS | 672 | engine_0 (smtbmc boolector) returned pass |
| insn_amoswap_w_ch0 | 21 | PASS | 605 | engine_0 (smtbmc boolector) returned pass |
| insn_amoxor_w_ch0 | 21 | PASS | 491 | engine_0 (smtbmc boolector) returned pass |
| insn_and_ch0 | 21 | PASS | 413 | engine_0 (smtbmc boolector) returned pass |
| insn_andi_ch0 | 21 | PASS | 510 | engine_0 (smtbmc boolector) returned pass |
| insn_andn_ch0 | 21 | PASS | 433 | engine_0 (smtbmc boolector) returned pass |
| insn_auipc_ch0 | 21 | PASS | 1692 | engine_0 (smtbmc boolector) returned pass |
| insn_bclr_ch0 | 21 | PASS | 431 | engine_0 (smtbmc boolector) returned pass |
| insn_bclri_ch0 | 21 | PASS | 538 | engine_0 (smtbmc boolector) returned pass |
| insn_beq_ch0 | 21 | PASS | 1614 | engine_0 (smtbmc boolector) returned pass |
| insn_bext_ch0 | 21 | PASS | 308 | engine_0 (smtbmc boolector) returned pass |
| insn_bexti_ch0 | 21 | PASS | 384 | engine_0 (smtbmc boolector) returned pass |
| insn_bge_ch0 | 21 | PASS | 1640 | engine_0 (smtbmc boolector) returned pass |
| insn_bgeu_ch0 | 21 | PASS | 2055 | engine_0 (smtbmc boolector) returned pass |
| insn_binv_ch0 | 21 | PASS | 442 | engine_0 (smtbmc boolector) returned pass |
| insn_binvi_ch0 | 21 | PASS | 422 | engine_0 (smtbmc boolector) returned pass |
| insn_blt_ch0 | 21 | PASS | 2331 | engine_0 (smtbmc boolector) returned pass |
| insn_bltu_ch0 | 21 | PASS | 1388 | engine_0 (smtbmc boolector) returned pass |
| insn_bne_ch0 | 21 | PASS | 1821 | engine_0 (smtbmc boolector) returned pass |
| insn_bset_ch0 | 21 | PASS | 562 | engine_0 (smtbmc boolector) returned pass |
| insn_bseti_ch0 | 21 | PASS | 383 | engine_0 (smtbmc boolector) returned pass |
| insn_c_add_ch0 | 21 | PASS | 506 | engine_0 (smtbmc boolector) returned pass |
| insn_c_addi16sp_ch0 | 21 | PASS | 552 | engine_0 (smtbmc boolector) returned pass |
| insn_c_addi4spn_ch0 | 21 | PASS | 669 | engine_0 (smtbmc boolector) returned pass |
| insn_c_addi_ch0 | 21 | PASS | 621 | engine_0 (smtbmc boolector) returned pass |
| insn_c_and_ch0 | 21 | PASS | 306 | engine_0 (smtbmc boolector) returned pass |
| insn_c_andi_ch0 | 21 | PASS | 447 | engine_0 (smtbmc boolector) returned pass |
| insn_c_beqz_ch0 | 21 | PASS | 1105 | engine_0 (smtbmc boolector) returned pass |
| insn_c_bnez_ch0 | 21 | PASS | 1315 | engine_0 (smtbmc boolector) returned pass |
| insn_c_j_ch0 | 21 | PASS | 1863 | engine_0 (smtbmc boolector) returned pass |
| insn_c_jal_ch0 | 21 | PASS | 1398 | engine_0 (smtbmc boolector) returned pass |
| insn_c_jalr_ch0 | 21 | PASS | 384 | engine_0 (smtbmc boolector) returned pass |
| insn_c_jr_ch0 | 21 | PASS | 427 | engine_0 (smtbmc boolector) returned pass |
| insn_c_li_ch0 | 21 | PASS | 332 | engine_0 (smtbmc boolector) returned pass |
| insn_c_lui_ch0 | 21 | PASS | 392 | engine_0 (smtbmc boolector) returned pass |
| insn_c_lw_ch0 | 21 | PASS | 400 | engine_0 (smtbmc boolector) returned pass |
| insn_c_lwsp_ch0 | 21 | PASS | 358 | engine_0 (smtbmc boolector) returned pass |
| insn_c_mv_ch0 | 21 | PASS | 401 | engine_0 (smtbmc boolector) returned pass |
| insn_c_or_ch0 | 21 | PASS | 329 | engine_0 (smtbmc boolector) returned pass |
| insn_c_slli_ch0 | 21 | PASS | 547 | engine_0 (smtbmc boolector) returned pass |
| insn_c_srai_ch0 | 21 | PASS | 548 | engine_0 (smtbmc boolector) returned pass |
| insn_c_srli_ch0 | 21 | PASS | 386 | engine_0 (smtbmc boolector) returned pass |
| insn_c_sub_ch0 | 21 | PASS | 554 | engine_0 (smtbmc boolector) returned pass |
| insn_c_sw_ch0 | 21 | PASS | 590 | engine_0 (smtbmc boolector) returned pass |
| insn_c_swsp_ch0 | 21 | PASS | 443 | engine_0 (smtbmc boolector) returned pass |
| insn_c_xor_ch0 | 21 | PASS | 404 | engine_0 (smtbmc boolector) returned pass |
| insn_clz_ch0 | 21 | PASS | 362 | engine_0 (smtbmc boolector) returned pass |
| insn_cpop_ch0 | 21 | PASS | 915 | engine_0 (smtbmc boolector) returned pass |
| insn_ctz_ch0 | 21 | PASS | 401 | engine_0 (smtbmc boolector) returned pass |
| insn_div_ch0 | 21 | PASS | 983 | engine_0 (smtbmc boolector) returned pass |
| insn_divu_ch0 | 21 | PASS | 1136 | engine_0 (smtbmc boolector) returned pass |
| insn_jal_ch0 | 21 | PASS | 2389 | engine_0 (smtbmc boolector) returned pass |
| insn_jalr_ch0 | 21 | PASS | 1209 | engine_0 (smtbmc boolector) returned pass |
| insn_lb_ch0 | 21 | PASS | 1275 | engine_0 (smtbmc boolector) returned pass |
| insn_lbu_ch0 | 21 | PASS | 700 | engine_0 (smtbmc boolector) returned pass |
| insn_lh_ch0 | 21 | PASS | 726 | engine_0 (smtbmc boolector) returned pass |
| insn_lhu_ch0 | 21 | PASS | 1419 | engine_0 (smtbmc boolector) returned pass |
| insn_lr_w_ch0 | 21 | PASS | 285 | engine_0 (smtbmc boolector) returned pass |
| insn_lui_ch0 | 21 | PASS | 549 | engine_0 (smtbmc boolector) returned pass |
| insn_lw_ch0 | 21 | PASS | 836 | engine_0 (smtbmc boolector) returned pass |
| insn_max_ch0 | 21 | PASS | 454 | engine_0 (smtbmc boolector) returned pass |
| insn_maxu_ch0 | 21 | PASS | 511 | engine_0 (smtbmc boolector) returned pass |
| insn_min_ch0 | 21 | PASS | 397 | engine_0 (smtbmc boolector) returned pass |
| insn_minu_ch0 | 21 | PASS | 529 | engine_0 (smtbmc boolector) returned pass |
| insn_mul_ch0 | 21 | PASS | 498 | engine_0 (smtbmc boolector) returned pass |
| insn_mulh_ch0 | 21 | PASS | 434 | engine_0 (smtbmc boolector) returned pass |
| insn_mulhsu_ch0 | 21 | PASS | 510 | engine_0 (smtbmc boolector) returned pass |
| insn_mulhu_ch0 | 21 | PASS | 521 | engine_0 (smtbmc boolector) returned pass |
| insn_or_ch0 | 21 | PASS | 360 | engine_0 (smtbmc boolector) returned pass |
| insn_orc_b_ch0 | 21 | PASS | 424 | engine_0 (smtbmc boolector) returned pass |
| insn_ori_ch0 | 21 | PASS | 646 | engine_0 (smtbmc boolector) returned pass |
| insn_orn_ch0 | 21 | PASS | 594 | engine_0 (smtbmc boolector) returned pass |
| insn_rem_ch0 | 21 | PASS | 1226 | engine_0 (smtbmc boolector) returned pass |
| insn_remu_ch0 | 21 | PASS | 942 | engine_0 (smtbmc boolector) returned pass |
| insn_rev8_ch0 | 21 | PASS | 368 | engine_0 (smtbmc boolector) returned pass |
| insn_rol_ch0 | 21 | PASS | 533 | engine_0 (smtbmc boolector) returned pass |
| insn_ror_ch0 | 21 | PASS | 426 | engine_0 (smtbmc boolector) returned pass |
| insn_rori_ch0 | 21 | PASS | 494 | engine_0 (smtbmc boolector) returned pass |
| insn_sb_ch0 | 21 | PASS | 837 | engine_0 (smtbmc boolector) returned pass |
| insn_sext_b_ch0 | 21 | PASS | 352 | engine_0 (smtbmc boolector) returned pass |
| insn_sext_h_ch0 | 21 | PASS | 417 | engine_0 (smtbmc boolector) returned pass |
| insn_sh1add_ch0 | 21 | PASS | 522 | engine_0 (smtbmc boolector) returned pass |
| insn_sh2add_ch0 | 21 | PASS | 480 | engine_0 (smtbmc boolector) returned pass |
| insn_sh3add_ch0 | 21 | PASS | 558 | engine_0 (smtbmc boolector) returned pass |
| insn_sh_ch0 | 21 | PASS | 493 | engine_0 (smtbmc boolector) returned pass |
| insn_sll_ch0 | 21 | PASS | 439 | engine_0 (smtbmc boolector) returned pass |
| insn_slli_ch0 | 21 | PASS | 458 | engine_0 (smtbmc boolector) returned pass |
| insn_slt_ch0 | 21 | PASS | 356 | engine_0 (smtbmc boolector) returned pass |
| insn_slti_ch0 | 21 | PASS | 505 | engine_0 (smtbmc boolector) returned pass |
| insn_sltiu_ch0 | 21 | PASS | 489 | engine_0 (smtbmc boolector) returned pass |
| insn_sltu_ch0 | 21 | PASS | 358 | engine_0 (smtbmc boolector) returned pass |
| insn_sra_ch0 | 21 | PASS | 616 | engine_0 (smtbmc boolector) returned pass |
| insn_srai_ch0 | 21 | PASS | 457 | engine_0 (smtbmc boolector) returned pass |
| insn_srl_ch0 | 21 | PASS | 408 | engine_0 (smtbmc boolector) returned pass |
| insn_srli_ch0 | 21 | PASS | 405 | engine_0 (smtbmc boolector) returned pass |
| insn_sub_ch0 | 21 | PASS | 627 | engine_0 (smtbmc boolector) returned pass |
| insn_sw_ch0 | 21 | PASS | 670 | engine_0 (smtbmc boolector) returned pass |
| insn_xnor_ch0 | 21 | PASS | 342 | engine_0 (smtbmc boolector) returned pass |
| insn_xor_ch0 | 21 | PASS | 286 | engine_0 (smtbmc boolector) returned pass |
| insn_xori_ch0 | 21 | PASS | 709 | engine_0 (smtbmc boolector) returned pass |
| insn_zext_h_ch0 | 21 | PASS | 239 | engine_0 (smtbmc boolector) returned pass |
| liveness_ch0 | 41 | FAIL | 558 | failed assertion rvfi_testbench._witness_.check_flatten_checker_inst__rvfi_liveness_check_sv_38_assert_78 at rvfi_liveness_check.sv:38.5-38.28 step 40 |
| pc_bwd_ch0 | 31 | PASS | 45 | engine_0 (smtbmc boolector) returned pass |
| pc_fwd_ch0 | 31 | TIMEOUT |  |  |
| reg_ch0 | 26 | PASS | 10479 | engine_0 (smtbmc boolector) returned pass |
| unique_ch0 | 31 | PASS | 35 | engine_0 (smtbmc boolector) returned pass |

Totals: 117 checks; FAIL 1; PASS 114; TIMEOUT 2; 

Caps: instruction checks 4,800 s each; reg, pc_fwd, pc_bwd, causal, unique, liveness 20,100 s each; the cache proofs 10,800 s for both together.
pc_fwd_ch0 was stopped at its 20,100 s cap (shard 09:25 to 15:00 UTC) and cache_flat_built_i256 at 10,800 s: not finished at those depths. A single check cannot be split further.
The run's status is failure because riscv-formal has a FAIL (liveness_ch0) and a TIMEOUT (pc_fwd_ch0); counterexample trace: formal_full_traces/liveness_ch0/.
Diagnostic only (local, 9 Dec 2026, not part of this run): liveness_ch0 with the check at step 60 instead of 40 passes in 448 s.
