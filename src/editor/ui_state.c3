// #thanksClaude
module storyboard_editor::editor;

import rl;
import rlgl;
import std::math;

const int MAX_UI_DEPTH = 16;

struct UiArea {
    rl::Rectangle bounds;
    rl::Rectangle clip;
    bool overflow;
}

struct UiContext {
    UiArea[MAX_UI_DEPTH] areas;
    int depth;
    rl::Vector2 mouse;
}

fn void UiContext.begin(&self, float width, float height, rl::Vector2 mouse) {
    rl::Rectangle root = { 0, 0, width, height };
    self.depth = 0;
    self.areas[0] = { .bounds = root, .clip = root };
    self.mouse = mouse;
}

fn void UiContext.push(&self, rl::Rectangle local, bool overflow = false) {
    UiArea parent = self.areas[self.depth];
    rl::Rectangle bounds = { parent.bounds.x + local.x, parent.bounds.y + local.y, local.width, local.height };
    rl::Rectangle clip = overflow ? parent.clip : intersectRectangles(parent.clip, bounds);

    self.depth++;
    self.areas[self.depth] = { bounds, clip, overflow };

    rlgl::pushMatrix();
    rlgl::translatef(local.x, local.y, 0);
    if (!overflow) applyClip(self);
}

fn void UiContext.pop(&self) {
    bool overflow = self.areas[self.depth].overflow;
    rlgl::popMatrix();
    self.depth--;

    if (self.depth == 0) {
        rl::endScissorMode();
    } else if (!overflow) {
        applyClip(self);
    }
}

fn rl::Vector2 UiContext.size(&self) => { self.areas[self.depth].bounds.width, self.areas[self.depth].bounds.height };
fn rl::Vector2 UiContext.localMouse(
    &self
) => { self.mouse.x - self.areas[self.depth].bounds.x, self.mouse.y - self.areas[self.depth].bounds.y };
fn bool UiContext.isHovered(&self) {
    UiArea area = self.areas[self.depth];
    return rl::checkCollisionPointRec(self.mouse, area.bounds) && rl::checkCollisionPointRec(self.mouse, area.clip);
}

macro void UiContext.@area(&self, rl::Rectangle local, bool overflow = false; @body()) {
    self.push(local, overflow);
    defer self.pop();
    @body();
}

fn rl::Rectangle intersectRectangles(rl::Rectangle a, rl::Rectangle b) @private {
    float x = max(a.x, b.x);
    float y = max(a.y, b.y);
    float right = min(a.x + a.width, b.x + b.width);
    float bottom = min(a.y + a.height, b.y + b.height);
    return { x, y, max(right - x, 0.0f), max(bottom - y, 0.0f) };
}

fn void applyClip(UiContext* self) @private {
    rl::Rectangle clip = self.areas[self.depth].clip;
    int x = (int)math::floor(clip.x);
    int y = (int)math::floor(clip.y);
    int right = (int)math::ceil(clip.x + clip.width);
    int bottom = (int)math::ceil(clip.y + clip.height);
    rl::beginScissorMode(x, y, right - x, bottom - y);
}
