module storyboard_editor::util::mapset;

import std::io::file;
import std::io::path;

excuse OSU_ERROR;

fn Path? resolveFileWithExtensionPath(Path basePath, String extension) {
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

fn Path? resolveOsbPath(Path basePath) => resolveFileWithExtensionPath(basePath, ".osb");
fn Path? resolveOsuPath(Path basePath) => resolveFileWithExtensionPath(basePath, ".osu");
fn bool validateMapsetDir(Path basePath) {
    @pool() {
        if (!path::is_dir(basePath)) return false;
        Path? osuPath = resolveOsuPath(basePath);
        if (catch excuse = osuPath) {
            return false;
        }
        return true;
    };
}

fn String? resolveAudioPathFromOsuFile(Path osuPath) {
    File? f = file::open(osuPath, "rb");
    if (catch excuse = f) {
        io::printfn("Failed to open file: %s", osuPath);
        return excuse~;
    }

    defer f.close();
    @pool() {
        while (try line = io::treadline(&f)) {
            if (!line.trim().starts_with("AudioFilename:")) continue;
            String[] split = line.split(tmem, " ", 2);
            if (split.len < 2) {
                io::printn("Failed to resolve audio file name from .osu file.");
                return OSU_ERROR~;
            }

            return split[1].trim().copy(mem);
        }
    };

    io::printn("Failed to resolve audio file name from .osu file.");
    return OSU_ERROR~;
}
