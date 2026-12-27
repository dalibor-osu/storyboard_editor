module storyboard_editor::editor::components;

import rl;

struct LoadSpinner {
    rl::Vector2 position;
    float radius;
    float angle;
    float spinSpeed;
    ZString text;
    int textLength;
}

fn void LoadSpinner.init(&self, rl::Vector2 position, float radius = 15, String text = "") {
    self.position = position;
    self.radius = radius;
    self.angle = 0;
    self.spinSpeed = 500;
    self.text = text.zstr_copy(mem);
    self.textLength = text.len;
}

fn void LoadSpinner.deinit(&self) {
    mem::free(self.text);
}

fn void LoadSpinner.setText(&self, String text) {
    if (self.text != null) mem::free(self.text);
    self.text = text.zstr_copy(mem);
    self.textLength = text.len;
}

fn void LoadSpinner.render(&self) {
    self.angle += rl::getFrameTime() * self.spinSpeed;
    self.angle %= 360;
    rl::drawCircleSector(self.position, self.radius, self.angle, self.angle + 270, 10, rl::WHITE);
    rl::drawCircleV(self.position, self.radius * 0.8, rl::BLACK);
    if (self.textLength > 0) {
        rl::drawText(
            self.text,
            (int)(self.position.x + self.radius + self.radius * 0.75f),
            (int)(self.position.y - self.radius * 0.65f),
            (int)(self.radius * 2 * 0.75f),
            rl::WHITE
        );
    }
}
