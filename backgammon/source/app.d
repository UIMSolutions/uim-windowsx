module app;

version (Windows):

import core.sys.windows.windows;
import std.array : appender;
import std.algorithm.sorting : sort;
import std.file : exists, readText, write;
import std.string : replace, split, splitLines, strip, toStringz;

pragma(lib, "user32.lib");
pragma(lib, "gdi32.lib");

enum int IDC_INPUT = 101;
enum int IDC_DUE = 102;
enum int IDC_PRIORITY = 103;
enum int IDC_SORT_MODE = 104;
enum int IDC_PENDING = 105;
enum int IDC_DONE = 106;
enum int IDC_ADD = 201;
enum int IDC_SORT = 202;
enum int IDC_MARK_DONE = 203;
enum int IDC_MARK_PENDING = 204;
enum int IDC_DELETE = 205;
enum int IDC_SAVE = 206;

enum string DATA_FILE = "todo_data.txt";
enum string DONE_SEPARATOR = "---DONE---";

enum int PRIORITY_LOW = 1;
enum int PRIORITY_MEDIUM = 2;
enum int PRIORITY_HIGH = 3;

enum int SORT_PRIORITY = 0;
enum int SORT_DUE_DATE = 1;
enum int SORT_TITLE = 2;

struct Task
{
    string title;
    string dueDate;
    int priority;
}

HWND gInput;
HWND gDueInput;
HWND gPriorityCombo;
HWND gSortCombo;
HWND gPendingList;
HWND gDoneList;
HWND gAddButton;
HWND gSortButton;
HWND gDoneButton;
HWND gPendingButton;
HWND gDeleteButton;
HWND gSaveButton;

Task[] gPending;
Task[] gDone;

int gSortMode = SORT_PRIORITY;

ushort loword(size_t value)
{
    return cast(ushort)(value & 0xFFFF);
}

ushort hiword(size_t value)
{
    return cast(ushort)((value >> 16) & 0xFFFF);
}

void addListItem(HWND listHandle, string text)
{
    SendMessageA(listHandle, LB_ADDSTRING, 0, cast(LPARAM)toStringz(text));
}

void addComboItem(HWND comboHandle, string text)
{
    SendMessageA(comboHandle, CB_ADDSTRING, 0, cast(LPARAM)toStringz(text));
}

int selectedIndex(HWND listHandle)
{
    return cast(int)SendMessageA(listHandle, LB_GETCURSEL, 0, 0);
}

int selectedComboIndex(HWND comboHandle)
{
    return cast(int)SendMessageA(comboHandle, CB_GETCURSEL, 0, 0);
}

void setComboIndex(HWND comboHandle, int idx)
{
    SendMessageA(comboHandle, CB_SETCURSEL, cast(WPARAM)idx, 0);
}

bool isDigits(string text)
{
    foreach (ch; text)
    {
        if (ch < '0' || ch > '9')
        {
            return false;
        }
    }
    return text.length > 0;
}

bool isValidDueDate(string dueDate)
{
    if (dueDate.length == 0)
    {
        return true;
    }

    if (dueDate.length != 10)
    {
        return false;
    }

    if (dueDate[4] != '-' || dueDate[7] != '-')
    {
        return false;
    }

    auto year = dueDate[0 .. 4];
    auto month = dueDate[5 .. 7];
    auto day = dueDate[8 .. 10];
    if (!isDigits(year) || !isDigits(month) || !isDigits(day))
    {
        return false;
    }

    auto monthValue = (month[0] - '0') * 10 + (month[1] - '0');
    auto dayValue = (day[0] - '0') * 10 + (day[1] - '0');

    if (monthValue < 1 || monthValue > 12)
    {
        return false;
    }

    if (dayValue < 1 || dayValue > 31)
    {
        return false;
    }

    return true;
}

string normalizeField(string text)
{
    auto value = text.strip();
    value = value.replace("\t", " ");
    return value;
}

string priorityLabel(int priority)
{
    switch (priority)
    {
    case PRIORITY_HIGH:
        return "H";
    case PRIORITY_MEDIUM:
        return "M";
    case PRIORITY_LOW:
        return "L";
    default:
        return "M";
    }
}

int selectedPriority()
{
    auto idx = selectedComboIndex(gPriorityCombo);
    if (idx == 0)
    {
        return PRIORITY_HIGH;
    }
    if (idx == 2)
    {
        return PRIORITY_LOW;
    }
    return PRIORITY_MEDIUM;
}

int prioritySortValue(int priority)
{
    switch (priority)
    {
    case PRIORITY_HIGH:
        return 3;
    case PRIORITY_MEDIUM:
        return 2;
    case PRIORITY_LOW:
        return 1;
    default:
        return 2;
    }
}

string dueSortValue(string dueDate)
{
    if (dueDate.length == 0)
    {
        return "9999-99-99";
    }
    return dueDate;
}

string formatTask(Task task)
{
    auto dueText = task.dueDate.length > 0 ? task.dueDate : "No due date";
    return "[" ~ priorityLabel(task.priority) ~ "] [" ~ dueText ~ "] " ~ task.title;
}

bool taskLess(Task a, Task b)
{
    if (gSortMode == SORT_DUE_DATE)
    {
        auto da = dueSortValue(a.dueDate);
        auto db = dueSortValue(b.dueDate);
        if (da != db)
        {
            return da < db;
        }

        auto pa = prioritySortValue(a.priority);
        auto pb = prioritySortValue(b.priority);
        if (pa != pb)
        {
            return pa > pb;
        }
        return a.title < b.title;
    }

    if (gSortMode == SORT_TITLE)
    {
        if (a.title != b.title)
        {
            return a.title < b.title;
        }

        auto pa = prioritySortValue(a.priority);
        auto pb = prioritySortValue(b.priority);
        if (pa != pb)
        {
            return pa > pb;
        }
        return dueSortValue(a.dueDate) < dueSortValue(b.dueDate);
    }

    auto pa = prioritySortValue(a.priority);
    auto pb = prioritySortValue(b.priority);
    if (pa != pb)
    {
        return pa > pb;
    }

    auto da = dueSortValue(a.dueDate);
    auto db = dueSortValue(b.dueDate);
    if (da != db)
    {
        return da < db;
    }

    return a.title < b.title;
}

void applySort()
{
    gSortMode = selectedComboIndex(gSortCombo);
    if (gSortMode < SORT_PRIORITY || gSortMode > SORT_TITLE)
    {
        gSortMode = SORT_PRIORITY;
    }

    sort!taskLess(gPending);
    sort!taskLess(gDone);
}

string controlText(HWND control)
{
    auto length = GetWindowTextLengthA(control);
    if (length <= 0)
    {
        return "";
    }

    auto buffer = new char[length + 1];
    GetWindowTextA(control, buffer.ptr, length + 1);
    return buffer[0 .. length].idup;
}

void refreshList(HWND listHandle, string[] items)
{
    SendMessageA(listHandle, LB_RESETCONTENT, 0, 0);
    foreach (item; items)
    {
        addListItem(listHandle, item);
    }
}

void refreshTaskList(HWND listHandle, Task[] tasks)
{
    SendMessageA(listHandle, LB_RESETCONTENT, 0, 0);
    foreach (task; tasks)
    {
        addListItem(listHandle, formatTask(task));
    }
}

void refreshUI()
{
    refreshTaskList(gPendingList, gPending);
    refreshTaskList(gDoneList, gDone);
}

void saveTodos()
{
    auto outText = appender!string();

    foreach (task; gPending)
    {
        outText.put(normalizeField(task.title));
        outText.put("\t");
        outText.put(normalizeField(task.dueDate));
        outText.put("\t");
        outText.put(priorityLabel(task.priority));
        outText.put("\n");
    }

    outText.put(DONE_SEPARATOR);
    outText.put("\n");

    foreach (task; gDone)
    {
        outText.put(normalizeField(task.title));
        outText.put("\t");
        outText.put(normalizeField(task.dueDate));
        outText.put("\t");
        outText.put(priorityLabel(task.priority));
        outText.put("\n");
    }

    write(DATA_FILE, outText.data);
}

void loadTodos()
{
    gPending.length = 0;
    gDone.length = 0;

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
            task.title = parts[0];
            task.dueDate = "";
            task.priority = PRIORITY_MEDIUM;
        }
        else
        {
            task.title = parts[0].strip();
            task.dueDate = parts.length > 1 ? parts[1].strip() : "";

            auto pri = parts.length > 2 ? parts[2].strip() : "M";
            if (pri == "H")
            {
                task.priority = PRIORITY_HIGH;
            }
            else if (pri == "L")
            {
                task.priority = PRIORITY_LOW;
            }
            else
            {
                task.priority = PRIORITY_MEDIUM;
            }
        }

        if (doneSection)
        {
            gDone ~= task;
        }
        else
        {
            gPending ~= task;
        }
    }

    applySort();
}

void resizeLayout(HWND hwnd)
{
    RECT rc;
    GetClientRect(hwnd, &rc);

    int width = rc.right - rc.left;
    int height = rc.bottom - rc.top;

    int margin = 12;
    int topRowHeight = 28;
    int buttonHeight = 30;
    int bottomHeight = buttonHeight + margin;

    int rowGap = 8;
    int secondRowTop = margin + topRowHeight + rowGap;

    int listTop = secondRowTop + topRowHeight + margin;
    int listBottom = height - bottomHeight - margin;
    if (listBottom < listTop + 80)
    {
        listBottom = listTop + 80;
    }
    int listHeight = listBottom - listTop;

    int colGap = 12;
    int colWidth = (width - margin * 2 - colGap) / 2;
    if (colWidth < 120)
    {
        colWidth = 120;
    }

    int addWidth = 100;
    int inputWidth = width - margin * 2 - addWidth - colGap;
    if (inputWidth < 120)
    {
        inputWidth = 120;
    }

    MoveWindow(gInput, margin, margin, inputWidth, topRowHeight, TRUE);
    MoveWindow(gAddButton, margin + inputWidth + colGap, margin, addWidth, topRowHeight, TRUE);

    int dueWidth = 150;
    int priorityWidth = 120;
    int sortComboWidth = 210;
    int sortButtonWidth = 80;

    MoveWindow(gDueInput, margin, secondRowTop, dueWidth, topRowHeight, TRUE);
    MoveWindow(gPriorityCombo, margin + dueWidth + colGap, secondRowTop, priorityWidth, topRowHeight + 200, TRUE);
    MoveWindow(
        gSortCombo,
        margin + dueWidth + colGap + priorityWidth + colGap,
        secondRowTop,
        sortComboWidth,
        topRowHeight + 200,
        TRUE
    );
    MoveWindow(
        gSortButton,
        margin + dueWidth + colGap + priorityWidth + colGap + sortComboWidth + colGap,
        secondRowTop,
        sortButtonWidth,
        topRowHeight,
        TRUE
    );

    MoveWindow(gPendingList, margin, listTop, colWidth, listHeight, TRUE);
    MoveWindow(gDoneList, margin + colWidth + colGap, listTop, colWidth, listHeight, TRUE);

    int buttonY = listBottom + margin;
    int buttonWidth = (width - margin * 2 - 3 * colGap) / 4;

    MoveWindow(gDoneButton, margin, buttonY, buttonWidth, buttonHeight, TRUE);
    MoveWindow(gPendingButton, margin + (buttonWidth + colGap), buttonY, buttonWidth, buttonHeight, TRUE);
    MoveWindow(gDeleteButton, margin + 2 * (buttonWidth + colGap), buttonY, buttonWidth, buttonHeight, TRUE);
    MoveWindow(gSaveButton, margin + 3 * (buttonWidth + colGap), buttonY, buttonWidth, buttonHeight, TRUE);
}

extern (Windows) LRESULT windowProc(HWND hwnd, UINT msg, WPARAM wParam, LPARAM lParam)
{
    switch (msg)
    {
    case WM_CREATE:
        gInput = CreateWindowExA(
            0,
            "EDIT".toStringz,
            "".toStringz,
            WS_CHILD | WS_VISIBLE | WS_BORDER | ES_AUTOHSCROLL,
            0,
            0,
            0,
            0,
            hwnd,
            cast(HMENU)IDC_INPUT,
            cast(HINSTANCE)GetWindowLongPtrA(hwnd, GWLP_HINSTANCE),
            null
        );

        gAddButton = CreateWindowExA(
            0,
            "BUTTON".toStringz,
            "Add".toStringz,
            WS_CHILD | WS_VISIBLE | BS_PUSHBUTTON,
            0,
            0,
            0,
            0,
            hwnd,
            cast(HMENU)IDC_ADD,
            cast(HINSTANCE)GetWindowLongPtrA(hwnd, GWLP_HINSTANCE),
            null
        );

        gDueInput = CreateWindowExA(
            0,
            "EDIT".toStringz,
            "YYYY-MM-DD (optional)".toStringz,
            WS_CHILD | WS_VISIBLE | WS_BORDER | ES_AUTOHSCROLL,
            0,
            0,
            0,
            0,
            hwnd,
            cast(HMENU)IDC_DUE,
            cast(HINSTANCE)GetWindowLongPtrA(hwnd, GWLP_HINSTANCE),
            null
        );

        gPriorityCombo = CreateWindowExA(
            0,
            "COMBOBOX".toStringz,
            "".toStringz,
            WS_CHILD | WS_VISIBLE | CBS_DROPDOWNLIST | WS_VSCROLL,
            0,
            0,
            0,
            0,
            hwnd,
            cast(HMENU)IDC_PRIORITY,
            cast(HINSTANCE)GetWindowLongPtrA(hwnd, GWLP_HINSTANCE),
            null
        );

        addComboItem(gPriorityCombo, "High");
        addComboItem(gPriorityCombo, "Medium");
        addComboItem(gPriorityCombo, "Low");
        setComboIndex(gPriorityCombo, 1);

        gSortCombo = CreateWindowExA(
            0,
            "COMBOBOX".toStringz,
            "".toStringz,
            WS_CHILD | WS_VISIBLE | CBS_DROPDOWNLIST | WS_VSCROLL,
            0,
            0,
            0,
            0,
            hwnd,
            cast(HMENU)IDC_SORT_MODE,
            cast(HINSTANCE)GetWindowLongPtrA(hwnd, GWLP_HINSTANCE),
            null
        );

        addComboItem(gSortCombo, "Priority (High first)");
        addComboItem(gSortCombo, "Due Date (Soon first)");
        addComboItem(gSortCombo, "Title (A-Z)");
        setComboIndex(gSortCombo, SORT_PRIORITY);

        gSortButton = CreateWindowExA(
            0,
            "BUTTON".toStringz,
            "Sort".toStringz,
            WS_CHILD | WS_VISIBLE | BS_PUSHBUTTON,
            0,
            0,
            0,
            0,
            hwnd,
            cast(HMENU)IDC_SORT,
            cast(HINSTANCE)GetWindowLongPtrA(hwnd, GWLP_HINSTANCE),
            null
        );

        gPendingList = CreateWindowExA(
            WS_EX_CLIENTEDGE,
            "LISTBOX".toStringz,
            "".toStringz,
            WS_CHILD | WS_VISIBLE | WS_VSCROLL | LBS_NOTIFY,
            0,
            0,
            0,
            0,
            hwnd,
            cast(HMENU)IDC_PENDING,
            cast(HINSTANCE)GetWindowLongPtrA(hwnd, GWLP_HINSTANCE),
            null
        );

        gDoneList = CreateWindowExA(
            WS_EX_CLIENTEDGE,
            "LISTBOX".toStringz,
            "".toStringz,
            WS_CHILD | WS_VISIBLE | WS_VSCROLL | LBS_NOTIFY,
            0,
            0,
            0,
            0,
            hwnd,
            cast(HMENU)IDC_DONE,
            cast(HINSTANCE)GetWindowLongPtrA(hwnd, GWLP_HINSTANCE),
            null
        );

        gDoneButton = CreateWindowExA(
            0,
            "BUTTON".toStringz,
            "Mark Done".toStringz,
            WS_CHILD | WS_VISIBLE | BS_PUSHBUTTON,
            0,
            0,
            0,
            0,
            hwnd,
            cast(HMENU)IDC_MARK_DONE,
            cast(HINSTANCE)GetWindowLongPtrA(hwnd, GWLP_HINSTANCE),
            null
        );

        gPendingButton = CreateWindowExA(
            0,
            "BUTTON".toStringz,
            "Mark Pending".toStringz,
            WS_CHILD | WS_VISIBLE | BS_PUSHBUTTON,
            0,
            0,
            0,
            0,
            hwnd,
            cast(HMENU)IDC_MARK_PENDING,
            cast(HINSTANCE)GetWindowLongPtrA(hwnd, GWLP_HINSTANCE),
            null
        );

        gDeleteButton = CreateWindowExA(
            0,
            "BUTTON".toStringz,
            "Delete Selected".toStringz,
            WS_CHILD | WS_VISIBLE | BS_PUSHBUTTON,
            0,
            0,
            0,
            0,
            hwnd,
            cast(HMENU)IDC_DELETE,
            cast(HINSTANCE)GetWindowLongPtrA(hwnd, GWLP_HINSTANCE),
            null
        );

        gSaveButton = CreateWindowExA(
            0,
            "BUTTON".toStringz,
            "Save".toStringz,
            WS_CHILD | WS_VISIBLE | BS_PUSHBUTTON,
            0,
            0,
            0,
            0,
            hwnd,
            cast(HMENU)IDC_SAVE,
            cast(HINSTANCE)GetWindowLongPtrA(hwnd, GWLP_HINSTANCE),
            null
        );

        loadTodos();
        refreshUI();
        resizeLayout(hwnd);
        return 0;

    case WM_SIZE:
        resizeLayout(hwnd);
        return 0;

    case WM_COMMAND:
        immutable controlId = loword(cast(size_t)wParam);
        immutable notifyCode = hiword(cast(size_t)wParam);

        if (notifyCode == BN_CLICKED)
        {
            switch (controlId)
            {
            case IDC_ADD:
                auto text = normalizeField(controlText(gInput));
                auto due = normalizeField(controlText(gDueInput));
                if (due == "YYYY-MM-DD (optional)")
                {
                    due = "";
                }

                if (!isValidDueDate(due))
                {
                    MessageBoxA(
                        hwnd,
                        "Due date must be YYYY-MM-DD (or empty).".toStringz,
                        "Invalid Date".toStringz,
                        MB_OK | MB_ICONWARNING
                    );
                    return 0;
                }

                if (text.length > 0)
                {
                    gPending ~= Task(text, due, selectedPriority());
                    applySort();
                    SetWindowTextA(gInput, "".toStringz);
                    SetWindowTextA(gDueInput, "".toStringz);
                    setComboIndex(gPriorityCombo, 1);
                    refreshUI();
                }
                return 0;

            case IDC_SORT:
                applySort();
                refreshUI();
                return 0;

            case IDC_MARK_DONE:
                auto idx = selectedIndex(gPendingList);
                if (idx >= 0 && idx < cast(int)gPending.length)
                {
                    gDone ~= gPending[idx];
                    gPending = gPending[0 .. idx] ~ gPending[idx + 1 .. $];
                    applySort();
                    refreshUI();
                }
                return 0;

            case IDC_MARK_PENDING:
                auto idx = selectedIndex(gDoneList);
                if (idx >= 0 && idx < cast(int)gDone.length)
                {
                    gPending ~= gDone[idx];
                    gDone = gDone[0 .. idx] ~ gDone[idx + 1 .. $];
                    applySort();
                    refreshUI();
                }
                return 0;

            case IDC_DELETE:
                auto pendingIdx = selectedIndex(gPendingList);
                if (pendingIdx >= 0 && pendingIdx < cast(int)gPending.length)
                {
                    gPending = gPending[0 .. pendingIdx] ~ gPending[pendingIdx + 1 .. $];
                    applySort();
                    refreshUI();
                    return 0;
                }

                auto doneIdx = selectedIndex(gDoneList);
                if (doneIdx >= 0 && doneIdx < cast(int)gDone.length)
                {
                    gDone = gDone[0 .. doneIdx] ~ gDone[doneIdx + 1 .. $];
                    applySort();
                    refreshUI();
                }
                return 0;

            case IDC_SAVE:
                saveTodos();
                MessageBoxA(hwnd, "Saved todo_data.txt".toStringz, "Todo".toStringz, MB_OK | MB_ICONINFORMATION);
                return 0;

            default:
                break;
            }
        }
        return DefWindowProcA(hwnd, msg, wParam, lParam);

    case WM_DESTROY:
        saveTodos();
        PostQuitMessage(0);
        return 0;

    default:
        return DefWindowProcA(hwnd, msg, wParam, lParam);
    }
}

extern (Windows) int WinMain(HINSTANCE hInstance, HINSTANCE hPrevInstance, LPSTR lpCmdLine, int nCmdShow)
{
    enum className = "DlangTodoApp";

    WNDCLASSEXA wc;
    wc.cbSize = wc.sizeof;
    wc.style = CS_HREDRAW | CS_VREDRAW;
    wc.lpfnWndProc = cast(WNDPROC)&windowProc;
    wc.cbClsExtra = 0;
    wc.cbWndExtra = 0;
    wc.hInstance = hInstance;
    wc.hIcon = LoadIconW(null, IDI_APPLICATION);
    wc.hCursor = LoadCursorW(null, IDC_ARROW);
    wc.hbrBackground = cast(HBRUSH)(COLOR_WINDOW + 1);
    wc.lpszMenuName = null;
    wc.lpszClassName = className.toStringz;
    wc.hIconSm = LoadIconW(null, IDI_APPLICATION);

    if (RegisterClassExA(&wc) == 0)
    {
        MessageBoxA(null, "Unable to register window class.".toStringz, "Error".toStringz, MB_OK | MB_ICONERROR);
        return 1;
    }

    auto hwnd = CreateWindowExA(
        0,
        className.toStringz,
        "Todo App (Dlang + Win32)".toStringz,
        WS_OVERLAPPEDWINDOW | WS_VISIBLE,
        CW_USEDEFAULT,
        CW_USEDEFAULT,
        840,
        560,
        null,
        null,
        hInstance,
        null
    );

    if (hwnd is null)
    {
        MessageBoxA(null, "Unable to create main window.".toStringz, "Error".toStringz, MB_OK | MB_ICONERROR);
        return 1;
    }

    ShowWindow(hwnd, nCmdShow);
    UpdateWindow(hwnd);

    MSG msg;
    while (GetMessageA(&msg, null, 0, 0) > 0)
    {
        TranslateMessage(&msg);
        DispatchMessageA(&msg);
    }

    return cast(int)msg.wParam;
}
