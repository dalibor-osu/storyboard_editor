module storyboard_editor::editor::scenes;

import rl;
import nfd;
import raygui;
import std::io;
import storyboard_editor::async;
import storyboard_editor::util::logger;
import storyboard_editor::editor::components;
import storyboard_editor::util::file_dialog;

struct PickMapsetJob (Job) {
    Editor* editor;
    void* window;
    String path;
}

fn void? PickMapsetJob.run(&self) @dynamic {
    self.path = file_dialog::pickPath(DialogType.DIR, self.window)!;
}

fn void PickMapsetJob.complete(&self, fault error) @dynamic {
    defer self.path.free(mem);

    switch (error) {
        case { }:
            Path? mapsetPath = self.path.to_absolute_path(mem);
            if (catch excuse = mapsetPath) {
                if (excuse == nfd::CANCELLED) return;

                logger::warning("Invalid mapset path: %s", excuse.description);
                return;
            }
            PlayerInitPayload* payload = mem::new(PlayerInitPayload, { .mapsetPath = mapsetPath });
            self.editor.scene.requestSceneSwitch(PLAYER, payload);
        case nfd::CANCELLED:
        case async::JOB_CANCELLED:
            logger::info("Cancelled");
        default:
            logger::error("Dialog failed: %s", error.description);
    }
}

struct MainMenu (Scene) {
    Editor* editor;
    Button playButton;
    JobGroup jobs;
}

fn void? MainMenu.init(&self, Editor* editor, any initPayload) @dynamic {
    self.editor = editor;
    self.jobs.init(&editor.jobs);
    self.playButton.init(editor, "Play!");
    self.playButton.registerCallback(self, fn void (mainMenu) {
        MainMenu* parent = anycast(mainMenu, MainMenu)!!;
        if (!parent.jobs.isDone()) return;
        parent.jobs.submit(mem::new(PickMapsetJob, { .editor = parent.editor, .window = rl::getWindowHandle() }));
    });
}

fn void? MainMenu.update(&self) @dynamic {
    handleMenuInput(self);
    if (self.editor.isCloseRequested) return;

    self.playButton.update();
}

fn void? MainMenu.render(&self, UiContext* ui) @dynamic {
    rl::clearBackground(rl::GRAY);
    self.playButton.render(ui);
}

fn void? MainMenu.deinit(&self) @dynamic {
    self.jobs.cancel();
    self.playButton.deinit();
}

fn SceneType MainMenu.getType(&self) @dynamic => SceneType.MAIN_MENU;

fn void MainMenu.onResize(&self, UiContext* ui) @dynamic {
    updatePlayButtonSizeAndPosition(self, ui);
}

fn void updatePlayButtonSizeAndPosition(MainMenu* self, UiContext* ui) @private {
    Vector2 screenSize = ui.size();

    float buttonWidth = (float)screenSize.x / 5;
    self.playButton.size = { buttonWidth, buttonWidth * 9 / 16 };

    self.playButton.position = {
        (float)screenSize.x / 2 - self.playButton.size[0] / 2,
        (float)screenSize.y / 2 - self.playButton.size[1] / 2,
    };
}

fn void handleMenuInput(MainMenu* self) @private {
    if (rl::isKeyPressed(rl::KEY_ESCAPE)) {
        self.editor.requestClose();
    }
}
