module storyboard_editor::util;

import raylib6::rl;
import storyboard_editor;
import std::hash::a5hash;

const int STORYBOARD_VIEWPORT_WIDTH  = 640;
const int STORYBOARD_VIEWPORT_HEIGHT = 480;

struct Color {
    char r;
    char g;
    char b;
}

struct Vector2f {
    float x;
    float y;
}

alias PositionGlobal = Vector2f;
alias PositionLocal = Vector2f;

alias ScaleVec = Vector2f;

macro viewportRatio() {
    return STORYBOARD_VIEWPORT_HEIGHT / storyboard_editor::state.view.height;
}

fn PositionGlobal PositionLocal.toGlobal(&self) {
    float r = viewportRatio();
    return {
        .x = (self.x + (storyboard_editor::state.view.width * r - STORYBOARD_VIEWPORT_WIDTH) / 2) / r,
        .y = self.y / r
    };
}

fn PositionLocal PositionGlobal.toLocal(&self) {
    float r = viewportRatio();
    return { .x = r * (self.x - (storyboard_editor::state.view.width * r - 640) / 2), .y = self.y * r };
}

fn RLVector2 Vector2f.toRLVector2(&self) {
    return { self.x, self.y };
}

fn ulong textureKey(String path) => a5hash::hash(path);
