module storyboard_editor::osu;

import storyboard_editor::util;

enum Easing : int {
    LINEAR,
    OUT,
    IN,
    QUAD_IN,
    QUAD_OUT,
    QUAD_IN_OUT,
    CUBIC_IN,
    CUBIC_OUT,
    CUBIC_IN_OUT,
    QUART_IN,
    QUART_OUT,
    QUART_IN_OUT,
    QUINT_IN,
    QUINT_OUT,
    QUINT_IN_OUT,
    SINE_IN,
    SINE_OUT,
    SINE_IN_OUT,
    EXPO_IN,
    EXPO_OUT,
    EXPO_IN_OUT,
    CIRC_IN,
    CIRC_OUT,
    CIRC_IN_OUT,
    ELASTIC_IN,
    ELASTIC_OUT,
    ELASTIC_HALF_OUT,
    ELASTIC_QUARTER_OUT,
    ELASTIC_IN_OUT,
    BACK_IN,
    BACK_OUT,
    BACK_IN_OUT,
    BOUNCE_IN,
    BOUNCE_OUT,
    BOUNCE_IN_OUT,
}

enum OsbCommandType {
    FADE,
    MOVE,
    MOVE_X,
    MOVE_Y,
    SCALE,
    SCALE_VEC,
    ROTATE,
    COLOR,
    PARAMETER
}

enum ParameterCommandType : (char name) {
    FLIP_HORIZONTAL { 'H' },
    FLIP_VERTICAL { 'V' },
    ADDITIVE_COLOR { 'A' }
}

enum OsbLayer : (String name) {
    BACKGROUND { "Background" },
    FAIL { "Fail" },
    PASS { "Pass" },
    FOREGROUND { "Foreground" },
    OVERLAY { "Overlay" }
}

enum Origin : (String name) {
    TOP_LEFT { "TopLeft" },
    CENTRE { "Centre" },
    CENTRE_LEFT { "CentreLeft" },
    TOP_RIGHT { "TopRight" },
    BOTTOM_CENTRE { "BottomCentre" },
    TOP_CENTRE { "TopCentre" },
    CUSTOM { "Custom" },
    CENTRE_RIGHT { "CentreRight" },
    BOTTOM_LEFT { "BottomLeft" },
    BOTTOM_RIGHT { "BottomRight" }
}

fn Vector2f Origin.getAnchor(&self) {
    switch (*self) {
        case TOP_LEFT:
            return { 0, 0 };
        case CENTRE:
            return { 0.5, 0.5 };
        case CENTRE_LEFT:
            return { 0, 0.5 };
        case TOP_RIGHT:
            return { 1, 0 };
        case BOTTOM_CENTRE:
            return { 0.5, 1 };
        case TOP_CENTRE:
            return { 0.5, 0 };
        case CUSTOM:
            return { 0, 0 };
        case CENTRE_RIGHT:
            return { 1, 0.5 };
        case BOTTOM_LEFT:
            return { 0, 1 };
        case BOTTOM_RIGHT:
            return { 1, 1 };
    }
}

enum OsbAnimationLoopType : (String name) {
    LOOP_FOREVER { "LoopForever" },
    LOOP_ONCE { "LoopOnce" }
}

enum OsbObjectType : (String name) {
    SPRITE { "Sprite" },
    ANIMATION { "Animation" }
}

enum SampleSet : (String name) {
    NONE { "None" },
    NORMAL { "Normal" },
    SOFT { "Soft" },
    DRUM { "Drum" },
}

enum GameMode {
    OSU,
    TAIKO,
    CATCH,
    MAINA
}

enum OverlayPosition : (String name) {
    NO_CHANGE { "NoChange" },
    BELOW { "Below" },
    ABOVE { "Above" },
}
