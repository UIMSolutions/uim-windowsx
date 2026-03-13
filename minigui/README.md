# Windows Todo App (D + arsd.minigui)

A simple Windows todo app built with D and `arsd.minigui`.

## Features

- Add tasks with optional due date and priority
- Move tasks between Pending and Done using indices
- Delete tasks from either list
- Save manually and auto-save on close
- Load data from `todo_data_minigui.txt` on startup

## Build

```powershell
dub build
```

## Run

```powershell
dub run
```

## Notes

- This project targets `arsd-official:minigui` version `~>11.5.3` for better compatibility with standard D toolchains.
- Due date format is expected to be `YYYY-MM-DD` (basic format validation only).
