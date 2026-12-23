module storyboard_editor::osb;

import storyboard_editor;

struct FadeCommand {
    float startOpacity;
    float endOpacity;
}

struct MoveCommand {
    PositionLocal startPosition;
    PositionLocal endPosition;
}

fn PositionLocal MoveCommand.getPositionAt(&self, Command* parent, long time) {
    if (time <= parent.startTime) return self.startPosition;
    if (time >= parent.endTime) return self.endPosition;

    return {
        .x = easeAtTime(
            parent.startTime,
            parent.endTime,
            time,
            self.startPosition.x,
            self.endPosition.x,
            parent.easing
        ),
        .y = easeAtTime(
            parent.startTime,
            parent.endTime,
            time,
            self.startPosition.y,
            self.endPosition.y,
            parent.easing
        )
    };
}

struct MoveXCommand {
    float startX;
    float endX;
}

struct MoveYCommand {
    float startY;
    float endY;
}

struct ScaleCommand {
    float startScale;
    float endScale;
}

struct ScaleVecCommand {
    float startScaleX;
    float startScaleY;
    float endScaleX;
    float endScaleY;
}

struct RotateCommand {
    float startRotation;
    float endRotation;
}

struct ColorCommand {
    Color startColor;
    Color endColor;
}

struct ParameterCommand {
    ParameterType type;
}

struct Command {
    Easing easing;
    long startTime;
    long endTime;
    CommandType type;
    union {
        FadeCommand fade;
        MoveCommand move;
        MoveXCommand moveX;
        MoveYCommand moveY;
        ScaleCommand scale;
        ScaleVecCommand scaleVec;
        RotateCommand rotate;
        ColorCommand color;
        ParameterCommand parameter;
    }
}

fn Command* Command.clone(&self) {
    return mem::new(Command, *self);
}
