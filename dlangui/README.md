# Windows Todo App (Dlang + DlangUI)

A Windows todo app built with Dlang and the DlangUI framework.

## Features

- Add tasks with optional due date and priority
- Move tasks from Pending to Done and back
- Delete tasks from either list
- Save manually with a Save button
- Load saved tasks on startup

## Requirements

- Windows
- DMD (or another supported D compiler)
- Dub package manager

## Build

```powershell
dub build
```

## Run

```powershell
dub run
```

## Usage

- Enter a task title, due date (`YYYY-MM-DD` optional), and priority (`high|medium|low`).
- Click `Add`.
- Use 1-based index fields for move/delete actions.
- Click `Save` to persist immediately.

## Data file

- Tasks are stored in `todo_data_dlangui.txt` in the working directory.
