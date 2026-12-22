module storyboard_editor;

import std::io;
import raylib6::rl;
import storyboard_editor::osb;

fn int main(String[] args) {
    // rl::init_window(800, 600, "Hello, World!");
    // rl::set_target_fps(60);

    // while (!rl::window_should_close())
    // {
    // 	rl::begin_drawing();

    // 	{
    // 		rl::clear_background(rl::RAYWHITE);
    // 		rl::draw_text("Hello, world!", 10, 10, 10, rl::BLACK);
    // 	}
    // 	rl::end_drawing();
    // }

    Storyboard*? storyboard = parse((Path)"C:\\repos\\personal\\storyboard_editor\\test.osb");
    if (catch storyboard) {
        io::printn("Failed to parse storyboard");
        return 1;
    }

    io::printfn("Successfully parsed storyboard with %d objects", storyboard.objects.len());
    return 0;
}
