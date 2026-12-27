module storyboard_editor::editor;

import rl;
import std::io;
import std::collections::map;
import storyboard_editor::async;
import storyboard_editor::editor::scenes;

struct SceneHandler {
    Editor* editor;
    Scene currentScene;
    bool needsLayout;
    JobGroup jobs;
    struct switchState {
        bool isSwitchRequested;
        SceneType requestedScene;
        any initPayload;
    }
}

fn void? SceneHandler.init(&self, Editor* editor) {
    self.editor = editor;
    self.jobs.init(&editor.jobs);

    self.switchState = { true, MAIN_MENU, null };
    switchScene(self)!;
}

fn void SceneHandler.deinit(&self) {
    self.jobs.cancel();
    if (self.currentScene == null) return;
    if (catch excuse = self.currentScene.deinit()) {
        io::printfn("Failed to deinit scene %s | %s", self.currentScene.getType(), excuse.description);
    }
    mem::free(self.currentScene);
}

fn void? SceneHandler.update(&self) {
    if (self.switchState.isSwitchRequested && self.jobs.isDone()) {
        if (catch excuse = switchScene(self)) {
            io::printfn("Failed to switch scene | %s", excuse.description);
            return excuse~;
        }
    }
    if (self.currentScene == null) return;

    self.currentScene.update()!;
}

fn void SceneHandler.layout(&self, UiContext* ui) {
    if (!self.needsLayout || self.currentScene == null) return;
    self.needsLayout = false;
    if (&self.currentScene.onResize) self.currentScene.onResize(ui);
}

fn void? SceneHandler.render(&self, UiContext* ui) {
    if (self.currentScene == null) {
        renderLoading(ui);
        return;
    }
    self.currentScene.render(ui)!;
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
        self.currentScene = null;
    }

    self.switchState.isSwitchRequested = false;
    self.jobs.submit(
        mem::new(
            LoadSceneJob,
            { .handler = self, .scene = newScene(self.switchState.requestedScene), .initPayload = self.switchState.initPayload }
        )
    );
}

macro Scene newScene(SceneType type) @private {
    switch (type) {
        case MAIN_MENU: return mem::new(MainMenu);
        case PLAYER:    return mem::new(Player);
    }
}

// Load scene job impl

struct LoadSceneJob (Job) @private {
    SceneHandler* handler;
    Scene scene;
    any initPayload;
    bool isInitialized;
}

fn void? LoadSceneJob.run(&self) @dynamic {
    self.scene.init(self.handler.editor, self.initPayload)!;
    self.isInitialized = true;
}

fn void LoadSceneJob.complete(&self, fault error) @dynamic {
    if (!error && &self.scene.start) {
        if (catch excuse = self.scene.start()) error = excuse;
    }

    if (!error) {
        self.handler.currentScene = self.scene;
        self.handler.needsLayout = true;
        return;
    }

    if (self.isInitialized) (void)self.scene.deinit();
    mem::free(self.scene);
    if (error == async::JOB_CANCELLED) return;

    io::printfn("Failed to load scene | %s", error.description);
    self.handler.requestSceneSwitch(MAIN_MENU, null);
}

fn void renderLoading(UiContext* ui) @private {
    const int FONT_SIZE = 40;
    rl::Vector2 size = ui.size();
    int textWidth = rl::measureText("Loading...", FONT_SIZE);
    rl::drawText("Loading...", ((int)size.x - textWidth) / 2, ((int)size.y - FONT_SIZE) / 2, FONT_SIZE, rl::WHITE);
}
