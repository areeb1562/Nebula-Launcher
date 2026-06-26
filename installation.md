# Nebula Launcher - Installation & Portability Guide

This guide explains how to install and run the **Nebula Launcher** executable on any other Windows system, and how to transfer your existing games database and image assets so you don't lose your setup.

---

## 📋 System Requirements & Dependencies

To run the built launcher on another Windows PC, the target system needs:

1. **Windows 10 or Windows 11 (64-bit)**
2. **Microsoft Visual C++ Redistributable** (Most modern Windows systems already have this installed).
   - If the app fails to launch with an error like *“vcruntime140.dll is missing”* or *“msvcp140.dll was not found”*, download and install the official runtime from Microsoft:
   - [📥 Download Visual C++ Redistributable (x64)](https://aka.ms/vs/17/release/vc_redist.x64.exe)

---

## 🚀 Step-by-Step Installation

### Step 1: Copy the Build Folder
When you build the app, the output files are located in the `build\windows\x64\runner\Release` directory.
1. Copy the entire **`Release`** folder to the other system (you can rename this folder to `Nebula Launcher` or whatever you prefer).
2. Inside that folder, you will find:
   - `nebula_launcher.exe` (The main application launcher)
   - `flutter_windows.dll`, `sqlite3.dll`, `url_launcher_windows_plugin.dll` (Required system library files)
   - `data/` folder (The compiled Flutter application code)
   - `assets/` folder (Your covers, cards, backgrounds, cache, and logos)

### Step 2: Run the Application
1. Open the copied folder on the new system.
2. Double-click **`nebula_launcher.exe`** to run the launcher.

---

## 💾 Transferring Your Existing Data (Database & Images)

If you have already configured games, covers, and settings on your development system, you can migrate them to the new system.

### Part A: Copy the Game Images
1. Locate the `assets` folder inside your build folder (e.g., `Release\assets`).
2. Copy the entire contents of this `assets` directory (specifically `covers`, `cards`, `backgrounds`, `cache`, and `avatars`).
3. Paste them into the `assets` directory next to the `nebula_launcher.exe` on the new system.

### Part B: Copy the Games Database
The launcher stores your games and settings in a local SQLite database in the system's AppData directory.
1. On your **development system**, press `Win + R`, type `%APPDATA%`, and hit **Enter**.
2. Navigate to: `com.nebula\nebula_launcher`
3. Copy the file named **`nebula_launcher.db`**.
4. On the **target system**, run `nebula_launcher.exe` once, then close it (this creates the folder structure).
5. Open `%APPDATA%` on the target system, go to `com.nebula\nebula_launcher`, and paste/overwrite the **`nebula_launcher.db`** file there.

Once both the database and images are placed in their respective locations, the launcher on the new system will display all your games, covers, backgrounds, and settings exactly as they were on your system!
