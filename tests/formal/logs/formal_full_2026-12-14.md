# riscv-formal at full depth (checks.cfg) and the cache proofs at built size, run 49284822236, commit e6dbdb1e00ad8057f2563d8b73b745a7c1534fa5

Depth is the sby file's (riscv-formal adds one step to the checks.cfg depth). Time is sby's wall clock on a
GitHub ubuntu-24.04 runner; TIMEOUT means the check was stopped by its shard's time limit (not finished at that depth).

| Check | Depth | Result | Time (s) | Last sby summary |
|---|---|---|---|---|
| cache_built_mapped_fi256b | 4 | PASS | 34 | successful proof by k-induction. |
| cache_built_mapped_fi256br | 4 | PASS | 1472 | successful proof by k-induction. |
| cache_built_mapped_fi256y | 4 | PASS | 31 | successful proof by k-induction. |
| cache_built_mapped_vd64 | 1 | PASS | 3 | successful proof by k-induction. |
| cache_built_mapped_vi256 | 1 | PASS | 46 | successful proof by k-induction. |
| cache_flat_built_d64 | 4 | PASS | 7571 | successful proof by k-induction. |
| cache_flat_built_i256 | 4 | PASS | 2411 | successful proof by k-induction. |
| causal_ch0 | unbounded (smtbmc yices k-induction, length 4, proved helper invariants) | PASS | 4 | engine_0 (smtbmc yices) returned pass for induction |
| insn_add_ch0 | 21 | PASS | 606 | engine_0 (smtbmc boolector) returned pass |
| insn_addi_ch0 | 21 | PASS | 1149 | engine_0 (smtbmc boolector) returned pass |
| insn_amoadd_w_ch0 | 21 | PASS | 532 | engine_0 (smtbmc boolector) returned pass |
| insn_amoand_w_ch0 | 21 | PASS | 496 | engine_0 (smtbmc boolector) returned pass |
| insn_amomax_w_ch0 | 21 | PASS | 496 | engine_0 (smtbmc boolector) returned pass |
| insn_amomaxu_w_ch0 | 21 | PASS | 593 | engine_0 (smtbmc boolector) returned pass |
| insn_amomin_w_ch0 | 21 | PASS | 805 | engine_0 (smtbmc boolector) returned pass |
| insn_amominu_w_ch0 | 21 | PASS | 444 | engine_0 (smtbmc boolector) returned pass |
| insn_amoor_w_ch0 | 21 | PASS | 624 | engine_0 (smtbmc boolector) returned pass |
| insn_amoswap_w_ch0 | 21 | PASS | 631 | engine_0 (smtbmc boolector) returned pass |
| insn_amoxor_w_ch0 | 21 | PASS | 497 | engine_0 (smtbmc boolector) returned pass |
| insn_and_ch0 | 21 | PASS | 369 | engine_0 (smtbmc boolector) returned pass |
| insn_andi_ch0 | 21 | PASS | 518 | engine_0 (smtbmc boolector) returned pass |
| insn_andn_ch0 | 21 | PASS | 440 | engine_0 (smtbmc boolector) returned pass |
| insn_auipc_ch0 | 21 | PASS | 2105 | engine_0 (smtbmc boolector) returned pass |
| insn_bclr_ch0 | 21 | PASS | 405 | engine_0 (smtbmc boolector) returned pass |
| insn_bclri_ch0 | 21 | PASS | 488 | engine_0 (smtbmc boolector) returned pass |
| insn_beq_ch0 | 21 | PASS | 1668 | engine_0 (smtbmc boolector) returned pass |
| insn_bext_ch0 | 21 | PASS | 307 | engine_0 (smtbmc boolector) returned pass |
| insn_bexti_ch0 | 21 | PASS | 342 | engine_0 (smtbmc boolector) returned pass |
| insn_bge_ch0 | 21 | PASS | 1793 | engine_0 (smtbmc boolector) returned pass |
| insn_bgeu_ch0 | 21 | PASS | 2081 | engine_0 (smtbmc boolector) returned pass |
| insn_binv_ch0 | 21 | PASS | 553 | engine_0 (smtbmc boolector) returned pass |
| insn_binvi_ch0 | 21 | PASS | 391 | engine_0 (smtbmc boolector) returned pass |
| insn_blt_ch0 | 21 | PASS | 2098 | engine_0 (smtbmc boolector) returned pass |
| insn_bltu_ch0 | 21 | PASS | 1439 | engine_0 (smtbmc boolector) returned pass |
| insn_bne_ch0 | 21 | PASS | 1782 | engine_0 (smtbmc boolector) returned pass |
| insn_bset_ch0 | 21 | PASS | 496 | engine_0 (smtbmc boolector) returned pass |
| insn_bseti_ch0 | 21 | PASS | 396 | engine_0 (smtbmc boolector) returned pass |
| insn_c_add_ch0 | 21 | PASS | 511 | engine_0 (smtbmc boolector) returned pass |
| insn_c_addi16sp_ch0 | 21 | PASS | 703 | engine_0 (smtbmc boolector) returned pass |
| insn_c_addi4spn_ch0 | 21 | PASS | 616 | engine_0 (smtbmc boolector) returned pass |
| insn_c_addi_ch0 | 21 | PASS | 579 | engine_0 (smtbmc boolector) returned pass |
| insn_c_and_ch0 | 21 | PASS | 324 | engine_0 (smtbmc boolector) returned pass |
| insn_c_andi_ch0 | 21 | PASS | 450 | engine_0 (smtbmc boolector) returned pass |
| insn_c_beqz_ch0 | 21 | PASS | 1020 | engine_0 (smtbmc boolector) returned pass |
| insn_c_bnez_ch0 | 21 | PASS | 1440 | engine_0 (smtbmc boolector) returned pass |
| insn_c_j_ch0 | 21 | PASS | 1888 | engine_0 (smtbmc boolector) returned pass |
| insn_c_jal_ch0 | 21 | PASS | 1753 | engine_0 (smtbmc boolector) returned pass |
| insn_c_jalr_ch0 | 21 | PASS | 338 | engine_0 (smtbmc boolector) returned pass |
| insn_c_jr_ch0 | 21 | PASS | 402 | engine_0 (smtbmc boolector) returned pass |
| insn_c_li_ch0 | 21 | PASS | 347 | engine_0 (smtbmc boolector) returned pass |
| insn_c_lui_ch0 | 21 | PASS | 385 | engine_0 (smtbmc boolector) returned pass |
| insn_c_lw_ch0 | 21 | PASS | 354 | engine_0 (smtbmc boolector) returned pass |
| insn_c_lwsp_ch0 | 21 | PASS | 366 | engine_0 (smtbmc boolector) returned pass |
| insn_c_mv_ch0 | 21 | PASS | 416 | engine_0 (smtbmc boolector) returned pass |
| insn_c_or_ch0 | 21 | PASS | 413 | engine_0 (smtbmc boolector) returned pass |
| insn_c_slli_ch0 | 21 | PASS | 497 | engine_0 (smtbmc boolector) returned pass |
| insn_c_srai_ch0 | 21 | PASS | 515 | engine_0 (smtbmc boolector) returned pass |
| insn_c_srli_ch0 | 21 | PASS | 395 | engine_0 (smtbmc boolector) returned pass |
| insn_c_sub_ch0 | 21 | PASS | 543 | engine_0 (smtbmc boolector) returned pass |
| insn_c_sw_ch0 | 21 | PASS | 544 | engine_0 (smtbmc boolector) returned pass |
| insn_c_swsp_ch0 | 21 | PASS | 462 | engine_0 (smtbmc boolector) returned pass |
| insn_c_xor_ch0 | 21 | PASS | 412 | engine_0 (smtbmc boolector) returned pass |
| insn_clz_ch0 | 21 | PASS | 450 | engine_0 (smtbmc boolector) returned pass |
| insn_cpop_ch0 | 21 | PASS | 845 | engine_0 (smtbmc boolector) returned pass |
| insn_ctz_ch0 | 21 | PASS | 370 | engine_0 (smtbmc boolector) returned pass |
| insn_div_ch0 | 21 | PASS | 976 | engine_0 (smtbmc boolector) returned pass |
| insn_divu_ch0 | 21 | PASS | 1091 | engine_0 (smtbmc boolector) returned pass |
| insn_jal_ch0 | 21 | PASS | 2176 | engine_0 (smtbmc boolector) returned pass |
| insn_jalr_ch0 | 21 | PASS | 1373 | engine_0 (smtbmc boolector) returned pass |
| insn_lb_ch0 | 21 | PASS | 1284 | engine_0 (smtbmc boolector) returned pass |
| insn_lbu_ch0 | 21 | PASS | 864 | engine_0 (smtbmc boolector) returned pass |
| insn_lh_ch0 | 21 | PASS | 669 | engine_0 (smtbmc boolector) returned pass |
| insn_lhu_ch0 | 21 | PASS | 1300 | engine_0 (smtbmc boolector) returned pass |
| insn_lr_w_ch0 | 21 | PASS | 290 | engine_0 (smtbmc boolector) returned pass |
| insn_lui_ch0 | 21 | PASS | 525 | engine_0 (smtbmc boolector) returned pass |
| insn_lw_ch0 | 21 | PASS | 767 | engine_0 (smtbmc boolector) returned pass |
| insn_max_ch0 | 21 | PASS | 507 | engine_0 (smtbmc boolector) returned pass |
| insn_maxu_ch0 | 21 | PASS | 516 | engine_0 (smtbmc boolector) returned pass |
| insn_min_ch0 | 21 | PASS | 492 | engine_0 (smtbmc boolector) returned pass |
| insn_minu_ch0 | 21 | PASS | 499 | engine_0 (smtbmc boolector) returned pass |
| insn_mul_ch0 | 21 | PASS | 460 | engine_0 (smtbmc boolector) returned pass |
| insn_mulh_ch0 | 21 | PASS | 438 | engine_0 (smtbmc boolector) returned pass |
| insn_mulhsu_ch0 | 21 | PASS | 483 | engine_0 (smtbmc boolector) returned pass |
| insn_mulhu_ch0 | 21 | PASS | 503 | engine_0 (smtbmc boolector) returned pass |
| insn_or_ch0 | 21 | PASS | 405 | engine_0 (smtbmc boolector) returned pass |
| insn_orc_b_ch0 | 21 | PASS | 427 | engine_0 (smtbmc boolector) returned pass |
| insn_ori_ch0 | 21 | PASS | 810 | engine_0 (smtbmc boolector) returned pass |
| insn_orn_ch0 | 21 | PASS | 560 | engine_0 (smtbmc boolector) returned pass |
| insn_rem_ch0 | 21 | PASS | 1131 | engine_0 (smtbmc boolector) returned pass |
| insn_remu_ch0 | 21 | PASS | 905 | engine_0 (smtbmc boolector) returned pass |
| insn_rev8_ch0 | 21 | PASS | 346 | engine_0 (smtbmc boolector) returned pass |
| insn_rol_ch0 | 21 | PASS | 485 | engine_0 (smtbmc boolector) returned pass |
| insn_ror_ch0 | 21 | PASS | 473 | engine_0 (smtbmc boolector) returned pass |
| insn_rori_ch0 | 21 | PASS | 485 | engine_0 (smtbmc boolector) returned pass |
| insn_sb_ch0 | 21 | PASS | 1050 | engine_0 (smtbmc boolector) returned pass |
| insn_sext_b_ch0 | 21 | PASS | 327 | engine_0 (smtbmc boolector) returned pass |
| insn_sext_h_ch0 | 21 | PASS | 384 | engine_0 (smtbmc boolector) returned pass |
| insn_sh1add_ch0 | 21 | PASS | 527 | engine_0 (smtbmc boolector) returned pass |
| insn_sh2add_ch0 | 21 | PASS | 429 | engine_0 (smtbmc boolector) returned pass |
| insn_sh3add_ch0 | 21 | PASS | 514 | engine_0 (smtbmc boolector) returned pass |
| insn_sh_ch0 | 21 | PASS | 599 | engine_0 (smtbmc boolector) returned pass |
| insn_sll_ch0 | 21 | PASS | 433 | engine_0 (smtbmc boolector) returned pass |
| insn_slli_ch0 | 21 | PASS | 624 | engine_0 (smtbmc boolector) returned pass |
| insn_slt_ch0 | 21 | PASS | 352 | engine_0 (smtbmc boolector) returned pass |
| insn_slti_ch0 | 21 | PASS | 443 | engine_0 (smtbmc boolector) returned pass |
| insn_sltiu_ch0 | 21 | PASS | 452 | engine_0 (smtbmc boolector) returned pass |
| insn_sltu_ch0 | 21 | PASS | 324 | engine_0 (smtbmc boolector) returned pass |
| insn_sra_ch0 | 21 | PASS | 574 | engine_0 (smtbmc boolector) returned pass |
| insn_srai_ch0 | 21 | PASS | 519 | engine_0 (smtbmc boolector) returned pass |
| insn_srl_ch0 | 21 | PASS | 407 | engine_0 (smtbmc boolector) returned pass |
| insn_srli_ch0 | 21 | PASS | 525 | engine_0 (smtbmc boolector) returned pass |
| insn_sub_ch0 | 21 | PASS | 606 | engine_0 (smtbmc boolector) returned pass |
| insn_sw_ch0 | 21 | PASS | 623 | engine_0 (smtbmc boolector) returned pass |
| insn_xnor_ch0 | 21 | PASS | 392 | engine_0 (smtbmc boolector) returned pass |
| insn_xor_ch0 | 21 | PASS | 310 | engine_0 (smtbmc boolector) returned pass |
| insn_xori_ch0 | 21 | PASS | 637 | engine_0 (smtbmc boolector) returned pass |
| insn_zext_h_ch0 | 21 | PASS | 222 | engine_0 (smtbmc boolector) returned pass |
| liveness_ch0 | 42 | PASS | 176 | engine_0 (smtbmc boolector) returned pass |
| pc_bwd_ch0 | unbounded (smtbmc yices k-induction, length 4, proved helper invariants) | PASS | 5 | engine_0 (smtbmc yices) returned pass for induction |
| pc_fwd_ch0 | unbounded (smtbmc yices k-induction, length 4, proved helper invariants) | PASS | 10 | engine_0 (smtbmc yices) returned pass for induction |
| reg_ch0 | unbounded (smtbmc yices k-induction, length 4, proved helper invariants) | PASS | 36 | engine_0 (smtbmc yices) returned pass for induction |
| unique_ch0 | unbounded (smtbmc yices k-induction, length 4, proved helper invariants) | PASS | 5 | engine_0 (smtbmc yices) returned pass for induction |

Totals: 122 checks; PASS 122; 
