# riscv-formal at full depth (checks.cfg) and the cache proofs at built size, run 48812704778, commit 882f17a519c9f84e4fda79cb274d005cf0f3f6f5

Depth is the sby file's (riscv-formal adds one step to the checks.cfg depth). Time is sby's wall clock on a
GitHub ubuntu-24.04 runner; TIMEOUT means the check was stopped by its shard's time limit (not finished at that depth).

| Check | Depth | Result | Time (s) | Last sby summary |
|---|---|---|---|---|
| cache_built_mapped_fi256b | 4 | PASS | 25 | successful proof by k-induction. |
| cache_built_mapped_fi256br | 4 | PASS | 1405 | successful proof by k-induction. |
| cache_built_mapped_fi256y | 4 | PASS | 27 | successful proof by k-induction. |
| cache_built_mapped_vd64 | 1 | PASS | 3 | successful proof by k-induction. |
| cache_built_mapped_vi256 | 1 | PASS | 38 | successful proof by k-induction. |
| cache_flat_built_d64 | 4 | PASS | 6065 | successful proof by k-induction. |
| cache_flat_built_i256 | 4 | TIMEOUT |  |  |
| causal_ch0 | 31 | PASS | 1323 | engine_0 (smtbmc boolector) returned pass |
| insn_add_ch0 | 21 | PASS | 537 | engine_0 (smtbmc boolector) returned pass |
| insn_addi_ch0 | 21 | PASS | 1088 | engine_0 (smtbmc boolector) returned pass |
| insn_amoadd_w_ch0 | 21 | PASS | 679 | engine_0 (smtbmc boolector) returned pass |
| insn_amoand_w_ch0 | 21 | PASS | 483 | engine_0 (smtbmc boolector) returned pass |
| insn_amomax_w_ch0 | 21 | PASS | 491 | engine_0 (smtbmc boolector) returned pass |
| insn_amomaxu_w_ch0 | 21 | PASS | 554 | engine_0 (smtbmc boolector) returned pass |
| insn_amomin_w_ch0 | 21 | PASS | 603 | engine_0 (smtbmc boolector) returned pass |
| insn_amominu_w_ch0 | 21 | PASS | 466 | engine_0 (smtbmc boolector) returned pass |
| insn_amoor_w_ch0 | 21 | PASS | 554 | engine_0 (smtbmc boolector) returned pass |
| insn_amoswap_w_ch0 | 21 | PASS | 589 | engine_0 (smtbmc boolector) returned pass |
| insn_amoxor_w_ch0 | 21 | PASS | 644 | engine_0 (smtbmc boolector) returned pass |
| insn_and_ch0 | 21 | PASS | 355 | engine_0 (smtbmc boolector) returned pass |
| insn_andi_ch0 | 21 | PASS | 508 | engine_0 (smtbmc boolector) returned pass |
| insn_andn_ch0 | 21 | PASS | 405 | engine_0 (smtbmc boolector) returned pass |
| insn_auipc_ch0 | 21 | PASS | 1586 | engine_0 (smtbmc boolector) returned pass |
| insn_bclr_ch0 | 21 | PASS | 421 | engine_0 (smtbmc boolector) returned pass |
| insn_bclri_ch0 | 21 | PASS | 427 | engine_0 (smtbmc boolector) returned pass |
| insn_beq_ch0 | 21 | PASS | 1594 | engine_0 (smtbmc boolector) returned pass |
| insn_bext_ch0 | 21 | PASS | 409 | engine_0 (smtbmc boolector) returned pass |
| insn_bexti_ch0 | 21 | PASS | 336 | engine_0 (smtbmc boolector) returned pass |
| insn_bge_ch0 | 21 | PASS | 1627 | engine_0 (smtbmc boolector) returned pass |
| insn_bgeu_ch0 | 21 | PASS | 1889 | engine_0 (smtbmc boolector) returned pass |
| insn_binv_ch0 | 21 | PASS | 411 | engine_0 (smtbmc boolector) returned pass |
| insn_binvi_ch0 | 21 | PASS | 422 | engine_0 (smtbmc boolector) returned pass |
| insn_blt_ch0 | 21 | PASS | 1890 | engine_0 (smtbmc boolector) returned pass |
| insn_bltu_ch0 | 21 | PASS | 1371 | engine_0 (smtbmc boolector) returned pass |
| insn_bne_ch0 | 21 | PASS | 2355 | engine_0 (smtbmc boolector) returned pass |
| insn_bset_ch0 | 21 | PASS | 482 | engine_0 (smtbmc boolector) returned pass |
| insn_bseti_ch0 | 21 | PASS | 385 | engine_0 (smtbmc boolector) returned pass |
| insn_c_add_ch0 | 21 | PASS | 472 | engine_0 (smtbmc boolector) returned pass |
| insn_c_addi16sp_ch0 | 21 | PASS | 517 | engine_0 (smtbmc boolector) returned pass |
| insn_c_addi4spn_ch0 | 21 | PASS | 649 | engine_0 (smtbmc boolector) returned pass |
| insn_c_addi_ch0 | 21 | PASS | 497 | engine_0 (smtbmc boolector) returned pass |
| insn_c_and_ch0 | 21 | PASS | 310 | engine_0 (smtbmc boolector) returned pass |
| insn_c_andi_ch0 | 21 | PASS | 571 | engine_0 (smtbmc boolector) returned pass |
| insn_c_beqz_ch0 | 21 | PASS | 896 | engine_0 (smtbmc boolector) returned pass |
| insn_c_bnez_ch0 | 21 | PASS | 1308 | engine_0 (smtbmc boolector) returned pass |
| insn_c_j_ch0 | 21 | PASS | 1700 | engine_0 (smtbmc boolector) returned pass |
| insn_c_jal_ch0 | 21 | PASS | 1284 | engine_0 (smtbmc boolector) returned pass |
| insn_c_jalr_ch0 | 21 | PASS | 373 | engine_0 (smtbmc boolector) returned pass |
| insn_c_jr_ch0 | 21 | PASS | 349 | engine_0 (smtbmc boolector) returned pass |
| insn_c_li_ch0 | 21 | PASS | 338 | engine_0 (smtbmc boolector) returned pass |
| insn_c_lui_ch0 | 21 | PASS | 498 | engine_0 (smtbmc boolector) returned pass |
| insn_c_lw_ch0 | 21 | PASS | 340 | engine_0 (smtbmc boolector) returned pass |
| insn_c_lwsp_ch0 | 21 | PASS | 363 | engine_0 (smtbmc boolector) returned pass |
| insn_c_mv_ch0 | 21 | PASS | 369 | engine_0 (smtbmc boolector) returned pass |
| insn_c_or_ch0 | 21 | PASS | 314 | engine_0 (smtbmc boolector) returned pass |
| insn_c_slli_ch0 | 21 | PASS | 531 | engine_0 (smtbmc boolector) returned pass |
| insn_c_srai_ch0 | 21 | PASS | 443 | engine_0 (smtbmc boolector) returned pass |
| insn_c_srli_ch0 | 21 | PASS | 373 | engine_0 (smtbmc boolector) returned pass |
| insn_c_sub_ch0 | 21 | PASS | 696 | engine_0 (smtbmc boolector) returned pass |
| insn_c_sw_ch0 | 21 | PASS | 493 | engine_0 (smtbmc boolector) returned pass |
| insn_c_swsp_ch0 | 21 | PASS | 443 | engine_0 (smtbmc boolector) returned pass |
| insn_c_xor_ch0 | 21 | PASS | 369 | engine_0 (smtbmc boolector) returned pass |
| insn_clz_ch0 | 21 | PASS | 344 | engine_0 (smtbmc boolector) returned pass |
| insn_cpop_ch0 | 21 | PASS | 882 | engine_0 (smtbmc boolector) returned pass |
| insn_ctz_ch0 | 21 | PASS | 323 | engine_0 (smtbmc boolector) returned pass |
| insn_div_ch0 | 21 | PASS | 957 | engine_0 (smtbmc boolector) returned pass |
| insn_divu_ch0 | 21 | PASS | 1418 | engine_0 (smtbmc boolector) returned pass |
| insn_jal_ch0 | 21 | PASS | 1925 | engine_0 (smtbmc boolector) returned pass |
| insn_jalr_ch0 | 21 | PASS | 1199 | engine_0 (smtbmc boolector) returned pass |
| insn_lb_ch0 | 21 | PASS | 1161 | engine_0 (smtbmc boolector) returned pass |
| insn_lbu_ch0 | 21 | PASS | 657 | engine_0 (smtbmc boolector) returned pass |
| insn_lh_ch0 | 21 | PASS | 690 | engine_0 (smtbmc boolector) returned pass |
| insn_lhu_ch0 | 21 | PASS | 1162 | engine_0 (smtbmc boolector) returned pass |
| insn_lr_w_ch0 | 21 | PASS | 269 | engine_0 (smtbmc boolector) returned pass |
| insn_lui_ch0 | 21 | PASS | 700 | engine_0 (smtbmc boolector) returned pass |
| insn_lw_ch0 | 21 | PASS | 669 | engine_0 (smtbmc boolector) returned pass |
| insn_max_ch0 | 21 | PASS | 440 | engine_0 (smtbmc boolector) returned pass |
| insn_maxu_ch0 | 21 | PASS | 468 | engine_0 (smtbmc boolector) returned pass |
| insn_min_ch0 | 21 | PASS | 371 | engine_0 (smtbmc boolector) returned pass |
| insn_minu_ch0 | 21 | PASS | 501 | engine_0 (smtbmc boolector) returned pass |
| insn_mul_ch0 | 21 | PASS | 407 | engine_0 (smtbmc boolector) returned pass |
| insn_mulh_ch0 | 21 | PASS | 416 | engine_0 (smtbmc boolector) returned pass |
| insn_mulhsu_ch0 | 21 | PASS | 642 | engine_0 (smtbmc boolector) returned pass |
| insn_mulhu_ch0 | 21 | PASS | 430 | engine_0 (smtbmc boolector) returned pass |
| insn_or_ch0 | 21 | PASS | 363 | engine_0 (smtbmc boolector) returned pass |
| insn_orc_b_ch0 | 21 | PASS | 388 | engine_0 (smtbmc boolector) returned pass |
| insn_ori_ch0 | 21 | PASS | 617 | engine_0 (smtbmc boolector) returned pass |
| insn_orn_ch0 | 21 | PASS | 563 | engine_0 (smtbmc boolector) returned pass |
| insn_rem_ch0 | 21 | PASS | 1024 | engine_0 (smtbmc boolector) returned pass |
| insn_remu_ch0 | 21 | PASS | 917 | engine_0 (smtbmc boolector) returned pass |
| insn_rev8_ch0 | 21 | PASS | 452 | engine_0 (smtbmc boolector) returned pass |
| insn_rol_ch0 | 21 | PASS | 442 | engine_0 (smtbmc boolector) returned pass |
| insn_ror_ch0 | 21 | PASS | 430 | engine_0 (smtbmc boolector) returned pass |
| insn_rori_ch0 | 21 | PASS | 448 | engine_0 (smtbmc boolector) returned pass |
| insn_sb_ch0 | 21 | PASS | 774 | engine_0 (smtbmc boolector) returned pass |
| insn_sext_b_ch0 | 21 | PASS | 336 | engine_0 (smtbmc boolector) returned pass |
| insn_sext_h_ch0 | 21 | PASS | 347 | engine_0 (smtbmc boolector) returned pass |
| insn_sh1add_ch0 | 21 | PASS | 515 | engine_0 (smtbmc boolector) returned pass |
| insn_sh2add_ch0 | 21 | PASS | 558 | engine_0 (smtbmc boolector) returned pass |
| insn_sh3add_ch0 | 21 | PASS | 465 | engine_0 (smtbmc boolector) returned pass |
| insn_sh_ch0 | 21 | PASS | 540 | engine_0 (smtbmc boolector) returned pass |
| insn_sll_ch0 | 21 | PASS | 399 | engine_0 (smtbmc boolector) returned pass |
| insn_slli_ch0 | 21 | PASS | 484 | engine_0 (smtbmc boolector) returned pass |
| insn_slt_ch0 | 21 | PASS | 364 | engine_0 (smtbmc boolector) returned pass |
| insn_slti_ch0 | 21 | PASS | 384 | engine_0 (smtbmc boolector) returned pass |
| insn_sltiu_ch0 | 21 | PASS | 468 | engine_0 (smtbmc boolector) returned pass |
| insn_sltu_ch0 | 21 | PASS | 455 | engine_0 (smtbmc boolector) returned pass |
| insn_sra_ch0 | 21 | PASS | 520 | engine_0 (smtbmc boolector) returned pass |
| insn_srai_ch0 | 21 | PASS | 448 | engine_0 (smtbmc boolector) returned pass |
| insn_srl_ch0 | 21 | PASS | 348 | engine_0 (smtbmc boolector) returned pass |
| insn_srli_ch0 | 21 | PASS | 393 | engine_0 (smtbmc boolector) returned pass |
| insn_sub_ch0 | 21 | PASS | 607 | engine_0 (smtbmc boolector) returned pass |
| insn_sw_ch0 | 21 | PASS | 545 | engine_0 (smtbmc boolector) returned pass |
| insn_xnor_ch0 | 21 | PASS | 360 | engine_0 (smtbmc boolector) returned pass |
| insn_xor_ch0 | 21 | PASS | 412 | engine_0 (smtbmc boolector) returned pass |
| insn_xori_ch0 | 21 | PASS | 572 | engine_0 (smtbmc boolector) returned pass |
| insn_zext_h_ch0 | 21 | PASS | 240 | engine_0 (smtbmc boolector) returned pass |
| liveness_ch0 | 42 | PASS | 195 | engine_0 (smtbmc boolector) returned pass |
| pc_bwd_ch0 | 31 | PASS | 32 | engine_0 (smtbmc boolector) returned pass |
| pc_fwd_ch0 | unbounded (smtbmc boolector k-induction, length 4, proved helper invariants) | PASS | 8 | engine_0 (smtbmc boolector) returned pass for induction |
| reg_ch0 | 26 | PASS | 10198 | engine_0 (smtbmc boolector) returned pass |
| unique_ch0 | 31 | PASS | 44 | engine_0 (smtbmc boolector) returned pass |

Totals: 122 checks; PASS 121; TIMEOUT 1; 
