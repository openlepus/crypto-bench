### SHA-512-crypt: qemu

5,000 rounds, 48-byte password, 16-byte salt. 18 fresh processes per provider, five subsequent samples per process. Times in ms, nearest-rank quantiles. Every result matched the synthetic password record.

| Provider | First p50 | First p95 | Subsequent p50 | Subsequent p95 |
|---|---:|---:|---:|---:|
| musl | 19.023 | 19.246 | 16.552 | 16.685 |
| libxcrypt | 8.39 | 8.458 | 6.412 | 6.483 |
| stream | 73.225 | 74.944 | 71.292 | 71.582 |
| mooncrypt | 86.281 | 86.748 | 83.554 | 83.962 |
| scalar | 20.739 | 20.781 | 18.243 | 18.347 |
| mooncry | 75.642 | 75.953 | 73.019 | 73.234 |
| mbhash | 82.216 | 82.981 | 79.003 | 79.735 |
| core | 649.974 | 653.242 | 647.097 | 649.848 |
| patched | 21.82 | 21.974 | 19.107 | 19.244 |
