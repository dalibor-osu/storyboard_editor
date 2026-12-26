module storyboard_editor::editor::scenes;

import storyboard_editor::editor;

enum SceneType {
    MAIN_MENU,
    PLAYER
}

interface Scene {
    fn void? init(Editor* editor, any initPayload);
    fn void? update();
    fn void? render(UiContext* ui);
    fn void? deinit();
    fn SceneType getType();
    fn void onResize(UiContext* ui) @optional;
}
