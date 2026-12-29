# Architecture

<!-- Keep this current with every structural change; agents read it before planning. -->

## Overview

A Flutter app (D-016) with one database on the phone. [`SCOPE.md`](SCOPE.md) describes what it does. The code follows the steps in [`BUILD_PLAN.md`](BUILD_PLAN.md), which also holds the planned data model.

## Components

| Component | Responsibility | Depends on |
|---|---|---|
| App (Flutter) | Screens, plans, workouts, charts, progress check | Database |
| Database (SQLite) | Plans, workouts, body data; versioned migrations | - |
| Backup | Copies to Google Drive, Nextcloud or a folder | Database |
| AI hand-over | Shares question and data, reads a pasted answer, shows the changes | Database |
| Expert connection | MCP over the home network, off by default | Database |
| Android part | Notifications, later the links to watch apps | App |

## Data storage

On the user's phone. SQLite, with versioned migrations and a copy before each one (D-017). A copy leaves the app only if the user turns the backup on (D-018). Android's own app backup is switched off.

## Boundaries

The app works fully without a network. Only the backup and the AI access may use it, and both are off by default.
