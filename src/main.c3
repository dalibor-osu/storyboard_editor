module storyboard_editor;

import rl;
import std::io;
import std::io::path;
import storyboard_editor::osb;
import storyboard_editor::editor;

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

fn int runApp(String[] args) {
    if (args.len < 2) {
        io::printn("Please provide path to a mapset dir.");
        return 1;
    }

    Path? mapsetPath = args[1].to_absolute_path(mem);
    if (catch excuse = mapsetPath) {
        io::printfn("Provided path doesn't seem to be correct: %s", args[1]);
        return 1;
    }

    defer mapsetPath.free(mem);

    if (!validateMapsetDir(mapsetPath)) {
        io::printfn("Provided path doesn't seem to be an osu mapset path: %s", args[1]);
        return 1;
    }

    Path? osbPath = resolveOsbPath(mapsetPath);
    if (catch osbPath) return 1;
    defer osbPath.free(mem);

    Path? osuPath = resolveOsuPath(mapsetPath);
    if (catch osuPath) return 1;
    defer osuPath.free(mem);

    String? audioFileName = resolveAudioPathFromOsuFile(osuPath);
    if (catch audioFileName) return 1;
    defer audioFileName.free(mem);

    Path? audioPath = mapsetPath.append(mem, audioFileName);
    if (catch audioPath) return 1;
    defer audioPath.free(mem);

    Editor editor;
    if (catch editor.init(mem)) {
        io::printn("Failed to init editor");
        return 1;
    }

    defer editor.deinit();

    if (catch excuse = editor.loadStoryboard(osbPath)) {
        io::printn("Failed to load storyboard");
        return 1;
    }

    editor.audio.loadAndPlayMusic(audioPath);

    if (catch excuse = editor.runRenderLoop()) {
        return 1;
    }

    return 0;
}

fn int main(String[] args) {
    // mem::@report_heap_allocs_in_scope() {
    //     return runApp(args);
    // };

    return runApp(args);
}
