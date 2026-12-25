module storyboard_editor::osu::storyboard::commands;

import storyboard_editor;

struct MoveCommand {
    PositionLocal startPosition;
    PositionLocal endPosition;
}

fn PositionLocal MoveCommand.getPositionAt(&self, Command* parent, long time) {
    if (time <= parent.startTime) return self.startPosition;
    if (time >= parent.endTime) return self.endPosition;

    return {
        .x = storyboard::easeAtTime(parent.startTime, parent.endTime, time, self.startPosition.x, self.endPosition.x, parent.easing),
        .y = storyboard::easeAtTime(parent.startTime, parent.endTime, time, self.startPosition.y, self.endPosition.y, parent.easing)
    };
}
