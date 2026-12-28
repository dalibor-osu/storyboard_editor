module storyboard_editor::editor::components;

import rl;
import std::math;
import storyboard_editor::util;
import storyboard_editor::editor::scenes;

struct TimeRuler {
    ushort divisor;
    Player* player;
    float beatDuration;
}

fn void TimeRuler.init(&self, Player* player) {
    self.player = player;
    self.divisor = 4;
}

fn void TimeRuler.update(&self) {
}

fn void TimeRuler.render(&self, UiContext* ui) {
    Vector2 uiSize = ui.size();
    float time = self.player.editor.audio.getMusicTime();
    float beatsOnScreen = 4 * 2;

    float offset = self.player.beatmap.getAudioOffset();
    float beatLengthSeconds = self.player.beatmap.getBeatLengthSecondsAt(time);
    float beatScreenWidth = uiSize.x / beatsOnScreen;
    float center = uiSize.x / 2;

    rl::Rectangle box = { .x = 0, .y = 0, .width = uiSize.x, .height = uiSize.y };

    Vector2 mousePos = ui.localMouse();

    float opacity = rl::checkCollisionPointRec(mousePos, box) ? 1 : 0.2;
    rl::Color boxColor = rl::fade(rl::BLACK, 0.8 * opacity);
    rl::Color beatColor = rl::fade(rl::GRAY, opacity);
    rl::Color halfBeatColor = rl::fade(rl::RED, opacity);
    rl::Color quarterBeatColor = rl::fade(rl::BLUE, opacity);
    rl::Color currentTimeColor = rl::fade(rl::WHITE, opacity);

    rl::Vector2 boxTopCenter = rectangleTopCenter(box);
    rl::Vector2 boxBottomCenter = rectangleBottomCenter(box);

    float beatPhase = (time - offset) / beatLengthSeconds;
    beatPhase -= math::floor(beatPhase);

    float firstLineX = center - beatPhase * beatScreenWidth;
    firstLineX -= math::floor(firstLineX / beatScreenWidth) * beatScreenWidth;
    firstLineX -= beatScreenWidth;

    rl::drawRectangleRec(box, boxColor);

    for (float x = firstLineX; x <= uiSize.x; x += beatScreenWidth) {
        rl::Vector2 start = { .x = x, .y = boxTopCenter.y };
        rl::Vector2 end = { .x = x, .y = boxBottomCenter.y };
        rl::drawLineEx(start, end, 2, beatColor);

        start.x += beatScreenWidth / 4;
        start.y += uiSize.y / 2;
        end.x = start.x;
        rl::drawLineEx(start, end, 2, quarterBeatColor);

        start.x += beatScreenWidth / 4;
        end.x = start.x;
        rl::drawLineEx(start, end, 2, halfBeatColor);

        start.x += beatScreenWidth / 4;
        end.x = start.x;
        rl::drawLineEx(start, end, 2, quarterBeatColor);
    }

    rl::drawLineEx(boxTopCenter, boxBottomCenter, 3, currentTimeColor);
}

macro rl::Vector2 relativePositionInRectangle(rl::Rectangle rec, Vector2f pos) => { .x = rec.x + pos.x, .y = rec.y + pos.y };
macro rl::Vector2 rectangleCenter(rl::Rectangle rec) => { .x = rec.x + (rec.width / 2), .y = rec.y + (rec.height / 2) };
macro rl::Vector2 rectangleTopCenter(rl::Rectangle rec) => { .x = rec.x + (rec.width / 2), .y = rec.y };
macro rl::Vector2 rectangleBottomCenter(rl::Rectangle rec) => { .x = rec.x + (rec.width / 2), .y = rec.y + rec.height };
