### SHA-512-crypt: qemu

5,000 rounds, 48-byte password, 16-byte salt. 16 fresh processes per provider, five subsequent samples per process. Times in ms, nearest-rank quantiles. Every result matched the synthetic password record.

| Provider | First p50 | First p95 | Subsequent p50 | Subsequent p95 |
|---|---:|---:|---:|---:|
| musl | 16.655 | 16.732 | 14.657 | 14.702 |
| libxcrypt | 6.694 | 7.102 | 5.102 | 5.489 |
| stream | 47.079 | 47.227 | 45.574 | 45.681 |
| mooncrypt | 56.618 | 57.42 | 54.376 | 55.146 |
| scalar | 15.448 | 15.56 | 13.565 | 13.653 |
| mooncry | 65.135 | 65.36 | 63.003 | 63.191 |
| mbhash | 58.794 | 58.996 | 56.211 | 56.498 |
| core | 496.556 | 498.412 | 494.184 | 495.82 |
