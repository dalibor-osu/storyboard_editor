module storyboard_editor;

import rl;
import std::io;
import std::io::path;
import storyboard_editor::osu::storyboard;
import storyboard_editor::editor;


fn int runApp(String[] args) {
    Editor editor;
    if (catch editor.init(mem)) {
        io::printn("Failed to init editor");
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
