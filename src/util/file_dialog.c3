module storyboard_editor::util::file_dialog;

import std::thread, std::atomic::types;
import rl, nfd;

enum DialogType {
    FILE,
    DIR
}

struct DialogJob {
    Thread thread;
    Atomic{bool} done;
    DialogType type;
    void* window;
    String path;
    fault error;
}

fn void? DialogJob.start(&self, DialogType type) {
    *self = { .type = type, .window = rl::getWindowHandle() };
    self.thread.create(&runDialog, self)!;
}

fn int runDialog(void* arg) @private {
    DialogJob* job = arg;
    defer job.done.store(true);

    @pool_init(mem, 64 * 1024) {
        if (catch excuse = pickPath(job)) job.error = excuse;
    };
    return 0;
}

fn void? pickPath(DialogJob* job) @private {
    nfd::init()!;
    defer nfd::quit();

    nfd::WindowHandle parent = { WINDOWS, job.window };
    switch (job.type) {
        case FILE:
            job.path = nfd::openFile(mem, parent: parent)!;
        case DIR:
            job.path = nfd::pickFolder(mem, parent: parent)!;
    }
}
