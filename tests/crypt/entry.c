// The generated library entry initializes the runtime and command arguments.
extern int crypt_init(int argc, char **argv);
extern void crypt_bench(void);

int main(int argc, char **argv) {
    if (crypt_init(argc, argv)) return 1;
    crypt_bench();
    return 0;
}
