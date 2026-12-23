module storyboard_editor;

import std::io;
import rl;
import storyboard_editor::osb;

<*
 Calculates 16:9 viewport size based on provided width and height of the target draw area. Thanks Claude.
*>
fn RLRectangle fitViewport(int sw, int sh) {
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
    Path? path = "test_storyboards/dj_mag/sabi - true DJ MAG top ranker's song Zenpen (katagiri Remix) (Nathan).osb".to_absolute_path(mem);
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

    io::printfn("Successfully parsed storyboard with %d objects", storyboard.objects.len());

    state.init(mem);
    defer state.deinit();

    rl::setTraceLogLevel(RLTraceLogLevel.WARNING);
    rl::set_config_flags(WINDOW_RESIZABLE | VSYNC_HINT);
    rl::init_window(1280, 720, "16:9 viewport");
    rl::set_target_fps(60);
    defer rl::close_window();

    rl::init_audio_device();
    defer rl::close_audio_device();

    RLRenderTexture2D target;
    defer rl::unload_render_texture(target);

    RLMusic music = rl::load_music_stream("test_storyboards/dj_mag/audio.mp3");
    defer rl::unload_music_stream(music);

    @pool() {
        foreach (obj : storyboard.objects) {
            if (state.textureMap.has_key(obj.info.pathHash)) continue;
            Path? imagePath = storyboard.path.parent().append(tmem, obj.info.filePath);
            if (catch excuse = imagePath) {
                io::printfn("Failed to resolve image path: %s | %s", obj.info.filePath, excuse.description);
                return 1;
            }
            RLImage image       = rl::load_image(imagePath.zstr_tcopy());
            RLTexture2D texture = rl::load_texture_from_image(image);
            rl::unload_image(image);
            state.textureMap.set(obj.info.pathHash, texture);
        }
    };

    rl::play_music_stream(music);
    while MAIN: (!rl::window_should_close()) {
        rl::update_music_stream(music);
        float time = music.get_time_played();
        state.view = fitViewport(rl::get_screen_width(), rl::get_screen_height());

        if (rl::is_key_pressed(RLKeyboardKey.LEFT)) {
            time -= 10;
            if (time < 0) time = 0;
            rl::seek_music_stream(music, time);
        }

        if (rl::is_key_pressed(RLKeyboardKey.RIGHT)) {
            time += 10;
            float totalMusicTime = music.get_time_length();
            if (time > totalMusicTime) time = totalMusicTime;
            rl::seek_music_stream(music, time);
        }

        if (target.texture.width != (int)state.view.width || target.texture.height != (int)state.view.height) {
            if (target.id != 0) rl::unload_render_texture(target);
            target = rl::load_render_texture((int)state.view.width, (int)state.view.height);
        }

        RLVector2 offset = { state.view.x, state.view.y };
        rl::begin_texture_mode(target);
        {
            rl::clear_background(rl::BLACK);
            long osbTime = (long)(time * 1000);
            foreach (obj : storyboard.objects) {
                if (catch excuse = obj.render(osbTime)) {
                    io::printfn("Failed to render object: %s", excuse.description);
                    rl::end_texture_mode();
                    break MAIN;
                }
            }
        }
        rl::end_texture_mode();

        rl::begin_drawing();
        {
            rl::clear_background(rl::BLACK);
            rl::begin_blend_mode(RLBlendMode.ALPHA_PREMULTIPLY);
            {
                rl::draw_texture_rec(target.texture, { 0, 0, state.view.width, -state.view.height }, offset, rl::WHITE);
            }
            rl::end_blend_mode();
            rl::draw_fps(10, 10);
        }
        rl::end_drawing();
    }

    return 0;
}

fn int main(String[] args) {
    // mem::@report_heap_allocs_in_scope() {
    //     return runApp();
    // };

    return runApp();
}
