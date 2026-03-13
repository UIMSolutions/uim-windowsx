# Windows Todo App (D + DFL)

A Windows todo application built with D and D Forms Library (DFL).

## Features

- Add tasks with optional due date and priority
- Click to select tasks in `Pending` and `Done`
- Move selected tasks between lists
- Delete selected tasks
- Save automatically on close and manually with `Save`
- Persist tasks in `todo_data_dfl.txt`

## Requirements

- Windows
- DMD / Dub
- DFL available via Dub
- If your environment does not already provide the required DFL libraries, you may need the MSVC-based DFL library setup described in the DFL package docs

## Build

```powershell
dub build
```

## Run

```powershell
dub run
```

## Notes

- DFL is Win32-specific.
- Due date validation is intentionally lightweight and expects `YYYY-MM-DD` formatting.
