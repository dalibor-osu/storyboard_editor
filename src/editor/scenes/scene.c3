module storyboard_editor::editor::scenes;

interface Scene {
    fn void init(Editor* editor);
    fn void? update();
    fn void? render();
    fn void deinit();
    fn void onResize(int width, int height) @optional;
}
