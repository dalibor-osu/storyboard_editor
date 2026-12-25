module storyboard_editor::editor::components;

import storyboard_editor::editor::scenes;

struct TimeRuler {
    ushort divisor;
    Player* player;
}

fn void TimeRuler.init(&self, Player* player) {
    self.player = player;
    self.divisor = 4;
}
