module storyboard_editor;

import rl;
import std::collections::map;

alias TextureMap = HashMap{ulong, rl::Texture2D};

struct GlobalState {
    Allocator allocator;
    rl::Rectangle view;
    TextureMap textureMap;
}

GlobalState state;

fn void GlobalState.init(&self, Allocator allocator) {
    self.allocator = allocator;
    self.view = { };
    self.textureMap.init(allocator);
}

fn void GlobalState.deinit(&self) {
    foreach (entry : self.textureMap.iter()) {
        rl::unloadTexture(entry.value);
    }
    self.textureMap.free();
    self.view = { };
}
