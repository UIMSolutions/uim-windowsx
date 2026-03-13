module app;

import dlangui;

import std.array : appender;
import std.conv : to;
import std.file : exists, readText, write;
import std.string : split, splitLines, strip;

mixin APP_ENTRY_POINT;

enum string DATA_FILE = "todo_data_dlangui.txt";
enum string DONE_SEPARATOR = "---DONE---";

struct Task
{
    string title;
    string dueDate;
    string priority;
}

class TodoView : VerticalLayout
{
private:
    EditLine _titleEdit;
    EditLine _dueEdit;
    EditLine _priorityEdit;

    EditLine _pendingIndexEdit;
    EditLine _doneIndexEdit;

    EditBox _pendingBox;
    EditBox _doneBox;

    Task[] _pending;
    Task[] _done;

public:
    this()
    {
        super("todo_root");
        layoutWidth = FILL_PARENT;
        layoutHeight = FILL_PARENT;
        padding = Rect(10, 10, 10, 10);

        addChild(new TextWidget("title", "DlangUI Todo App"d).fontSize(150.pointsToPixels));

        auto row1 = new HorizontalLayout("row_inputs");
        row1.layoutWidth = FILL_PARENT;
        _titleEdit = new EditLine("todo_title", "Task title"d);
        _titleEdit.layoutWidth = FILL_PARENT;
        _dueEdit = new EditLine("todo_due", "Due YYYY-MM-DD (optional)"d);
        _dueEdit.layoutWidth = 240.pointsToPixels;
        _priorityEdit = new EditLine("todo_priority", "Priority: high|medium|low"d);
        _priorityEdit.layoutWidth = 220.pointsToPixels;

        auto addButton = new Button("btn_add", "Add"d);
        addButton.click = delegate(Widget src) {
            return onAddTask();
        };

        row1.addChild(_titleEdit);
        row1.addChild(_dueEdit);
        row1.addChild(_priorityEdit);
        row1.addChild(addButton);
        addChild(row1);

        auto row2 = new HorizontalLayout("row_actions");
        row2.layoutWidth = FILL_PARENT;

        _pendingIndexEdit = new EditLine("pending_idx", "Pending index"d);
        _pendingIndexEdit.layoutWidth = 170.pointsToPixels;

        auto doneButton = new Button("btn_done", "Mark Pending -> Done"d);
        doneButton.click = delegate(Widget src) {
            return onMarkDone();
        };

        auto delPendingButton = new Button("btn_del_pending", "Delete Pending"d);
        delPendingButton.click = delegate(Widget src) {
            return onDeletePending();
        };

        _doneIndexEdit = new EditLine("done_idx", "Done index"d);
        _doneIndexEdit.layoutWidth = 170.pointsToPixels;

        auto restoreButton = new Button("btn_restore", "Restore Done -> Pending"d);
        restoreButton.click = delegate(Widget src) {
            return onRestoreDone();
        };

        auto delDoneButton = new Button("btn_del_done", "Delete Done"d);
        delDoneButton.click = delegate(Widget src) {
            return onDeleteDone();
        };

        auto saveButton = new Button("btn_save", "Save"d);
        saveButton.click = delegate(Widget src) {
            saveTodos();
            if (window !is null)
            {
                window.showMessageBox(UIString.fromRaw("Saved"d), UIString.fromRaw("Saved todo_data_dlangui.txt"d));
            }
            return true;
        };

        row2.addChild(_pendingIndexEdit);
        row2.addChild(doneButton);
        row2.addChild(delPendingButton);
        row2.addChild(_doneIndexEdit);
        row2.addChild(restoreButton);
        row2.addChild(delDoneButton);
        row2.addChild(saveButton);
        addChild(row2);

        auto row3 = new HorizontalLayout("row_lists");
        row3.layoutWidth = FILL_PARENT;
        row3.layoutHeight = FILL_PARENT;

        auto pendingCol = new VerticalLayout("pending_col");
        pendingCol.layoutWidth = FILL_PARENT;
        pendingCol.layoutHeight = FILL_PARENT;
        pendingCol.addChild(new TextWidget("pending_lbl", "Pending"d));
        _pendingBox = new EditBox("pending_box");
        _pendingBox.layoutWidth = FILL_PARENT;
        _pendingBox.layoutHeight = FILL_PARENT;
        pendingCol.addChild(_pendingBox);

        auto doneCol = new VerticalLayout("done_col");
        doneCol.layoutWidth = FILL_PARENT;
        doneCol.layoutHeight = FILL_PARENT;
        doneCol.addChild(new TextWidget("done_lbl", "Done"d));
        _doneBox = new EditBox("done_box");
        _doneBox.layoutWidth = FILL_PARENT;
        _doneBox.layoutHeight = FILL_PARENT;
        doneCol.addChild(_doneBox);

        row3.addChild(pendingCol);
        row3.addChild(doneCol);
        addChild(row3);

        addChild(new TextWidget("hint", "Use 1-based indices for move/delete actions."d));

        loadTodos();
        refreshLists();
    }

private:
    string lowerAscii(string value)
    {
        auto chars = value.dup;
        foreach (i, ch; chars)
        {
            if (ch >= 'A' && ch <= 'Z')
            {
                chars[i] = cast(char)(ch + 32);
            }
        }
        return chars.idup;
    }

    void showError(string msg)
    {
        if (window !is null)
        {
            window.showMessageBox(UIString.fromRaw("Invalid Input"d), UIString.fromRaw(to!dstring(msg)));
        }
    }

    string normalizedPriority(string value)
    {
        auto p = lowerAscii(value.strip());
        if (p == "high" || p == "h")
        {
            return "high";
        }
        if (p == "low" || p == "l")
        {
            return "low";
        }
        return "medium";
    }

    int parseIndex(string value)
    {
        auto text = value.strip();
        if (text.length == 0)
        {
            return -1;
        }
        try
        {
            return to!int(text) - 1;
        }
        catch (Exception)
        {
            return -1;
        }
    }

    string renderTask(int idx, Task task)
    {
        auto dueText = task.dueDate.length > 0 ? task.dueDate : "no due date";
        return to!string(idx + 1) ~ ". [" ~ task.priority ~ "] [" ~ dueText ~ "] " ~ task.title;
    }

    void refreshLists()
    {
        auto pendingText = appender!string();
        foreach (i, task; _pending)
        {
            pendingText.put(renderTask(cast(int)i, task));
            pendingText.put("\n");
        }

        auto doneText = appender!string();
        foreach (i, task; _done)
        {
            doneText.put(renderTask(cast(int)i, task));
            doneText.put("\n");
        }

        _pendingBox.text = to!dstring(pendingText.data);
        _doneBox.text = to!dstring(doneText.data);
    }

    bool onAddTask()
    {
        auto title = to!string(_titleEdit.text).strip();
        auto due = to!string(_dueEdit.text).strip();
        auto priority = normalizedPriority(to!string(_priorityEdit.text));

        if (title.length == 0 || title == "Task title")
        {
            showError("Task title is required.");
            return true;
        }

        if (due == "Due YYYY-MM-DD (optional)")
        {
            due = "";
        }

        if (due.length > 0 && due.length != 10)
        {
            showError("Due date should look like YYYY-MM-DD or be left empty.");
            return true;
        }

        _pending ~= Task(title, due, priority);
        _titleEdit.text = ""d;
        _dueEdit.text = ""d;
        _priorityEdit.text = "medium"d;
        refreshLists();
        return true;
    }

    bool onMarkDone()
    {
        auto idx = parseIndex(to!string(_pendingIndexEdit.text));
        if (idx < 0 || idx >= cast(int)_pending.length)
        {
            showError("Pending index is out of range.");
            return true;
        }
        _done ~= _pending[idx];
        _pending = _pending[0 .. idx] ~ _pending[idx + 1 .. $];
        refreshLists();
        return true;
    }

    bool onRestoreDone()
    {
        auto idx = parseIndex(to!string(_doneIndexEdit.text));
        if (idx < 0 || idx >= cast(int)_done.length)
        {
            showError("Done index is out of range.");
            return true;
        }
        _pending ~= _done[idx];
        _done = _done[0 .. idx] ~ _done[idx + 1 .. $];
        refreshLists();
        return true;
    }

    bool onDeletePending()
    {
        auto idx = parseIndex(to!string(_pendingIndexEdit.text));
        if (idx < 0 || idx >= cast(int)_pending.length)
        {
            showError("Pending index is out of range.");
            return true;
        }
        _pending = _pending[0 .. idx] ~ _pending[idx + 1 .. $];
        refreshLists();
        return true;
    }

    bool onDeleteDone()
    {
        auto idx = parseIndex(to!string(_doneIndexEdit.text));
        if (idx < 0 || idx >= cast(int)_done.length)
        {
            showError("Done index is out of range.");
            return true;
        }
        _done = _done[0 .. idx] ~ _done[idx + 1 .. $];
        refreshLists();
        return true;
    }

    void saveTodos()
    {
        auto outText = appender!string();
        foreach (task; _pending)
        {
            outText.put(task.title);
            outText.put("\t");
            outText.put(task.dueDate);
            outText.put("\t");
            outText.put(task.priority);
            outText.put("\n");
        }

        outText.put(DONE_SEPARATOR);
        outText.put("\n");

        foreach (task; _done)
        {
            outText.put(task.title);
            outText.put("\t");
            outText.put(task.dueDate);
            outText.put("\t");
            outText.put(task.priority);
            outText.put("\n");
        }

        write(DATA_FILE, outText.data);
    }

    void loadTodos()
    {
        _pending.length = 0;
        _done.length = 0;

        if (!exists(DATA_FILE))
        {
            return;
        }

        bool doneSection = false;
        foreach (rawLine; readText(DATA_FILE).splitLines())
        {
            auto line = rawLine.strip();
            if (line.length == 0)
            {
                continue;
            }
            if (line == DONE_SEPARATOR)
            {
                doneSection = true;
                continue;
            }

            auto parts = line.split("\t");
            Task task;
            if (parts.length == 1)
            {
                task = Task(parts[0], "", "medium");
            }
            else
            {
                task.title = parts[0].strip();
                task.dueDate = parts.length > 1 ? parts[1].strip() : "";
                task.priority = parts.length > 2 ? normalizedPriority(parts[2]) : "medium";
            }

            if (doneSection)
            {
                _done ~= task;
            }
            else
            {
                _pending ~= task;
            }
        }
    }

public:
    void saveOnExit()
    {
        saveTodos();
    }
}

extern (C) int UIAppMain(string[] args)
{
    auto window = Platform.instance.createWindow("DlangUI Todo App"d, null, WindowFlag.Resizable | WindowFlag.ExpandSize, 980, 620);

    auto todoView = new TodoView();
    window.mainWidget = todoView;

    window.show();
    auto result = Platform.instance.enterMessageLoop();
    todoView.saveOnExit();
    return result;
}
