module storyboard_editor::util;

import rl;
import storyboard_editor;
import storyboard_editor::editor;
import std::hash::a5hash;

const int STORYBOARD_VIEWPORT_WIDTH = 640;
const int STORYBOARD_VIEWPORT_HEIGHT = 480;

struct Color {
    char r;
    char g;
    char b;
}

struct Vector2<Type> {
    Type x;
    Type y;
}

alias Vector2f = Vector2{float};
alias Vector2i = Vector2{int};

alias PositionGlobal = Vector2f;
alias PositionLocal = Vector2f;

alias ScaleVec = Vector2f;

macro viewportRatio(EditorState* state) {
    return STORYBOARD_VIEWPORT_HEIGHT / state.view.height;
}

fn PositionGlobal PositionLocal.toGlobal(&self, EditorState* state) {
    float r = viewportRatio(state);
    return { .x = (self.x + (state.view.width * r - STORYBOARD_VIEWPORT_WIDTH) / 2) / r, .y = self.y / r };
}

fn PositionLocal PositionGlobal.toLocal(&self, EditorState* state) {
    float r = viewportRatio(state);
    return { .x = r * (self.x - (state.view.width * r - 640) / 2), .y = self.y * r };
}

fn rl::Vector2 Vector2f.toRLVector2(&self) {
    return { self.x, self.y };
}

fn ulong textureKey(String path) => a5hash::hash(path);
