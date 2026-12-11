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
| Masked Keccak-f[1600], one round, shares separated | masked | 1898 (919 / 979) | 2732 | 4.0 (pass) | 4.1 (pass) | 4.0 (pass) |
| Masked Keccak-f[1600], one round, broken mask (chi on recombined lanes) | brokenk | 1812 (870 / 942) | 8805 | 58.1 (FAIL) | 55.2 (FAIL) | 57.7 (FAIL) |
| Null run: masked Keccak round, identical inputs, random labels | masked | 1898 (940 / 958) | 2732 | 3.7 (pass) | 3.7 (pass) | 3.7 (pass) |
| Re-encryption compare, interval check of two coefficients, shares separated | masked | 2852 (1387 / 1465) | 2962 | 3.6 (pass) | 3.6 (pass) | 3.5 (pass) |
| Re-encryption compare, interval check, broken mask | broken | 1905 (1316 / 589) | 162 | 50.5 (FAIL) | 47.3 (FAIL) | 57.1 (FAIL) |
| Re-encryption sampling, masked centred binomial (B2A) of one coefficient, shares separated | masked | 2854 (1388 / 1466) | 803 | 3.1 (pass) | 3.1 (pass) | 3.1 (pass) |
| Re-encryption sampling, masked centred binomial, broken mask | broken | 2992 (1453 / 1539) | 123 | 10.6 (FAIL) | 10.9 (FAIL) | 8.8 (FAIL) |
| Masked sponge, first-block absorb of 32 shared bytes, shares separated | masked | 2194 (1100 / 1094) | 2134 | 4.4 (pass) | 3.4 (pass) | 3.9 (pass) |
| Masked sponge absorb, broken mask (input recombined) | brokens | 2183 (1093 / 1090) | 1941 | 65.5 (FAIL) | 54.8 (FAIL) | 61.5 (FAIL) |
| Masked sponge, squeeze of 32 bytes, shares separated | masked | 1840 (926 / 914) | 607 | 3.5 (pass) | 3.5 (pass) | 3.5 (pass) |
| Masked sponge squeeze, broken mask (lanes recombined) | brokens | 1777 (881 / 896) | 434 | 80.9 (FAIL) | 32.4 (FAIL) | 50.4 (FAIL) |
| Key choice on shares (K' or the rejection key), shares separated | masked | 1992 (1004 / 988) | 590 | 2.6 (pass) | 2.7 (pass) | 2.6 (pass) |
| Key choice, broken mask (on the recombined keys) | brokens | 1992 (1004 / 988) | 146 | 36.4 (FAIL) | 28.8 (FAIL) | 30.9 (FAIL) |
| Refresh of z's shares with the random-word feed, shares separated | masked | 1992 (1004 / 988) | 923 | 3.2 (pass) | 3.2 (pass) | 3.2 (pass) |
| Refresh of z's shares, broken mask (z recombined) | brokens | 1992 (1004 / 988) | 483 | 27.9 (FAIL) | 23.0 (FAIL) | 28.6 (FAIL) |
