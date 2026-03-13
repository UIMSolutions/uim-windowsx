module app;

import arsd.minigui;

import std.array : appender;
import std.conv : to;
import std.file : exists, readText, write;
import std.string : split, splitLines, strip;

enum string dataFile = "todo_data_minigui.txt";
enum string doneSeparator = "---DONE---";

struct Task {
    string title;
    string dueDate;
    string priority;
}

string lowerAscii(string value) {
    auto chars = value.dup;
    foreach (i, ch; chars) {
        if (ch >= 'A' && ch <= 'Z') {
            chars[i] = cast(char)(ch + 32);
        }
    }
    return chars.idup;
}

string normalizePriority(string value) {
    auto p = lowerAscii(value.strip());
    if (p == "high" || p == "h") {
        return "high";
    }
    if (p == "low" || p == "l") {
        return "low";
    }
    return "medium";
}

bool isValidDueDate(string value) {
    if (value.length == 0) {
        return true;
    }
    if (value.length != 10) {
        return false;
    }
    return value[4] == '-' && value[7] == '-';
}

string renderTask(int idx, Task t) {
    auto due = t.dueDate.length ? t.dueDate : "no due date";
    return to!string(idx + 1) ~ ". [" ~ t.priority ~ "] [" ~ due ~ "] " ~ t.title;
}

string renderList(Task[] tasks) {
    auto outText = appender!string();
    foreach (i, task; tasks) {
        outText.put(renderTask(cast(int)i, task));
        outText.put("\n");
    }
    return outText.data;
}

void saveTodos(Task[] pending, Task[] done) {
    auto outText = appender!string();

    foreach (task; pending) {
        outText.put(task.title);
        outText.put("\t");
        outText.put(task.dueDate);
        outText.put("\t");
        outText.put(task.priority);
        outText.put("\n");
    }

    outText.put(doneSeparator);
    outText.put("\n");

    foreach (task; done) {
        outText.put(task.title);
        outText.put("\t");
        outText.put(task.dueDate);
        outText.put("\t");
        outText.put(task.priority);
        outText.put("\n");
    }

    write(dataFile, outText.data);
}

void loadTodos(out Task[] pending, out Task[] done) {
    pending.length = 0;
    done.length = 0;

    if (!exists(dataFile)) {
        return;
    }

    bool inDone = false;
    foreach (rawLine; readText(dataFile).splitLines()) {
        auto line = rawLine.strip();
        if (line.length == 0) {
            continue;
        }

        if (line == doneSeparator) {
            inDone = true;
            continue;
        }

        auto parts = line.split("\t");
        Task t;
        t.title = parts.length > 0 ? parts[0].strip() : "";
        t.dueDate = parts.length > 1 ? parts[1].strip() : "";
        t.priority = parts.length > 2 ? normalizePriority(parts[2]) : "medium";

        if (inDone) {
            done ~= t;
        } else {
            pending ~= t;
        }
    }
}

int parseOneBasedIndex(string text) {
    auto cleaned = text.strip();
    if (cleaned.length == 0) {
        return -1;
    }
    try {
        return to!int(cleaned) - 1;
    } catch (Exception) {
        return -1;
    }
}

void main() {
    auto window = new MainWindow("Todo App (arsd.minigui)");

    auto root = new VerticalLayout(window);

    auto inputRow = new HorizontalLayout(root);
    auto titleEdit = new LineEdit(inputRow);
    titleEdit.content = "Task title";

    auto dueEdit = new LineEdit(inputRow);
    dueEdit.content = "YYYY-MM-DD";

    auto priorityEdit = new LineEdit(inputRow);
    priorityEdit.content = "medium";

    auto addButton = new Button("Add", inputRow);
    auto saveButton = new Button("Save", inputRow);

    auto actionRow = new HorizontalLayout(root);
    auto pendingIndexEdit = new LineEdit(actionRow);
    pendingIndexEdit.content = "pending idx";
    auto doneIndexEdit = new LineEdit(actionRow);
    doneIndexEdit.content = "done idx";

    auto markDoneButton = new Button("Pending -> Done", actionRow);
    auto restoreButton = new Button("Done -> Pending", actionRow);
    auto deletePendingButton = new Button("Delete Pending", actionRow);
    auto deleteDoneButton = new Button("Delete Done", actionRow);

    auto listRow = new HorizontalLayout(root);
    auto pendingText = new TextDisplay("", listRow);
    auto doneText = new TextDisplay("", listRow);

    auto statusText = new TextDisplay("Ready", root);

    Task[] pending;
    Task[] done;

    void refreshUI() {
        pendingText.content = renderList(pending);
        doneText.content = renderList(done);
        statusText.content = "Pending: " ~ to!string(pending.length) ~ " | Done: " ~ to!string(done.length);
    }

    void setStatus(string text) {
        statusText.content = text;
    }

    loadTodos(pending, done);
    refreshUI();

    addButton.addWhenTriggered(() {
        auto title = titleEdit.content.strip();
        auto due = dueEdit.content.strip();
        auto priority = normalizePriority(priorityEdit.content);

        if (title == "Task title") {
            title = "";
        }
        if (due == "YYYY-MM-DD") {
            due = "";
        }

        if (title.length == 0) {
            messageBox("Task title is required.");
            return;
        }

        if (!isValidDueDate(due)) {
            messageBox("Due date must be empty or YYYY-MM-DD.");
            return;
        }

        pending ~= Task(title, due, priority);
        titleEdit.content = "";
        dueEdit.content = "";
        priorityEdit.content = "medium";
        refreshUI();
        setStatus("Added task.");
    });

    markDoneButton.addWhenTriggered(() {
        auto idx = parseOneBasedIndex(pendingIndexEdit.content);
        if (idx < 0 || idx >= cast(int)pending.length) {
            messageBox("Enter a valid pending index.");
            return;
        }

        done ~= pending[idx];
        pending = pending[0 .. idx] ~ pending[idx + 1 .. $];
        refreshUI();
        setStatus("Moved to done.");
    });

    restoreButton.addWhenTriggered(() {
        auto idx = parseOneBasedIndex(doneIndexEdit.content);
        if (idx < 0 || idx >= cast(int)done.length) {
            messageBox("Enter a valid done index.");
            return;
        }

        pending ~= done[idx];
        done = done[0 .. idx] ~ done[idx + 1 .. $];
        refreshUI();
        setStatus("Restored to pending.");
    });

    deletePendingButton.addWhenTriggered(() {
        auto idx = parseOneBasedIndex(pendingIndexEdit.content);
        if (idx < 0 || idx >= cast(int)pending.length) {
            messageBox("Enter a valid pending index.");
            return;
        }

        pending = pending[0 .. idx] ~ pending[idx + 1 .. $];
        refreshUI();
        setStatus("Deleted pending task.");
    });

    deleteDoneButton.addWhenTriggered(() {
        auto idx = parseOneBasedIndex(doneIndexEdit.content);
        if (idx < 0 || idx >= cast(int)done.length) {
            messageBox("Enter a valid done index.");
            return;
        }

        done = done[0 .. idx] ~ done[idx + 1 .. $];
        refreshUI();
        setStatus("Deleted done task.");
    });

    saveButton.addWhenTriggered(() {
        saveTodos(pending, done);
        setStatus("Saved todo_data_minigui.txt");
    });

    window.loop();
    saveTodos(pending, done);
}
