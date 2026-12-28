module storyboard_editor::parser;

import std::io::path;
import std::collections::list;
import storyboard_editor::osu::mapset;
import storyboard_editor::osu::beatmap;
import storyboard_editor::util::logger;
import storyboard_editor::util::iterator;

fn Beatmap*? parseBeatmap(Path filePath) {
    Beatmap* beatmap = mem::new(Beatmap);
    defer catch mem::free(beatmap);
    beatmap.init(filePath);
    defer catch beatmap.deinit();

    FileLineIterator iterator;
    if (catch excuse = iterator.init(filePath)) return excuse~;
    defer iterator.deinit();

    while (iterator.hasNext()) {
        String line = iterator.next()!;
        String lineTrimmed = line.trim();

        if (lineTrimmed.starts_with("\xEF\xBB\xBF")) lineTrimmed = lineTrimmed[3..];
        if (lineTrimmed.len <= 0) continue;
        if (lineTrimmed[0] == '/') continue;
        if (lineTrimmed.starts_with("osu file format")) continue;

        switch (lineTrimmed) {
            case "[Editor]":       beatmap.editor = parseEditorSection(&iterator)!;
            case "[Metadata]":     beatmap.metadata = parseMetadataSection(&iterator)!;
            case "[Difficulty]":   beatmap.difficulty = parseDifficultySection(&iterator)!;
            case "[Events]":       beatmap.events = parseEventsSection(&iterator)!;
            case "[General]":      parseGeneralSection(&iterator, beatmap)!;
            case "[TimingPoints]": parseTimingPoints(&iterator, beatmap)!;
            case "[Colours]":      parseColors(&iterator, beatmap)!;
            case "[HitObjects]":   parseHitObjects(&iterator)!;
            default:
                {
                    logger::error("Found unknown section: %s", lineTrimmed);
                    return PARSER_ERROR~;
                }
        }
    }

    return beatmap;
}

<* @require $defined(BeatmapSection s = ($Type*)null) : "$Type must implement BeatmapSection" *>
macro @setupSectionParsing($Type, FileLineIterator* iterator; @body(section, line, lineTrimmed)) @private {
    $Type section;
    $if $defined(section.init()):
        section.init();
    $endif
    section.setDefaults();
    defer catch {
        $if $defined(section.deinit()):
            section.deinit();
        $endif
    }

    while (iterator.hasNext()) {
        if (iterator.peek()!.trim().starts_with("[")) return section;
        String line = iterator.next()!;
        String lineTrimmed = line.trim();
        if (lineTrimmed.len == 0) continue;
        if (lineTrimmed[0] == '/') continue;
        @body(&section, line, lineTrimmed);
    }

    return section;
}

<* @require $defined(BeatmapSection s = ($Type*)null) : "$Type must implement BeatmapSection" *>
macro @setupKeyValueSectionParsing(
    $Type,
    FileLineIterator* iterator; @body(section, line, lineTrimmed, key, value, valueTrimmed)
) @private {
    return @setupSectionParsing($Type, iterator ; section, line, lineTrimmed) {
        String[2] keyValue = getKeyValueOsuProperty(line)!;
        defer {
            keyValue[0].free(mem);
            keyValue[1].free(mem);
        }

        String key = keyValue[0].trim();
        String value = keyValue[1].trim_right();
        String valueTrimmed = value.trim();
        @body(section, line, lineTrimmed, key, value, valueTrimmed);
    };
}

fn void? parseGeneralSection(FileLineIterator* iterator, Beatmap* beatmap) @private {
    GeneralSection generalSection = @setupKeyValueSectionParsing(
        GeneralSection,
        iterator ; GeneralSection* section, String line, String lineTrimmed, String key, String value, String valueTrimmed
    ) {
        switch (key) {
            case "AudioFilename":            section.audioFileName = valueTrimmed.copy(mem);
            case "AudioLeadIn":              section.audioLeadIn = valueTrimmed.to_int()!;
            case "PreviewTime":              section.previewTime = valueTrimmed.to_int()!;
            case "Countdown":                section.countdown = valueTrimmed.to_int()!;
            case "SampleSet":                section.sampleSet = (SampleSet::lookup_field(name, valueTrimmed) ?? PARSER_ERROR~)!;
            case "StackLeniency":            section.stackLeniency = valueTrimmed.to_float()!;
            case "LetterboxInBreaks":        section.letterboxInBreaks = valueTrimmed.to_int()! != 0;
            case "UseSkinSprites":           section.useSkinSprites = valueTrimmed.to_int()! != 0;
            case "OverlayPosition":          section.overlayPosition = (OverlayPosition::lookup_field(name, valueTrimmed) ?? PARSER_ERROR~)!;
            case "SkinPreference":           section.skinPreference = valueTrimmed.copy(mem);
            case "EpilepsyWarning":          section.epilepsyWarning = valueTrimmed.to_int()! != 0;
            case "CountdownOffset":          section.countdownOffset = valueTrimmed.to_int()!;
            case "SpecialStyle":             section.specialStyle = valueTrimmed.to_int()! != 0;
            case "WidescreenStoryboard":     section.widescreenStoryboard = valueTrimmed.to_int()! != 0;
            case "SamplesMatchPlaybackRate": section.samplesMatchPlaybackRate = valueTrimmed.to_int()! != 0;
            case "Mode":                     section.mode = toEnum(GameMode, valueTrimmed)!;
            case "AudioHash":                nextcase;
            case "StoryFireInFront":         nextcase;
            case "AlwaysShowPlayfield":      logger::warning("Skipping deprecated option: %s", key);
            default:                         logger::warning("Skipping unknown key in [General] section: %s", key);
        }
    }!;

    defer catch generalSection.deinit();

    if (generalSection.audioFileName.len > 0) {
        beatmap.audioPath = beatmap.filePath.parent().append(mem, generalSection.audioFileName)!;
    }

    beatmap.general = generalSection;
}

fn EditorSection? parseEditorSection(FileLineIterator* iterator) {
    return @setupKeyValueSectionParsing(
        EditorSection,
        iterator ; EditorSection* section, String line, String lineTrimmed, String key, String value, String valueTrimmed
    ) {
        switch (key) {
            case "DistanceSpacing": section.distanceSpacing = value.to_float()!;
            case "BeatDivisor":     section.beatDivisor = value.to_int()!;
            case "GridSize":        section.gridSize = value.to_int()!;
            case "TimelineZoom":    section.timelineZoom = value.to_float()!;
            case "VelocityPresets":
                String[] presets = value.split(mem, ",", skip_empty: true);
                defer mem::free(presets);
                section.velocityPresets = mem::new_array(float, presets.len);
                foreach (i, preset : presets) section.velocityPresets[i] = preset.to_float()!;
            case "Bookmarks":
                String[] bookmarks = value.split(mem, ",", skip_empty: true);
                defer mem::free(bookmarks);
                List{int} finalBookmarks;
                finalBookmarks.init(mem);
                defer finalBookmarks.free();
                foreach (bookmark : bookmarks) if (try current = bookmark.to_int()) finalBookmarks.push(current);
                section.bookmarks = finalBookmarks.to_array(mem);
            default: logger::warning("Skipping unknown key in [Editor] section: %s", key);
        }
    };
}

fn MetadataSection? parseMetadataSection(FileLineIterator* iterator) {
    return @setupKeyValueSectionParsing(
        MetadataSection,
        iterator ; MetadataSection* section, String line, String lineTrimmed, String key, String value, String valueTrimmed
    ) {
        switch (key) {
            case "Title":         section.title = value.copy(mem);
            case "TitleUnicode":  section.titleUnicode = value.copy(mem);
            case "Artist":        section.artist = value.copy(mem);
            case "ArtistUnicode": section.artistUnicode = value.copy(mem);
            case "Creator":       section.creator = value.copy(mem);
            case "Version":       section.version = value.copy(mem);
            case "Source":        section.source = value.copy(mem);
            case "BeatmapID":     section.beatmapId = value.to_int()!;
            case "BeatmapSetID":  section.beatmapSetId = value.to_int()!;
            case "Tags":
                section.tags = value.split(mem, " ", skip_empty: true);
                foreach (&tag : section.tags) *tag = tag.copy(mem);
            default: logger::warning("Skipping unknown key in [Metadata] section: %s", key);
        }
    };
}

fn DifficultySection? parseDifficultySection(FileLineIterator* iterator) {
    return @setupKeyValueSectionParsing(
        DifficultySection,
        iterator ; DifficultySection* section, String line, String lineTrimmed, String key, String value, String valueTrimmed
    ) {
        switch (key) {
            case "HPDrainRate":       section.hpDrainRate = value.to_float()!;
            case "CircleSize":        section.circleSize = value.to_float()!;
            case "OverallDifficulty": section.overallDifficulty = value.to_float()!;
            case "ApproachRate":      section.approachRate = value.to_float()!;
            case "SliderMultiplier":  section.sliderMultiplier = value.to_float()!;
            case "SliderTickRate":    section.sliderTickRate = value.to_float()!;
            default:                  logger::warning("Skipping unknown key in [Difficulty] section: %s", key);
        }
    };
}

fn EventsSection? parseEventsSection(FileLineIterator* iterator) {
    EventsSection? parsedSection = @setupSectionParsing(EventsSection, iterator ; EventsSection* section, String line, String lineTrimmed) {
        switch {
            case lineTrimmed.starts_with("0,") || lineTrimmed.starts_with("Background"):
                section.background = parseBeatmapBackground(lineTrimmed)!;
            case lineTrimmed.starts_with("1,") || lineTrimmed.starts_with("Video"):
                section.videos.push(parseBeatmapVideo(lineTrimmed)!);
            case lineTrimmed.starts_with("2,") || lineTrimmed.starts_with("Break"):
                section.breaks.push(parseBeatmapBreak(lineTrimmed)!);
        }
    };

    if (catch parsedSection) return parsedSection;
    defer catch parsedSection.deinit();

    parsedSection.storyboard = parseStoryboard(iterator.filePath)!;
    return parsedSection;
}

fn void? parseTimingPoints(FileLineIterator* iterator, Beatmap* beatmap) {
    while (iterator.hasNext()) {
        if (iterator.peek()!.trim().starts_with("[")) return;
        String lineTrimmed = iterator.next().trim()!;
        if (lineTrimmed.len == 0) continue;
        if (lineTrimmed[0] == '/') continue;

        String[] split = lineTrimmed.split(mem, ",");
        defer mem::free(split);
        if (split.len != 8) {
            logger::warning("Found invalid timing point, skipping: %s", lineTrimmed);
            continue;
        }

        float time = floatField(split[0], "time", lineTrimmed)!;
        float beatLength = floatField(split[1], "beatLength", lineTrimmed)!;
        int meter = intField(split[2], "meter", lineTrimmed)!;

        SampleSet? sampleSet = toEnum(SampleSet, split[3].trim());
        if (catch excuse = sampleSet) {
            logger::error("Failed to resolve timing point's sampleSet: %s", lineTrimmed);
            return PARSER_ERROR~;
        }

        int sampleIndex = intField(split[4], "sampleIndex", lineTrimmed)!;
        int volume = intField(split[5], "volume", lineTrimmed)!;
        bool uninherited = intField(split[6], "uninherited", lineTrimmed)! == 1;
        int effects = intField(split[7], "effects", lineTrimmed)!;

        beatmap.timingPoints.push(
            {
                .time = time,
                .beatLength = beatLength,
                .meter = meter,
                .sampleSet = sampleSet,
                .sampleIndex = sampleIndex,
                .volume = volume,
                .uninherited = uninherited,
                .effects = effects
            }
        );
    }
}

fn void? parseColors(FileLineIterator* iterator, Beatmap* beatmap) {
    while (iterator.hasNext()) {
        if (iterator.peek()!.trim().starts_with("[")) return;
        String lineTrimmed = iterator.next().trim()!;
        if (lineTrimmed.len == 0) continue;
        if (lineTrimmed[0] == '/') continue;
        if (!lineTrimmed.contains_char(':')) {
            logger::warning("Found color line without colon: %s", lineTrimmed);
            continue;
        }

        String[] split = lineTrimmed.split(mem, ":");
        defer mem::free(split);

        if (split.len != 2) {
            logger::warning("Found color line with invalid amount of values: %s", lineTrimmed);
            continue;
        }

        int? index = split[0].trim().trim_left("Combo").to_int();
        if (catch excuse = index) {
            logger::warning("Failed to parse index from combo color: %s", lineTrimmed);
            continue;
        }

        String[] colorSplit = split[1].trim().split(mem, ",");
        defer mem::free(colorSplit);

        if (colorSplit.len != 3) {
            logger::warning("Invalid color value: %s", lineTrimmed);
            continue;
        }

        char? r = colorSplit[0].trim().to_char();
        if (catch excuse = r) {
            logger::warning("Failed to parse red value of color: %s", lineTrimmed);
            continue;
        }

        char? g = colorSplit[1].trim().to_char();
        if (catch excuse = g) {
            logger::warning("Failed to parse green value of color: %s", lineTrimmed);
            continue;
        }

        char? b = colorSplit[2].trim().to_char();
        if (catch excuse = b) {
            logger::warning("Failed to parse blue value of color: %s", lineTrimmed);
            continue;
        }

        beatmap.colors.set(index, { .r = r, .g = g, .b = b });
    }
}

fn void? parseHitObjects(FileLineIterator* iterator) {
    // Skip for now
    while (iterator.hasNext()) {
        if (iterator.peek()!.trim().starts_with("[")) return;
        iterator.next()!;
    }
}

fn BeatmapBackground? parseBeatmapBackground(String lineTrimmed) {
    assert(lineTrimmed.starts_with("0,") || lineTrimmed.starts_with("Background"));
    @pool() {
        String[] split = lineTrimmed.tsplit(",");
        if (split.len < 3) {
            logger::error("Beatmap background line contains invalid amount of parameters: %s", lineTrimmed);
            return PARSER_ERROR~;
        }

        int? xOffset = split.len > 3 ? split[3].to_int() : 0;
        if (catch excuse = xOffset) {
            logger::error("Failed to resolve xOffset of background: %s | %s", lineTrimmed, excuse);
            return PARSER_ERROR~;
        }

        int? yOffset = split.len > 4 ? split[4].to_int() : 0;
        if (catch excuse = yOffset) {
            logger::error("Failed to resolve yOffset of background: %s | %s", lineTrimmed, excuse);
            return PARSER_ERROR~;
        }

        return { .fileName = split[2].copy(mem), .xOffset = xOffset, .yOffset = yOffset };
    };
}

fn BeatmapVideo? parseBeatmapVideo(String lineTrimmed) {
    assert(lineTrimmed.starts_with("1,") || lineTrimmed.starts_with("Video"));
    @pool() {
        String[] split = lineTrimmed.tsplit(",");
        if (split.len < 3) {
            logger::error("Beatmap video line contains invalid amount of parameters: %s", lineTrimmed);
            return PARSER_ERROR~;
        }

        int? startTime = split[1].to_int();
        if (catch excuse = startTime) {
            logger::error("Failed to resolve start time of video: %s | %s", lineTrimmed, excuse);
            return PARSER_ERROR~;
        }

        int? xOffset = split.len > 3 ? split[3].to_int() : 0;
        if (catch excuse = xOffset) {
            logger::error("Failed to resolve xOffset of video: %s | %s", lineTrimmed, excuse);
            return PARSER_ERROR~;
        }

        int? yOffset = split.len > 4 ? split[4].to_int() : 0;
        if (catch excuse = yOffset) {
            logger::error("Failed to resolve yOffset of video: %s | %s", lineTrimmed, excuse);
            return PARSER_ERROR~;
        }

        return { .startTime = startTime, .fileName = split[2].copy(mem), .xOffset = xOffset, .yOffset = yOffset };
    };
}

fn BeatmapBreak? parseBeatmapBreak(String lineTrimmed) {
    assert(lineTrimmed.starts_with("2,") || lineTrimmed.starts_with("Break"));
    @pool() {
        String[] split = lineTrimmed.tsplit(",");
        if (split.len != 3) {
            logger::error("Beatmap break line contains invalid amount of parameters: %s", lineTrimmed);
            return PARSER_ERROR~;
        }

        int? startTime = split[1].to_int();
        if (catch excuse = startTime) {
            logger::error("Failed to resolve start time of video: %s | %s", lineTrimmed, excuse);
            return PARSER_ERROR~;
        }

        int? endTime = split[2].to_int();
        if (catch excuse = endTime) {
            logger::error("Failed to resolve end time of video: %s | %s", lineTrimmed, excuse);
            return PARSER_ERROR~;
        }

        return { .startTime = startTime, .endTime = endTime };
    };
}

fn String[2]? getKeyValueOsuProperty(String line) {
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

    String value = split.len == 2 ? split[1] : "";

    return { split[0].copy(mem), split[1].copy(mem) };
}

macro toEnum($Type, String value) @private {
    int ordinal = value.to_int()!;
    if (ordinal < 0 || ordinal >= $Type::len) return PARSER_ERROR~;
    return $Type::from_ordinal(ordinal);
}

macro int? intField(String v, String n, String l) @local {
    int? r = v.trim().to_int();
    if (catch err = r) {
        logger::error("Failed to resolve timing point's %s: %s", n, l);
        return PARSER_ERROR~;
    }
    return r;
}

macro float? floatField(String v, String n, String l) @local {
    float? r = v.trim().to_float();
    if (catch err = r) {
        logger::error("Failed to resolve timing point's %s: %s", n, l);
        return PARSER_ERROR~;
    }
    return r;
}
