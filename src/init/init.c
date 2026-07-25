#define _GNU_SOURCE

#include <dirent.h>
#include <errno.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include <sys/mount.h>
#include <sys/stat.h>
#include <sys/types.h>
#include <sys/wait.h>
#include <unistd.h>

static void mount_guest_fs(const char *source, const char *target,
                           const char *type)
{
    if (mount(source, target, type, 0, NULL) && errno != EBUSY) {
        printf("RK3588-RKNPU-TEST mount %s failed: %s\n", target,
               strerror(errno));
    }
}
static void list_directory(const char *path)
{
    DIR *directory = opendir(path);
    struct dirent *entry;

    if (!directory) {
        printf("RK3588-RKNPU-TEST directory %s unavailable: %s\n", path,
               strerror(errno));
        return;
    }
    while ((entry = readdir(directory))) {
        if (entry->d_name[0] != '.') {
            printf("RK3588-RKNPU-TEST %s/%s\n", path, entry->d_name);
        }
    }
    closedir(directory);
}

int main(void)
{
    static char *const argv[] = {
        "/opt/yolov8/rknn_yolov8_image",
        "/opt/yolov8/model/yolov8.rknn",
        "/opt/yolov8/validation/tennis-ball-close.jpg",
        NULL,
    };
    pid_t child;
    int status;

    setvbuf(stdout, NULL, _IONBF, 0);
    setvbuf(stderr, NULL, _IONBF, 0);
    mount_guest_fs("proc", "/proc", "proc");
    mount_guest_fs("sysfs", "/sys", "sysfs");
    mount_guest_fs("devtmpfs", "/dev", "devtmpfs");
    mkdir("/dev/dri", 0755);

    printf("RK3588-RKNPU-TEST init reached\n");
    list_directory("/dev/dri");
    setenv("LD_LIBRARY_PATH",
           "/opt/yolov8/lib:/lib/aarch64-linux-gnu:"
           "/usr/lib/aarch64-linux-gnu",
           1);

    child = fork();
    if (child == 0) {
        if (chdir("/opt/yolov8")) {
            printf("RK3588-RKNPU-TEST chdir failed: %s\n", strerror(errno));
            _exit(127);
        }
        execv(argv[0], argv);
        printf("RK3588-RKNPU-TEST exec failed: %s\n", strerror(errno));
        _exit(127);
    }
    if (child < 0) {
        printf("RK3588-RKNPU-TEST fork failed: %s\n", strerror(errno));
        status = 127 << 8;
    } else if (waitpid(child, &status, 0) < 0) {
        printf("RK3588-RKNPU-TEST wait failed: %s\n", strerror(errno));
        status = 127 << 8;
    }

    if (WIFEXITED(status)) {
        printf("RK3588-RKNPU-TEST workload exit=%d\n", WEXITSTATUS(status));
    } else if (WIFSIGNALED(status)) {
        printf("RK3588-RKNPU-TEST workload signal=%d\n", WTERMSIG(status));
    }

    for (;;) {
        pause();
    }
}
