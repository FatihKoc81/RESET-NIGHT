/* Ephemeral native Android emulator input fixture. Creates a true Linux
 * evdev/uinput controller, recognized by Android InputReader as a physical HID.
 * No application private data involved. Never run on a personal device. */
#include <errno.h>
#include <fcntl.h>
#include <linux/input.h>
#include <linux/uinput.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include <sys/ioctl.h>
#include <unistd.h>

static void require(int rc, const char *what) {
    if (rc < 0) { perror(what); exit(2); }
}
static void emit(int fd, unsigned short type, unsigned short code, int value) {
    struct input_event e = {0};
    e.type = type; e.code = code; e.value = value;
    require((int)write(fd, &e, sizeof(e)), "write event");
}
static void sync_event(int fd) { emit(fd, EV_SYN, SYN_REPORT, 0); }

int main(int argc, char **argv) {
    int digital = argc > 1 && !strcmp(argv[1], "digital");
    int fd = open("/dev/uinput", O_WRONLY | O_NONBLOCK);
    if (fd < 0) fd = open("/dev/input/uinput", O_WRONLY | O_NONBLOCK);
    require(fd, "open /dev/uinput");
    require(ioctl(fd, UI_SET_EVBIT, EV_SYN), "EV_SYN");
    require(ioctl(fd, UI_SET_EVBIT, EV_KEY), "EV_KEY");
    require(ioctl(fd, UI_SET_EVBIT, EV_ABS), "EV_ABS");
    int buttons[] = { BTN_SOUTH, BTN_EAST, BTN_NORTH, BTN_WEST, BTN_TL, BTN_TR,
        BTN_TL2, BTN_TR2, BTN_SELECT, BTN_START, BTN_MODE, BTN_THUMBL,
        BTN_THUMBR, BTN_DPAD_UP, BTN_DPAD_DOWN, BTN_DPAD_LEFT, BTN_DPAD_RIGHT };
    for (unsigned int i=0;i<sizeof(buttons)/sizeof(buttons[0]);i++)
        require(ioctl(fd, UI_SET_KEYBIT, buttons[i]), "set gamepad key");
    // AOSP Generic.kl maps these Linux cursor keys to Android DPAD_*.
    // BTN_DPAD_* 544–547 are not mapped by the emulator generic profile.
    if (digital) {
        int dpad[] = { KEY_UP, KEY_DOWN, KEY_LEFT, KEY_RIGHT };
        for (unsigned int i=0;i<sizeof(dpad)/sizeof(dpad[0]);i++)
            require(ioctl(fd, UI_SET_KEYBIT, dpad[i]), "set digital D-pad key");
    }
    int axes[] = { ABS_X, ABS_Y, ABS_RX, ABS_RY, ABS_Z, ABS_RZ, ABS_HAT0X, ABS_HAT0Y };
    struct uinput_user_dev d;
    memset(&d, 0, sizeof(d));
    snprintf(d.name, sizeof(d.name), "RN QA USB Controller");
    d.id.bustype = BUS_USB;
    d.id.vendor = digital ? 0x4321 : 0x045e;
    d.id.product = digital ? 0x1234 : 0x028e;
    d.id.version = 0x0110;
    for (unsigned int i=0;i<sizeof(axes)/sizeof(axes[0]);i++) {
        int a = axes[i];
        if (digital && (a == ABS_Z || a == ABS_RZ || a == ABS_HAT0X || a == ABS_HAT0Y)) continue;
        require(ioctl(fd, UI_SET_ABSBIT, a), "set gamepad axis");
        if (a == ABS_HAT0X || a == ABS_HAT0Y) {
            d.absmin[a] = -1; d.absmax[a] = 1;
        } else if (a == ABS_Z || a == ABS_RZ) {
            d.absmin[a] = 0; d.absmax[a] = 255;
        } else {
            d.absmin[a] = -32768; d.absmax[a] = 32767; d.absflat[a] = 128;
        }
    }
    require((int)write(fd, &d, sizeof(d)), "uinput setup");
    require(ioctl(fd, UI_DEV_CREATE), "uinput create");
    sleep(2);
    puts("READY RN QA USB Controller"); fflush(stdout);
    char line[100], cmd[12];
    int code, value;
    while (fgets(line, sizeof(line), stdin)) {
        if (!strncmp(line, "quit", 4)) break;
        if (sscanf(line, "%11s %d %d", cmd, &code, &value) == 3) {
            if (!strcmp(cmd, "key")) emit(fd, EV_KEY, (unsigned short)code, value);
            else if (!strcmp(cmd, "axis")) emit(fd, EV_ABS, (unsigned short)code, value);
            else continue;
            sync_event(fd); puts("OK"); fflush(stdout);
        } else if (sscanf(line, "%11s %d", cmd, &code) == 2 && !strcmp(cmd, "tap")) {
            emit(fd, EV_KEY, (unsigned short)code, 1); sync_event(fd);
            usleep(180000);
            emit(fd, EV_KEY, (unsigned short)code, 0); sync_event(fd);
            puts("OK"); fflush(stdout);
        }
    }
    ioctl(fd, UI_DEV_DESTROY); close(fd);
    return 0;
}
