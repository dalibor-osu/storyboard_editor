module storyboard_editor::util;

import rl;
import storyboard_editor;
import storyboard_editor::editor;
import storyboard_editor::util::logger;
import std::hash::a5hash;
import std::io::path;

excuse NOT_A_DIR;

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

<* @param [in] view *>
macro viewportRatio(rl::Rectangle* view) {
    return STORYBOARD_VIEWPORT_HEIGHT / view.height;
}

<* @param [in] view *>
fn PositionGlobal PositionLocal.toGlobal(&self, rl::Rectangle* view) {
    float r = viewportRatio(view);
    return { .x = (self.x + (view.width * r - STORYBOARD_VIEWPORT_WIDTH) / 2) / r, .y = self.y / r };
}

<* @param [in] view *>
fn PositionLocal PositionGlobal.toLocal(&self, rl::Rectangle* view) {
    float r = viewportRatio(view);
    return { .x = r * (self.x - (view.width * r - 640) / 2), .y = self.y * r };
}

fn rl::Vector2 Vector2f.toRLVector2(&self) {
    return { self.x, self.y };
}

fn ulong textureKey(String path) => a5hash::hash(path);

macro Vector2i getScreenSize() => { .x = rl::getScreenWidth(), .y = rl::getScreenHeight() };

fn PathList? listFilesInDir(Path basePath, String mask = "") {
    if (!path::is_dir(basePath)) {
        logger::error("Provided path is not a dir: %s", basePath);
        return NOT_A_DIR~;
    }

    PathList? matchingFiles = path::ls(mem, basePath, mask: mask, relative: false);
    if (catch excuse = matchingFiles) {
        logger::error("Failed to list dir: %s", basePath);
        return excuse~;
    }

    return matchingFiles;
}
