# Architecture

<!-- Keep this current with every structural change; agents read it before planning. -->

## Overview

Not decided yet (Q-003). The product comes first: [`SCOPE.md`](SCOPE.md) describes what the app does; the parts below follow once the maintainer has approved it.

## Components

| Component | Responsibility | Depends on |
|---|---|---|

## Data storage

On the user's phone. A copy goes to Google Drive or Nextcloud only if the user turns the backup on. Format and migrations: Q-003.

## Boundaries

The app works fully without a network. Only the backup and the AI access may use it, and both are off by default.
