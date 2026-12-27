module storyboard_editor::osu::beatmap;

import std::math;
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

fn void GeneralSection.setDefaults(&self) {
    *self = {
        .countdown = 1,
        .audioLeadIn = 0,
        .previewTime = -1,
        .countdownOffset = 0,
        .stackLeniency = 0.7f,
        .specialStyle = false,
        .useSkinSprites = false,
        .epilepsyWarning = false,
        .letterboxInBreaks = false,
        .widescreenStoryboard = false,
        .samplesMatchPlaybackRate = false,
        .audioFileName = "",
        .skinPreference = "",
        .mode = GameMode.OSU,
        .sampleSet = SampleSet.NORMAL,
        .overlayPosition = OverlayPosition.NO_CHANGE
    };
}

fn void GeneralSection.deinit(&self) {
    self.audioFileName.free(mem);
    self.skinPreference.free(mem);
}

struct EditorSection {
    int[] bookmarks;
    float distanceSpacing;
    int beatDivisor;
    int gridSize;
    float timelineZoom;
}

fn void EditorSection.setDefaults(&self) {
    *self = {
        
    };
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
    List{BeatmapVideo} videos;
    List{BeatmapBreak} breaks;
    List{OsbObject} storyboardObjects;
}

fn void EventsSection.init(&self) {
    self.videos.init(mem);
    self.breaks.init(mem);
    self.storyboardObjects.init(mem);
}

fn void EventsSection.deinit(&self) {
    self.videos.free();
    self.breaks.free();
    self.storyboardObjects.free();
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

fn void Beatmap.init(&self) {
    self.timingPoints.init(mem);
    self.colors.init(mem);
}

fn void Beatmap.deinit(&self) {
    self.timingPoints.free();
    self.colors.free();

    self.general.deinit();
}

fn float Beatmap.getBeatLengthAt(&self, float time) {
    @pool() {
        TimingPoint[] uninheritedPoints = array::@filter(tmem, self.timingPoints.array_view(), fn (e, u) => e.uninherited);

        // First check because this is mostly likely to happen (micro-optimization is my passion)
        if (uninheritedPoints.len == 1) return uninheritedPoints[0].beatLength;

        if (uninheritedPoints.len == 0) return 0;
        if (time <= uninheritedPoints[0].time) return uninheritedPoints[0].beatLength;
        foreach_r (point : uninheritedPoints) {
            if (point.time < time) return point.beatLength;
        }
        unreachable("oopsie woopsie bug in Beatmap.getBeatLengthAt!");
    };
}

macro float Beatmap.getBpmAt(&self, float time) => beatLengthToBpm(self.getBeatLengthAt(time));

macro float beatLengthToBpm(float beatLength) => math::round_to_decimals(1 / beatLength * 1000 * 60, 2);
