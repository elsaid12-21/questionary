# Questionary Mobile App

The official native mobile companion to the Questionary learning platform.

This Flutter project is the mobile version of the Questionary web app located in the sibling `Frontend/` folder. It preserves the same dark / indigo / purple / glassmorphism design language while reshaping every flow for native mobile UX (bottom navigation, large touch targets, safe areas, floating AI assistant button).

## Status

UI scaffolding complete for the screens listed below. State is local / mocked — wiring to the real backend (`../Backend`) is a follow-up step.

## Stack

- **Flutter** ≥ 3.22 (Dart 3)
- **flutter_riverpod** — state management
- **go_router** — declarative routing
- **dio** — HTTP client (ready to wire to the Backend)
- **flutter_secure_storage** — auth token storage
- **google_fonts** — Inter font family (matches web frontend)
- **flutter_animate** — entry animations
- **file_picker** — PDF uploads

## Project structure

```
lib/
├── main.dart                      # App entry point
├── core/
│   ├── theme/                     # AppColors, AppTypography, AppSpacing, AppTheme
│   ├── widgets/                   # Reusable UI atoms (GlowLogo, GlassCard, PrimaryButton, ...)
│   ├── router/                    # go_router configuration & guards
│   └── constants/                 # App-wide constants
├── shell/                         # Main scaffold w/ bottom nav + FAB
└── features/
    ├── splash/
    ├── auth/                      # Login + Register
    ├── home/                      # Dashboard
    ├── quiz/                      # Quiz library + sessions
    ├── flashcards/                # Decks + study mode
    ├── files/                     # PDF library + uploads
    └── summaries/                 # AI-generated summaries
```

## Setup

This repo only ships Dart source + `pubspec.yaml`. Generate the platform folders (Android, iOS, Web, Windows, etc.) once before the first run:

```bash
cd Questionary_Mobile_App

# 1) Scaffold the platform folders without touching lib/
flutter create . --platforms=android,ios --org com.questionary --project-name questionary_mobile_app

# 2) Install dependencies
flutter pub get

# 3) Run on a device / emulator
flutter run
```

> The `flutter create .` command is non-destructive — it only adds the missing `android/`, `ios/`, etc. folders and won't overwrite anything inside `lib/`.

## Design language (preserved from web)

| Token              | Value                          | Notes                                  |
| ------------------ | ------------------------------ | -------------------------------------- |
| Background         | `#08080C`                      | Near-black, premium dark               |
| Surface            | `#0F0F14`                      | Card / sheet                           |
| Glass border       | `rgba(255,255,255,0.10)`       | Subtle white border on cards           |
| Indigo (primary)   | `#6366F1`                      | Tailwind indigo-500 — brand            |
| Purple             | `#A855F7`                      | Tailwind purple-500 — gradient partner |
| Glow shadow        | `rgba(99,102,241,0.25)` 20px   | Indigo halo on logo + primary buttons  |
| Gradient headline  | indigo-200 → purple-500        | "Master anything with Questionary"     |
| Text primary       | `#FAFAFA`                      |                                        |
| Text secondary     | `#A1A1AA`                      |                                        |
| Radius (cards)     | 16–20 px                       |                                        |
| Radius (buttons)   | 12–14 px                       |                                        |
| Font               | Inter (loaded via google_fonts)|                                        |

## Mobile UX adjustments vs. web

- Top desktop navbar → **Top app bar** with glowing Q logo + avatar button
- Center horizontal nav links → **Bottom navigation** (Home · Quiz · Flashcards · Files · Summaries)
- Card grid → **Stacked vertical cards** with mobile-first padding & spacing
- Sticky chatbot widget → **Floating circular AI button** (glowing indigo) above the bottom nav
- Hover effects → **Pressed-state ripples** (Material) / scale animations (Cupertino-friendly)
- All touch targets ≥ 48 dp; respect device safe areas everywhere
