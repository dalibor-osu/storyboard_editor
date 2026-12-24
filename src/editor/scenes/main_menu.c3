module storyboard_editor::editor::scenes;

import std::io;
import storyboard_editor::editor::components;

struct MainMenu (Scene) {
    Editor* editor;
    Button playButton;
}

fn void MainMenu.init(&self, Editor* editor) @dynamic {
    self.playButton.init(editor, "Play!");
    self.playButton.registerCallback(fn void (editor) => io::printn("Button clicked!"));
}

fn void? MainMenu.update(&self) @dynamic {
    self.playButton.update();
}

fn void? MainMenu.render(&self) @dynamic {
    self.playButton.render();
}

fn void MainMenu.deinit(&self) @dynamic {
    self.playButton.deinit();
}

fn void MainMenu.onResize(&self, int width, int height) @dynamic {
}
