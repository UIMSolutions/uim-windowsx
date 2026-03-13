module app;

import dfl;

import std.array : appender;
import std.conv : to;
import std.file : exists, readText, write;
import std.string : split, splitLines, strip;

version(Have_dfl)
{
}
else
{
    pragma(lib, "dfl.lib");
}

enum string dataFile = "todo_data_dfl.txt";
enum string doneSeparator = "---DONE---";

struct Task
{
    string title;
    string dueDate;
    string priority;
}

class MainForm : Form
{
private:
    TextBox _titleBox;
    TextBox _dueBox;
    ComboBox _priorityBox;

    ListBox _pendingList;
    ListBox _doneList;

    Button _addButton;
    Button _markDoneButton;
    Button _restoreButton;
    Button _deleteButton;
    Button _saveButton;

    Label _pendingLabel;
    Label _doneLabel;
    Label _statusLabel;

    Task[] _pending;
    Task[] _done;

public:
    this()
    {
        text = "DFL Todo App";
        size = Size(920, 620);
        minimumSize = Size(760, 480);
        startPosition = FormStartPosition.CENTER_SCREEN;
        formBorderStyle = FormBorderStyle.SIZABLE;

        createControls();
        wireEvents();
        loadTodos();
        refreshLists();
    }

private:
    void createControls()
    {
        _titleBox = new TextBox();
        _titleBox.parent = this;
        _titleBox.location = Point(16, 16);
        _titleBox.size = Size(330, 28);
        _titleBox.text = "Task title";

        _dueBox = new TextBox();
        _dueBox.parent = this;
        _dueBox.location = Point(356, 16);
        _dueBox.size = Size(160, 28);
        _dueBox.text = "YYYY-MM-DD";

        _priorityBox = new ComboBox();
        _priorityBox.parent = this;
        _priorityBox.location = Point(526, 16);
        _priorityBox.size = Size(130, 400);
        _priorityBox.dropDownStyle = ComboBoxStyle.DROP_DOWN_LIST;
        _priorityBox.items.addRange(["high", "medium", "low"]);
        _priorityBox.selectedIndex = 1;

        _addButton = new Button();
        _addButton.parent = this;
        _addButton.location = Point(666, 14);
        _addButton.size = Size(100, 32);
        _addButton.text = "Add";

        _saveButton = new Button();
        _saveButton.parent = this;
        _saveButton.location = Point(776, 14);
        _saveButton.size = Size(110, 32);
        _saveButton.text = "Save";

        _pendingLabel = new Label();
        _pendingLabel.parent = this;
        _pendingLabel.location = Point(16, 64);
        _pendingLabel.text = "Pending";
        _pendingLabel.autoSize = true;

        _doneLabel = new Label();
        _doneLabel.parent = this;
        _doneLabel.location = Point(468, 64);
        _doneLabel.text = "Done";
        _doneLabel.autoSize = true;

        _pendingList = new ListBox();
        _pendingList.parent = this;
        _pendingList.location = Point(16, 90);
        _pendingList.size = Size(400, 420);

        _doneList = new ListBox();
        _doneList.parent = this;
        _doneList.location = Point(468, 90);
        _doneList.size = Size(400, 420);

        _markDoneButton = new Button();
        _markDoneButton.parent = this;
        _markDoneButton.location = Point(16, 524);
        _markDoneButton.size = Size(150, 34);
        _markDoneButton.text = "Mark Done";

        _restoreButton = new Button();
        _restoreButton.parent = this;
        _restoreButton.location = Point(176, 524);
        _restoreButton.size = Size(170, 34);
        _restoreButton.text = "Restore To Pending";

        _deleteButton = new Button();
        _deleteButton.parent = this;
        _deleteButton.location = Point(356, 524);
        _deleteButton.size = Size(120, 34);
        _deleteButton.text = "Delete";

        _statusLabel = new Label();
        _statusLabel.parent = this;
        _statusLabel.location = Point(16, 570);
        _statusLabel.size = Size(852, 24);
        _statusLabel.text = "Ready";
    }

    void wireEvents()
    {
        _addButton.click ~= &handleAdd;
        _saveButton.click ~= &handleSave;
        _markDoneButton.click ~= &handleMarkDone;
        _restoreButton.click ~= &handleRestore;
        _deleteButton.click ~= &handleDelete;

        this.closing ~= (Control c, CancelEventArgs e) {
            saveTodos();
        };

        this.resize ~= (Control c, EventArgs e) {
            relayout();
        };
    }

    void relayout()
    {
        int margin = 16;
        int gap = 10;
        int widthAvailable = clientSize.width - margin * 2;
        int heightAvailable = clientSize.height;
        int inputRowY = 16;
        int inputHeight = 28;
        int addWidth = 100;
        int saveWidth = 110;
        int priorityWidth = 130;
        int dueWidth = 160;
        int titleWidth = widthAvailable - dueWidth - priorityWidth - addWidth - saveWidth - gap * 4;
        if (titleWidth < 180)
            titleWidth = 180;

        _titleBox.bounds = Rect(margin, inputRowY, titleWidth, inputHeight);
        _dueBox.bounds = Rect(_titleBox.right + gap, inputRowY, dueWidth, inputHeight);
        _priorityBox.bounds = Rect(_dueBox.right + gap, inputRowY, priorityWidth, 250);
        _addButton.bounds = Rect(_priorityBox.right + gap, inputRowY - 2, addWidth, 32);
        _saveButton.bounds = Rect(_addButton.right + gap, inputRowY - 2, saveWidth, 32);

        int listTop = 90;
        int listHeight = heightAvailable - listTop - 110;
        if (listHeight < 180)
            listHeight = 180;
        int listWidth = (widthAvailable - gap) / 2;

        _pendingLabel.location = Point(margin, 64);
        _doneLabel.location = Point(margin + listWidth + gap, 64);
        _pendingList.bounds = Rect(margin, listTop, listWidth, listHeight);
        _doneList.bounds = Rect(margin + listWidth + gap, listTop, listWidth, listHeight);

        int buttonsY = _pendingList.bottom + 14;
        _markDoneButton.bounds = Rect(margin, buttonsY, 150, 34);
        _restoreButton.bounds = Rect(_markDoneButton.right + gap, buttonsY, 170, 34);
        _deleteButton.bounds = Rect(_restoreButton.right + gap, buttonsY, 120, 34);
        _statusLabel.bounds = Rect(margin, buttonsY + 46, widthAvailable, 24);
    }

    string normalizePriority(string value)
    {
        auto text = value.strip();
        if (text == "high")
            return "high";
        if (text == "low")
            return "low";
        return "medium";
    }

    bool isValidDate(string value)
    {
        if (value.length == 0)
            return true;
        if (value.length != 10)
            return false;
        return value[4] == '-' && value[7] == '-';
    }

    string taskText(Task task)
    {
        auto dueText = task.dueDate.length > 0 ? task.dueDate : "no due date";
        return "[" ~ task.priority ~ "] [" ~ dueText ~ "] " ~ task.title;
    }

    void refreshLists()
    {
        _pendingList.items.clear();
        foreach (task; _pending)
        {
            _pendingList.items.add(taskText(task));
        }

        _doneList.items.clear();
        foreach (task; _done)
        {
            _doneList.items.add(taskText(task));
        }

        _statusLabel.text = "Pending: " ~ to!string(_pending.length) ~ " | Done: " ~ to!string(_done.length);
    }

    void showStatus(string message)
    {
        _statusLabel.text = message;
    }

    void handleAdd(Control sender, EventArgs e)
    {
        auto title = _titleBox.text.to!string.strip();
        auto due = _dueBox.text.to!string.strip();
        if (title == "Task title")
            title = "";
        if (due == "YYYY-MM-DD")
            due = "";

        if (title.length == 0)
        {
            msgBox("Task title is required.");
            return;
        }

        if (!isValidDate(due))
        {
            msgBox("Due date must be empty or use YYYY-MM-DD.");
            return;
        }

        string priority = "medium";
        if (_priorityBox.selectedIndex >= 0)
            priority = normalizePriority(_priorityBox.text.to!string);

        _pending ~= Task(title, due, priority);
        _titleBox.text = "";
        _dueBox.text = "";
        _priorityBox.selectedIndex = 1;
        refreshLists();
        showStatus("Added task.");
    }

    void handleSave(Control sender, EventArgs e)
    {
        saveTodos();
        showStatus("Saved todo_data_dfl.txt");
    }

    void handleMarkDone(Control sender, EventArgs e)
    {
        int idx = _pendingList.selectedIndex;
        if (idx < 0 || idx >= cast(int)_pending.length)
        {
            msgBox("Select a pending task first.");
            return;
        }

        _done ~= _pending[idx];
        _pending = _pending[0 .. idx] ~ _pending[idx + 1 .. $];
        refreshLists();
        showStatus("Moved task to Done.");
    }

    void handleRestore(Control sender, EventArgs e)
    {
        int idx = _doneList.selectedIndex;
        if (idx < 0 || idx >= cast(int)_done.length)
        {
            msgBox("Select a done task first.");
            return;
        }

        _pending ~= _done[idx];
        _done = _done[0 .. idx] ~ _done[idx + 1 .. $];
        refreshLists();
        showStatus("Restored task to Pending.");
    }

    void handleDelete(Control sender, EventArgs e)
    {
        int pendingIndex = _pendingList.selectedIndex;
        if (pendingIndex >= 0 && pendingIndex < cast(int)_pending.length)
        {
            _pending = _pending[0 .. pendingIndex] ~ _pending[pendingIndex + 1 .. $];
            refreshLists();
            showStatus("Deleted pending task.");
            return;
        }

        int doneIndex = _doneList.selectedIndex;
        if (doneIndex >= 0 && doneIndex < cast(int)_done.length)
        {
            _done = _done[0 .. doneIndex] ~ _done[doneIndex + 1 .. $];
            refreshLists();
            showStatus("Deleted done task.");
            return;
        }

        msgBox("Select a task from either list first.");
    }

    void saveTodos()
    {
        auto content = appender!string();
        foreach (task; _pending)
        {
            content.put(task.title);
            content.put("\t");
            content.put(task.dueDate);
            content.put("\t");
            content.put(task.priority);
            content.put("\n");
        }

        content.put(doneSeparator);
        content.put("\n");

        foreach (task; _done)
        {
            content.put(task.title);
            content.put("\t");
            content.put(task.dueDate);
            content.put("\t");
            content.put(task.priority);
            content.put("\n");
        }

        write(dataFile, content.data);
    }

    void loadTodos()
    {
        _pending.length = 0;
        _done.length = 0;

        if (!exists(dataFile))
            return;

        bool doneSection = false;
        foreach (rawLine; readText(dataFile).splitLines())
        {
            auto line = rawLine.strip();
            if (line.length == 0)
                continue;
            if (line == doneSeparator)
            {
                doneSection = true;
                continue;
            }

            auto parts = line.split("\t");
            Task task;
            task.title = parts.length > 0 ? parts[0].strip() : "";
            task.dueDate = parts.length > 1 ? parts[1].strip() : "";
            task.priority = parts.length > 2 ? normalizePriority(parts[2]) : "medium";

            if (doneSection)
                _done ~= task;
            else
                _pending ~= task;
        }
    }
}

int main()
{
    Application.enableVisualStyles();
    Application.setHighDpiMode(HighDpiMode.PER_MONITOR_V2);
    Application.run(new MainForm());
    return 0;
}
