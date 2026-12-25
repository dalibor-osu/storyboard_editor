module storyboard_editor::editor;

import rl;
import std::io;
import std::collections::map;
import storyboard_editor::editor::scenes;

struct SceneHandler {
    Editor* editor;
    Scene currentScene;
    struct switchState {
        bool isSwitchRequested;
        SceneType requestedScene;
        any initPayload;
    }
}

fn void? SceneHandler.init(&self, Editor* editor) {
    self.editor = editor;

    self.switchState = { true, MAIN_MENU, null };
    switchScene(self)!;
}

fn void SceneHandler.deinit(&self) {
    if (self.currentScene == null) return;
    if (catch excuse = self.currentScene.deinit()) {
        io::printfn("Failed to deinit scene %s | %s", self.currentScene.getType(), excuse.description);
    }
    mem::free(self.currentScene);
}

fn void? SceneHandler.update(&self) {
    if (self.switchState.isSwitchRequested) {
        if (catch excuse = switchScene(self)) {
            io::printfn("Failed to switch scene | %s", excuse.description);
            return excuse~;
        }
    }
    if (self.currentScene == null) return;

    self.currentScene.update()!;
}

fn void? SceneHandler.onResize(&self) {
    if (self.currentScene == null || !&self.currentScene.onResize) return;
    self.currentScene.onResize();
}

fn void? SceneHandler.render(&self) {
    if (self.currentScene == null) return;
    self.currentScene.render()!;
}

fn void SceneHandler.requestSceneSwitch(&self, SceneType sceneType, any initPayload) {
    self.switchState.isSwitchRequested = true;
    self.switchState.requestedScene = sceneType;
    self.switchState.initPayload = initPayload;
}

fn void? switchScene(SceneHandler* self) @private {
    if (self.currentScene != null) {
        self.currentScene.deinit()!;
        mem::free(self.currentScene);
    }

    Scene scene = newScene(self.switchState.requestedScene);
    scene.init(self.editor, self.switchState.initPayload)!;
    self.currentScene = scene;
    self.switchState.isSwitchRequested = false;
}

macro Scene newScene(SceneType type) @private {
    switch (type) {
        case MAIN_MENU: return mem::new(MainMenu);
        case PLAYER:    return mem::new(Player);
    }
}
