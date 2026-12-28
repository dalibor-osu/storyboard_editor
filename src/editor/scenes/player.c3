module storyboard_editor::editor::scenes;

import rl;
import std::math;
import std::io::path;
import storyboard_editor::util;
import storyboard_editor::async;
import storyboard_editor::parser;
import storyboard_editor::osu::mapset;
import storyboard_editor::osu::beatmap;
import storyboard_editor::osu::storyboard;
import storyboard_editor::editor::components;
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
    TextureMap textureMap;
    Storyboard* currentStoryboard;
    rl::RenderTexture2D viewport;
    rl::Rectangle view;
    Mapset mapset;
    TimeRuler ruler;
    char[] musicData;
    JobGroup jobs;
    LoadSpinner loadSpinner;
    Beatmap* beatmap;
}

fn void? Player.init(&self, Editor* editor, any initPayload) @dynamic {
    PlayerInitPayload payload = initPayload.as(PlayerInitPayload);
    defer {
        payload.mapsetPath.free(mem);
        mem::free(initPayload);
    }

    self.editor = editor;
    self.mapsetPath = payload.mapsetPath.copy(mem);
    self.textureMap.init(mem);
    self.currentStoryboard = null;
    self.jobs.init(&editor.jobs);
    self.loadSpinner.init({ 30, 30 }, 15, "Loading textures...");

    defer catch {
        self.textureMap.free();
        self.mapsetPath.free(mem);
    }

    if (catch self.mapset.init(self.mapsetPath)) {
        logger::error("Provided path doesn't seem to be an osu mapset path: %s", self.mapsetPath);
        return LOAD_ERROR~;
    }

    defer catch self.mapset.deinit();

    if (!self.mapset.osbPath.has_value) {
        logger::error("No .osb found at mapset path: %s", self.mapsetPath);
        return LOAD_ERROR~;
    }


    Path diffPath = self.mapset.difficulties.value_iter().get(0);
    self.beatmap = parser::parseBeatmap(diffPath)!;
    self.loadStoryboard()!;

    ZString audioPath = self.beatmap.audioPath.zstr_copy(mem);
    defer mem::free(audioPath);

    self.musicData = audio_handler::decodeToWav(audioPath);
    self.ruler.init(self);
}

fn void? Player.start(&self) @dynamic {
    self.loadTextures()!;
    self.editor.audio.playMusicData(self.musicData);
    self.musicData = { };
}

fn void? Player.update(&self) @dynamic {
    self.editor.audio.updateMusic();
    self.ruler.update();
    handleInput(self)!;
}

fn void Player.onResize(&self, UiContext* ui) @dynamic {
    // Ignores UI on purpose
    Vector2i size = self.editor.windowSize;
    self.view = fitViewport(size.x, size.y);

    if (self.viewport.texture.width != (int)self.view.width || self.viewport.texture.height != (int)self.view.height) {
        if (self.viewport.id != 0) rl::unloadRenderTexture(self.viewport);
        self.viewport = rl::loadRenderTexture((int)self.view.width, (int)self.view.height);
    }
}

fn void? Player.render(&self, UiContext* ui) @dynamic {
    float musicTime = self.editor.audio.getMusicTime();
    rl::Vector2 offset = { self.view.x, self.view.y };
    rl::beginTextureMode(self.viewport);
    {
        rl::clearBackground(rl::BLACK);
        long osbTime = (long)(musicTime * 1000);
        foreach (obj : self.currentStoryboard.objects) {
            if (catch excuse = obj.render(&self.view, &self.textureMap, osbTime)) {
                logger::error("Failed to render object: %s", excuse.description);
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


    // I want to draw on the storyboard only => ignoring ui size and using the view size instead
    float rulerHeight = self.view.height / 25;
    Rectangle rulerRec = { self.view.x, self.view.y + self.view.height - rulerHeight, self.view.width, rulerHeight };
    ui.@area(rulerRec) {
        self.ruler.render(ui);
    };

    if (!self.jobs.isDone()) {
        self.loadSpinner.render();
    }
}

fn void? Player.deinit(&self) @dynamic {
    self.jobs.cancel();
    self.audioPath.free(mem);
    self.mapsetPath.free(mem);
    self.osuPath.free(mem);
    self.osbPath.free(mem);
    self.loadSpinner.deinit();
    self.beatmap.deinit();
    mem::free(self.beatmap);

    if (self.currentStoryboard != null) {
        self.currentStoryboard.deinit();
        mem::free(self.currentStoryboard);
    }

    self.unloadTextures();
    self.textureMap.free();
    rl::unloadRenderTexture(self.viewport);
    self.mapset.deinit();
    mem::free(self.musicData.ptr);
}

fn SceneType Player.getType(&self) @dynamic => SceneType.PLAYER;

excuse LOAD_ERROR;

fn void? Player.loadStoryboard(&self) {
    if (self.currentStoryboard != null) {
        self.unloadStoryboard();
    }

    Storyboard* diffStoryboard = self.beatmap.events.storyboard;
    Storyboard* osbStoryboard = parser::parseStoryboard(self.mapset.osbPath.value)!;
    defer {
        if (diffStoryboard != null) {
            osbStoryboard.deinit();
            mem::free(osbStoryboard);
        }
    }

    self.currentStoryboard = diffStoryboard != null ? diffStoryboard.appendCopy(mem, osbStoryboard)! : osbStoryboard;

    defer catch {
        self.currentStoryboard.deinit();
        mem::free(self.currentStoryboard);
        self.currentStoryboard = null;
    }
}

fn void Player.unloadStoryboard(&self) {
    if (self.currentStoryboard == null) return;

    self.unloadTextures();
    self.currentStoryboard.deinit();
    mem::free(self.currentStoryboard);
    self.currentStoryboard = null;
}

fn void? Player.loadTextures(&self) {
    @pool() {
        foreach (obj : self.currentStoryboard.objects) {
            if (obj.type == OsbObjectType.SPRITE) {
                if (self.textureMap.has_key(obj.info.pathHash)) continue;
                self.textureMap.set(obj.info.pathHash, { });

                Path? imagePath = self.mapsetPath.append(tmem, obj.info.filePath);
                if (catch excuse = imagePath) {
                    logger::error("Failed to resolve image path: %s | %s", obj.info.filePath, excuse.description);
                    return excuse~;
                }

                self.jobs.submit(
                    mem::new(
                        ImageLoadJob,
                        (ImageLoadJob) { .path = imagePath.copy(mem), .pathHash = obj.info.pathHash, .map = &self.textureMap }
                    )
                );
                continue;
            }

            for (uint i = 0; i < obj.animationInfo.frameCount; i++) {
                String framePath = obj.getFramePath(tmem, i);
                ulong frameHash = util::textureKey(framePath);

                if (self.textureMap.has_key(frameHash)) continue;
                self.textureMap.set(frameHash, { });

                Path? imagePath = self.mapsetPath.append(tmem, framePath);
                if (catch excuse = imagePath) {
                    logger::error("Failed to resolve image path: %s | %s", obj.info.filePath, excuse.description);
                    return excuse~;
                }

                self.jobs.submit(
                    mem::new(ImageLoadJob, (ImageLoadJob) { .path = imagePath.copy(mem), .pathHash = frameHash, .map = &self.textureMap })
                );
            }
        }
    };
}

fn void Player.unloadTextures(&self) {
    self.textureMap.@each(; key, value) {
        rl::unloadTexture(value);
    };

    self.textureMap.clear();
}

const double SCROLL_CHAIN_SECONDS = 0.5;

fn void? handleInput(Player* self) @private {
    static double lastScrollTime = -1;

    AudioHandler* audioHandler = &self.editor.audio;
    float time = audioHandler.getMusicTime();
    float wheelMove = rl::getMouseWheelMove();
    float totalMusicTime = audioHandler.music.getTimeLength();

    float beatLengthSeconds = self.beatmap.getBeatLengthSecondsAt(time * 1000);
    float offset = self.beatmap.getAudioOffset();

    if (wheelMove != 0) {
        handleWheelMove(self, &time, totalMusicTime, beatLengthSeconds, offset, &lastScrollTime, wheelMove);
    }

    if (rl::isKeyPressed(rl::KEY_SPACE)) {
        audioHandler.toggleMusic();
    }

    if (rl::isKeyPressed(rl::KEY_LEFT)) {
        time -= rl::isKeyDown(rl::KEY_LEFT_SHIFT) ? 10 : 1;
        audioHandler.seekMusic(time);
        lastScrollTime = -1;
    }

    if (rl::isKeyPressed(rl::KEY_RIGHT)) {
        time += rl::isKeyDown(rl::KEY_LEFT_SHIFT) ? 10 : 1;
        audioHandler.seekMusic(time);
        lastScrollTime = -1;
    }

    if (rl::isKeyPressed(rl::KEY_ESCAPE)) {
        self.editor.scene.requestSceneSwitch(MAIN_MENU, null);
        audioHandler.unloadMusic();
    }
}

fn void handleWheelMove(
    Player* self,
    float* time,
    float totalMusicTime,
    float beatLengthSeconds,
    float offset,
    double* lastScrollTime,
    float wheelMove
) @private {
    static float scrollTarget;
    if (rl::isKeyDown(rl::KEY_LEFT_ALT)) {
        float by = wheelMove > 0 ? 0.1f : -0.1f;
        self.editor.audio.increaseVolume(by);
        return;
    }

    int divisor = rl::isKeyDown(rl::KEY_LEFT_SHIFT) ? 1 : 4;
    double now = rl::getTime();
    if (now - *lastScrollTime < SCROLL_CHAIN_SECONDS) *time = scrollTarget;
    *time = wheelMove > 0
        ? getPreviousBeat(*time, offset, beatLengthSeconds, divisor)
        : getNextBeat(*time, offset, beatLengthSeconds, divisor);
    *time = math::clamp(*time, 0.0f, totalMusicTime);
    self.editor.audio.seekMusic(*time);
    scrollTarget = *time;
    *lastScrollTime = now;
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

// TODO: move to beatmap
const float QUARTER_BEAT_EPSILON = 0.01;

fn float getNextBeat(float time, float offset, float beatLength, int divisor = 1) {
    float subBeatLength = beatLength / divisor;
    float index = math::floor((time - offset) / subBeatLength + QUARTER_BEAT_EPSILON) + 1;
    return offset + index * subBeatLength;
}

fn float getPreviousBeat(float time, float offset, float beatLength, int divisor = 1) {
    float subBeatLength = beatLength / divisor;
    float index = math::ceil((time - offset) / subBeatLength - QUARTER_BEAT_EPSILON) - 1;
    return offset + index * subBeatLength;
}

struct ImageLoadJob (Job) {
    Path path;
    ulong pathHash;
    TextureMap* map;
    Image image;
}

fn void? ImageLoadJob.run(&self) @dynamic {
    self.image = rl::loadImage(self.path.zstr_tcopy());
    if (self.image.data == null) return LOAD_ERROR~;
    self.image.alphaPremultiply();
}

fn void ImageLoadJob.complete(&self, fault error) @dynamic {
    defer {
        rl::unloadImage(self.image);
        self.path.free(mem);
    }

    if (error == async::JOB_CANCELLED) return;
    if (error) {
        logger::error("Failed to load image from path: %s | %s", self.path, error);
        return;
    }

    rl::Texture2D texture = rl::loadTextureFromImage(self.image);
    texture.genMipmaps();
    texture.setFilter(rl::TEXTURE_FILTER_TRILINEAR);
    texture.setWrap(rl::TEXTURE_WRAP_CLAMP);
    self.map.set(self.pathHash, texture);
}
