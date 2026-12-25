module storyboard_editor::osu::storyboard::commands;

struct Command {
    Easing easing;
    long startTime;
    long endTime;
    OsbCommandType type;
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
