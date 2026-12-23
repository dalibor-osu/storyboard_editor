module storyboard_editor;

import raylib6::rl;

struct GlobalState {
    RLRectangle view;
}

GlobalState state = { .view = { } };
