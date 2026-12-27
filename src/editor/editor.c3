module storyboard_editor::editor;

import rl;
import std::io::path;
import storyboard_editor::osu::storyboard;
import storyboard_editor::util;
import storyboard_editor::async;
import storyboard_editor::parser;
import storyboard_editor::editor::audio_handler;

struct Editor {
    Allocator allocator;
    double windowTime;
    bool isCloseRequested;
    Vector2i windowSize;

    JobSystem jobs;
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

    self.jobs.init()!;
    self.audio.init();
    self.scene.init(self)!;
    self.windowSize = util::getScreenSize();
}

fn void Editor.deinit(&self) {
    self.audio.deinit();
    self.scene.deinit();
    self.jobs.deinit();

    rl::closeAudioDevice();
    rl::closeWindow();
}


fn void? Editor.runRenderLoop(&self) {
    while MAIN: (!self.isCloseRequested && !rl::windowShouldClose()) {
        if (rl::isWindowResized()) {
            self.windowSize = util::getScreenSize();
            self.scene.needsLayout = true;
        }
        self.jobs.update();
        self.scene.update()!;

        UiContext ui;
        ui.begin(self.windowSize.x, self.windowSize.y, rl::getMousePosition());
        self.scene.layout(&ui);

        rl::beginDrawing();
        rl::clearBackground(rl::BLACK);
        self.scene.render(&ui)!;
        rl::endDrawing();
    }
}

fn void Editor.requestClose(&self) => self.isCloseRequested = true;
