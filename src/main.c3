module storyboard_editor;

import std::io;
import raylib6::rl;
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

fn void freeStoryboard(Storyboard* storyboard) {
    assert(storyboard != null);

    foreach (obj : *storyboard.objects) {
        foreach (command : *obj.commands) {
            mem::free(command);
        }
        obj.commands.free();
        mem::free(obj.commands);
        mem::free(obj);
    }
    storyboard.objects.free();
    mem::free(storyboard.objects);
    mem::free(storyboard);
}

fn int main(String[] args) {
    mem::@report_heap_allocs_in_scope() {
        rl::set_config_flags(WINDOW_RESIZABLE | VSYNC_HINT);
        rl::init_window(1280, 720, "16:9 viewport");
        rl::set_target_fps(60);
        defer rl::close_window();

        Storyboard*? storyboard = parse((Path)"C:\\repos\\personal\\storyboard_editor\\test.osb");
        if (catch storyboard) {
            io::printn("Failed to parse storyboard");
            return 1;
        }

        defer freeStoryboard(storyboard);

        io::printfn("Successfully parsed storyboard with %d objects", storyboard.objects.len());

        RLRenderTexture2D target;
        defer rl::unload_render_texture(target);

        while (!rl::window_should_close()) {
            state.view = fitViewport(rl::get_screen_width(), rl::get_screen_height());

            if (target.texture.width != (int)state.view.width || target.texture.height != (int)state.view.height) {
                if (target.id != 0) rl::unload_render_texture(target);
                target = rl::load_render_texture((int)state.view.width, (int)state.view.height);
            }

            RLVector2 offset = { state.view.x, state.view.y };
            rl::begin_texture_mode(target);
            {
                rl::clear_background(rl::RAYWHITE);
                rl::draw_rectangle(0, 0, 20, 20, rl::BLACK);
            }
            rl::end_texture_mode();

            rl::begin_drawing();
            {
                rl::clear_background(rl::BLACK);
                rl::draw_texture_rec(target.texture, { 0, 0, state.view.width, -state.view.height }, offset, rl::WHITE);
            }
            rl::end_drawing();
        }
    };
    return 0;
}
