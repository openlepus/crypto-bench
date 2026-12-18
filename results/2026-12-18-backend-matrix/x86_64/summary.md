| Backend/mode | p50 ms / million iterations | p95 ms | malloc calls | malloc requested bytes |
|---|---:|---:|---:|---:|
| llvm/shuffle | 9.404 | 10.332 | 1000000 | 112000000 |
| native/shuffle | 8.563 | 8.745 | 1000000 | 112000000 |
| llvm/lanes | 0.264 | 0.282 | 0 | 0 |
| native/lanes | 0.561 | 0.593 | 0 | 0 |
| native-ssse3/shuffle | 0.528 | 0.544 | 0 | 0 |
| native-ssse3/lanes | 0.533 | 0.547 | 0 | 0 |
