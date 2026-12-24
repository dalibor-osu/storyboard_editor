module storyboard_editor;

import std::io;
import std::io::path;
import std::io::file;
import std::collections::list;
import storyboard_editor::util;
import storyboard_editor::util::iterator;

faultdef PARSER_ERROR;

fn Storyboard*? parse(Path filePath) {
    Storyboard* storyboard = mem::new(Storyboard);
    storyboard.objects = mem::new(List{OsbObject*});
    storyboard.objects.init(mem);
    storyboard.path = filePath.copy(mem);
    @pool() {
        char[]? data = file::load_temp(filePath);
        if (catch excuse = data) {
            io::printfn("Failed to load file at path %s | %s", filePath, excuse.description);
            return excuse~;
        }

        String[] lines = ((String)data).tsplit("\n");
        ArrayIterator{String} iterator;
        iterator.init(lines);

        OsbObject* currentObject = null;
        while (iterator.hasNext()) {
            String line = iterator.next()!;
            int i       = iterator.cursor;
            defer catch {
                io::printn(line);
            }

            $if $defined(VERBOSE): io::printfn("\nLine %d: %s", i + 1, line); $endif
            if (line.len <= 0) {
                $if $defined(VERBOSE): io::printn("Skipping empty line"); $endif
                continue;
            }

            if (line[0] == '[' || line[0] == '/') {
                $if $defined(VERBOSE): io::printn("Skipping comment/section marker"); $endif
                continue;
            }

            if ((line[0] == '_' || line[0] == ' ') && currentObject == null) {
                $if $defined(VERBOSE): io::printn("Found command before any object declaration. Failing..."); $endif
                return PARSER_ERROR~;
            }

            if (line[0] != '_' && line[0] != ' ') {
                $if $defined(VERBOSE): io::printn("Found line that is not a command"); $endif
                if (currentObject != null) {
                    if (currentObject.commands.len() > 0) {
                        $if $defined(VERBOSE): io::printn("Adding currentObject to storyboard objects"); $endif
                        storyboard.objects.push(currentObject);
                    } else {
                        currentObject.commands.free();
                        currentObject.info.filePath.free(mem);
                        mem::free(currentObject.commands);
                        mem::free(currentObject);
                    }
                }
                $if $defined(VERBOSE): io::printn("Parsing object"); $endif
                currentObject = parseObject(line)!;
                continue;
            }

            if (line[1] == ' ' || line[1] == '_') continue; // Skip loops for now
            $if $defined(VERBOSE): io::printn("Parsing command"); $endif
            List{Command*} commands = parseCommand(line, &iterator)!;
            $if $defined(VERBOSE): io::printfn("Parsed %d commands", commands.len()); $endif
            currentObject.commands.add_all(&commands);
            $if $defined(VERBOSE): io::printfn("Added commands to current objects. It now has %d commands", currentObject.commands.len()); $endif
        }

        if (currentObject != null && currentObject.commands.len() > 0) {
            $if $defined(VERBOSE): io::printn("Adding currentObject to storyboard objects"); $endif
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

fn List{Command*}? parseCommand(
    String line,
    ArrayIterator{String}* iterator
) // 1 line may contain multiple commands written in shorthand or as a loop
{
    List{Command*} commands;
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

fn void? parseLoop(String[] split, List{Command*}* commands, ArrayIterator{String}* iterator) {
    assert(split.len == 3);
    assert(split[0].ends_with("L"));

    long loopStartTime = (split[1].trim().to_long() ?? PARSER_ERROR~)!;
    long loopCount     = (split[2].trim().to_long() ?? PARSER_ERROR~)!;

    List{Command*} loopCommands;
    loopCommands.init(mem);
    defer loopCommands.free();

    while (iterator.hasNext() && (iterator.peek()!.starts_with("  ") || iterator.peek()!.starts_with("__"))) {
        String next                    = iterator.next()!;
        List{Command*} currentCommands = parseCommand(next, iterator)!;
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
            Command* clone = command.clone();
            clone.startTime += currentOffset;
            clone.endTime += currentOffset;
            commands.push(clone);
        }

        currentIterationOffset += loopDuration;
    }

    foreach (command : loopCommands) {
        mem::free(command);
    }
}

fn void? parseFadeCommand(String[] split, List{Command*}* commands) {
    assert(split.len >= 5);
    assert(split[0].ends_with("F"));

    Command baseCommand = { .type = CommandType.FADE };
    parseEasing(split, &baseCommand)!;
    parseStartTimeEndTime(split, &baseCommand)!;

    if (split.len <= 6) {
        Command* resultCommand = mem::new(Command, baseCommand);
        float startOpacity     = toFloat(split[4])!;
        float endOpacity       = split.len == 5 ? startOpacity : toFloat(split[5])!;

        resultCommand.fade = { .startOpacity = startOpacity, .endOpacity = endOpacity };
        commands.push(resultCommand);
        return;
    }

    long timeDiff = baseCommand.endTime - baseCommand.startTime;
    for (int i = 4; i < split.len - 1; i++) {
        Command* currentCommand = mem::new(Command, baseCommand);
        long offset             = timeDiff * (long)(i - 4);
        currentCommand.startTime += offset;
        currentCommand.endTime += offset;

        float startOpacity = toFloat(split[i])!;
        float endOpacity   = toFloat(split[i + 1])!;
        currentCommand.fade = { .startOpacity = startOpacity, .endOpacity = endOpacity };
        commands.push(currentCommand);
    }
}

fn void? parseRotateCommand(String[] split, List{Command*}* commands) {
    assert(split.len >= 5);
    assert(split[0].ends_with("R"));

    Command baseCommand = { .type = CommandType.ROTATE };
    parseEasing(split, &baseCommand)!;
    parseStartTimeEndTime(split, &baseCommand)!;

    if (split.len <= 6) {
        Command* resultCommand = mem::new(Command, baseCommand);
        float startRotation    = toFloat(split[4])!;
        float endRotation      = split.len == 5 ? startRotation : toFloat(split[5])!;

        resultCommand.rotate = { .startRotation = startRotation, .endRotation = endRotation };
        commands.push(resultCommand);
        return;
    }

    long timeDiff = baseCommand.endTime - baseCommand.startTime;
    for (int i = 4; i < split.len - 1; i++) {
        Command* currentCommand = mem::new(Command, baseCommand);
        long offset             = timeDiff * (long)(i - 4);
        currentCommand.startTime += offset;
        currentCommand.endTime += offset;

        float startRotation = toFloat(split[i])!;
        float endRotation   = toFloat(split[i + 1])!;
        currentCommand.rotate = { .startRotation = startRotation, .endRotation = endRotation };
        commands.push(currentCommand);
    }
}

fn void? parseScaleCommand(String[] split, List{Command*}* commands) {
    assert(split.len >= 5);
    assert(split[0].ends_with("S"));

    Command baseCommand = { .type = CommandType.SCALE };
    parseEasing(split, &baseCommand)!;
    parseStartTimeEndTime(split, &baseCommand)!;

    if (split.len <= 6) {
        Command* resultCommand = mem::new(Command, baseCommand);
        float startScale       = toFloat(split[4])!;
        float endScale         = split.len == 5 ? startScale : toFloat(split[5])!;

        resultCommand.scale = { .startScale = startScale, .endScale = endScale };
        commands.push(resultCommand);
        return;
    }

    long timeDiff = baseCommand.endTime - baseCommand.startTime;
    for (int i = 4; i < split.len - 1; i++) {
        Command* currentCommand = mem::new(Command, baseCommand);
        long offset             = timeDiff * (long)(i - 4);
        currentCommand.startTime += offset;
        currentCommand.endTime += offset;

        float startScale = toFloat(split[i])!;
        float endScale   = toFloat(split[i + 1])!;
        currentCommand.scale = { .startScale = startScale, .endScale = endScale };
        commands.push(currentCommand);
    }
}

fn void? parseScaleVecCommand(String[] split, List{Command*}* commands) {
    assert(split.len >= 6);
    assert(split.len % 2 == 0);
    assert(split[0].ends_with("V"));

    Command baseCommand = { .type = CommandType.SCALE_VEC };
    parseEasing(split, &baseCommand)!;
    parseStartTimeEndTime(split, &baseCommand)!;

    if (split.len <= 8) {
        Command* resultCommand = mem::new(Command, baseCommand);
        float startScaleX      = toFloat(split[4])!;
        float startScaleY      = toFloat(split[5])!;
        float endScaleX        = split.len == 6 ? startScaleX : toFloat(split[6])!;
        float endScaleY        = split.len == 6 ? startScaleY : toFloat(split[7])!;

        resultCommand.scaleVec = {
            .startScaleX = startScaleX,
            .startScaleY = startScaleY,
            .endScaleX = endScaleX,
            .endScaleY = endScaleY
        };

        commands.push(resultCommand);
        return;
    }

    long timeDiff = baseCommand.endTime - baseCommand.startTime;
    for (int i = 4; i < split.len - 4; i += 2) {
        Command* currentCommand = mem::new(Command, baseCommand);
        long offset             = timeDiff * (long)((i - 4) / 2);
        currentCommand.startTime += offset;
        currentCommand.endTime += offset;

        float startScaleX = toFloat(split[i])!;
        float startScaleY = toFloat(split[i + 1])!;
        float endScaleX   = toFloat(split[i + 2])!;
        float endScaleY   = toFloat(split[i + 3])!;
        currentCommand.scaleVec = {
            .startScaleX = startScaleX,
            .startScaleY = startScaleY,
            .endScaleX = endScaleX,
            .endScaleY = endScaleY
        };
        commands.push(currentCommand);
    }
}

fn void? parseMoveXCommand(String[] split, List{Command*}* commands) {
    assert(split.len >= 5);
    assert(split[0].ends_with("MX"));

    Command baseCommand = { .type = CommandType.MOVE_X };
    parseEasing(split, &baseCommand)!;
    parseStartTimeEndTime(split, &baseCommand)!;

    if (split.len <= 6) {
        Command* resultCommand = mem::new(Command, baseCommand);
        float startX           = toFloat(split[4])!;
        float endX             = split.len == 5 ? startX : toFloat(split[5])!;

        resultCommand.moveX = { .startX = startX, .endX = endX };
        commands.push(resultCommand);
        return;
    }

    long timeDiff = baseCommand.endTime - baseCommand.startTime;
    for (int i = 4; i < split.len - 1; i++) {
        Command* currentCommand = mem::new(Command, baseCommand);
        long offset             = timeDiff * (long)(i - 4);
        currentCommand.startTime += offset;
        currentCommand.endTime += offset;

        float startX = toFloat(split[i])!;
        float endX   = toFloat(split[i + 1])!;
        currentCommand.moveX = { .startX = startX, .endX = endX };
        commands.push(currentCommand);
    }
}

fn void? parseMoveYCommand(String[] split, List{Command*}* commands) {
    assert(split.len >= 5);
    assert(split[0].ends_with("MY"));

    Command baseCommand = { .type = CommandType.MOVE_Y };
    parseEasing(split, &baseCommand)!;
    parseStartTimeEndTime(split, &baseCommand)!;

    if (split.len <= 6) {
        Command* resultCommand = mem::new(Command, baseCommand);
        float startY           = toFloat(split[4])!;
        float endY             = split.len == 5 ? startY : toFloat(split[5])!;

        resultCommand.moveY = { .startY = startY, .endY = endY };
        commands.push(resultCommand);
        return;
    }

    long timeDiff = baseCommand.endTime - baseCommand.startTime;
    for (int i = 4; i < split.len - 1; i++) {
        Command* currentCommand = mem::new(Command, baseCommand);
        long offset             = timeDiff * (long)(i - 4);
        currentCommand.startTime += offset;
        currentCommand.endTime += offset;

        float startY = toFloat(split[i])!;
        float endY   = toFloat(split[i + 1])!;
        currentCommand.moveY = { .startY = startY, .endY = endY };
        commands.push(currentCommand);
    }
}

fn void? parseMoveCommand(String[] split, List{Command*}* commands) {
    assert(split.len >= 6);
    assert(split.len % 2 == 0);
    assert(split[0].ends_with("M"));

    Command baseCommand = { .type = CommandType.MOVE };
    parseEasing(split, &baseCommand)!;
    parseStartTimeEndTime(split, &baseCommand)!;

    if (split.len <= 8) {
        Command* resultCommand = mem::new(Command, baseCommand);
        float startX           = toFloat(split[4])!;
        float startY           = toFloat(split[5])!;
        float endX             = split.len == 6 ? startX : toFloat(split[6])!;
        float endY             = split.len == 6 ? startY : toFloat(split[7])!;

        resultCommand.move = { .startPosition = { .x = startX, .y = startY }, .endPosition = { .x = endX, .y = endY } };
        commands.push(resultCommand);
        return;
    }

    long timeDiff = baseCommand.endTime - baseCommand.startTime;
    for (int i = 4; i < split.len - 4; i += 2) {
        Command* currentCommand = mem::new(Command, baseCommand);
        long offset             = timeDiff * (long)((i - 4) / 2);
        currentCommand.startTime += offset;
        currentCommand.endTime += offset;

        float startX = toFloat(split[i])!;
        float startY = toFloat(split[i + 1])!;
        float endX   = toFloat(split[i + 2])!;
        float endY   = toFloat(split[i + 3])!;
        currentCommand.move = {
            .startPosition = { .x = startX, .y = startY },
            .endPosition = { .x = endX, .y = endY }
        };
        commands.push(currentCommand);
    }
}

fn void? parseColorCommand(String[] split, List{Command*}* commands) {
    assert(split.len >= 7);
    assert((split.len - 4) % 3 == 0);
    assert(split[0].ends_with("C"));

    Command baseCommand = { .type = CommandType.COLOR };
    parseEasing(split, &baseCommand)!;
    parseStartTimeEndTime(split, &baseCommand)!;

    if (split.len <= 10) {
        Command* resultCommand = mem::new(Command, baseCommand);
        char startR            = toChar(split[4])!;
        char startG            = toChar(split[5])!;
        char startB            = toChar(split[6])!;
        char endR              = split.len == 7 ? startR : toChar(split[7])!;
        char endG              = split.len == 7 ? startG : toChar(split[8])!;
        char endB              = split.len == 7 ? startB : toChar(split[9])!;

        resultCommand.color = {
            .startColor = { .r = startR, .g = startG, .b = startB },
            .endColor = { .r = endR, .g = endG, .b = endB }
        };
        commands.push(resultCommand);
        return;
    }

    long timeDiff = baseCommand.endTime - baseCommand.startTime;
    for (int i = 4; i < split.len - 6; i += 3) {
        Command* currentCommand = mem::new(Command, baseCommand);
        long offset             = timeDiff * (long)((i - 4) / 3);
        currentCommand.startTime += offset;
        currentCommand.endTime += offset;

        char startR = toChar(split[i])!;
        char startG = toChar(split[i + 1])!;
        char startB = toChar(split[i + 2])!;
        char endR   = toChar(split[i + 3])!;
        char endG   = toChar(split[i + 4])!;
        char endB   = toChar(split[i + 5])!;

        currentCommand.color = {
            .startColor = { .r = startR, .g = startG, .b = startB },
            .endColor = { .r = endR, .g = endG, .b = endB }
        };
        commands.push(currentCommand);
    }
}

fn OsbObject*? parseObject(String line) {
    OsbObject* obj = mem::new(OsbObject);
    String[] split = line.tsplit(",");
    if (split.len < 1) {
        return PARSER_ERROR~;
    }

    obj.type = (OsbObjectType::lookup_field(name, split[0]) ?? PARSER_ERROR~)!;
    if ((obj.type == OsbObjectType.SPRITE && split.len != 6)
        || (obj.type == OsbObjectType.ANIMATION && split.len != 9)) {
        return PARSER_ERROR~;
    }

    OsbObjectInfo info;
    info.layer = (Layer::lookup_field(name, split[1]) ?? PARSER_ERROR~)!;
    info.origin = (Origin::lookup_field(name, split[2]) ?? PARSER_ERROR~)!;

    info.filePath = split[3].trim().trim("\"").treplace("\\", "/").copy(mem);
    info.pathHash = util::textureKey(info.filePath);
    info.initPos = ((PositionLocal) { .x = split[4].to_float(), .y = split[5].to_float() } ?? PARSER_ERROR~)!;

    obj.commands = mem::new(List{Command*});
    obj.commands.init(mem);
    obj.info = info;

    if (obj.type == OsbObjectType.SPRITE) {
        return obj;
    }

    OsbAnimation? animation = (OsbAnimation) {
        .frameCount = split[6].to_uint(),
        .frameDelay = split[7].to_float()
    } ?? PARSER_ERROR~;

    if (catch excuse = animation) {
        io::printn("Failed to parse frameCount or frameDelay");
        return excuse~;
    }

    LoopType? loopType = LoopType::lookup_field(name, split[8].trim()) ?? PARSER_ERROR~;
    if (catch excuse = loopType) {
        io::printn("Failed to parse loopType");
        return excuse~;
    }

    animation.loopType = loopType;
    obj.animationInfo = animation;

    return obj;
}

fn void? parseParameterCommand(String[] split, List{Command*}* commands) {
    assert(split.len == 5);
    assert(split[0].ends_with("P"));

    Command* resultCommand = mem::new(Command);
    parseEasing(split, resultCommand)!;
    parseStartTimeEndTime(split, resultCommand)!;
    resultCommand.type = CommandType.PARAMETER;

    String trim              = split[4].trim();
    ParameterType? parameter = trim.len == 1 ? ParameterType::lookup_field(name, trim[0]) : PARSER_ERROR~;

    if (catch parameter) {
        return PARSER_ERROR~;
    }

    resultCommand.parameter = { .type = parameter };
    commands.push(resultCommand);
    return;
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
    long endTime          = endTimeTrimmed.len == 0 ? startTime : (endTimeTrimmed.to_long() ?? PARSER_ERROR~)!;

    command.startTime = startTime;
    command.endTime = endTime;
}

fn float? toFloat(String num) {
    return num.trim().to_float() ?? PARSER_ERROR~;
}

fn char? toChar(String num) {
    return num.trim().to_char() ?? PARSER_ERROR~;
}
