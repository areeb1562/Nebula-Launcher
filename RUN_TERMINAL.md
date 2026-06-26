# Nebula Launcher - Terminal Quickstart Guide

This file explains how to set up, configure, and run **Nebula Launcher** from your terminal.

---

## 🛠️ Step 1: Install Dependencies

From the workspace root (`c:\Project\Nebula Launcher`), run the following command to install all dependencies for both the Express backend and React frontend concurrently:

```bash
npm run install:all
```

*Note: This command installs the root package dependencies (`concurrently`), the server dependencies (`express`, `mysql2`, `sharp`, `multer`), and the client dependencies (`react`, `framer-motion`, `tailwindcss`, `vite`).*

---

## ⚙️ Step 2: Configure Environment

Open the `.env` file in the project root and make sure it has your MySQL database details.
Out of the box, we have pre-configured it with your verified local MySQL connection:

```env
PORT=5000
HOST=http://localhost:5000

# Connection URL format (user:password@host:port/database)
DATABASE_URL=mysql://root:ab123456@localhost:3306/nebula_launcher

SECRET_KEY=your-secret-key-here-change-in-production
ALGORITHM=HS256
ACCESS_TOKEN_EXPIRE_MINUTES=30
APP_NAME=Nebula Launcher
DEBUG=true
```

---

## 🚀 Step 3: Run the Application

Start both the backend server and frontend Vite development server concurrently by executing:

```bash
npm start
```

Once running:
* 🖥️ **Standalone Window**: The backend will automatically launch Google Chrome (or Microsoft Edge) in **App Mode** (`--app`), which opens a dedicated, borderless desktop window without URL bars or tabs.
* **Frontend Web App**: Also manually available at: **`http://localhost:3000`**
* **Backend API**: running at: **`http://localhost:5000`**
* **Database Setup**: On startup, the backend will automatically:
  1. Check connection to your local MySQL server.
  2. Create the `nebula_launcher` database if it is missing.
  3. Generate the required tables (`games` and `settings`).
  4. Seed 6 default console games (Elden Ring, Ghost of Tsushima, Forza Horizon 5, Red Dead Redemption 2, The Witcher 3, Cyberpunk 2077) with placeholder image vectors.

---

## 🎮 Step 4: Controls & Navigation

Nebula Launcher features **Dynamic Input Detection** that fades between button glyph layouts in 150ms depending on which input you touch.

### Keyboard Mappings:
* **WASD / Arrow Keys**: Move focus / navigate cards
* **Enter**: Select / Confirm / Play Game
* **Escape**: Go Back / Exit view
* **Tab**: Open Menu (Toggle between Main Dashboard & Library view)

### Controller Mappings (Xbox / PlayStation):
* **D-Pad / Left Stick**: Move focus / navigate cards
* **A / Cross (✕)**: Select / Confirm / Play Game
* **B / Circle (◯)**: Go Back / Exit view
* **Menu Button (☰)**: Open Menu (Toggle between Main Dashboard & Library view)

---

## 🖥️ Running as Tauri App (Optional)

If you have Rust and Cargo installed, you can build and run this app as a native Windows desktop client:

```bash
# Run in development mode wrapped in Tauri
npx tauri dev

# Build final native standalone executable
npx tauri build
```
