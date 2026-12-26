module storyboard_editor::osu::mapset;

import std::io::path;
import std::collections::map;
import std::collections::maybe;
import storyboard_editor::util;
import std::io::file;

excuse INVALID_MAPSET_DIR, OSU_ERROR, LOAD_ERROR;

struct Mapset {
    Path root;
    Path audioPath;
    Maybe{Path} osbPath;
    HashMap{String, Path} difficulties;
}

fn void? Mapset.init(&self, Path root) {
    if (!validateMapsetDir(root)) {
        return INVALID_MAPSET_DIR~;
    }

    self.root = root.copy(mem);
    self.difficulties.init(mem);

    PathList osuFiles = util::listFilesInDir(root, "*.osu")!;
    defer osuFiles.free();

    foreach (file : osuFiles) {
        String? diffName = resolveStringValueFromOsuFile(file, "Version");
        if (catch diffName) continue;
        defer diffName.free(mem);
        self.difficulties.set(diffName, file);
    }

    if (try osbPath = resolveOsbPath(self.root)) {
        self.osbPath.set(osbPath);
    }

    String? audioFileName = resolveAudioPathFromOsuFile(osuFiles.first());
    if (catch excuse = audioFileName) {
        io::printfn("Failed to resolve audio file name | %s", excuse.description);
        return LOAD_ERROR~;
    }
    defer audioFileName.free(mem);

    Path? audioPath = self.root.append(mem, audioFileName);
    if (catch audioPath) return LOAD_ERROR~;
    self.audioPath = audioPath;
}

fn void Mapset.deinit(&self) {
    self.root.free(mem);
    self.audioPath.free(mem);
    self.difficulties.@each(; key, value) {
        value.free(mem);
    };
    self.difficulties.free();
    if (self.osbPath.has_value) {
        self.osbPath.value.free(mem);
        self.osbPath.reset();
    }
}

fn Path? resolveFileWithExtensionPath(Path basePath, String extension) @private {
    if (basePath.ends_with(extension)) return basePath;
    @pool() {
        if (!path::is_dir(basePath)) basePath = basePath.parent().to_path(tmem)!;
        PathList? matchingFiles = path::ls(tmem, basePath, mask: string::format(tmem, "*%s", extension), relative: false);
        if (catch excuse = matchingFiles) {
            io::printfn("Failed to list dir: %s", basePath);
            return excuse~;
        }

        if (matchingFiles.size < 1) {
            io::printfn("%s not found at dir: %s", extension, basePath);
            return NOT_FOUND~;
        }

        return matchingFiles.first().copy(mem);
    };
}

fn Path? resolveOsbPath(Path basePath) @private => resolveFileWithExtensionPath(basePath, ".osb");
fn Path? resolveOsuPath(Path basePath) @private => resolveFileWithExtensionPath(basePath, ".osu");
fn bool validateMapsetDir(Path basePath) @private {
    @pool() {
        if (!path::is_dir(basePath)) return false;
        Path? osuPath = resolveOsuPath(basePath);
        if (catch excuse = osuPath) {
            return false;
        }
        osuPath.free(mem);
        return true;
    };
}

fn String? resolveAudioPathFromOsuFile(Path osuPath) @private => resolveStringValueFromOsuFile(osuPath, "AudioFilename");

fn float? resloveFloatValueFromOsuFile(Path osuPath, String key) @private => resolveStringValueFromOsuFile(osuPath, key).to_float();
fn float? resloveFloatIntFromOsuFile(Path osuPath, String key) @private => resolveStringValueFromOsuFile(osuPath, key).to_int();

fn String? resolveStringValueFromOsuFile(Path osuPath, String key) @private {
    File? f = file::open(osuPath, "rb");
    if (catch excuse = f) {
        io::printfn("Failed to open file: %s", osuPath);
        return excuse~;
    }

    defer f.close();
    @pool() {
        String finalKey = key.concat(tmem, ":");
        while (try line = io::treadline(&f)) {
            if (!line.trim().starts_with(finalKey)) continue;
            String[] split = line.split(tmem, ":", 2);
            if (split.len < 2) {
                io::printfn("Failed to value of key: \'%s\' from .osu file.", key);
                return OSU_ERROR~;
            }

            return split[1].trim().copy(mem);
        }
    };

    io::printfn("Failed to find key: \'%s\' in .osu file.", key);
    return OSU_ERROR~;
}
