module storyboard_editor::util::file_dialog;

import nfd;

enum DialogType {
    FILE,
    DIR
}

// Should not log using logger module because it is expected to not run on the main thread
fn String? pickPath(DialogType type, void* window) {
    nfd::init()!;
    defer nfd::quit();

    nfd::WindowHandle parent = { WINDOWS, window };
    switch (type) {
        case FILE:
            return nfd::openFile(mem, parent: parent);
        case DIR:
            return nfd::pickFolder(mem, parent: parent);
    }
}
