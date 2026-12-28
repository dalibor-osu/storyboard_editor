module storyboard_editor::config;

import std::os::env;
import std::io::file;
import std::io::path;
import std::encoding::json;
import storyboard_editor::util::logger;

alias ConfigUpdateCallback = fn void?(Config* config, any payload);
excuse CONFIG_SAVE_ERROR;

const String CONFIG_FILE = "config.json";
const Config DEFAULT @private = { .preferedEditor = "nvim" };
Config current @private;

struct Config {
    String preferedEditor;
    bool logToFile;
}

fn Path? getAppConfigDir(Allocator allocator) {
    Path? configDir = env::get_config_dir(allocator);
    if (catch excuse = configDir) {
        logger::error("Failed to resolve systems root config dir", excuse);
        return excuse~;
    }

    Path? configDirPath = configDir.append(allocator, storyboard_editor::APP_NAME);
    if (catch excuse = configDirPath) {
        logger::error("Failed to resolve apps config dir", excuse);
        return excuse~;
    }

    return configDirPath;
}

fn void load() {
    @pool() {
        loadDefault();
        Path? configDir = getAppConfigDir(tmem);
        if (catch excuse = configDir) {
            logger::error("Failed to resolve config dir. Using default config. | %s", excuse);
            (void)save();
            return;
        }

        Path? configFilePath = configDir.append(tmem, CONFIG_FILE);
        if (catch excuse = configFilePath) {
            logger::error("Failed to resolve config file path. Using default config. | %s", excuse);
            (void)save();
            return;
        }

        if (!path::exists(configFilePath)) {
            logger::warning("Config file path does not exist (%s). Using default config.", configFilePath);
            (void)save();
            return;
        }

        char[]? data = file::load_path(tmem, configFilePath);
        if (catch excuse = data) {
            logger::warning("Failed to read config file. Using default config. | %s", excuse);
            return;
        }

        Config? loaded = json::unmarshal(mem, (String)data, Config);
        if (catch excuse = loaded) {
            logger::warning("Failed to read config file. Using default config. | %s", excuse);
            return;
        }

        current = loaded;
        (void)save();
        logger::debug("Successfully loaded config file: %s", configFilePath);
    };
}

fn void? save() @private => @pool() {
    String? json = json::marshal(tmem, current, JsonIndent.SPACE_4);
    if (catch excuse = json) {
        logger::error("Failed to convert config to JSON | %s", excuse);
        return CONFIG_SAVE_ERROR~;
    }

    Path? configDir = getAppConfigDir(tmem);
    if (catch excuse = configDir) return CONFIG_SAVE_ERROR~;

    if (!path::exists(configDir) && !(path::mkdir(configDir, true) ?? false)) {
        logger::error("Failed to create config dir");
        return CONFIG_SAVE_ERROR~;
    }

    Path configFilePath = configDir.append(tmem, CONFIG_FILE)!;
    File? file = file::open(configFilePath, "w+");
    if (catch excuse = file) {
        logger::error("Failed to open config file: %s | %s", configFilePath, excuse);
        return CONFIG_SAVE_ERROR~;
    }

    defer file.close();

    sz? writeResult = file.write(json);
    if (catch excuse = writeResult) {
        logger::error("Failed to write config file: %s | %s", configFilePath, excuse);
        return CONFIG_SAVE_ERROR~;
    }

    logger::info("Successfully saved config file");
}

fn void? set(any payload, ConfigUpdateCallback callback) {
    if (catch excuse = callback(&current, payload)) {
        logger::error("Failed to update config | %s", excuse);
        return excuse~;
    }

    return save();
}

<* Returns a copy to prevent accidental updating. To update config, use config::set. *>
fn Config getCopy() => current.copy();

<* Should be used sparely, mainly for logger *>
fn Config* getReference() => &current;

fn void free() {
    current.preferedEditor.free(mem);
    current = { };
}

fn void loadDefault() @private {
    current = { .preferedEditor = DEFAULT.preferedEditor.copy(mem) };
}

fn Config Config.copy(&self) {
    return { .preferedEditor = current.preferedEditor.copy(mem) };
}

fn void Config.free(&self) {
    self.preferedEditor.free(mem);
    *self = { };
}
