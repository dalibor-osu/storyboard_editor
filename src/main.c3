module storyboard_editor;

import storyboard_editor::config;
import storyboard_editor::editor;

const String APP_NAME = "storyboard_editor";

fn int runApp(String[] args) {
    config::load();
    defer config::free();

    logger::init();
    defer logger::deinit();

    Editor editor;
    if (catch editor.init(mem)) {
        return 1;
    }

    defer editor.deinit();

    if (catch excuse = editor.runRenderLoop()) {
        return 1;
    }

    return 0;
}

fn int main(String[] args) {
    // mem::@report_heap_allocs_in_scope() {
    //     return runApp(args);
    // };

    return runApp(args);
}
