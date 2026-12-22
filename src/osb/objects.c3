module storyboard_editor::osb;

import std::collections::list;
import storyboard_editor;

struct OsbObjectInfo {
    Layer layer;
    Origin origin;
    String filePath;
    Position initPos;
}

struct OsbAnimation {
    uint frameCount;
    uint frameDelay;
    LoopType loopType;
}

struct OsbObject {
    OsbObjectInfo info;
    List{Command*}* commands;
    OsbObjectType type;
    OsbAnimation animationInfo;
}

fn Command* OsbObject.getLastValidCommandAt(OsbObject* self, CommandType commandType, long time) {
    foreach_r (command : self.commands) {
        if (command.type == commandType && command.startTime <= time) return command;
    }
    return null;
}

fn float OsbObject.getRotationAt(OsbObject* self, long time) {
    Command* cmd = self.getLastValidCommandAt(CommandType.ROTATE, time);
    if (cmd == null) return 0f;
    if (cmd.endTime <= time) return cmd.rotate.endRotation;

    return easeAtTime(cmd.startTime, cmd.endTime, time, cmd.rotate.startRotation, cmd.rotate.endRotation, cmd.easing);
}
