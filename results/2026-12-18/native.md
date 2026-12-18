### SHA-512-crypt: native

5,000 rounds, 48-byte password, 16-byte salt. 16 fresh processes per provider, five subsequent samples per process. Times in ms, nearest-rank quantiles. Every result matched the synthetic password record.

| Provider | First p50 | First p95 | Subsequent p50 | Subsequent p95 |
|---|---:|---:|---:|---:|
| musl | 4.542 | 4.554 | 4.531 | 4.548 |
| libxcrypt | 2.126 | 2.142 | 2.111 | 2.124 |
| stream | 5.479 | 5.61 | 5.472 | 5.597 |
| mooncrypt | 6.002 | 6.135 | 5.989 | 6.125 |
| scalar | 2.566 | 2.576 | 2.558 | 2.572 |
| mooncry | 6.562 | 6.594 | 6.549 | 6.566 |
| mbhash | 6.44 | 6.651 | 6.425 | 6.614 |
| core | 41.904 | 42.415 | 41.608 | 41.911 |
