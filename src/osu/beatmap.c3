module storyboard_editor::osu::beatmap;

import std::math;
import std::io::path;
import std::collections::map;
import std::collections::list;
import storyboard_editor::osu;
import storyboard_editor::util;

interface BeatmapSection {
    fn void setDefaults();
    fn void init() @optional;
    fn void deinit() @optional;
}

struct GeneralSection (BeatmapSection) {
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

fn void GeneralSection.setDefaults(&self) @dynamic {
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
        .audioFileName = { },
        .skinPreference = { },
        .mode = GameMode.OSU,
        .sampleSet = SampleSet.NORMAL,
        .overlayPosition = OverlayPosition.NO_CHANGE
    };
}

fn void GeneralSection.deinit(&self) @dynamic {
    self.audioFileName.free(mem);
    self.skinPreference.free(mem);
}

<* Not being used (parsed) for now at least *>
struct EditorSection (BeatmapSection) {
    int[] bookmarks;
    float distanceSpacing;
    int beatDivisor;
    int gridSize;
    float timelineZoom;
    float[] velocityPresets;
}

fn void EditorSection.setDefaults(&self) @dynamic {
    *self = { .bookmarks = { }, .distanceSpacing = 1, .beatDivisor = 1, .gridSize = 1, .timelineZoom = 1, .velocityPresets = { } };
}

fn void EditorSection.deinit(&self) @dynamic {
    if (self.bookmarks.ptr != null) mem::free(self.bookmarks);
    if (self.velocityPresets.ptr != null) mem::free(self.velocityPresets);
}

struct MetadataSection (BeatmapSection) {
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

fn void MetadataSection.setDefaults(&self) @dynamic {
    *self = {
        .beatmapId = 0,
        .beatmapSetId = -1,
        .title = { },
        .titleUnicode = { },
        .artist = { },
        .artistUnicode = { },
        .creator = { },
        .version = { },
        .source = { },
        .tags = { }
    };
}

fn void MetadataSection.deinit(&self) @dynamic {
    self.title.free(mem);
    self.titleUnicode.free(mem);
    self.artist.free(mem);
    self.artistUnicode.free(mem);
    self.creator.free(mem);
    self.version.free(mem);
    self.source.free(mem);

    foreach (tag : self.tags) tag.free(mem);
    mem::free(self.tags);
}

struct DifficultySection (BeatmapSection) {
    float hpDrainRate;
    float circleSize;
    float overallDifficulty;
    float approachRate;
    float sliderMultiplier;
    float sliderTickRate;
}

fn void DifficultySection.setDefaults(&self) @dynamic {
    *self = {
        .hpDrainRate = 5,
        .circleSize = 5,
        .overallDifficulty = 5,
        .approachRate = 5,
        .sliderMultiplier = 1.4f,
        .sliderTickRate = 1,
    };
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

struct BeatmapBackground {
    String fileName;
    int xOffset;
    int yOffset;
}

struct EventsSection (BeatmapSection) {
    BeatmapBackground background;
    List{BeatmapVideo} videos;
    List{BeatmapBreak} breaks;
    Storyboard* storyboard;
}

fn void EventsSection.setDefaults(&self) @dynamic {
    *self = { .background = { .fileName = { }, .xOffset = 0, .yOffset = 0 }, .storyboard = null };
}

fn void EventsSection.init(&self) @dynamic {
    self.videos.init(mem);
    self.breaks.init(mem);
}

fn void EventsSection.deinit(&self) @dynamic {
    foreach (video : self.videos) video.fileName.free(mem);
    self.videos.free();
    self.breaks.free();
    self.background.fileName.free(mem);
    if (self.storyboard != null) {
        self.storyboard.deinit();
        mem::free(self.storyboard);
    }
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
    Path filePath;
    Path audioPath;
    GeneralSection general;
    EditorSection editor;
    MetadataSection metadata;
    DifficultySection difficulty;
    EventsSection events;
    List{TimingPoint} timingPoints;
    HashMap{int, Color} colors;
    // TODO: Hitobjects
}

fn void Beatmap.init(&self, Path filePath) {
    self.timingPoints.init(mem);
    self.colors.init(mem);
    self.filePath = filePath.copy(mem);
}

fn void Beatmap.deinit(&self) {
    self.filePath.free(mem);
    self.audioPath.free(mem);
    self.timingPoints.free();
    self.colors.free();

    self.general.deinit();
    self.metadata.deinit();
    self.events.deinit();
    self.editor.deinit();
}

macro TimingPoint[] Beatmap.getUninheritedPoints(
    &self,
    Allocator allocator
) => array::@filter(tmem, self.timingPoints.array_view(), fn (e, u) => e.uninherited);

macro float Beatmap.getAudioOffset(&self) => @pool() {
    TimingPoint[] timingPoints = self.getUninheritedPoints(tmem);
    if (timingPoints.len < 1) return 0;
    return timingPoints[0].time;
}

fn float Beatmap.getBeatLengthAt(&self, float time) {
    @pool() {
        TimingPoint[] uninheritedPoints = self.getUninheritedPoints(tmem);

        // First check because this is mostly likely to happen (micro-optimization is my passion)
        if (uninheritedPoints.len == 1) return uninheritedPoints[0].beatLength;

        if (uninheritedPoints.len == 0) return 0;
        if (time <= uninheritedPoints[0].time) return uninheritedPoints[0].beatLength;
        foreach_r (point : uninheritedPoints) {
            if (point.time <= time) return point.beatLength;
        }
        unreachable("oopsie woopsie bug in Beatmap.getBeatLengthAt!");
    };
}

macro float Beatmap.getBeatLengthSecondsAt(&self, float time) => self.getBeatLengthAt(time) / 1000;

macro float Beatmap.getBpmAt(&self, float time) => beatLengthToBpm(self.getBeatLengthAt(time));

macro float beatLengthToBpm(float beatLength) => math::round_to_decimals(1 / beatLength * 1000 * 60, 2);
