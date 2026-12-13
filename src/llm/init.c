/* SPDX-License-Identifier: GPL-2.0-or-later */
/* Guest init for the Qwen3-0.6B open-runtime generation test. */
#include <math.h>
#include <stdio.h>
#include <stdlib.h>
#include <sys/mount.h>
#include <sys/reboot.h>
#include <sys/wait.h>
#include <unistd.h>

static int generate(void)
{
    int status;
    pid_t child = fork();

    if (!child) {
        /* Keep runtime progress output off the serial terminal. */
        if (!freopen("/tmp/runtime.log", "w", stderr)) {
            _exit(127);
        }
        execl("/lib/ld-linux-aarch64.so.1", "ld.so", "--library-path", "/lib",
              "/runtime", "-m", "/model", "--ctx-size", "32",
              "--ubatch-size", "8", "--threads", "1", "--cpu-mask", "0",
              "--npu-mask", "1", "--no-tune", "--attention-tile", "256",
              "run", "--temp", "0", "-n", "8", "--stats",
              "-p", "The capital of France is", NULL);
        perror("runtime");
        _exit(127);
    }
    if (child < 0 || waitpid(child, &status, 0) < 0 ||
        !WIFEXITED(status) || WEXITSTATUS(status)) {
        FILE *log = fopen("/tmp/runtime.log", "r");
        int c;

        if (log) {
            while ((c = fgetc(log)) != EOF) {
                putchar(c);
            }
            fclose(log);
        }
        return 1;
    }
    /* Temperature zero with default penalties selects the first maximum. */
    for (int pos = 5; pos < 13; pos++) {
        char path[80];
        float value, maximum = -INFINITY;
        unsigned token = 0, best = 0;
        FILE *f;

        snprintf(path, sizeof(path), "/tmp/trace/p%d-l-1-logits.f32", pos);
        f = fopen(path, "rb");
        if (!f) {
            perror(path);
            return 1;
        }
        while (fread(&value, sizeof(value), 1, f) == 1) {
            if (!isfinite(value)) {
                fclose(f);
                return 1;
            }
            if (value > maximum) {
                maximum = value;
                best = token;
            }
            token++;
        }
        fclose(f);
        if (token != 151936) {
            return 1;
        }
        printf("LLM position=%d token=%u\n", pos, best);
    }
    return 0;
}

int main(void)
{
    setvbuf(stdout, NULL, _IONBF, 0);
    mount("proc", "/proc", "proc", 0, NULL);
    mount("sysfs", "/sys", "sysfs", 0, NULL);
    mount("devtmpfs", "/dev", "devtmpfs", 0, NULL);
    mount("tmpfs", "/tmp", "tmpfs", 0, "size=256m");
    setenv("OMP_WAIT_POLICY", "PASSIVE", 1);
    setenv("GOMP_SPINCOUNT", "0", 1);
    setenv("XDG_CACHE_HOME", "/tmp/cache", 1);
    setenv("OPEN_RKNPU2_TRACE_DIR", "/tmp/trace", 1);
    puts(generate() ? "LLM GUEST FAIL" : "LLM GUEST PASS");
    sync();
    reboot(RB_POWER_OFF);
    for (;;) {
        pause();
    }
}
