### SHA-512-crypt: native

5,000 rounds, 48-byte password, 16-byte salt. 18 fresh processes per provider, five subsequent samples per process. Times in ms, nearest-rank quantiles. Every result matched the synthetic password record.

| Provider | First p50 | First p95 | Subsequent p50 | Subsequent p95 |
|---|---:|---:|---:|---:|
| musl | 4.56 | 4.578 | 4.532 | 4.55 |
| libxcrypt | 2.327 | 2.35 | 2.305 | 2.326 |
| stream | 6.679 | 6.755 | 6.639 | 6.695 |
| mooncrypt | 7.473 | 7.63 | 7.423 | 7.477 |
| scalar | 3.124 | 3.143 | 3.101 | 3.124 |
| mooncry | 8.076 | 8.2 | 8.03 | 8.073 |
| mbhash | 7.928 | 8.068 | 7.876 | 7.94 |
| core | 49.799 | 50.088 | 49.524 | 49.83 |
| patched | 2.88 | 3.182 | 2.857 | 2.88 |
