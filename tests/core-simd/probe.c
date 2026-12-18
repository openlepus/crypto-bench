#include <stddef.h>
#include <stdint.h>
#include <time.h>

static int64_t calls;
static int64_t bytes;

#ifdef COUNT_ALLOCATIONS
extern void *__real_moonbit_malloc(size_t size);
void *__wrap_moonbit_malloc(size_t size) {
    calls++;
    bytes += (int64_t)size;
    return __real_moonbit_malloc(size);
}
#endif

void probe_reset(void) { calls = 0; bytes = 0; }
int64_t probe_calls(void) { return calls; }
int64_t probe_bytes(void) { return bytes; }
int64_t sample_usec(void) {
    struct timespec ts;
    clock_gettime(CLOCK_MONOTONIC, &ts);
    return ts.tv_sec * 1000000LL + ts.tv_nsec / 1000;
}
