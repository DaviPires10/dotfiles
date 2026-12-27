#include <X11/Xlib.h>
#include <X11/keysym.h>
#include <X11/extensions/record.h>
#include <signal.h>
#include <stdint.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include <sys/prctl.h>
#include <sys/wait.h>
#include <unistd.h>

static Display *ctrl;
static KeyCode escape_code;
static const char *target;
static const char *method;
static const char *helper_path;
static int px, py, pw, ph;

static void spawn_helper(const char *action) {
    pid_t pid = fork();
    if (pid == 0) {
        if (fork() == 0) {
            execlp("bash", "bash", helper_path, action, (char *)NULL);
            _exit(127);
        }
        _exit(0);
    }
    if (pid > 0) {
        waitpid(pid, NULL, 0);
    }
}

static void close_popup(void) {
    pid_t pid = fork();
    if (pid == 0) {
        execlp("quickshell", "quickshell", "ipc", "call", target, method, (char *)NULL);
        _exit(127);
    }
    if (pid > 0) {
        waitpid(pid, NULL, 0);
    }
    /* Keep listening while the popup stays open; Quickshell stops the
       watcher when the popup actually closes. */
}

static void on_record(XPointer closure, XRecordInterceptData *hook) {
    (void)closure;
    if (hook->category != XRecordFromServer || hook->client_swapped) {
        XRecordFreeData(hook);
        return;
    }

    /* XRecord hands back raw wire events, not Xlib's XEvent union. */
    const unsigned char *data = hook->data;
    unsigned long len = hook->data_len * 4;
    int type = data[0] & 0x7f;
    int detail = data[1];
    int x = 0, y = 0;
    if (len >= 24) {
        int16_t sx = 0, sy = 0;
        memcpy(&sx, data + 20, sizeof(sx));
        memcpy(&sy, data + 22, sizeof(sy));
        x = sx;
        y = sy;
    }
    XRecordFreeData(hook);

    if (type == KeyPress && (KeyCode)detail == escape_code) {
        close_popup();
    } else if (type == ButtonPress && detail == 1) {
        int inside = pw > 0 && ph > 0
            && x >= px && x < px + pw
            && y >= py && y < py + ph;
        spawn_helper(inside ? "focus-popup" : "focus-outside");
    }
}

int main(int argc, char **argv) {
    if (argc < 7) {
        fprintf(stderr, "usage: %s <target> <method> <x> <y> <w> <h>\n", argv[0]);
        return 2;
    }
    target = argv[1];
    method = argv[2];
    px = atoi(argv[3]);
    py = atoi(argv[4]);
    pw = atoi(argv[5]);
    ph = atoi(argv[6]);

    const char *home = getenv("HOME");
    if (!home) return 1;
    char helper[1024];
    snprintf(helper, sizeof(helper), "%s/.local/share/bin/quickshell-controlcenter.sh", home);
    helper_path = helper;

    prctl(PR_SET_PDEATHSIG, SIGTERM);
    if (getppid() == 1) return 0;

    ctrl = XOpenDisplay(NULL);
    if (!ctrl) return 1;

    int major = 0, minor = 0;
    if (!XRecordQueryVersion(ctrl, &major, &minor)) {
        XCloseDisplay(ctrl);
        return 1;
    }

    escape_code = XKeysymToKeycode(ctrl, XK_Escape);
    XRecordRange *range = XRecordAllocRange();
    if (!range) {
        XCloseDisplay(ctrl);
        return 1;
    }
    range->device_events.first = KeyPress;
    range->device_events.last = ButtonPress;
    XRecordClientSpec clients = XRecordAllClients;
    XRecordContext context = XRecordCreateContext(ctrl, 0, &clients, 1, &range, 1);
    XFree(range);
    if (!context) {
        XCloseDisplay(ctrl);
        return 1;
    }

    XSync(ctrl, False);
    XRecordEnableContext(ctrl, context, on_record, NULL);
    XRecordFreeContext(ctrl, context);
    XCloseDisplay(ctrl);
    return 0;
}
