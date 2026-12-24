module storyboard_editor::editor::state;

import rl;
import std::collections::map;
import storyboard_editor::osb;

alias TextureMap = HashMap{ulong, rl::Texture2D};

struct EditorState {
    rl::Rectangle view;
    bool areTexturesLoaded;
    TextureMap textureMap;
    Storyboard* currentStoryboard;
    double windowTime;
    float musicTime;
}

fn void EditorState.init(&self, Allocator allocator) {
    self.view = { };
    self.areTexturesLoaded = false;
    self.textureMap.init(allocator);
    self.currentStoryboard = null;
}

fn void EditorState.deinit(&self) {
    self.view = { };
    self.unloadTextures();
    if (self.currentStoryboard != null) {
        self.currentStoryboard.free();
        mem::free(self.currentStoryboard);
    }
}

fn void EditorState.unloadTextures(&self) {
    if (!self.areTexturesLoaded) return;

    foreach (entry : self.textureMap.iter()) {
        rl::unloadTexture(entry.value);
    }

    self.textureMap.free();
    self.areTexturesLoaded = false;
}
