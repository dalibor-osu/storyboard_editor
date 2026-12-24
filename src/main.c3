module storyboard_editor;

import std::io;
import rl;
import storyboard_editor::osb;
import storyboard_editor::editor;

fn int runApp() {
    Path? path = "test_storyboards/world_execute/Mili - world.execute(me); (Exile-).osb".to_absolute_path(mem);
    if (catch path) {
        io::printn("Invalid osb path");
        return 1;
    }
    defer path.free(mem);

    Path? musicPath = "test_storyboards/world_execute/audio.mp3".to_absolute_path(mem);
    if (catch musicPath) {
        io::printn("Invalid music path");
        return 1;
    }
    defer musicPath.free(mem);

    Editor editor;
    editor.init(mem);
    defer editor.deinit();

    if (catch excuse = editor.loadStoryboard(path)) {
        io::printn("Failed to load storyboard");
        return 1;
    }

    editor.audio.loadAndPlayMusic(musicPath);

    if (catch excuse = editor.runRenderLoop()) {
        return 1;
    }

    return 0;
}

fn int main(String[] args) {
    mem::@report_heap_allocs_in_scope() {
        return runApp();
    };

    return runApp();
}
