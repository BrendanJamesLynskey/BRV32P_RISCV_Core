| Result | Build | N (fixed / random) | cycles | HD model max abs t | HW model max abs t | HD+HW model max abs t |
|---|---|---|---|---|---|---|
| Message decode, unmasked | unmasked | 3992 (2011 / 1981) | 93 | 82.7 (FAIL) | 60.4 (FAIL) | 77.4 (FAIL) |
| Message decode, masked, before the fix (no share separation) | masked | 2992 (1480 / 1512) | 2999 | 18.8 (FAIL) | 3.3 (pass) | 16.4 (FAIL) |
| Message decode, masked, shares separated | masked | 2992 (1480 / 1512) | 2870 | 3.5 (pass) | 3.4 (pass) | 3.5 (pass) |
| Message decode, broken mask | broken | 3992 (2011 / 1981) | 163 | 25.7 (FAIL) | 29.5 (FAIL) | 28.0 (FAIL) |
| Decode, unmasked, bit-matched classes | unmasked | 3992 (2011 / 1981) | 93 | 85.4 (FAIL) | 60.5 (FAIL) | 82.7 (FAIL) |
| Decode, masked, shares separated, bit-matched classes | masked | 2946 (1449 / 1497) | 3799 | 3.5 (pass) | 3.5 (pass) | 3.7 (pass) |
| Decode, broken mask, bit-matched classes | broken | 3992 (2011 / 1981) | 163 | 11.1 (FAIL) | 15.1 (FAIL) | 12.2 (FAIL) |
| Re-encryption compare, unmasked | unmasked | 976 (462 / 514) | 5500 | 97.5 (FAIL) | 112.9 (FAIL) | 170.2 (FAIL) |
| Re-encryption compare, masked, shares separated (c' arrives unshared) | masked | 492 (234 / 258) | 22848 | 27.4 (FAIL) | 28.9 (FAIL) | 29.3 (FAIL) |
| Compare of shares (c' arrives shared), before the fix | masked | 1932 (943 / 989) | 1803 | 199.3 (FAIL) | 3.4 (pass) | 119.7 (FAIL) |
| Compare of shares (c' arrives shared), shares separated | masked | 1962 (962 / 1000) | 3527 | 3.5 (pass) | 3.2 (pass) | 2.9 (pass) |
| Compare of shares, one constant write between shares (C-level experiment) | masked | 1960 (957 / 1003) | 2068 | 22.0 (FAIL) | 3.2 (pass) | 13.7 (FAIL) |
| Compare of shares, five constant writes between shares (C-level experiment) | masked | 1960 (957 / 1003) | 3866 | 3.3 (pass) | 3.2 (pass) | 3.3 (pass) |
| Null run: masked decode, shares separated, identical inputs, random labels | masked | 1962 (1008 / 954) | 3799 | 3.2 (pass) | 3.5 (pass) | 3.5 (pass) |
| Null run: masked compare of shares, shares separated, identical inputs, random labels | masked | 1962 (962 / 1000) | 3527 | 3.7 (pass) | 3.2 (pass) | 3.3 (pass) |
| Null run: five-write C-level compare, identical inputs, random labels | masked | 1960 (961 / 999) | 3866 | 4.0 (pass) | 3.7 (pass) | 3.7 (pass) |
| AES-128 first round, Zkne, unmasked | unmasked | 5992 (2998 / 2994) | 55 | 160.7 (FAIL) | 67.4 (FAIL) | 127.1 (FAIL) |
| Masked Keccak-f[1600], one round, shares separated | masked | 1992 (960 / 1032) | 2730 | 3.9 (pass) | 3.9 (pass) | 3.9 (pass) |
| Masked Keccak-f[1600], one round, broken mask (chi on recombined lanes) | brokenk | 1992 (960 / 1032) | 8843 | 60.9 (FAIL) | 58.1 (FAIL) | 61.7 (FAIL) |
| Null run: masked Keccak round, identical inputs, random labels | masked | 1898 (940 / 958) | 2732 | 3.7 (pass) | 3.7 (pass) | 3.7 (pass) |
| Re-encryption compare, interval check of two coefficients, shares separated | masked | 2992 (1453 / 1539) | 3077 | 3.6 (pass) | 3.6 (pass) | 3.6 (pass) |
| Re-encryption compare, interval check, broken mask | broken | 2092 (1453 / 639) | 169 | 54.5 (FAIL) | 53.3 (FAIL) | 66.1 (FAIL) |
| Re-encryption sampling, masked centred binomial (B2A), two coefficients of cbd_poly, shares separated | masked | 2992 (1453 / 1539) | 1156 | 3.1 (pass) | 3.2 (pass) | 3.0 (pass) |
| Re-encryption sampling, masked centred binomial, broken mask | broken | 2992 (1453 / 1539) | 304 | 10.4 (FAIL) | 9.3 (FAIL) | 9.4 (FAIL) |
| Masked sponge, first-block absorb of 32 shared bytes, shares separated | masked | 1992 (1004 / 988) | 2122 | 3.6 (pass) | 3.6 (pass) | 3.6 (pass) |
| Masked sponge absorb, second seed (52) | masked | 1992 (1033 / 959) | 2122 | 3.4 (pass) | 3.5 (pass) | 3.5 (pass) |
| Masked sponge absorb, broken mask (input recombined) | brokens | 1992 (1004 / 988) | 1917 | 61.7 (FAIL) | 53.6 (FAIL) | 61.3 (FAIL) |
| Masked sponge, squeeze of 32 bytes, shares separated | masked | 1992 (1004 / 988) | 602 | 3.1 (pass) | 3.3 (pass) | 3.1 (pass) |
| Masked sponge squeeze, broken mask (lanes recombined) | brokens | 1992 (1004 / 988) | 441 | 80.6 (FAIL) | 33.6 (FAIL) | 58.3 (FAIL) |
| Key choice on shares (K' or the rejection key), shares separated | masked | 1992 (1004 / 988) | 624 | 3.4 (pass) | 3.3 (pass) | 3.3 (pass) |
| Key choice, broken mask (on the recombined keys) | brokens | 1992 (1004 / 988) | 147 | 42.7 (FAIL) | 29.6 (FAIL) | 31.1 (FAIL) |
| Refresh of z's shares with the random-word feed, shares separated | masked | 1992 (1004 / 988) | 982 | 3.2 (pass) | 3.3 (pass) | 3.3 (pass) |
| Refresh of z's shares, broken mask (z recombined) | brokens | 1992 (1004 / 988) | 486 | 37.8 (FAIL) | 22.8 (FAIL) | 35.2 (FAIL) |
| Key load from share records (copies, refresh of s and z), shares separated | masked | 1992 (971 / 1021) | 3849 | 4.0 (pass) | 4.0 (pass) | 4.0 (pass) |
| Key load, broken mask (the share records recombined) | brokens | 1992 (971 / 1021) | 2928 | 55.6 (FAIL) | 31.2 (FAIL) | 53.1 (FAIL) |
