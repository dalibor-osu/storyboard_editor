module storyboard_editor::editor;

import rl;
import std::io::path;
import storyboard_editor::osb;
import storyboard_editor::util;
import storyboard_editor::parser;
import storyboard_editor::editor::audio_handler;

struct Editor {
    Allocator allocator;
    rl::RenderTexture2D viewport;
    rl::Rectangle view;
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

    rl::unloadRenderTexture(self.viewport);
    rl::closeAudioDevice();
    rl::closeWindow();
}


fn void? Editor.runRenderLoop(&self) {
    while MAIN: (!rl::windowShouldClose()) {
        self.scene.update()!;

        self.view = fitViewport(rl::getScreenWidth(), rl::getScreenHeight());

        if (self.viewport.texture.width != (int)self.view.width || self.viewport.texture.height != (int)self.view.height) {
            if (self.viewport.id != 0) rl::unloadRenderTexture(self.viewport);
            self.viewport = rl::loadRenderTexture((int)self.view.width, (int)self.view.height);
        }

        rl::beginDrawing();
        defer rl::endDrawing();
        rl::clearBackground(rl::BLACK);
        self.scene.render()!;
    }
}

<*
 Calculates 16:9 viewport size based on provided width and height of the target draw area. Thanks Claude.
*>
fn rl::Rectangle fitViewport(int sw, int sh) @private {
    int w = sw;
    int h = sw * 9 / 16;

    if (sw * 9 > sh * 16) {
        w = sh * 16 / 9;
        h = sh;
    }

    w = max(w, 1);
    h = max(h, 1);

    return { (float)((sw - w) / 2), (float)((sh - h) / 2), (float)w, (float)h };
}
