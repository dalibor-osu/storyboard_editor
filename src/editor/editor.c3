module storyboard_editor::editor;

import rl;
import std::io::path;
import storyboard_editor::osb;
import storyboard_editor::util;
import storyboard_editor::parser;
import storyboard_editor::editor::audio_handler;

struct Editor {
    Allocator allocator;
    double windowTime;

    AudioHandler audio;
    SceneHandler scene;
}

fn void? Editor.init(&self, Allocator allocator) {
    self.allocator = allocator;

    rl::setTraceLogLevel(rl::LOG_WARNING);
    rl::setConfigFlags(rl::FLAG_WINDOW_RESIZABLE);
    rl::initWindow(1280, 720, "storyboard_editor");
    rl::initAudioDevice();
    rl::setExitKey(rl::KEY_NULL);

    self.audio.init();
    self.scene.init(self)!;
}

fn void Editor.deinit(&self) {
    self.audio.deinit();
    self.scene.deinit();

    rl::closeAudioDevice();
    rl::closeWindow();
}


fn void? Editor.runRenderLoop(&self) {
    while MAIN: (!rl::windowShouldClose()) {
        self.scene.update()!;

        rl::beginDrawing();
        rl::clearBackground(rl::BLACK);
        self.scene.render()!;
        rl::endDrawing();
    }
}
