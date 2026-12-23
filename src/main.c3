module storyboard_editor;

import std::io;
import rl;
import storyboard_editor::osb;

<*
 Calculates 16:9 viewport size based on provided width and height of the target draw area. Thanks Claude.
*>
fn rl::Rectangle fitViewport(int sw, int sh) {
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

fn int runApp() {
    Path? path = "test_storyboards/world_execute/Mili - world.execute(me); (Exile-).osb".to_absolute_path(mem);

    if (catch path) {
        io::printn("Invalid osb path");
        return 1;
    }

    defer path.free(mem);
    Storyboard*? storyboard = parse(path);
    if (catch excuse = storyboard) {
        io::printfn("Failed to parse storyboard: %s", excuse.description);
        return 1;
    }

    defer storyboard.free();
    defer mem::free(storyboard);

    state.init(mem);
    defer state.deinit();

    rl::setTraceLogLevel(rl::LOG_WARNING);
    rl::setConfigFlags(rl::FLAG_WINDOW_RESIZABLE);
    rl::initWindow(1280, 720, "16:9 viewport");
    // rl::setTargetFPS(60);
    defer rl::closeWindow();

    @pool() {
        foreach (obj : storyboard.objects) {
            if (obj.type == OsbObjectType.SPRITE) {
                if (state.textureMap.has_key(obj.info.pathHash)) continue;
                Path? imagePath = storyboard.path.parent().append(tmem, obj.info.filePath);
                if (catch excuse = imagePath) {
                    io::printfn("Failed to resolve image path: %s | %s", obj.info.filePath, excuse.description);
                    return 1;
                }
                rl::Image image       = rl::loadImage(imagePath.zstr_tcopy());
                rl::Texture2D texture = rl::loadTextureFromImage(image);
                rl::unloadImage(image);
                state.textureMap.set(obj.info.pathHash, texture);
                continue;
            }

            for (uint i = 0; i < obj.animationInfo.frameCount; i++) {
                String framePath = obj.getFramePath(tmem, i);
                if (state.textureMap.has_key(util::textureKey(framePath))) continue;

                Path? imagePath  = storyboard.path.parent().append(tmem, framePath);
                if (catch excuse = imagePath) {
                    io::printfn("Failed to resolve image path: %s | %s", obj.info.filePath, excuse.description);
                    return 1;
                }
                rl::Image image       = rl::loadImage(imagePath.zstr_tcopy());
                rl::Texture2D texture = rl::loadTextureFromImage(image);
                rl::unloadImage(image);
                state.textureMap.set(util::textureKey(framePath), texture);
            }
        }
    };

    rl::initAudioDevice();
    defer rl::closeAudioDevice();

    rl::RenderTexture2D target;
    defer rl::unloadRenderTexture(target);

    rl::Music music = rl::loadMusicStream("test_storyboards/world_execute/audio.mp3");
    defer rl::unloadMusicStream(music);

    bool pause = false;
    rl::playMusicStream(music);
    while MAIN: (!rl::windowShouldClose()) {
        rl::updateMusicStream(music);
        float time = music.getTimePlayed();
        state.view = fitViewport(rl::getScreenWidth(), rl::getScreenHeight());

        float wheelMove = rl::getMouseWheelMove();
        if (wheelMove != 0) {
            time += wheelMove > 0 ? 0.5 : -0.5;
            float totalMusicTime = music.getTimeLength();
            if (time < 0) time = 0;
            if (time > totalMusicTime) time = totalMusicTime;
            rl::seekMusicStream(music, time);
        }

        if (rl::isKeyPressed(rl::KEY_SPACE)) {
            if (pause) {
                rl::resumeMusicStream(music);
            } else {
                rl::pauseMusicStream(music);
            }

            pause = !pause;
        }

        if (rl::isKeyPressed(rl::KEY_LEFT)) {
            time -= rl::isKeyDown(rl::KEY_LEFT_SHIFT) ? 10 : 1;
            if (time < 0) time = 0;
            rl::seekMusicStream(music, time);
        }

        if (rl::isKeyPressed(rl::KEY_RIGHT)) {
            time += rl::isKeyDown(rl::KEY_LEFT_SHIFT) ? 10 : 1;
            float totalMusicTime = music.getTimeLength();
            if (time > totalMusicTime) time = totalMusicTime;
            rl::seekMusicStream(music, time);
        }

        if (target.texture.width != (int)state.view.width || target.texture.height != (int)state.view.height) {
            if (target.id != 0) rl::unloadRenderTexture(target);
            target = rl::loadRenderTexture((int)state.view.width, (int)state.view.height);
        }

        rl::Vector2 offset = { state.view.x, state.view.y };
        rl::beginTextureMode(target);
        {
            rl::clearBackground(rl::BLACK);
            long osbTime = (long)(time * 1000);
            foreach (obj : storyboard.objects) {
                if (catch excuse = obj.render(osbTime)) {
                    io::printfn("Failed to render object: %s", excuse.description);
                    rl::endTextureMode();
                    break MAIN;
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
                rl::drawTextureRec(target.texture, { 0, 0, state.view.width, -state.view.height }, offset, rl::WHITE);
            }
            rl::endBlendMode();
            rl::drawFps(10, 10);
        }
        rl::endDrawing();
    }

    return 0;
}

fn int main(String[] args) {
    // mem::@report_heap_allocs_in_scope() {
    //     return runApp();
    // };

    return runApp();
}
