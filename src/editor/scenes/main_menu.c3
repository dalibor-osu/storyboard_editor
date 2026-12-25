module storyboard_editor::editor::scenes;

import rl;
import nfd;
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
    self.playButton.render();
    @pool() {
        String time = string::format(tmem, "%f.2", rl::getTime());
        rl::drawText(time.zstr_tcopy(), 100, 100, 20, rl::RAYWHITE);
    };
}

fn void? MainMenu.deinit(&self) @dynamic {
    self.playButton.deinit();
}

fn SceneType MainMenu.getType(&self) @dynamic => SceneType.MAIN_MENU;

fn void MainMenu.onResize(&self, int width, int height) @dynamic {
}
