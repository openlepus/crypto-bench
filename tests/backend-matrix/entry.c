#include <stdint.h>

#ifdef MATRIX_C
extern void moonbit_init(void);
extern void moonbit_runtime_init(int argc, char **argv);
extern int32_t crypt_bench(void);
#else
extern int crypt_init(int argc, char **argv);
extern void crypt_bench(void);
#endif

int main(int argc, char **argv) {
#ifdef MATRIX_C
    moonbit_init();
    moonbit_runtime_init(argc, argv);
#else
    if (crypt_init(argc, argv)) return 1;
#endif
    crypt_bench();
    return 0;
}
