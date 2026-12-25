module storyboard_editor::editor::audio_handler;

import rl;
import std::io::path;

struct AudioHandler {
    bool isMusicLoaded;
    bool isMusicPlaying;
    rl::Music music;
}

fn AudioHandler* AudioHandler.init(&self) {
    self.isMusicLoaded = false;
    return self;
}

fn void AudioHandler.deinit(&self) {
    self.unloadMusic();
}

fn void AudioHandler.playMusic(&self) {
    if (self.isMusicPlaying || !self.isMusicLoaded) return;

    self.music.playStream();
    self.isMusicPlaying = true;
}

fn void AudioHandler.pauseMusic(&self) {
    if (!self.isMusicPlaying || !self.isMusicLoaded) return;

    self.music.pauseStream();
    self.isMusicPlaying = false;
}

fn void AudioHandler.resumeMusic(&self) {
    if (self.isMusicPlaying || !self.isMusicLoaded) return;

    self.music.resumeStream();
    self.isMusicPlaying = true;
}

fn void AudioHandler.toggleMusic(&self) {
    if (!self.isMusicLoaded) return;

    if (self.isMusicPlaying) {
        self.pauseMusic();
    } else {
        self.resumeMusic();
    }
}

fn void AudioHandler.seekMusic(&self, float time) {
    float totalMusicTime = self.music.getTimeLength();
    if (time < 0) time = 0;
    if (time > totalMusicTime) time = totalMusicTime;
    self.music.seekStream(time);
}

fn rl::Music AudioHandler.loadMusic(&self, Path path) {
    self.unloadMusic();
    @pool() {
        self.music = rl::loadMusicStream(path.zstr_tcopy());
    };

    self.isMusicLoaded = true;
    return self.music;
}

fn rl::Music AudioHandler.loadAndPlayMusic(&self, Path path) {
    self.loadMusic(path);
    self.playMusic();
    return self.music;
}

fn void AudioHandler.unloadMusic(&self) {
    if (!self.isMusicLoaded) return;

    self.music.stopStream();
    self.music.unloadStream();
    self.isMusicLoaded = false;
    self.isMusicPlaying = false;
}

fn void AudioHandler.updateMusic(&self) {
    if (!self.isMusicLoaded) return;

    self.music.updateStream();
}

fn float AudioHandler.getMusicTime(&self) {
    if (!self.isMusicLoaded) return 0;
    return self.music.getTimePlayed();
}
