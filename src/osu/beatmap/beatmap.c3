module storyboard_editor::osu::beatmap;

import std::collections::list;
import storyboard_editor::osu;
import storyboard_editor::util;

struct GeneralSection {
    int countdown;
    int audioLeadIn;
    int previewTime;
    int countdownOffset;

    float stackLeniency;

    bool specialStyle;
    bool useSkinSprites;
    bool epilepsyWarning;
    bool letterboxInBreaks;
    bool widescreenStoryboard;
    bool samplesMatchPlaybackRate;

    String audioFileName;
    String skinPreference;

    GameMode mode;
    SampleSet sampleSet;
    OverlayPosition overlayPosition;
}

struct EditorSection {
    int[] bookmarks;
    float distanceSpacing;
    int beatDivisor;
    int gridSize;
    float timelineZoom;
}

struct MetadataSection {
    int beatmapId;
    int beatmapSetId;
    String title;
    String titleUnicode;
    String artist;
    String artistUnicode;
    String creator;
    String version;
    String source;
    String[] tags;
}

struct DifficultySection {
    float hpDrainRate;
    float circleSize;
    float overallDifficulty;
    float approachRate;
    float sliderMultiplier;
    float sliderTickRate;
}

struct BeatmapVideo {
    int startTime;
    String fileName;
    int xOffset;
    int yOffset;
    // TODO: Video commands, like storyboard commands but for video. That's apparently a thing.
}

struct BeatmapBreak {
    int startTime;
    int endTime;
}

struct EventsSection {
    struct background {
        String fileName;
        int xOffset;
        int yOffset;
    }
    List{BeatmapVideo*} videos;
    List{BeatmapBreak*} breaks;
    List{OsbObject*} storyboardObjects;
}

struct TimingPoint {
    float time;
    float beatLength;
    int meter;
    SampleSet sampleSet;
    int sampleIndex;
    int volume;
    bool uninherited;
    int effects;
}

<* Represents a single beatmap difficulty *>
struct Beatmap {
    GeneralSection general;
    EditorSection editor;
    MetadataSection metadata;
    DifficultySection difficulty;
    EventsSection events;
    List{TimingPoint} timingPoints;
    List{Color} colors;
    // TODO: Hitobjects
}
