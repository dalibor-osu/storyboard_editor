module storyboard_editor::editor::scenes;

import rl;
import nfd;
import raygui;
import std::io;
import storyboard_editor::editor::components;
import storyboard_editor::util::file_dialog;

struct MainMenu (Scene) {
    Editor* editor;
    Button playButton;
    DialogJob* dialogJob;
}

fn void? MainMenu.init(&self, Editor* editor, any initPayload) @dynamic {
    self.editor = editor;

    self.playButton.init(editor, "Play!");
    updatePlayButtonSizeAndPosition(self);

    self.dialogJob = null;
    self.playButton.registerCallback(self, fn void (mainMenu) {
        MainMenu* parent = anycast(mainMenu, MainMenu)!!;
        if (parent.dialogJob != null) return;

        parent.dialogJob = mem::new(DialogJob);
        if (catch excuse = parent.dialogJob.start(DialogType.DIR)) {
            io::printfn("Failed to start dialog job: %s", excuse.description);
            mem::free(parent.dialogJob);
            parent.dialogJob = null;
        }
    });
}

fn void? MainMenu.update(&self) @dynamic {
    handleMenuInput(self);
    if (self.editor.isCloseRequested) return;

    self.handleDialogResult()!;
    self.playButton.update();
}

fn void? MainMenu.handleDialogResult(&self) {
    DialogJob* job = self.dialogJob;
    if (job == null || !job.done.load()) return;

    job.thread.join()!;
    defer {
        job.path.free(mem);
        mem::free(job);
        self.dialogJob = null;
    }

    switch (job.error) {
        case { }:
            PlayerInitPayload* payload = mem::new(PlayerInitPayload);
            payload.mapsetPath = job.path.to_absolute_path(mem)!;
            self.editor.scene.requestSceneSwitch(PLAYER, payload);
        case nfd::CANCELLED:
            io::printn("Cancelled");
        default:
            io::printfn("Dialog failed: %s (%s)", job.error.description, nfd::getError());
    }
}

fn void? MainMenu.render(&self) @dynamic {
    rl::clearBackground(rl::GRAY);
    self.playButton.render();
}

fn void? MainMenu.deinit(&self) @dynamic {
    self.playButton.deinit();
}

fn SceneType MainMenu.getType(&self) @dynamic => SceneType.MAIN_MENU;

fn void MainMenu.onResize(&self) @dynamic {
    updatePlayButtonSizeAndPosition(self);
}

fn void updatePlayButtonSizeAndPosition(MainMenu* self) @private {
    Vector2i* screenSize = &self.editor.windowSize;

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
