# Windows Todo App (Dlang)

This is a native Windows Todo app written in Dlang using the Win32 API.

## Features

- Add todo items
- Optional due date per task (`YYYY-MM-DD`)
- Priority levels (`High`, `Medium`, `Low`)
- Move items between `Pending` and `Done`
- Sort modes:
	- `Priority (High first)`
	- `Due Date (Soon first)`
	- `Title (A-Z)`
- Delete selected items
- Save todos to `todo_data.txt`
- Auto-save on close and auto-load on startup

## Requirements

- Windows
- [D compiler](https://dlang.org/download.html) (`dmd`)
- [Dub](https://dub.pm/)

## Build

From the project root:

```powershell
dub build
```

## Run

```powershell
dub run
```

If `dub run` does not start a GUI window with your setup, run the built executable directly from the `.dub` build output, or build with release flags:

```powershell
dub build --build=release
```

## Notes

- Data is persisted in `todo_data.txt` in the current working directory.
- The layout is responsive when resizing the window.
- Existing plain-text tasks from older versions are loaded as `Medium` priority with no due date.
- Click `Sort` after choosing a sort mode to re-order both lists.
