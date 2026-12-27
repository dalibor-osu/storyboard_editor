module storyboard_editor::parser;

import std::io::path;
import storyboard_editor::osu::mapset;
import storyboard_editor::osu::beatmap;
import storyboard_editor::util::logger;
import storyboard_editor::util::iterator;

fn Beatmap*? parseBeatmap(Path filePath) {
    Beatmap* beatmap = mem::new(Beatmap);
    defer catch mem::free(beatmap);
    beatmap.init();
    defer catch beatmap.deinit();

    FileLineIterator iterator;
    if (catch excuse = iterator.init(filePath)) return excuse~;
    defer iterator.deinit();

    while (iterator.hasNext()) {
        String line = iterator.next()!;
        String lineTrimmed = line.trim();

        if (lineTrimmed.len <= 0) continue;
        if (lineTrimmed[0] == '/') continue;
        if (lineTrimmed.starts_with("osu file format")) continue;

        switch (lineTrimmed) {
        }
    }

    return beatmap;
}

fn GeneralSection? parseGeneralSection(FileLineIterator* iterator) @private {
    GeneralSection section;
    section.setDefaults();

    while (iterator.hasNext()) {
        if (iterator.peek()!.trim().starts_with("[")) return section;
        String line = iterator.next()!;
        String lineTrimmed = line.trim();
        if (lineTrimmed.len == 0) continue;
        if (lineTrimmed[0] == '/') continue;

        String[2] keyValue = getKeyValueOsuProperty(line)!;
        defer {
            keyValue[0].free(mem);
            keyValue[1].free(mem);
        }

        switch (keyValue[0]) {
            case "AudioFilename":            section.audioFileName = keyValue[1].copy(mem);
            case "AudioLeadIn":              section.audioLeadIn = keyValue[1].to_int()!;
            case "PreviewTime":              section.previewTime = keyValue[1].to_int()!;
            case "Countdown":                section.countdown = keyValue[1].to_int()!;
            case "SampleSet":                section.sampleSet = (SampleSet::lookup_field(name, keyValue[1]) ?? PARSER_ERROR~)!;
            case "StackLeniency":            section.stackLeniency = keyValue[1].to_float()!;
            case "LetterboxInBreaks":        section.letterboxInBreaks = keyValue[1].to_int()! != 0;
            case "UseSkinSprites":           section.useSkinSprites = keyValue[1].to_int()! != 0;
            case "OverlayPosition":          section.overlayPosition = (OverlayPosition::lookup_field(name, keyValue[1]) ?? PARSER_ERROR~)!;
            case "SkinPreference":           section.skinPreference = keyValue[1].copy(mem);
            case "EpilepsyWarning":          section.epilepsyWarning = keyValue[1].to_int()! != 0;
            case "CountdownOffset":          section.countdownOffset = keyValue[1].to_int()!;
            case "SpecialStyle":             section.specialStyle = keyValue[1].to_int()! != 0;
            case "WidescreenStoryboard":     section.widescreenStoryboard = keyValue[1].to_int()! != 0;
            case "SamplesMatchPlaybackRate": section.samplesMatchPlaybackRate = keyValue[1].to_int()! != 0;
            case "Mode":                     section.mode = toEnum(GameMode, keyValue[1])!;
            case "AudioHash":                nextcase;
            case "StoryFireInFront":         nextcase;
            case "AlwaysShowPlayfield":      logger::warning("Skipping deprecated option: %s", keyValue[0]);
        }
    }

    return section;
}

fn String[2]? getKeyValueOsuProperty(String line, bool trimValue = true, bool allowEmptyValue = true) {
    if (line.trim().len <= 0) {
        logger::error("Provided line is empty: %s", line);
        return PARSER_ERROR~;
    }

    if (!line.contains_char(':')) {
        logger::error("Provided line is missing a colon: %s", line);
        return PARSER_ERROR~;
    }

    String[] split = line.split(mem, ":", 2);
    defer mem::free(split);

    if (trimValue && split.len > 1) split[1] = split[1].trim();
    if (!allowEmptyValue && (split.len < 2 || split[1].trim().len == 0)) {
        logger::error("Provided line is missing a value: %s", line);
        return PARSER_ERROR~;
    }

    String value = split.len == 2 ? split[1] : "";

    return { split[0].copy(mem), split[1].copy(mem) };
}

macro toEnum($Type, String value) @private {
    int ordinal = value.to_int()!;
    if (ordinal < 0 || ordinal >= $Type::len) return PARSER_ERROR~;
    return $Type::from_ordinal(ordinal);
}
