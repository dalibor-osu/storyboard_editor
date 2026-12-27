module storyboard_editor::editor::components;

import raygui;
import rl;
import std::collections::list;

alias ButtonCallback = fn void(any payload);

struct ButtonCallbackWrapper @private {
    ButtonCallback callback;
    any payload;
}

struct Button {
    Editor* editor;
    ZString text;
    float[<2>] position;
    float[<2>] size;
    List{ButtonCallbackWrapper} callbacks;
    bool wasPressedLastFrame;
}

fn void Button.init(&self, Editor* editor, String text, float[<2>] position = { 0, 0 }, float[<2>] size = { 100, 100 }) {
    self.editor = editor;
    self.text = text.zstr_copy(mem);
    self.position = position;
    self.size = size;
    self.callbacks.init(mem);
}

fn void Button.deinit(&self) {
    mem::free(self.text);
    self.position = { 0, 0 };
    self.size = { 0, 0 };
    self.callbacks.free();
}

fn void Button.registerCallback(&self, any payload, ButtonCallback callback) {
    self.callbacks.push({ .callback = callback, .payload = payload });
}

fn void Button.unregisterCallback(&self, ButtonCallback callback) {
    self.callbacks.remove_using_test(
        fn bool (ButtonCallbackWrapper* item, any context) => item.callback == context.as(ButtonCallback),
        &callback
    );
}

fn void Button.update(&self) {
    defer self.wasPressedLastFrame = false;
    if (!self.wasPressedLastFrame) return;

    foreach (callbackWrapper : self.callbacks) {
        callbackWrapper.callback(callbackWrapper.payload);
    }
}

fn void Button.render(&self, UiContext* ui) {
    rl::Rectangle rect = { .x = self.position[0], .y = self.position[1], .width = self.size[0], .height = self.size[1] };
    if (raygui::button(rect, self.text)) self.wasPressedLastFrame = true;
}
