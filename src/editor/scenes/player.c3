module storyboard_editor::editor::scenes;

import rl;
import std::io::path;
import std::collections::map;
import storyboard_editor::osu::storyboard;
import storyboard_editor::util;
import storyboard_editor::parser;
import storyboard_editor::editor::audio_handler;

struct PlayerInitPayload {
    Path mapsetPath;
}

struct Player (Scene) {
    Editor* editor;
    Path mapsetPath;
    Path osbPath;
    Path osuPath;
    Path audioPath;
    bool areTexturesLoaded;
    TextureMap textureMap;
    Storyboard* currentStoryboard;
    rl::RenderTexture2D viewport;
    rl::Rectangle view;
}

fn void? Player.init(&self, Editor* editor, any initPayload) @dynamic {
    PlayerInitPayload payload = initPayload.as(PlayerInitPayload);
    defer {
        payload.mapsetPath.free(mem);
        mem::free(initPayload);
    }

    self.editor = editor;
    self.mapsetPath = payload.mapsetPath.copy(mem);
    self.areTexturesLoaded = false;
    self.textureMap.init(mem);
    self.currentStoryboard = null;

    io::printfn("Provided mapset path:\t%s", self.mapsetPath);

    if (!mapset::validateMapsetDir(self.mapsetPath)) {
        io::printfn("Provided path doesn't seem to be an osu mapset path: %s", self.mapsetPath);
        return LOAD_ERROR~;
    }

    Path? osbPath = mapset::resolveOsbPath(self.mapsetPath);
    if (catch osbPath) return LOAD_ERROR~;
    self.osbPath = osbPath;
    io::printfn("Resolved osbPath:\t%s", self.osbPath);
    defer catch osbPath.free(mem);

    Path? osuPath = mapset::resolveOsuPath(self.mapsetPath);
    if (catch osuPath) return LOAD_ERROR~;
    self.osuPath = osuPath;
    io::printfn("Resolved osuPath:\t%s", self.osuPath);
    defer catch osuPath.free(mem);

    String? audioFileName = mapset::resolveAudioPathFromOsuFile(self.osuPath);
    if (catch audioFileName) return LOAD_ERROR~;
    io::printfn("Resolved audioFile:\t%s", audioFileName);
    defer audioFileName.free(mem);

    Path? audioPath = self.mapsetPath.append(mem, audioFileName);
    if (catch audioPath) return LOAD_ERROR~;
    self.audioPath = audioPath;
    io::printfn("Resolved audioPath:\t%s", self.audioPath);
    defer catch audioPath.free(mem);


    self.loadStoryboard(self.osbPath)!;
    self.editor.audio.loadAndPlayMusic(self.audioPath);
    self.onResize();
}

fn void? Player.update(&self) @dynamic {
    self.editor.audio.updateMusic();
    handleInput(self)!;
}

fn void Player.onResize(&self) @dynamic {
    self.view = fitViewport(self.editor.windowSize.x, self.editor.windowSize.y);

    if (self.viewport.texture.width != (int)self.view.width || self.viewport.texture.height != (int)self.view.height) {
        if (self.viewport.id != 0) rl::unloadRenderTexture(self.viewport);
        self.viewport = rl::loadRenderTexture((int)self.view.width, (int)self.view.height);
    }
}

fn void? Player.render(&self) @dynamic {
    float musicTime = self.editor.audio.getMusicTime();
    rl::Vector2 offset = { self.view.x, self.view.y };
    rl::beginTextureMode(self.viewport);
    {
        rl::clearBackground(rl::BLACK);
        long osbTime = (long)(musicTime * 1000);
        foreach (obj : self.currentStoryboard.objects) {
            if (catch excuse = obj.render(&self.view, &self.textureMap, osbTime)) {
                io::printfn("Failed to render object: %s", excuse.description);
                rl::endTextureMode();
                return excuse~;
            }
        }
        rl::endBlendMode();
    }
    rl::endTextureMode();

    rl::beginBlendMode(rl::BLEND_ALPHA_PREMULTIPLY);
    {
        rl::drawTextureRec(self.viewport.texture, { 0, 0, self.view.width, -self.view.height }, offset, rl::WHITE);
    }
    rl::endBlendMode();
    rl::drawFps(10, 10);
}

fn void? Player.deinit(&self) @dynamic {
    self.audioPath.free(mem);
    self.mapsetPath.free(mem);
    self.osuPath.free(mem);
    self.osbPath.free(mem);

    if (self.currentStoryboard != null) {
        self.currentStoryboard.free();
        mem::free(self.currentStoryboard);
    }

    self.unloadTextures();
    self.textureMap.free();
    rl::unloadRenderTexture(self.viewport);
}

fn SceneType Player.getType(&self) @dynamic => SceneType.PLAYER;

excuse LOAD_ERROR;

fn void? Player.loadStoryboard(&self, Path path) {
    if (self.currentStoryboard != null) {
        self.unloadStoryboard();
    }

    Storyboard* storyboard = parser::parse(path)!;
    self.currentStoryboard = storyboard;

    defer catch {
        storyboard.free();
        mem::free(storyboard);
        self.currentStoryboard = null;
    }

    self.loadTextures()!;
}

fn void Player.unloadStoryboard(&self) {
    if (self.currentStoryboard == null) return;

    self.unloadTextures();
    self.currentStoryboard.free();
    mem::free(self.currentStoryboard);
    self.currentStoryboard = null;
}

fn void? Player.loadTextures(&self) {
    Storyboard* storyboard = self.currentStoryboard;
    @pool() {
        foreach (obj : self.currentStoryboard.objects) {
            if (obj.type == OsbObjectType.SPRITE) {
                if (self.textureMap.has_key(obj.info.pathHash)) continue;
                Path? imagePath = storyboard.path.parent().append(tmem, obj.info.filePath);
                if (catch excuse = imagePath) {
                    io::printfn("Failed to resolve image path: %s | %s", obj.info.filePath, excuse.description);
                    return excuse~;
                }
                rl::Texture2D texture = loadFilteredTexture(imagePath.zstr_tcopy());
                self.textureMap.set(obj.info.pathHash, texture);
                continue;
            }

            for (uint i = 0; i < obj.animationInfo.frameCount; i++) {
                String framePath = obj.getFramePath(tmem, i);
                if (self.textureMap.has_key(util::textureKey(framePath))) continue;

                Path? imagePath = storyboard.path.parent().append(tmem, framePath);
                if (catch excuse = imagePath) {
                    io::printfn("Failed to resolve image path: %s | %s", obj.info.filePath, excuse.description);
                    return excuse~;
                }
                rl::Texture2D texture = loadFilteredTexture(imagePath.zstr_tcopy());
                self.textureMap.set(util::textureKey(framePath), texture);
            }
        }
    };
    self.areTexturesLoaded = true;
}

fn void Player.unloadTextures(&self) {
    self.textureMap.@each(; key, value) {
        rl::unloadTexture(value);
    };

    self.textureMap.clear();
}

fn void? handleInput(Player* self) @private {
    AudioHandler* audioHandler = &self.editor.audio;
    float time = audioHandler.getMusicTime();
    float wheelMove = rl::getMouseWheelMove();
    float totalMusicTime = audioHandler.music.getTimeLength();

    if (wheelMove != 0) {
        time += wheelMove > 0 ? 0.5 : -0.5;
        audioHandler.seekMusic(time);
    }

    if (rl::isKeyPressed(rl::KEY_SPACE)) {
        audioHandler.toggleMusic();
    }

    if (rl::isKeyPressed(rl::KEY_LEFT)) {
        time -= rl::isKeyDown(rl::KEY_LEFT_SHIFT) ? 10 : 1;
        audioHandler.seekMusic(time);
    }

    if (rl::isKeyPressed(rl::KEY_RIGHT)) {
        time += rl::isKeyDown(rl::KEY_LEFT_SHIFT) ? 10 : 1;
        audioHandler.seekMusic(time);
    }

    if (rl::isKeyPressed(rl::KEY_ESCAPE)) {
        self.editor.scene.requestSceneSwitch(MAIN_MENU, null);
        audioHandler.unloadMusic();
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

fn rl::Texture2D loadFilteredTexture(ZString path) @private {
    rl::Image image = rl::loadImage(path);
    defer rl::unloadImage(image);
    image.alphaPremultiply();

    rl::Texture2D texture = rl::loadTextureFromImage(image);
    texture.genMipmaps();
    texture.setFilter(rl::TEXTURE_FILTER_TRILINEAR);
    texture.setWrap(rl::TEXTURE_WRAP_CLAMP);
    return texture;
}
