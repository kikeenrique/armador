//
//  ShellCommandWords.swift
//  Tools
//
//  Copyright © 2026 Enrique Garcia Alvarez. All rights reserved.
//

//  The declared word lists the commands graph reads shims with. An IGNORE list rather than an allow
//  list on purpose: a tool a shim starts calling shows up in the graph by itself, and a noisy word
//  that slips through is visible in the picture and gets one line here.
//

/// The shell words that are not a program worth drawing, and the ones that only prefix one.
public enum ShellCommandWords {
    /// Words that precede the command a simple command runs: control keywords, `!`, `exec`.
    public static let prefixes: Set<String> = [
        "if", "then", "else", "elif", "do", "while", "until", "!", "exec", "command", "builtin",
        "nocorrect", "noglob", "time", "nohup"
    ]

    /// Words that declare variables; the assignments after them are recorded like bare ones.
    public static let declarations: Set<String> = ["local", "typeset", "declare", "export", "readonly"]

    /// Shell keywords, builtins and the POSIX text and file utilities a shim uses for plumbing.
    /// They are left out of the graph: they are part of how a task runs, not of what it runs.
    public static let ignored: Set<String> = [
        // Reserved words and builtins.
        "case", "esac", "fi", "done", "for", "in", "select", "function", "return", "set", "unset", "cd",
        "echo", "print", "printf", "exit", "local", "typeset", "declare", "export", "readonly", "read",
        "trap", "wait", "shift", "true", "false", "test", "[", "source", ".", "continue", "break",
        "eval", "let", "setopt", "unsetopt", "emulate", "zmodload", "autoload", "whence", "type",
        // Text and file plumbing.
        "mkdir", "rm", "mv", "cp", "cat", "grep", "egrep", "sed", "awk", "find", "xargs", "sort",
        "uniq", "head", "tail", "cut", "tr", "basename", "dirname", "mktemp", "date", "tee", "wc",
        "ls", "touch", "ln", "chmod", "sleep", "env", "diff", "cmp", "readlink", "realpath", "pwd",
        "which", "printenv", "column", "comm", "kill"
    ]
}
