module storyboard_editor::editor;

import rl;
import std::io::path;
import storyboard_editor::osb;
import storyboard_editor::util;
import storyboard_editor::parser;
import storyboard_editor::editor::audio_handler;
import storyboard_editor::editor::input_handler;

struct Editor {
    Allocator allocator;
    EditorState state;
    rl::RenderTexture2D viewport;

    AudioHandler audio;
    SceneHandler scene;
}

fn void? Editor.init(&self, Allocator allocator) {
    self.allocator = allocator;
    self.state.init(allocator);

    rl::setTraceLogLevel(rl::LOG_WARNING);
    rl::setConfigFlags(rl::FLAG_WINDOW_RESIZABLE);
    rl::initWindow(1280, 720, "storyboard_editor");
    rl::initAudioDevice();

    self.audio.init();
    self.scene.init(self);
}

fn void Editor.deinit(&self) {
    self.state.deinit();
    self.audio.deinit();
    self.scene.deinit();

    rl::unloadRenderTexture(self.viewport);
    rl::closeAudioDevice();
    rl::closeWindow();
}

fn void? Editor.loadStoryboard(&self, Path path) {
    if (self.state.currentStoryboard != null) {
        self.unloadStoryboard();
    }

    Storyboard* storyboard = parser::parse(path)!;
    self.state.currentStoryboard = storyboard;
    self.loadTextures()!;
}

fn void Editor.unloadStoryboard(&self) {
    if (self.state.currentStoryboard == null) return;

    self.unloadTextures();
    self.state.currentStoryboard.free();
    mem::free(self.state.currentStoryboard);
    self.state.currentStoryboard = null;
}

fn void? Editor.loadTextures(&self) {
    EditorState* state = &self.state;
    Storyboard* storyboard = self.state.currentStoryboard;
    @pool() {
        foreach (obj : state.currentStoryboard.objects) {
            if (obj.type == OsbObjectType.SPRITE) {
                if (state.textureMap.has_key(obj.info.pathHash)) continue;
                Path? imagePath = storyboard.path.parent().append(tmem, obj.info.filePath);
                if (catch excuse = imagePath) {
                    io::printfn("Failed to resolve image path: %s | %s", obj.info.filePath, excuse.description);
                    return excuse~;
                }
                rl::Image image = rl::loadImage(imagePath.zstr_tcopy());
                rl::Texture2D texture = rl::loadTextureFromImage(image);
                rl::unloadImage(image);
                state.textureMap.set(obj.info.pathHash, texture);
                continue;
            }

            for (uint i = 0; i < obj.animationInfo.frameCount; i++) {
                String framePath = obj.getFramePath(tmem, i);
                if (state.textureMap.has_key(util::textureKey(framePath))) continue;

                Path? imagePath = storyboard.path.parent().append(tmem, framePath);
                if (catch excuse = imagePath) {
                    io::printfn("Failed to resolve image path: %s | %s", obj.info.filePath, excuse.description);
                    return excuse~;
                }
                rl::Image image = rl::loadImage(imagePath.zstr_tcopy());
                rl::Texture2D texture = rl::loadTextureFromImage(image);
                rl::unloadImage(image);
                state.textureMap.set(util::textureKey(framePath), texture);
            }
        }
    };
    self.state.areTexturesLoaded = true;
}

fn void Editor.unloadTextures(&self) {
    self.state.unloadTextures();
}

fn void? Editor.runRenderLoop(&self) {
    while MAIN: (!rl::windowShouldClose()) {
        // self.scene.update()!;
        //
        // rl::beginDrawing();
        // defer rl::endDrawing();
        // rl::clearBackground(rl::BLACK);
        // self.scene.render()!;
        self.renderFrame()!;
    }
}

fn void? Editor.renderFrame(&self) {
    self.audio.updateMusic();
    self.state.windowTime = rl::getTime();
    self.state.musicTime = self.audio.getMusicTime();
    self.state.view = fitViewport(rl::getScreenWidth(), rl::getScreenHeight());

    input_handler::handleInput(self)!;

    if (self.viewport.texture.width != (int)self.state.view.width || self.viewport.texture.height != (int)self.state.view.height) {
        if (self.viewport.id != 0) rl::unloadRenderTexture(self.viewport);
        self.viewport = rl::loadRenderTexture((int)self.state.view.width, (int)self.state.view.height);
    }

    rl::Vector2 offset = { self.state.view.x, self.state.view.y };
    rl::beginTextureMode(self.viewport);
    {
        rl::clearBackground(rl::BLACK);
        long osbTime = (long)(self.state.musicTime * 1000);
        foreach (obj : self.state.currentStoryboard.objects) {
            if (catch excuse = obj.render(&self.state, osbTime)) {
                io::printfn("Failed to render object: %s", excuse.description);
                rl::endTextureMode();
                return excuse~;
            }
        }
        rl::endBlendMode();
    }
    rl::endTextureMode();

    rl::beginDrawing();
    {
        rl::clearBackground(rl::BLACK);
        rl::beginBlendMode(rl::BLEND_ALPHA_PREMULTIPLY);
        {
            rl::drawTextureRec(self.viewport.texture, { 0, 0, self.state.view.width, -self.state.view.height }, offset, rl::WHITE);
        }
        rl::endBlendMode();
        rl::drawFps(10, 10);
    }
    rl::endDrawing();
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
