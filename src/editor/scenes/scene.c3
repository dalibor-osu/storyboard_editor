module storyboard_editor::editor::scenes;

import storyboard_editor::editor;

enum SceneType {
    MAIN_MENU,
    PLAYER
}

interface Scene {
    <*
     Run initialization of the scene on a worker thread. Use for initialization job that doesn't need OpenGL context.
     @param [in] editor
    *>
    fn void? init(Editor* editor, any initPayload);

    <*
     Runs before the first update/render is called and is guaranteed to run on a main thread.
    *>
    fn void? start() @optional;

    <*
     Should be used for updating scene state. Called before render()
    *>
    fn void? update();

    <*
     Should be used for scene rendering
    *>
    fn void? render(UiContext* ui);

    <*
     Deinitializes the scene and frees its resources
    *>
    fn void? deinit();

    <*
     Returns the SceneType of the scene
    *>
    fn SceneType getType();

    <*
     Called when the window is resized
    *>
    fn void onResize(UiContext* ui) @optional;
}
