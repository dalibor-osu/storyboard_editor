module storyboard_editor;

import raylib6::rl;
import std::collections::map;

alias TextureMap = HashMap{ulong, RLTexture2D};

struct GlobalState {
    Allocator allocator;
    RLRectangle view;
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
        rl::unload_texture(entry.value);
    }
    self.textureMap.free();
    self.view = { };
}
