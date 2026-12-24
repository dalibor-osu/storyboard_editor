module storyboard_editor::editor;

import std::collections::map;
import storyboard_editor::editor::scenes;

enum SceneType {
    MAIN_MENU
}

struct SceneHandler {
    Editor* editor;
    Scene currentScene;
}

fn void SceneHandler.init(&self, Editor* editor) {
    self.editor = editor;
    self.switchScene(MAIN_MENU);
}

fn void SceneHandler.deinit(&self) {
    if (self.currentScene == null) return;
    self.currentScene.deinit();
    mem::free(self.currentScene);
}

fn void? SceneHandler.update(&self) {
    if (self.currentScene == null) return;
    self.currentScene.update()!;
}

fn void? SceneHandler.render(&self) {
    if (self.currentScene == null) return;
    self.currentScene.render()!;
}

fn void SceneHandler.switchScene(&self, SceneType sceneType) {
    if (self.currentScene != null) {
        self.currentScene.deinit();
        mem::free(self.currentScene);
    }

    switch (sceneType) {
        case MAIN_MENU:
            MainMenu* mainMenu = mem::new(MainMenu);
            mainMenu.init(self.editor);
            self.currentScene = mainMenu;
            break;
    }
}
