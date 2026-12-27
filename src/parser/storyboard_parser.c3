module storyboard_editor::parser;

import std::io;
import std::io::path;
import std::io::file;
import std::collections::list;
import storyboard_editor::util;
import storyboard_editor::osu::storyboard;
import storyboard_editor::util::iterator;

faultdef PARSER_ERROR;

fn Storyboard*? parseStoryboard(Path filePath) {
    Storyboard* storyboard = mem::new(Storyboard);
    storyboard.init(filePath);
    @pool() {
        FileLineIterator iterator;
        if (catch excuse = iterator.init(filePath)) return excuse~;
        defer iterator.deinit();

        bool eventsFound = false;
        while (iterator.hasNext()) {
            String line = iterator.next()!;
            if (!line.trim().starts_with("[Events]")) continue;
            eventsFound = true;
            break;
        }

        iterator.next()!;

        OsbObject* currentObject = null;
        while EVENTS: (iterator.hasNext()) {
            @pool() {
                String line = iterator.next()!;
                String lineTrimmed = line.trim();
                defer catch {
                    io::printfn("Failed on line %d:\n%s", iterator.lines.cursor + 1, line);
                }

                if (lineTrimmed.len <= 0) {
                    continue;
                }

                if (lineTrimmed[0] == '/') {
                    continue;
                }

                // Skip non-storyboard events if we're parsing .osu file
                String[] invalidPrefixes = { "0", "1", "2", "background", "video", "break" };
                String lineTrimmedLowered = lineTrimmed.to_lower_tcopy();
                foreach (prefix : invalidPrefixes) {
                    if (!lineTrimmedLowered.starts_with(prefix)) continue;
                    if (!storyboard.isOsb) continue EVENTS;
                    logger::error("Found invalid prefix %s in .osb file on line %d", prefix, iterator.lines.cursor + 1);
                    return PARSER_ERROR~;
                }

                if (line[0] == '[') {
                    if (!storyboard.isOsb) break;
                    logger::error("Found invalid section %s in .osb file on line %d", line, iterator.lines.cursor + 1);
                    return PARSER_ERROR~;
                }

                if ((line[0] == '_' || line[0] == ' ') && currentObject == null) {
                    logger::error("Found command without parent object on line %d", iterator.lines.cursor + 1);
                    return PARSER_ERROR~;
                }

                if (line[0] != '_' && line[0] != ' ') {
                    if (currentObject != null) {
                        if (currentObject.commands.len() > 0) {
                            storyboard.objects.push(currentObject);
                        } else {
                            currentObject.commands.free();
                            currentObject.info.filePath.free(mem);
                            mem::free(currentObject);
                        }
                    }
                    currentObject = parseObject(line)!;
                    continue;
                }

                if (line[1] == ' ' || line[1] == '_') continue; // Skip loops for now
                List{Command} commands = parseCommand(line, &iterator.lines)!;
                currentObject.commands.add_all(&commands);
            };
        }

        if (currentObject != null && currentObject.commands.len() > 0) {
            storyboard.objects.push(currentObject);
        }

        foreach (obj : storyboard.objects) {
            obj.sortCommands();
            obj.updateBounds();
        }
        storyboard.sortObjects();
    };

    return storyboard;
}

// 1 line may contain multiple commands written in shorthand or as a loop
fn List{Command}? parseCommand(String line, ArrayIterator{String}* iterator) {
    defer (catch excuse) {
        logger::error("Failed to parse command at line %d: %s | %s", iterator.cursor + 1, line, excuse);
    }
    List{Command} commands;
    commands.init(tmem);

    String[] split = line.split(tmem, ",");
    assert(split.len > 1);

    switch (split[0].trim().trim("_")) {
        case "F":  parseFadeCommand(split, &commands)!;
        case "R":  parseRotateCommand(split, &commands)!;
        case "S":  parseScaleCommand(split, &commands)!;
        case "V":  parseScaleVecCommand(split, &commands)!;
        case "M":  parseMoveCommand(split, &commands)!;
        case "MX": parseMoveXCommand(split, &commands)!;
        case "MY": parseMoveYCommand(split, &commands)!;
        case "C":  parseColorCommand(split, &commands)!;
        case "P":  parseParameterCommand(split, &commands)!;
        case "L":  parseLoop(split, &commands, iterator)!;
        case "T":  break;
        default:   return PARSER_ERROR~;
    }

    return commands;
}

fn void? parseLoop(String[] split, List{Command}* commands, ArrayIterator{String}* iterator) {
    assert(split.len == 3);
    assert(split[0].ends_with("L"));

    long loopStartTime = (split[1].trim().to_long() ?? PARSER_ERROR~)!;
    long loopCount = (split[2].trim().to_long() ?? PARSER_ERROR~)!;

    List{Command} loopCommands;
    loopCommands.init(mem);
    defer loopCommands.free();

    while (iterator.hasNext() && (iterator.peek()!.starts_with("  ") || iterator.peek()!.starts_with("__"))) {
        String next = iterator.next()!;
        List{Command} currentCommands = parseCommand(next, iterator)!;
        loopCommands.add_all(&currentCommands);
    }

    long loopDuration = 0;
    foreach (command : loopCommands) {
        if (command.endTime > loopDuration) loopDuration = command.endTime;
    }

    long currentIterationOffset = 0;
    for (int i = 0; i < loopCount; i++) {
        long currentOffset = loopStartTime + currentIterationOffset;
        foreach (command : loopCommands) {
            Command clone = command;
            clone.startTime += currentOffset;
            clone.endTime += currentOffset;
            commands.push(clone);
        }

        currentIterationOffset += loopDuration;
    }
}

alias ValueAssignFn = fn void(Command* cmd, float startValue, float endValue);

macro createAssignFn(
    String $subCommand,
    String $fieldNameBase
) => fn void (
    Command* command,
    float startValue,
    float endValue
) => command.$eval($subCommand) = { .$eval("start" +++ $fieldNameBase) = startValue, .$eval("end" +++ $fieldNameBase) = endValue };

fn void? parseFadeCommand(
    String[] split,
    List{Command}* commands
) => parseSimpleCommand(split, commands, OsbCommandType.FADE, createAssignFn("fade", "Opacity"));

fn void? parseRotateCommand(
    String[] split,
    List{Command}* commands
) => parseSimpleCommand(split, commands, OsbCommandType.ROTATE, createAssignFn("rotate", "Rotation"));

fn void? parseScaleCommand(
    String[] split,
    List{Command}* commands
) => parseSimpleCommand(split, commands, OsbCommandType.SCALE, createAssignFn("scale", "Scale"));

fn void? parseMoveXCommand(
    String[] split,
    List{Command}* commands
) => parseSimpleCommand(split, commands, OsbCommandType.MOVE_X, createAssignFn("moveX", "X"));

fn void? parseMoveYCommand(
    String[] split,
    List{Command}* commands
) => parseSimpleCommand(split, commands, OsbCommandType.MOVE_Y, createAssignFn("moveY", "Y"));

fn void? parseSimpleCommand(String[] split, List{Command}* commands, OsbCommandType type, ValueAssignFn assignFn) {
    assert(split.len >= 5);

    Command baseCommand = { .type = type };
    parseEasing(split, &baseCommand)!;
    parseStartTimeEndTime(split, &baseCommand)!;

    if (split.len <= 6) {
        Command resultCommand = baseCommand;
        float startValue = toFloat(split[4])!;
        float endValue = split.len == 5 ? startValue : toFloat(split[5])!;

        assignFn(&resultCommand, startValue, endValue);
        commands.push(resultCommand);
        return;
    }

    long timeDiff = baseCommand.endTime - baseCommand.startTime;
    for (int i = 4; i < split.len - 1; i++) {
        Command currentCommand = baseCommand;
        long offset = timeDiff * (long)(i - 4);
        currentCommand.startTime += offset;
        currentCommand.endTime += offset;

        float startValue = toFloat(split[i])!;
        float endValue = toFloat(split[i + 1])!;

        assignFn(&currentCommand, startValue, endValue);
        commands.push(currentCommand);
    }
}

fn void? parseScaleVecCommand(String[] split, List{Command}* commands) {
    assert(split.len >= 6);
    assert(split.len % 2 == 0);
    assert(split[0].ends_with("V"));

    Command baseCommand = { .type = OsbCommandType.SCALE_VEC };
    parseEasing(split, &baseCommand)!;
    parseStartTimeEndTime(split, &baseCommand)!;

    if (split.len <= 8) {
        Command resultCommand = baseCommand;
        float startScaleX = toFloat(split[4])!;
        float startScaleY = toFloat(split[5])!;
        float endScaleX = split.len == 6 ? startScaleX : toFloat(split[6])!;
        float endScaleY = split.len == 6 ? startScaleY : toFloat(split[7])!;

        resultCommand.scaleVec = { .startScaleX = startScaleX, .startScaleY = startScaleY, .endScaleX = endScaleX, .endScaleY = endScaleY };

        commands.push(resultCommand);
        return;
    }

    long timeDiff = baseCommand.endTime - baseCommand.startTime;
    for (int i = 4; i < split.len - 3; i += 2) {
        Command currentCommand = baseCommand;
        long offset = timeDiff * (long)((i - 4) / 2);
        currentCommand.startTime += offset;
        currentCommand.endTime += offset;

        float startScaleX = toFloat(split[i])!;
        float startScaleY = toFloat(split[i + 1])!;
        float endScaleX = toFloat(split[i + 2])!;
        float endScaleY = toFloat(split[i + 3])!;
        currentCommand.scaleVec = {
            .startScaleX = startScaleX,
            .startScaleY = startScaleY,
            .endScaleX = endScaleX,
            .endScaleY = endScaleY
        };
        commands.push(currentCommand);
    }
}

fn void? parseMoveCommand(String[] split, List{Command}* commands) {
    assert(split.len >= 6);
    assert(split.len % 2 == 0);
    assert(split[0].ends_with("M"));

    Command baseCommand = { .type = OsbCommandType.MOVE };
    parseEasing(split, &baseCommand)!;
    parseStartTimeEndTime(split, &baseCommand)!;

    if (split.len <= 8) {
        Command resultCommand = baseCommand;
        float startX = toFloat(split[4])!;
        float startY = toFloat(split[5])!;
        float endX = split.len == 6 ? startX : toFloat(split[6])!;
        float endY = split.len == 6 ? startY : toFloat(split[7])!;

        resultCommand.move = { .startPosition = { .x = startX, .y = startY }, .endPosition = { .x = endX, .y = endY } };
        commands.push(resultCommand);
        return;
    }

    long timeDiff = baseCommand.endTime - baseCommand.startTime;
    for (int i = 4; i < split.len - 3; i += 2) {
        Command currentCommand = baseCommand;
        long offset = timeDiff * (long)((i - 4) / 2);
        currentCommand.startTime += offset;
        currentCommand.endTime += offset;

        float startX = toFloat(split[i])!;
        float startY = toFloat(split[i + 1])!;
        float endX = toFloat(split[i + 2])!;
        float endY = toFloat(split[i + 3])!;
        currentCommand.move = { .startPosition = { .x = startX, .y = startY }, .endPosition = { .x = endX, .y = endY } };
        commands.push(currentCommand);
    }
}

fn void? parseColorCommand(String[] split, List{Command}* commands) {
    assert(split.len >= 7);
    assert((split.len - 4) % 3 == 0);
    assert(split[0].ends_with("C"));

    Command baseCommand = { .type = OsbCommandType.COLOR };
    parseEasing(split, &baseCommand)!;
    parseStartTimeEndTime(split, &baseCommand)!;

    if (split.len <= 10) {
        Command resultCommand = baseCommand;
        char startR = toChar(split[4])!;
        char startG = toChar(split[5])!;
        char startB = toChar(split[6])!;
        char endR = split.len == 7 ? startR : toChar(split[7])!;
        char endG = split.len == 7 ? startG : toChar(split[8])!;
        char endB = split.len == 7 ? startB : toChar(split[9])!;

        resultCommand.color = { .startColor = { .r = startR, .g = startG, .b = startB }, .endColor = { .r = endR, .g = endG, .b = endB } };
        commands.push(resultCommand);
        return;
    }

    long timeDiff = baseCommand.endTime - baseCommand.startTime;
    for (int i = 4; i < split.len - 5; i += 3) {
        Command currentCommand = baseCommand;
        long offset = timeDiff * (long)((i - 4) / 3);
        currentCommand.startTime += offset;
        currentCommand.endTime += offset;

        char startR = toChar(split[i])!;
        char startG = toChar(split[i + 1])!;
        char startB = toChar(split[i + 2])!;
        char endR = toChar(split[i + 3])!;
        char endG = toChar(split[i + 4])!;
        char endB = toChar(split[i + 5])!;

        currentCommand.color = { .startColor = { .r = startR, .g = startG, .b = startB }, .endColor = { .r = endR, .g = endG, .b = endB } };
        commands.push(currentCommand);
    }
}

fn void? parseParameterCommand(String[] split, List{Command}* commands) {
    assert(split.len == 5);
    assert(split[0].ends_with("P"));

    Command resultCommand;
    parseEasing(split, &resultCommand)!;
    parseStartTimeEndTime(split, &resultCommand)!;
    resultCommand.type = OsbCommandType.PARAMETER;

    String trim = split[4].trim();
    ParameterCommandType? parameter = trim.len == 1 ? ParameterCommandType::lookup_field(name, trim[0]) : PARSER_ERROR~;

    if (catch parameter) {
        return PARSER_ERROR~;
    }

    resultCommand.parameter = { .type = parameter };
    commands.push(resultCommand);
    return;
}

fn OsbObject*? parseObject(String line) {
    OsbObject* obj = mem::new(OsbObject);
    String[] split = line.tsplit(",");
    if (split.len < 1) {
        return PARSER_ERROR~;
    }

    obj.type = (OsbObjectType::lookup_field(name, split[0]) ?? PARSER_ERROR~)!;
    if ((obj.type == OsbObjectType.SPRITE && split.len != 6) || (obj.type == OsbObjectType.ANIMATION && split.len != 9)) {
        return PARSER_ERROR~;
    }

    OsbObjectInfo info;
    info.layer = (OsbLayer::lookup_field(name, split[1]) ?? PARSER_ERROR~)!;
    info.origin = (Origin::lookup_field(name, split[2]) ?? PARSER_ERROR~)!;

    info.filePath = split[3].trim().trim("\"").treplace("\\", "/").copy(mem);
    info.pathHash = util::textureKey(info.filePath);
    info.initPos = ((PositionLocal) { .x = split[4].to_float(), .y = split[5].to_float() } ?? PARSER_ERROR~)!;

    obj.commands.init(mem);
    obj.info = info;

    if (obj.type == OsbObjectType.SPRITE) {
        return obj;
    }

    OsbAnimation? animation = (OsbAnimation) { .frameCount = split[6].to_uint(), .frameDelay = split[7].to_float() } ?? PARSER_ERROR~;

    if (catch excuse = animation) {
        return excuse~;
    }

    OsbAnimationLoopType? loopType = OsbAnimationLoopType::lookup_field(name, split[8].trim()) ?? PARSER_ERROR~;
    if (catch excuse = loopType) {
        return excuse~;
    }

    animation.loopType = loopType;
    obj.animationInfo = animation;

    return obj;
}

fn void? parseEasing(String[] split, Command* command) {
    assert(split.len >= 2);
    Easing easing = ((Easing)split[1].trim().to_int() ?? PARSER_ERROR~)!;
    command.easing = easing;
}

fn void? parseStartTimeEndTime(String[] split, Command* command) {
    assert(split.len >= 4);
    long startTime = (split[2].trim().to_long() ?? PARSER_ERROR~)!;

    String endTimeTrimmed = split[3].trim();
    long endTime = endTimeTrimmed.len == 0 ? startTime : (endTimeTrimmed.to_long() ?? PARSER_ERROR~)!;

    command.startTime = startTime;
    command.endTime = endTime;
}

fn float? toFloat(String num) {
    return num.trim().to_float() ?? PARSER_ERROR~;
}

fn char? toChar(String num) {
    return num.trim().to_char() ?? PARSER_ERROR~;
}
