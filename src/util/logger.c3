module storyboard_editor::util::logger;

import std::io;
import std::io::file;
import std::time::datetime;
import storyboard_editor::config;

excuse INIT_ERROR;

enum LogLevel : (String shortcut) {
    DEBUG { "DBG" },
    INFO { "INF" },
    WARNING { "WRG" },
    ERROR { "ERR" },
}

LogLevel currentLogLevel = DEBUG;

File logFile;
bool logToFile = false;

fn void init() {
    logToFile = config::getReference().logToFile;
    if (logToFile) {
        if (catch excuse = openLogFile()) {
            error("Failed to open log file, ignoring file logging | %s", excuse);
        }
    }
}

fn void deinit() {
    logFile.close();
}

fn void? openLogFile() => @pool() {
    String date = datetime::now().format(tmem, DateTimeFormat.RFC3339);
    String fileName = string::format(tmem, "%s_log.txt", date);
    Path? logDirPath = path::temp_directory(tmem).append(tmem, storyboard_editor::APP_NAME);
    if (catch excuse = logDirPath) {
        error("Failed to resolve log file dir | %s", excuse);
        return excuse~;
    }

    if (!path::exists(logDirPath)) {
        if (!(path::mkdir(logDirPath) ?? false)) {
            error("Failed to create log file dir: %s", logDirPath);
            return INIT_ERROR~;
        }
    }

    Path? logFilePath = path::temp_directory(tmem).append(tmem, storyboard_editor::APP_NAME, fileName);
    if (catch excuse = logFilePath) {
        logToFile = false;
        error("Failed to resolve log file path | %s", excuse);
        return excuse~;
    }

    File? file = file::open(logFilePath, "w+");
    if (catch excuse = file) {
        logToFile = false;
        error("Failed to open log file: %s | %s", logFilePath, excuse);
        return excuse~;
    }

    logFile = file;
}

fn void debug(String m, args...) => log(DEBUG, m, ...args);
fn void info(String m, args...) => log(INFO, m, ...args);
fn void warning(String m, args...) => log(WARNING, m, ...args);
fn void error(String m, args...) => log(ERROR, m, ...args);

fn void log(LogLevel l, String f, p...) {
    if (l < currentLogLevel) return;
    DateTime now = datetime::now();
    @pool() {
        String time = now.format(tmem, DateTimeFormat.TIMEONLY);
        String ansi = getAnsiColor(l);
        String message = string::format(tmem, f, ...p);
        String finalLog = string::format(tmem, "[%s] %s - %s\n", time, l.shortcut, message);
        io::print(ansi);
        io::print(finalLog);
        io::print("\e[0m");
        if (!logToFile) return;
        if (catch excuse = logFile.write(finalLog)) {
            io::print(getAnsiColor(LogLevel.ERROR));
            io::printfn("[%s] %s - %s", time, LogLevel.ERROR.shortcut, message);
            io::print("\e[0m");
        }
    };
}

macro String getAnsiColor(LogLevel l) @private {
    switch (l) {
        case DEBUG:   return "\e[1;30m";
        case INFO:    return "";
        case WARNING: return "\e[1;33m";
        case ERROR:   return "\e[1;31m";
    }
}
