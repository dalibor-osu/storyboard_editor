module storyboard_editor::osb;

import storyboard_editor;

struct FadeCommand {
    float startOpacity;
    float endOpacity;
}

struct MoveCommand {
    Position startPosition;
    Position endPosition;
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
