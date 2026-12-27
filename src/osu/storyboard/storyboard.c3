module storyboard_editor::osu::storyboard;

import storyboard_editor::util::logger;
import std::collections::list;
import std::io::path;
import std::sort;

struct Storyboard {
    bool isRealFile;
    bool isOsb;
    Path path;
    List{OsbObject*} objects;
}

fn void Storyboard.init(&self, Path path) {
    self.objects.init(mem);
    self.path = path.copy(mem);
    self.isOsb = self.path.ends_with(".osb");
}

fn void Storyboard.sortObjects(&self) {
    mergesort(&self.objects, fn int (OsbObject* a, OsbObject* b) => compare_to(a.info.layer.ordinal, b.info.layer.ordinal));
}

fn void Storyboard.deinit(&self) {
    foreach (obj : self.objects) {
        obj.deinit();
        mem::free(obj);
    }
    self.objects.free();
    self.path.free(mem);
}

fn Storyboard*? Storyboard.appendCopy(&self, Allocator allocator, Storyboard* other) {
    Storyboard*? new = allocator.acquire(Storyboard::size, AllocInitType.ZERO);
    if (catch excuse = new) {
        logger::error("Failed to allocate Storyboard copy | %s", excuse);
        return excuse~;
    }

    new.objects.init(mem);
    foreach (object : self.objects) {
        new.objects.push(object.copy(mem)!);
    }

    foreach (object : other.objects) {
        new.objects.push(object.copy(mem)!);
    }

    new.sortObjects();
    new.isRealFile = false;
    new.isOsb = false;
    return new;
}
