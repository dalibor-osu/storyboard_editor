module storyboard_editor::osu::storyboard;

import std::collections::list;
import std::io::path;
import std::sort;
import std::math;
import storyboard_editor;
import storyboard_editor::util;
import storyboard_editor::editor;
import storyboard_editor::util::logger;
import rl;

struct OsbObjectInfo {
    OsbLayer layer;
    Origin origin;
    String filePath;
    PositionLocal initPos;
    ulong pathHash;
}

struct OsbAnimation {
    uint frameCount;
    float frameDelay;
    OsbAnimationLoopType loopType;
}

struct OsbObject {
    long startTime;
    long endTime;
    OsbObjectInfo info;
    List{Command} commands;
    OsbObjectType type;
    OsbAnimation animationInfo;
}

fn void OsbObject.init(&self) {
    self.commands.init(mem);
}

fn void OsbObject.deinit(&self) {
    self.commands.free();
    self.info.filePath.free(mem);
}

fn OsbObject*? OsbObject.copy(&self, Allocator allocator) {
    OsbObject*? copy = allocator.acquire(OsbObject::size, AllocInitType.ZERO);
    if (catch excuse = copy) {
        logger::error("Failed to allocate OsbObject copy | %s", excuse);
        return excuse~;
    }

    *copy = *self;
    copy.commands.init(allocator);
    copy.commands.add_all(&self.commands);
    copy.info.filePath = self.info.filePath.copy(allocator);
    return copy;
}

<*
 @param [in] view
 @param [in] textureMap
*>
fn void? OsbObject.render(&self, rl::Rectangle* view, TextureMap* textureMap, long time) {
    if (!self.hasActiveCommandAt(time)) {
        return;
    }

    float fade = self.getFadeAt(time);
    if (fade <= 0) {
        return;
    }

    ulong textureHash = self.type == SPRITE ? self.info.pathHash : self.getFrameHashAt(time);
    rl::Texture2D? texture = textureMap.get(textureHash);
    if (catch texture) {
        logger::warning("Couldn't render object because texture is not loaded: %s", self.info.filePath);
        return;
    }

    if (texture.id == 0) {
        logger::debug("Skipping object render because texture is requested but not yet loaded: %s", self.info.filePath);
        return;
    }

    PositionLocal localPos = self.getPositionAt(time);
    ScaleVec scale = self.getScaleAt(time);
    float rotation = self.getRotationAt(time);
    util::Color osbColor = self.getColorAt(time);
    bool isHorizontallyFlipped = self.hasParameterAt(FLIP_HORIZONTAL, time);
    bool isVerticallyFlipped = self.hasParameterAt(FLIP_VERTICAL, time);

    rl::Color color = { (char)(osbColor.r * fade), (char)(osbColor.g * fade), (char)(osbColor.b * fade), (char)(fade * 255) };

    float width = texture.width * scale.x / util::viewportRatio(view);
    float height = texture.height * scale.y / util::viewportRatio(view);

    if (scale.x < 0) isHorizontallyFlipped = !isHorizontallyFlipped;
    if (scale.y < 0) isVerticallyFlipped = !isVerticallyFlipped;
    width = math::abs(width);
    height = math::abs(height);

    PositionGlobal pos = localPos.toGlobal(view);
    Vector2f anchor = self.info.origin.getAnchor();

    rl::Rectangle source = { 0, 0, texture.width, texture.height };
    if (isHorizontallyFlipped) source.width = -source.width;
    if (isVerticallyFlipped) source.height = -source.height;

    bool isAdditive = self.hasParameterAt(ADDITIVE_COLOR, time);
    rl::beginBlendMode(isAdditive ? rl::BLEND_ADD_COLORS : rl::BLEND_ALPHA_PREMULTIPLY);

    rl::drawTexturePro(
        texture,
        source,
        { pos.x, pos.y, width, height },
        { width * anchor.x, height * anchor.y },
        math::rad_to_deg(rotation),
        color
    );
}

fn void OsbObject.updateBounds(&self) {
    self.startTime = long::max;
    self.endTime = long::min;
    foreach (command : self.commands) {
        self.startTime = min(self.startTime, command.startTime);
        self.endTime = max(self.endTime, command.endTime);
    }
}

fn bool OsbObject.hasParameterAt(&self, ParameterCommandType type, long time) {
    foreach (command : self.commands) {
        if (command.type != OsbCommandType.PARAMETER || command.parameter.type != type) continue;
        if (command.startTime > time) continue;
        if (command.startTime == command.endTime || command.endTime >= time) return true;
    }

    return false;
}

fn bool OsbObject.hasActiveCommandAt(&self, long time) => self.startTime <= time && self.endTime >= time;

fn Command* OsbObject.getLastValidCommandAt(&self, OsbCommandType commandType, long time) {
    foreach_r (&command : self.commands) {
        if (command.type == commandType && command.startTime <= time) return command;
    }

    foreach (&command : self.commands) {
        if (command.type == commandType) return command;
    }

    return null;
}

fn float OsbObject.getRotationAt(&self, long time) {
    Command* cmd = self.getLastValidCommandAt(OsbCommandType.ROTATE, time);
    if (cmd == null) return 0f;
    if (cmd.endTime <= time) return cmd.rotate.endRotation;

    return easeAtTime(cmd.startTime, cmd.endTime, time, cmd.rotate.startRotation, cmd.rotate.endRotation, cmd.easing);
}

fn float OsbObject.getFadeAt(&self, long time) {
    Command* cmd = self.getLastValidCommandAt(OsbCommandType.FADE, time);
    if (cmd == null) return 1f;
    if (cmd.endTime <= time) return cmd.fade.endOpacity;

    return easeAtTime(cmd.startTime, cmd.endTime, time, cmd.fade.startOpacity, cmd.fade.endOpacity, cmd.easing);
}

fn util::Color OsbObject.getColorAt(&self, long time) {
    Command* cmd = self.getLastValidCommandAt(OsbCommandType.COLOR, time);
    if (cmd == null) return { .r = 255, .g = 255, .b = 255 };
    if (cmd.endTime <= time) return cmd.color.endColor;

    return {
        .r = (char)easeAtTime(cmd.startTime, cmd.endTime, time, cmd.color.startColor.r, cmd.color.endColor.r, cmd.easing),
        .g = (char)easeAtTime(cmd.startTime, cmd.endTime, time, cmd.color.startColor.g, cmd.color.endColor.g, cmd.easing),
        .b = (char)easeAtTime(cmd.startTime, cmd.endTime, time, cmd.color.startColor.b, cmd.color.endColor.b, cmd.easing),
    };
}

fn PositionLocal OsbObject.getPositionAt(&self, long time) {
    Command* cmdMove = self.getLastValidCommandAt(OsbCommandType.MOVE, time);
    Command* cmdMoveX = self.getLastValidCommandAt(OsbCommandType.MOVE_X, time);
    Command* cmdMoveY = self.getLastValidCommandAt(OsbCommandType.MOVE_Y, time);

    if (!cmdMove && !cmdMoveX && !cmdMoveY) {
        return self.info.initPos;
    }

    PositionLocal pos = self.info.initPos;
    if (cmdMove != null) {
        pos = cmdMove.move.getPositionAt(cmdMove, time);
    }

    if (cmdMoveX != null) {
        pos.x = easeAtTime(cmdMoveX.startTime, cmdMoveX.endTime, time, cmdMoveX.moveX.startX, cmdMoveX.moveX.endX, cmdMoveX.easing);
    }

    if (cmdMoveY != null) {
        pos.y = easeAtTime(cmdMoveY.startTime, cmdMoveY.endTime, time, cmdMoveY.moveY.startY, cmdMoveY.moveY.endY, cmdMoveY.easing);
    }

    return pos;
}

fn ScaleVec OsbObject.getScaleAt(&self, long time) {
    Command* cmdScale = self.getLastValidCommandAt(OsbCommandType.SCALE, time);
    Command* cmdScaleVec = self.getLastValidCommandAt(OsbCommandType.SCALE_VEC, time);

    ScaleVec result = { .x = 1, .y = 1 };

    if (cmdScale != null) {
        float scale = easeAtTime(
            cmdScale.startTime,
            cmdScale.endTime,
            time,
            cmdScale.scale.startScale,
            cmdScale.scale.endScale,
            cmdScale.easing
        );
        result.x *= scale;
        result.y *= scale;
    }

    if (cmdScaleVec != null) {
        result.x *= easeAtTime(
            cmdScaleVec.startTime,
            cmdScaleVec.endTime,
            time,
            cmdScaleVec.scaleVec.startScaleX,
            cmdScaleVec.scaleVec.endScaleX,
            cmdScaleVec.easing
        );
        result.y *= easeAtTime(
            cmdScaleVec.startTime,
            cmdScaleVec.endTime,
            time,
            cmdScaleVec.scaleVec.startScaleY,
            cmdScaleVec.scaleVec.endScaleY,
            cmdScaleVec.easing
        );
    }

    return result;
}

fn ulong OsbObject.getFrameHashAt(&self, long time) {
    @pool() {
        uint frame = self.getFrameAt(time);
        String framePath = self.getFramePath(tmem, frame);
        return util::textureKey(framePath);
    };
}

fn String OsbObject.getFramePath(&self, Allocator allocator, uint frame) {
    assert(self.type == OsbObjectType.ANIMATION);

    String path = self.info.filePath;
    sz dot = path.rindex_of_char('.') ?? path.len;
    return string::format(allocator, "%s%d%s", path[:dot], frame, path[dot..]);
}

fn uint OsbObject.getFrameAt(&self, long time) {
    assert(self.type == OsbObjectType.ANIMATION);

    OsbAnimation* animation = &self.animationInfo;
    if (animation.frameCount == 0 || animation.frameDelay == 0) return 0;

    long startTime = self.commands[0].startTime;
    long frame = (long)(max(time - startTime, 0) / animation.frameDelay);
    if (animation.loopType == OsbAnimationLoopType.LOOP_ONCE) return (uint)min(frame, (long)animation.frameCount - 1);
    return (uint)(frame % animation.frameCount);
}

fn void OsbObject.sortCommands(&self) {
    mergesort(&self.commands, fn int (Command* a, Command* b) => compare_to(a.startTime, b.startTime));
}
