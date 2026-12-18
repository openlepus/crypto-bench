| Backend/mode | p50 ms / million iterations | p95 ms | malloc calls | malloc requested bytes |
|---|---:|---:|---:|---:|
| llvm/shuffle | 14.514 | 14.675 | 1000000 | 112000000 |
| native/shuffle | 1.774 | 1.799 | 0 | 0 |
| llvm/lanes | 0.509 | 0.555 | 0 | 0 |
| native/lanes | 1.18 | 1.203 | 0 | 0 |
