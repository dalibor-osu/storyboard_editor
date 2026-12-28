module storyboard_editor::editor::audio_handler;

import rl;

const uint WAV_HEADER_SIZE = 44;

struct WavHeader @packed {
    char[4] riff;
    uint riffSize;
    char[4] wave;
    char[4] fmt;
    uint fmtSize;
    ushort format;
    ushort channels;
    uint sampleRate;
    uint byteRate;
    ushort blockAlign;
    ushort bitsPerSample;
    char[4] data;
    uint dataSize;
}

struct AudioHandler {
    bool isMusicLoaded;
    bool isMusicPlaying;
    rl::Music music;
    char[] musicData;
    float volume;
}

fn AudioHandler* AudioHandler.init(&self) {
    self.isMusicLoaded = false;
    self.volume = 0.5f;
    rl::setMasterVolume(self.volume);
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
    self.music.updateStream();
}

fn void AudioHandler.playMusicData(&self, char[] data) {
    self.unloadMusic();
    self.musicData = data;
    self.music = rl::loadMusicStreamFromMemory(".wav", (ZString)data.ptr, (int)data.len);
    self.isMusicLoaded = true;
    self.playMusic();
}

fn void AudioHandler.unloadMusic(&self) {
    if (!self.isMusicLoaded) return;

    self.music.stopStream();
    self.music.unloadStream();

    mem::free(self.musicData.ptr);

    self.musicData = { };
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

fn void AudioHandler.increaseVolume(&self, float by) {
    self.volume += by;
    if (self.volume < 0) self.volume = 0;
    if (self.volume > 1) self.volume = 1;

    rl::setMasterVolume(self.volume);
}

// #thanksClaude
fn char[] decodeToWav(ZString path) {
    rl::Wave wave = rl::loadWave(path);
    defer wave.unload();

    uint blockAlign = wave.channels * wave.sample_size / 8;
    uint dataSize = wave.frame_count * blockAlign;
    WavHeader header = {
        .riff = "RIFF",
        .riffSize = 36 + dataSize,
        .wave = "WAVE",
        .fmt = "fmt ",
        .fmtSize = 16,
        .format = wave.sample_size == 32 ? (ushort)3 : (ushort)1,
        .channels = (ushort)wave.channels,
        .sampleRate = wave.sample_rate,
        .byteRate = wave.sample_rate * blockAlign,
        .blockAlign = (ushort)blockAlign,
        .bitsPerSample = (ushort)wave.sample_size,
        .data = "data",
        .dataSize = dataSize
    };

    char[] buffer = mem::alloc_array(char, (sz)(WAV_HEADER_SIZE + dataSize));
    mem::copy(buffer.ptr, &header, WAV_HEADER_SIZE);
    mem::copy(buffer.ptr + WAV_HEADER_SIZE, wave.data, dataSize);
    return buffer;
}
