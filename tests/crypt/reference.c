#ifdef BENCH_MUSL
struct crypt_data { int initialized; char buf[256]; };
extern char *crypt_r(const char *, const char *, struct crypt_data *);
#else
#include <crypt.h>
#endif
#include <stdint.h>
#include <stdio.h>
#include <string.h>
#include <time.h>

static int64_t tick(void) {
    struct timespec ts;
    clock_gettime(CLOCK_MONOTONIC, &ts);
    return ts.tv_sec * 1000000LL + ts.tv_nsec / 1000;
}

int main(void) {
    const char *password = "0123456789abcdef0123456789abcdef0123456789abcdef";
    const char *expected = "$6$abcdefghijklmnop$hPVHUjj.WkyhRiqp7p3tbWOsvshqXCC6KyDh7KJQdlM39dABsDdSmWavf/Qv3opUJiHq4IH2urKlymTdRz0yu/";
    struct crypt_data data = {0};
    for (int i = 0; i < 6; i++) {
        int64_t start = tick();
        char *value = crypt_r(password, expected, &data);
        int ok = value && !strcmp(value, expected);
        int64_t us = tick() - start;
        if (!ok) return 1;
        printf("COST moon %d %lld 0\n", i, (long long)us);
    }
    return 0;
}
