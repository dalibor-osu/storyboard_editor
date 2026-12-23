module storyboard_editor::osb;

import std::collections::list;
import std::io::path;

struct Storyboard {
    Path path;
    List{OsbObject*}* objects;
}

fn void Storyboard.free(&self) {
    assert(self != null);

    foreach (obj : *self.objects) {
        foreach (command : *obj.commands) {
            mem::free(command);
        }
        obj.commands.free();
        obj.info.filePath.free(mem);
        mem::free(obj.commands);
        mem::free(obj);
    }
    self.objects.free();
    self.path.free(mem);
    mem::free(self.objects);
}
