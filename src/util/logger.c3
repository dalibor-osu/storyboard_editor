module storyboard_editor::util::logger;

import std::io;
import std::time::datetime;

enum LogLevel : (String shortcut) {
    DEBUG { "DBG" },
    INFO { "INF" },
    WARNING { "WRG" },
    ERROR { "ERR" },
}

LogLevel currentLogLevel = DEBUG;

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
        io::printfn("%s[%s] %s - %s", ansi, time, l.shortcut, message);
    };
}

macro String getAnsiColor(LogLevel l) @private {
    switch (l) {
        case DEBUG:   return "\e[1;30m";
        case INFO:    return "\e[0m";
        case WARNING: return "\e[1;33m";
        case ERROR:   return "\e[1;31m";
    }
}
