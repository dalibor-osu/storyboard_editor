module storyboard_editor::editor::input_handler;

import rl;

fn void? handleInput(Editor* editor) {
    float time           = editor.state.musicTime;
    float wheelMove      = rl::getMouseWheelMove();
    float totalMusicTime = editor.audio.music.getTimeLength();

    if (wheelMove != 0) {
        time += wheelMove > 0 ? 0.5 : -0.5;
        editor.audio.seekMusic(time);
    }

    if (rl::isKeyPressed(rl::KEY_SPACE)) {
        editor.audio.toggleMusic();
    }

    if (rl::isKeyPressed(rl::KEY_LEFT)) {
        time -= rl::isKeyDown(rl::KEY_LEFT_SHIFT) ? 10 : 1;
        editor.audio.seekMusic(time);
    }

    if (rl::isKeyPressed(rl::KEY_RIGHT)) {
        time += rl::isKeyDown(rl::KEY_LEFT_SHIFT) ? 10 : 1;
        editor.audio.seekMusic(time);
    }
}
