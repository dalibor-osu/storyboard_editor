module storyboard_editor::editor::scenes;

enum SceneType {
    MAIN_MENU,
    PLAYER
}

interface Scene {
    fn void? init(Editor* editor, any initPayload);
    fn void? update();
    fn void? render();
    fn void? deinit();
    fn SceneType getType();
    fn void onResize(int width, int height) @optional;
}
